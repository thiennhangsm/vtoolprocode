import Foundation

/// Write a payload to an absolute path using hotd0g (main-thread XPC).
enum Hotd0gPayloadDeployer {
    enum DeployError: LocalizedError {
        case hotd0gConnect(String)
        case grantFailed(String)
        case notWritable(String)
        case writeFailed(String)
        case verifyFailed(String)

        var errorDescription: String? { localizedDescription }

        var localizedDescription: String {
            switch self {
            case .hotd0gConnect(let d): return d
            case .grantFailed(let d): return d
            case .notWritable(let path): return "Not writable: \(path)"
            case .writeFailed(let d): return d
            case .verifyFailed(let d): return d
            }
        }
    }

    @MainActor
    static func replacePayload(
        at absolutePath: String,
        parentDirectory: String,
        payload: Data,
        removeSidecars suffixes: [String] = [],
        skipSessionSetup: Bool = false,
        log: ((String) -> Void)? = nil
    ) async -> Result<Void, DeployError> {
        let absolutePath = Hotd0gBridge.normalizedGrantPath(absolutePath)
        let parentDirectory = Hotd0gBridge.normalizedGrantPath(parentDirectory)

        if !skipSessionSetup {
            let connect = Hotd0gBridge.connectDict(maxAttempts: IOSVersionPolicy.hotd0gConnectMaxAttempts)
            FlowTrace.log("hotd0g connect ok=\(connect.ok) detail=\(connect.detail)")
            guard connect.ok else {
                let hint = Hotd0gBridge.connectFailureHint(detail: connect.detail)
                return .failure(.hotd0gConnect(hint))
            }
            await Task.yield()
            try? await Task.sleep(nanoseconds: IOSVersionPolicy.hotd0gConnectSettleNanoseconds)

            let carrier = Hotd0gBridge.ensureFileProviderCarrier()
            if IOSVersionPolicy.requiresFileProviderCarrier {
                guard carrier.ok else {
                    return .failure(.hotd0gConnect(carrier.detail))
                }
            }
        }

        let reach = Hotd0gBridge.reachForWrite(path: absolutePath, parentDir: parentDirectory)
        FlowTrace.log("hotd0g reach ok=\(reach.ok) method=\(reach.method) writable=\(reach.writable) \(reach.detail.prefix(120))")
        guard reach.ok else {
            let detail = reach.detail.contains("inode is unknown")
                ? "System access not ready — open Files → On My iPhone once, reboot, and retry."
                : "System write access denied — reboot once and retry."
            return .failure(.grantFailed(detail))
        }
        let writePath = reach.resolved.isEmpty ? absolutePath : reach.resolved
        log?("Access OK (\(reach.method))")

        let status = Hotd0gBridge.statusDict(path: writePath)
        guard status.writable || reach.writable else {
            return .failure(.notWritable(writePath))
        }

        let fm = FileManager.default
        for suffix in suffixes {
            clearFileWithGrant(at: absolutePath + suffix, parentDirectory: parentDirectory)
        }

        let tempPath = writePath + ".vtool-replace"
        do {
            if fm.fileExists(atPath: tempPath) { try fm.removeItem(atPath: tempPath) }
            try payload.write(to: URL(fileURLWithPath: tempPath), options: .atomic)
            if fm.fileExists(atPath: writePath) { try fm.removeItem(atPath: writePath) }
            try fm.moveItem(atPath: tempPath, toPath: writePath)
        } catch {
            try? fm.removeItem(atPath: tempPath)
            do {
                try payload.write(to: URL(fileURLWithPath: writePath), options: [])
            } catch {
                // In-place FileHandle overwrite fallback (matches ScreenTime-style write when directory unlink/rename is restricted)
                if let fh = FileHandle(forWritingAtPath: writePath) {
                    do {
                        try fh.truncate(atOffset: 0)
                        try fh.write(contentsOf: payload)
                        try fh.synchronize()
                        try? fh.close()
                    } catch {
                        try? fh.close()
                        return .failure(.writeFailed(error.localizedDescription))
                    }
                } else {
                    return .failure(.writeFailed(error.localizedDescription))
                }
            }
        }

        guard let readBack = try? Data(contentsOf: URL(fileURLWithPath: writePath)),
              readBack.count == payload.count
        else {
            return .failure(.verifyFailed("Size mismatch after write."))
        }
        // Sweep sidecars again post-write in case accountsd/sqlite re-created WAL during replacement.
        for suffix in suffixes {
            clearFileWithGrant(at: absolutePath + suffix, parentDirectory: parentDirectory)
        }
        return .success(())
    }

    /// Grants access to a sidecar/cache file via hotd0g and deletes or truncates it to 0 bytes.
    @MainActor
    static func clearFileWithGrant(at absolutePath: String, parentDirectory: String) {
        let normPath = Hotd0gBridge.normalizedGrantPath(absolutePath)
        let normParent = Hotd0gBridge.normalizedGrantPath(parentDirectory)
        let reach = Hotd0gBridge.reachForWrite(path: normPath, parentDir: normParent)
        let target = reach.resolved.isEmpty ? normPath : reach.resolved
        let fm = FileManager.default
        guard fm.fileExists(atPath: target) else { return }
        if (try? fm.removeItem(atPath: target)) == nil {
            try? Data().write(to: URL(fileURLWithPath: target), options: [])
        }
    }

    private static func shouldRetryGrant(_ error: DeployError) -> Bool {
        switch error {
        case .hotd0gConnect, .grantFailed:
            return true
        case .notWritable, .writeFailed, .verifyFailed:
            return false
        }
    }

    @MainActor
    static func replacePayloadWithRetry(
        at absolutePath: String,
        parentDirectory: String,
        payload: Data,
        removeSidecars suffixes: [String] = [],
        log: ((String) -> Void)? = nil
    ) async -> Result<Void, DeployError> {
        var result = await replacePayload(
            at: absolutePath,
            parentDirectory: parentDirectory,
            payload: payload,
            removeSidecars: suffixes,
            log: log
        )
        var retriesLeft = IOSVersionPolicy.hotd0gDeployRetryCount
        while case .failure(let err) = result, shouldRetryGrant(err), retriesLeft > 0 {
            retriesLeft -= 1
            log?("Retrying access (keep app open)…")
            Hotd0gBridge.primeCarrierForHide()
            try? await Task.sleep(nanoseconds: IOSVersionPolicy.current.majorVersion >= 27 ? 600_000_000 : 450_000_000)
            result = await replacePayload(
                at: absolutePath,
                parentDirectory: parentDirectory,
                payload: payload,
                removeSidecars: suffixes,
                log: log
            )
        }
        return result
    }
}