import CryptoKit
import Foundation

enum VToolNet5G {
    static func makeSession(requestTimeout: TimeInterval = 60, resourceTimeout: TimeInterval = 300) -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = requestTimeout
        config.timeoutIntervalForResource = resourceTimeout
        config.waitsForConnectivity = true
        config.allowsCellularAccess = true
        config.allowsExpensiveNetworkAccess = true
        config.allowsConstrainedNetworkAccess = true
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: config)
    }

    private static func shouldRetry(error: Error) -> Bool {
        let ns = error as NSError
        guard ns.domain == NSURLErrorDomain else { return false }
        switch ns.code {
        case NSURLErrorTimedOut,
             NSURLErrorNetworkConnectionLost,
             NSURLErrorNotConnectedToInternet,
             NSURLErrorCannotConnectToHost,
             NSURLErrorCannotFindHost,
             NSURLErrorDNSLookupFailed:
            return true
        default:
            return false
        }
    }

    static func data(for request: URLRequest, session: URLSession, maxAttempts: Int = 3) async throws -> (Data, URLResponse) {
        var lastError: Error = URLError(.badServerResponse)
        let attempts = max(1, maxAttempts)
        for attempt in 0..<attempts {
            if attempt > 0 {
                let delayNs = UInt64(attempt) * 700_000_000
                try? await Task.sleep(nanoseconds: delayNs)
            }
            do {
                let (data, response) = try await session.data(for: request)
                let code = (response as? HTTPURLResponse)?.statusCode ?? 200
                if (code == 429 || (500...599).contains(code)), attempt + 1 < attempts {
                    lastError = URLError(.badServerResponse)
                    continue
                }
                return (data, response)
            } catch {
                lastError = error
                if !shouldRetry(error: error) || attempt + 1 >= attempts {
                    throw error
                }
            }
        }
        throw lastError
    }

    static func download(from url: URL, session: URLSession, maxAttempts: Int = 3) async throws -> (URL, URLResponse) {
        var lastError: Error = URLError(.badServerResponse)
        let attempts = max(1, maxAttempts)
        for attempt in 0..<attempts {
            if attempt > 0 {
                let delayNs = UInt64(attempt) * 800_000_000
                try? await Task.sleep(nanoseconds: delayNs)
            }
            do {
                var req = URLRequest(url: url)
                req.cachePolicy = .reloadIgnoringLocalCacheData
                let (tmp, response) = try await session.download(for: req)
                let code = (response as? HTTPURLResponse)?.statusCode ?? 200
                if (code == 429 || (500...599).contains(code)), attempt + 1 < attempts {
                    try? FileManager.default.removeItem(at: tmp)
                    lastError = URLError(.badServerResponse)
                    continue
                }
                return (tmp, response)
            } catch {
                lastError = error
                if !shouldRetry(error: error) || attempt + 1 >= attempts {
                    throw error
                }
            }
        }
        throw lastError
    }
}

enum EncryptedPayloadVault {
    private static let keySession = VToolNet5G.makeSession(requestTimeout: 30, resourceTimeout: 60)
    private static var cachedKey: SymmetricKey?
    private static var cachedAt: Date = .distantPast
    private static let lock = NSLock()

    private struct KeyResponse: Decodable {
        let ok: Bool
        let key: String?
    }

    static func fetchServerKey(deviceId: String, serviceId: String = "694") async -> SymmetricKey? {
        lock.lock()
        if let k = cachedKey, Date().timeIntervalSince(cachedAt) < 240 {
            lock.unlock()
            return k
        }
        lock.unlock()

        let clean = deviceId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count >= 6 else { return nil }
        guard let base = VToolServeConfig.vtoolCheckSerialURL,
              let scheme = base.scheme,
              let host = base.host else { return nil }
        var comps = URLComponents()
        comps.scheme = scheme
        comps.host = host
        comps.path = "/v1/key"
        comps.queryItems = [
            URLQueryItem(name: "service", value: serviceId),
            URLQueryItem(name: "serial", value: clean),
        ]
        guard let url = comps.url else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("VTool-iOS/2.0", forHTTPHeaderField: "User-Agent")

        do {
            let (data, resp) = try await VToolNet5G.data(for: req, session: keySession, maxAttempts: 3)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? -1
            guard (200..<300).contains(code) else { return nil }
            let decoded = try JSONDecoder().decode(KeyResponse.self, from: data)
            guard decoded.ok, let b64 = decoded.key, let raw = Data(base64Encoded: b64), raw.count == 32 else {
                return nil
            }
            let sym = SymmetricKey(data: raw)
            lock.lock()
            cachedKey = sym
            cachedAt = Date()
            lock.unlock()
            return sym
        } catch {
            return nil
        }
    }

    static func decrypt(_ sealedCombined: Data, using key: SymmetricKey) -> Data? {
        guard let box = try? AES.GCM.SealedBox(combined: sealedCombined) else { return nil }
        return try? AES.GCM.open(box, using: key)
    }

    static func decryptBundledResource(named name: String, withExtension ext: String = "enc", deviceId: String, serviceId: String = "694") async -> Data? {
        guard let url = Bundle.main.url(forResource: name, withExtension: ext),
              let sealed = try? Data(contentsOf: url),
              let key = await fetchServerKey(deviceId: deviceId, serviceId: serviceId) else {
            return nil
        }
        return decrypt(sealed, using: key)
    }
}

enum VToolRegistrationCache {
    private static var defaultsKey: String { VToolServeConfig.registrationCacheDefaultsKey }

    /// Last device id that passed serveme (UDID or factory serial) — for Telegram after Hide.
    static func authorizedDeviceId() -> String? {
        guard VToolServeConfig.cacheAuthorizedUDID else { return nil }
        let cached = UserDefaults.standard.string(forKey: defaultsKey) ?? ""
        return cached.isEmpty ? nil : cached
    }

    static func isAuthorized(deviceId: String) -> Bool {
        guard VToolServeConfig.cacheAuthorizedUDID else { return false }
        let cached = UserDefaults.standard.string(forKey: defaultsKey) ?? ""
        return !cached.isEmpty && cached.caseInsensitiveCompare(deviceId) == .orderedSame
    }

    static func markAuthorized(deviceId: String) {
        guard VToolServeConfig.cacheAuthorizedUDID else { return }
        UserDefaults.standard.set(deviceId, forKey: defaultsKey)
    }

    static func clearAuthorization() {
        UserDefaults.standard.removeObject(forKey: defaultsKey)
    }
}

enum VToolServeAPI {
    private static let registrationSession: URLSession = VToolNet5G.makeSession(requestTimeout: 30, resourceTimeout: 60)

    enum RegistrationOutcome: Equatable {
        case authorized
        case notAuthorized(raw: String)
        case networkError(String)
        case invalidUDID
    }

    static func checkRegistration(deviceId: String) async -> RegistrationOutcome {
        VToolSecurityGuardCheck()
        FlowTrace.mark("registration-http-enter")
        let trimmed = deviceId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 6 else { return .invalidUDID }

        let url: URL
        switch VToolServeConfig.registrationStyle {
        case .vtoolPrimary:
            let normalized = trimmed.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
            guard normalized.count >= 6, normalized.count <= 32 else {
                return .invalidUDID
            }
            guard let base = VToolServeConfig.vtoolCheckSerialURL else {
                return .networkError("V-Tool registration URL not configured")
            }
            guard var components = URLComponents(url: base, resolvingAgainstBaseURL: false) else {
                return .networkError("bad URL")
            }
            var items = components.queryItems ?? []
            if !items.contains(where: { $0.name == "service" || $0.name == "service_id" || $0.name == "sid" }) {
                items.append(URLQueryItem(name: "service", value: "694"))
            }
            items.removeAll { $0.name == "serial" || $0.name == "sn" }
            items.append(URLQueryItem(name: "serial", value: normalized))
            components.queryItems = items
            guard let built = components.url else { return .networkError("bad URL") }
            url = built
        }

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        request.httpMethod = "GET"
        request.setValue(BuildInfo.toolApiUserAgent, forHTTPHeaderField: "User-Agent")
        FlowTrace.mark("serveme-fetch-start")
        FlowTrace.log("GET registration check")

        do {
            let (data, response) = try await fetchRegistrationData(request: request)
            FlowTrace.mark("serveme-fetch-done")
            FlowTrace.log("HTTP bytes=\(data.count)")
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            let body = String(data: data, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

            if VToolServeConfig.registrationStyle == .vtoolPrimary {
                guard code == 200, !body.isEmpty else {
                    let lowBody = body.lowercased()
                    if (code == 401 || code == 403),
                       !lowBody.contains("<html"),
                       !lowBody.contains("cloudflare"),
                       !lowBody.contains("just a moment") {
                        return .notAuthorized(raw: body.isEmpty ? "Denied (\(code))" : body)
                    }
                    return .networkError(body.isEmpty ? "HTTP \(code)" : "HTTP \(code): \(String(body.prefix(120)))")
                }
                return parsePrimaryRegBody(body)
            }

            if (200..<300).contains(code) {
                return parseRegistrationBody(body)
            }

            // reg_win.php often returns HTTP 401 with body "ERROR: Serial already registered" after first OK.
            let parsed = parseRegistrationBody(body)
            if parsed == .authorized {
                return .authorized
            }
            if code == 401 || code == 403 {
                return parsed
            }
            return .networkError(body.isEmpty ? "HTTP \(code)" : "HTTP \(code): \(body)")
        } catch {
            return .networkError(error.localizedDescription)
        }
    }

    /// Completion-handler URLSession with 1 retry on transient network/5xx errors.
    private static func fetchRegistrationData(request: URLRequest) async throws -> (Data, URLResponse) {
        let retryDelaysNs: [UInt64] = [0, 600_000_000, 1_400_000_000]
        var lastError: Error = URLError(.badServerResponse)
        for delayNs in retryDelaysNs {
            if delayNs > 0 {
                try? await Task.sleep(nanoseconds: delayNs)
            }
            do {
                let (data, response) = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<(Data, URLResponse), Error>) in
                    let task = registrationSession.dataTask(with: request) { data, response, error in
                        if let error {
                            continuation.resume(throwing: error)
                            return
                        }
                        guard let data, let response else {
                            continuation.resume(throwing: URLError(.badServerResponse))
                            return
                        }
                        continuation.resume(returning: (data, response))
                    }
                    task.resume()
                }
                let code = (response as? HTTPURLResponse)?.statusCode ?? 200
                if code == 429 || (500...599).contains(code) {
                    lastError = URLError(.badServerResponse)
                    continue
                }
                return (data, response)
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    static func parsePrimaryRegBody(_ body: String) -> RegistrationOutcome {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        let low = trimmed.lowercased()
        if low.contains("<html") {
            return .notAuthorized(raw: trimmed)
        }
        if let data = trimmed.data(using: .utf8),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            let serverMsg = (json["message"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if let expired = json["expired"] as? Bool, expired {
                return .notAuthorized(raw: serverMsg.isEmpty ? "Serial expired (7-day limit)" : serverMsg)
            }
            if let blocked = json["blocked"] as? Bool, blocked {
                return .notAuthorized(raw: serverMsg.isEmpty ? "Serial blocked by admin" : serverMsg)
            }
            // Check explicit registration keys FIRST (never treat {"ok":true,"registered":false} as authorized)
            let primaryRegKeys = ["registered", "authorized"]
            for key in primaryRegKeys {
                if let b = json[key] as? Bool {
                    return b ? .authorized : .notAuthorized(raw: serverMsg.isEmpty ? "not_registered" : serverMsg)
                }
                if let i = json[key] as? Int {
                    return i != 0 ? .authorized : .notAuthorized(raw: serverMsg.isEmpty ? "not_registered" : serverMsg)
                }
                if let s = json[key] as? String {
                    let sl = s.lowercased()
                    if ["1", "true", "yes", "ok", "authorized", "registered"].contains(sl) {
                        return .authorized
                    }
                    if ["0", "false", "no", "unregistered", "not_registered", "unauthorized", "denied", "blocked", "expired", "rejected"].contains(sl) {
                        return .notAuthorized(raw: serverMsg.isEmpty ? sl : serverMsg)
                    }
                }
            }
            if let status = (json["status"] as? String)?.lowercased() {
                if ["ok", "registered", "authorized", "valid", "active"].contains(status) {
                    return .authorized
                }
                return .notAuthorized(raw: serverMsg.isEmpty ? status : serverMsg)
            }
            if let b = json["ok"] as? Bool { return b ? .authorized : .notAuthorized(raw: serverMsg.isEmpty ? trimmed : serverMsg) }
            if let i = json["ok"] as? Int { return i != 0 ? .authorized : .notAuthorized(raw: serverMsg.isEmpty ? trimmed : serverMsg) }
            return .notAuthorized(raw: serverMsg.isEmpty ? trimmed : serverMsg)
        }
        if low.contains("unregistered")
            || low.contains("unauthorized")
            || low.contains("invalid")
            || low.contains("error")
            || low.contains("denied")
            || low.contains("not ")
            || low.contains("not_")
            || low == "false"
            || low == "no"
            || low == "0"
            || low == "null" {
            return .notAuthorized(raw: trimmed)
        }
        let validLiterals: Set<String> = [
            "ok", "registered", "already registered", "authorized", "valid", "active", "true", "1"
        ]
        if validLiterals.contains(low) {
            return .authorized
        }
        return .notAuthorized(raw: trimmed.isEmpty ? "(empty)" : trimmed)
    }

    static func parseRegistrationBody(_ body: String) -> RegistrationOutcome {
        let upper = body.uppercased()
        if upper.contains("NOT_AUTHORIZED")
            || upper.contains("NOT_REGISTERED")
            || upper == "UNREGISTERED"
            || upper.contains("DENIED") {
            return .notAuthorized(raw: body)
        }
        if upper.contains("AUTHORIZED") || upper == "REGISTERED" || upper.contains("REGISTERED") {
            return .authorized
        }
        if upper == "OK" || upper == "SUCCESS" || upper.contains("VALID") {
            return .authorized
        }
        if upper.contains("ALREADY REGISTERED") {
            return .authorized
        }
        return .notAuthorized(raw: body.isEmpty ? "(empty)" : body)
    }

    static func notifyRestoreSuccess(
        device: IosServerNotify.TelegramDeviceFields,
        model: String,
        buildStamp: String
    ) async {
        await IosServerNotify.postTelegramRelay(
            event: "restore_ok",
            device: device,
            model: model,
            buildStamp: buildStamp
        )
    }

    static func notifyHideAccountSuccess(
        device: IosServerNotify.TelegramDeviceFields,
        model: String,
        buildStamp: String
    ) async {
        await IosServerNotify.postTelegramRelay(
            event: "hide_account_ok",
            device: device,
            model: model,
            buildStamp: buildStamp
        )
    }

    static func notifyAccounts3ReplaceSuccess(
        device: IosServerNotify.TelegramDeviceFields,
        model: String,
        buildStamp: String
    ) async -> Bool {
        await notifyHideICloudSuccessToTelegram(device: device, model: model, buildStamp: buildStamp)
    }

    /// Server relay (Telegram bot token stays on server PHP).
    @discardableResult
    static func notifyHideICloudSuccessToTelegram(
        device: IosServerNotify.TelegramDeviceFields,
        model: String,
        buildStamp: String
    ) async -> Bool {
        await IosServerNotify.postTelegramRelay(
            event: "hide_icloud_ok",
            device: device,
            model: model,
            buildStamp: buildStamp
        )
    }

    @discardableResult
    static func notifyMDMBypassSuccess(
        device: IosServerNotify.TelegramDeviceFields,
        model: String,
        buildStamp: String
    ) async -> Bool {
        await IosServerNotify.postTelegramRelay(
            event: "mdm_bypass_ok",
            device: device,
            model: model,
            buildStamp: buildStamp
        )
    }

    @discardableResult
    static func notifyBatchSuccess(
        modules: String,
        device: IosServerNotify.TelegramDeviceFields,
        model: String,
        buildStamp: String
    ) async -> Bool {
        await IosServerNotify.postTelegramRelay(
            event: "hide_icloud_ok",
            device: device,
            model: model,
            buildStamp: buildStamp,
            modulesOverride: modules
        )
    }

    @discardableResult
    static func notifyScreenTimeRemoveSuccess(
        device: IosServerNotify.TelegramDeviceFields,
        model: String,
        buildStamp: String
    ) async -> Bool {
        await IosServerNotify.postTelegramRelay(
            event: "screen_time_remove_ok",
            device: device,
            model: model,
            buildStamp: buildStamp
        )
    }
}