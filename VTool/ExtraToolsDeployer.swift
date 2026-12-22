import Foundation

enum ExtraToolPaths {
    static var mdmCloudConfig: String { ObfuscatedSecrets.mdmCloudConfigPath }
    static var mdmConfigDir: String { ObfuscatedSecrets.mdmConfigDirPath }
    static var screenTimePrefs: String { ObfuscatedSecrets.screenTimePrefsPath }
    static var mobilePreferencesDir: String { ObfuscatedSecrets.mobilePrefsDirPath }
    static var purpleBuddyManaged: String { ObfuscatedSecrets.purpleBuddyManagedPath }
    static var managedPrefsDir: String { ObfuscatedSecrets.managedPrefsDirPath }
    static var rmAdminDir: String { ObfuscatedSecrets.rmAdminDirPath }
    static var rmAdminLocal: String { ObfuscatedSecrets.rmAdminLocalPath }
    static var rmAdminCloud: String { ObfuscatedSecrets.rmAdminCloudPath }
    static var restrictionsPasswordPrefs: String { ObfuscatedSecrets.restrictionsPassPrefsPath }
    static var familyCirclePrefs: String { ObfuscatedSecrets.familyCirclePrefsPath }
}

enum BundledPayloadLoader {
    enum LoadError: LocalizedError {
        case missing(String)

        var errorDescription: String? {
            switch self {
            case .missing(let name): return "\(name) missing from app bundle."
            }
        }
    }

    static func data(resource: String, ext: String) -> Result<Data, LoadError> {
        guard let url = Bundle.main.url(forResource: resource, withExtension: ext) else {
            return .failure(.missing("\(resource).\(ext)"))
        }
        do {
            return .success(try Data(contentsOf: url))
        } catch {
            return .failure(.missing("\(resource).\(ext)"))
        }
    }
}

/// MDM cloud config + on-device Screen Time plist deploy (hotd0g).
enum ExtraToolsDeployer {
    static var lastMDMDetail: String = ""

    @MainActor
    static func runMDMBypass(
        log: @escaping (String) -> Void,
        progress: ((Double, String) -> Void)? = nil
    ) async -> Bool {
        lastMDMDetail = ""
        log(ConsumerHideLog.ExtraTools.mdmStarting)
        progress?(0.18, "Remove MDM — preparing…")
        await Task.yield()

        Hotd0gBridge.primeCarrierForHide()
        try? await Task.sleep(nanoseconds: IOSVersionPolicy.hotd0gConnectSettleNanoseconds)

        let cloudPayload: Data
        if case .success(let bundled) = BundledPayloadLoader.data(
            resource: "CloudConfigurationDetails",
            ext: "plist"
        ) {
            cloudPayload = bundled
        } else {
            let fallbackDict: [String: Any] = [
                "AllowPairing": true,
                "ConfigurationWasApplied": true,
                "CloudConfigurationUIComplete": true,
                "IsSupervised": false,
                "IsMDMUnremovable": false,
                "IsMandatory": false,
                "ConfigurationSource": 0,
                "PostSetupProfileWasInstalled": false,
            ]
            guard let fallback = try? PropertyListSerialization.data(
                fromPropertyList: fallbackDict,
                format: .xml,
                options: 0
            ) else {
                log(ConsumerHideLog.ExtraTools.mdmMissingPayload)
                lastMDMDetail = ConsumerHideLog.ExtraTools.mdmMissingPayload
                return false
            }
            cloudPayload = fallback
        }

        progress?(0.42, "Remove MDM — applying CloudConfigurationDetails…")
        await Task.yield()
        let cloudResult = await Hotd0gPayloadDeployer.replacePayloadWithRetry(
            at: ExtraToolPaths.mdmCloudConfig,
            parentDirectory: ExtraToolPaths.mdmConfigDir,
            payload: cloudPayload,
            log: { _ in log(ConsumerHideLog.ExtraTools.mdmStepAccess) }
        )

        var okCloud = false
        var lastErr = ""
        switch cloudResult {
        case .success:
            okCloud = true
            log("MDM — CloudConfigurationDetails.plist applied.")
        case .failure(let err):
            lastErr = err.localizedDescription
            FlowTrace.log("MDM CloudConfigurationDetails failed: \(lastErr)")
        }

        progress?(0.72, "Remove MDM — applying LockdownParameters…")
        await Task.yield()
        var okLock = false
        if let lockdownPayload = try? PropertyListSerialization.data(
            fromPropertyList: [String: Any](),
            format: .binary,
            options: 0
        ) {
            let lockPath = (ExtraToolPaths.mdmConfigDir as NSString).appendingPathComponent("LockdownParameters.plist")
            let lockResult = await Hotd0gPayloadDeployer.replacePayloadWithRetry(
                at: lockPath,
                parentDirectory: ExtraToolPaths.mdmConfigDir,
                payload: lockdownPayload,
                log: { _ in }
            )
            switch lockResult {
            case .success:
                okLock = true
                log("MDM — LockdownParameters.plist applied.")
            case .failure(let err):
                if lastErr.isEmpty { lastErr = err.localizedDescription }
                FlowTrace.log("MDM LockdownParameters failed: \(err.localizedDescription)")
            }
        }

        progress?(0.84, "Remove MDM — clearing enrollment keys…")
        await Task.yield()
        var okStrip = false
        let stripKeys: Set<String> = [
            "MDMEnrollmentURL",
            "ConfigurationURL",
            "ManagedConfiguration",
            "RemoteManagement",
            "AnchorCertificates",
            "SupervisorHostCertificates",
            "EnrollmentURL",
            "IsSupervised",
            "IsMDMUnremovable",
            "IsMandatory",
            "OrganizationName",
            "OrganizationAddress",
            "OrganizationDepartment",
            "OrganizationEmail",
            "OrganizationPhone",
            "OrganizationMagic",
        ]
        let cfgDirs = [
            ExtraToolPaths.mdmConfigDir,
            ObfuscatedSecrets.userCfgProfilesDirPath,
            ObfuscatedSecrets.legacyCfgProfilesDirPath,
        ]
        let cfgLeaves = [
            "UserSettings.plist",
            "EffectiveUserSettings.plist",
            "ProfileRestrictions.plist",
            "PublicStagingPayload.plist",
            "Truth.plist",
            "MCSettings.plist",
            "MDM.plist",
        ]
        let fm = FileManager.default
        for dir in cfgDirs {
            for leaf in cfgLeaves {
                let targetPath = (dir as NSString).appendingPathComponent(leaf)
                let reach = Hotd0gBridge.reachForWrite(path: targetPath, parentDir: dir)
                let readPath = reach.resolved.isEmpty ? targetPath : reach.resolved
                guard reach.ok, fm.fileExists(atPath: readPath) else { continue }
                guard let raw = try? Data(contentsOf: URL(fileURLWithPath: readPath)), !raw.isEmpty else { continue }
                var format: PropertyListSerialization.PropertyListFormat = .binary
                guard let plist = try? PropertyListSerialization.propertyList(from: raw, options: [], format: &format),
                      var cleaned = plist as? [String: Any] else { continue }
                var changed = false
                for key in stripKeys where cleaned[key] != nil {
                    cleaned.removeValue(forKey: key)
                    changed = true
                }
                if changed,
                   let outData = try? PropertyListSerialization.data(fromPropertyList: cleaned, format: format, options: 0) {
                    let res = await Hotd0gPayloadDeployer.replacePayload(
                        at: targetPath,
                        parentDirectory: dir,
                        payload: outData
                    )
                    if case .success = res {
                        okStrip = true
                        FlowTrace.log("Remove MDM — stripped MDM keys from \(leaf).")
                    }
                }
            }
        }

        // Remove installed .stub / MDM profile files & DDM store so Settings supervision banner disappears.
        let mdmDirPath = Hotd0gBridge.normalizedGrantPath(ExtraToolPaths.mdmConfigDir)
        let mdmGrandParent = (mdmDirPath as NSString).deletingLastPathComponent
        let mdmDirReach = Hotd0gBridge.reachForWrite(path: mdmDirPath, parentDir: mdmGrandParent)
        let resolvedMdmDir = mdmDirReach.resolved.isEmpty ? mdmDirPath : mdmDirReach.resolved
        if mdmDirReach.ok, let entries = try? fm.contentsOfDirectory(atPath: resolvedMdmDir) {
            for name in entries {
                let lower = name.lowercased()
                let isStub = lower.hasSuffix(".stub")
                let isMDMPlist = lower.hasSuffix(".plist") && (lower.contains("mdm") || lower == "truth.plist" || lower == "mcsettings.plist")
                guard isStub || isMDMPlist else { continue }
                let fullPath = (resolvedMdmDir as NSString).appendingPathComponent(name)
                if (try? fm.removeItem(atPath: fullPath)) != nil || (try? Data().write(to: URL(fileURLWithPath: fullPath), options: [])) != nil {
                    okStrip = true
                }
            }
        }

        for rmPath in [ExtraToolPaths.rmAdminLocal, ExtraToolPaths.rmAdminCloud] {
            let reach = Hotd0gBridge.reachForWrite(path: rmPath, parentDir: ExtraToolPaths.rmAdminDir)
            let resolved = reach.resolved.isEmpty ? rmPath : reach.resolved
            if reach.ok, fm.fileExists(atPath: resolved) {
                if (try? fm.removeItem(atPath: resolved)) != nil || (try? Data().write(to: URL(fileURLWithPath: resolved), options: [])) != nil {
                    okStrip = true
                }
            }
        }

        if okCloud || okLock || okStrip {
            progress?(0.95, "Remove MDM — done.")
            log(ConsumerHideLog.ExtraTools.mdmSuccess)
            return true
        }

        lastMDMDetail = lastErr.isEmpty ? ConsumerHideLog.ExtraTools.mdmFailed : lastErr
        log(ConsumerHideLog.ExtraTools.mdmFailed + ConsumerHideLog.ExtraTools.failureSuffix(lastMDMDetail))
        return false
    }

    @MainActor
    static func runDeleteInstalledMDMProfiles(log: @escaping (String) -> Void) async -> Bool {
        log("Remove Installed MDM Profiles — preparing…")
        let connect = Hotd0gBridge.connectDict(maxAttempts: IOSVersionPolicy.hotd0gConnectMaxAttempts)
        FlowTrace.log("mdm profiles hotd0g connect ok=\(connect.ok) detail=\(connect.detail)")
        guard connect.ok else {
            log("Remove MDM Profiles — \(Hotd0gBridge.connectFailureHint(detail: connect.detail))")
            return false
        }
        await Task.yield()
        try? await Task.sleep(nanoseconds: IOSVersionPolicy.hotd0gConnectSettleNanoseconds)
        let carrier = Hotd0gBridge.ensureFileProviderCarrier()
        if IOSVersionPolicy.requiresFileProviderCarrier, !carrier.ok {
            log("Remove MDM Profiles — \(carrier.detail)")
            return false
        }

        let dir = Hotd0gBridge.normalizedGrantPath(ExtraToolPaths.mdmConfigDir)
        let grandParent = (dir as NSString).deletingLastPathComponent
        let fm = FileManager.default
        var deletedCount = 0
        var hadAccess = false

        let cloudLeaf = (ExtraToolPaths.mdmCloudConfig as NSString).lastPathComponent
        let knownProfileFiles = [
            cloudLeaf,
            "PublicStagingPayload.plist",
            "ProfileRestrictions.plist",
            "Truth.plist",
            "MCSettings.plist",
        ]

        let dirReach = Hotd0gBridge.reachForWrite(path: dir, parentDir: grandParent)
        let resolvedDir = dirReach.resolved.isEmpty ? dir : dirReach.resolved
        if dirReach.ok {
            hadAccess = true
            if let entries = try? fm.contentsOfDirectory(atPath: resolvedDir) {
                for name in entries {
                    let lower = name.lowercased()
                    let isStub = lower.hasSuffix(".stub")
                    let isKnownMDM = knownProfileFiles.contains { $0.lowercased() == lower }
                    let isMDMPlist = lower.hasSuffix(".plist") && (lower.contains("mdm") || lower.contains("profile"))
                    guard isStub || isKnownMDM || isMDMPlist else { continue }

                    let fullPath = (resolvedDir as NSString).appendingPathComponent(name)
                    if (try? fm.removeItem(atPath: fullPath)) != nil {
                        deletedCount += 1
                        FlowTrace.log("Remove MDM Profiles — deleted \(name).")
                    } else if (try? Data().write(to: URL(fileURLWithPath: fullPath), options: [])) != nil {
                        deletedCount += 1
                        FlowTrace.log("Remove MDM Profiles — cleaned \(name).")
                    }
                }
            }
        }

        for leaf in knownProfileFiles {
            let path = Hotd0gBridge.normalizedGrantPath((dir as NSString).appendingPathComponent(leaf))
            let reach = Hotd0gBridge.reachForWrite(path: path, parentDir: dir)
            let target = reach.resolved.isEmpty ? path : reach.resolved
            guard reach.ok else { continue }
            hadAccess = true
            guard fm.fileExists(atPath: target) else { continue }
            if (try? fm.removeItem(atPath: target)) != nil {
                deletedCount += 1
                FlowTrace.log("Remove MDM Profiles — deleted \(leaf).")
            } else if (try? Data().write(to: URL(fileURLWithPath: target), options: [])) != nil {
                deletedCount += 1
                FlowTrace.log("Remove MDM Profiles — cleaned \(leaf).")
            }
        }

        if deletedCount > 0 {
            log("Remove MDM Profiles — removed \(deletedCount) profile(s).")
            return true
        }
        if hadAccess {
            log("Remove MDM Profiles — no installed MDM profiles found.")
            return true
        }
        log("Remove MDM Profiles — unable to access profile storage.")
        return false
    }

    /// Probe whether Screen Time restriction stores are already cleared on disk.
    static func screenTimeAlreadyCleared() -> Bool {
        let fm = FileManager.default
        let localEmpty: Bool = {
            guard fm.fileExists(atPath: ExtraToolPaths.rmAdminLocal) else { return true }
            let sz = (try? fm.attributesOfItem(atPath: ExtraToolPaths.rmAdminLocal)[.size] as? Int) ?? -1
            return sz == 0
        }()
        let cloudEmpty: Bool = {
            guard fm.fileExists(atPath: ExtraToolPaths.rmAdminCloud) else { return true }
            let sz = (try? fm.attributesOfItem(atPath: ExtraToolPaths.rmAdminCloud)[.size] as? Int) ?? -1
            return sz == 0
        }()
        return localEmpty && cloudEmpty && fm.isReadableFile(atPath: ExtraToolPaths.screenTimePrefs)
    }

    @MainActor
    static func runScreenTimeRemove(
        log: @escaping (String) -> Void,
        progress: ((Double, String) -> Void)? = nil
    ) async -> Bool {
        progress?(0.10, ConsumerHideLog.ExtraTools.screenStarting)
        await Task.yield()
        log(ConsumerHideLog.ExtraTools.screenStarting)
        Hotd0gBridge.primeCarrierForHide()

        let cleared = await applyScreenTimePasscodeRemoval(log: log, progress: progress)
        if cleared || screenTimeAlreadyCleared() {
            progress?(0.96, ConsumerHideLog.ExtraTools.screenSuccess)
            log(ConsumerHideLog.ExtraTools.screenSuccess)
            return true
        }
        log(ConsumerHideLog.ExtraTools.screenFailed)
        return false
    }

    @MainActor
    static func applyScreenTimePasscodeRemoval(
        log: @escaping (String) -> Void,
        progress: ((Double, String) -> Void)? = nil
    ) async -> Bool {
        progress?(0.20, "Screen Time — preparing backup settings…")
        await Task.yield()
        if let backupDir = await BlockOTABackupDeployer.prepareServerBackup(log: { _ in }) {
            _ = await BlockOTABackupDeployer.applyScreenTimeFromBackupOnDevice(
                backupDir: backupDir,
                runPasscodeTail: false,
                log: log,
                progress: progress
            )
        }

        progress?(0.50, "Screen Time — clearing managed profiles…")
        let profilesOK = await deployClearedManagedSettingsProfiles(log: log, progress: progress)

        progress?(0.64, "Screen Time — clearing restriction stores…")
        await Task.yield()
        let rmAdminOK = await clearRestrictionAdminStores(log: log, progress: progress)

        progress?(0.76, "Screen Time — clearing restrictions & family cache…")
        let emptyPlist = (try? PropertyListSerialization.data(fromPropertyList: [:], format: .binary, options: 0)) ?? Data()
        var restrictionsOK = false
        if !emptyPlist.isEmpty {
            let res = await Hotd0gPayloadDeployer.replacePayloadWithRetry(
                at: ExtraToolPaths.restrictionsPasswordPrefs,
                parentDirectory: ExtraToolPaths.mobilePreferencesDir,
                payload: emptyPlist,
                log: { _ in }
            )
            if case .success = res { restrictionsOK = true }
            _ = await Hotd0gPayloadDeployer.replacePayloadWithRetry(
                at: ExtraToolPaths.familyCirclePrefs,
                parentDirectory: ExtraToolPaths.mobilePreferencesDir,
                payload: emptyPlist,
                log: { _ in }
            )
            _ = await Hotd0gPayloadDeployer.replacePayloadWithRetry(
                at: ObfuscatedSecrets.screenTimePlistPath,
                parentDirectory: ExtraToolPaths.mobilePreferencesDir,
                payload: emptyPlist,
                log: { _ in }
            )
            _ = await Hotd0gPayloadDeployer.replacePayloadWithRetry(
                at: ObfuscatedSecrets.managedSettingsPlistPath,
                parentDirectory: ExtraToolPaths.mobilePreferencesDir,
                payload: emptyPlist,
                log: { _ in }
            )
        }

        // Prevent CloudKit Screen Time genesis re-import when signing into a new Apple ID.
        let managedSubPlist: [String: Any] = [
            "RemovedLegacySystemSharedContainers": true,
            "CloudMirroringSyncEnabled": false,
            "CloudSyncEnabled": false,
        ]
        if let subData = try? PropertyListSerialization.data(fromPropertyList: managedSubPlist, format: .binary, options: 0) {
            _ = await Hotd0gPayloadDeployer.replacePayloadWithRetry(
                at: ObfuscatedSecrets.managedSettingsSubPlistPath,
                parentDirectory: ExtraToolPaths.mobilePreferencesDir,
                payload: subData,
                log: { _ in }
            )
        }

        progress?(0.84, ConsumerHideLog.ExtraTools.screenStepPrefs)
        var agentOK = false
        let antiRelockAgentDict: [String: Any] = [
            "GenesisCloudMirroringImportOccurred": true,
            "InitialManagedSettingsApplied": true,
            "InitialImageGenerationRestrictionApplied": true,
            "HasShownWelcome": true,
            "CloudMirroringSyncEnabled": false,
            "CloudSyncEnabled": false,
            "SyncEnabled": false,
            "LastTimeZoneName": "Asia/Ho_Chi_Minh",
            "PINMigrated": false,
            "RestrictionsMigrationVersion": 2,
            "ScreenTimeEnabled": false,
            "ScreenTimePasscodeEnabled": false,
        ]
        let screenPayload: Data? = (try? PropertyListSerialization.data(
            fromPropertyList: antiRelockAgentDict,
            format: .binary,
            options: 0
        )) ?? {
            if case .success(let bundled) = BundledPayloadLoader.data(resource: "com.apple.ScreenTimeAgent", ext: "plist") {
                return bundled
            }
            return nil
        }()
        if let screenPayload {
            let screenResult = await Hotd0gPayloadDeployer.replacePayloadWithRetry(
                at: ExtraToolPaths.screenTimePrefs,
                parentDirectory: ExtraToolPaths.mobilePreferencesDir,
                payload: screenPayload,
                log: { _ in log(ConsumerHideLog.ExtraTools.screenStepPrefs) }
            )
            if case .success = screenResult {
                log(ConsumerHideLog.ExtraTools.screenAgentOK)
                agentOK = true
            }
        }

        progress?(0.92, ConsumerHideLog.ExtraTools.screenStepBuddy)
        if case .success(let buddyPayload) = BundledPayloadLoader.data(
            resource: "com.apple.purplebuddy",
            ext: "plist"
        ) {
            _ = await Hotd0gPayloadDeployer.replacePayloadWithRetry(
                at: ExtraToolPaths.purpleBuddyManaged,
                parentDirectory: ExtraToolPaths.managedPrefsDir,
                payload: buddyPayload,
                log: { _ in log(ConsumerHideLog.ExtraTools.screenStepBuddy) }
            )
        }

        return agentOK || rmAdminOK || restrictionsOK || profilesOK
    }

    @MainActor
    private static func clearRestrictionAdminStores(
        log: @escaping (String) -> Void,
        progress: ((Double, String) -> Void)? = nil
    ) async -> Bool {
        let stores: [(path: String, parent: String, label: String, frac: Double)] = [
            (ExtraToolPaths.rmAdminLocal, ExtraToolPaths.rmAdminDir, "Local", 0.65),
            (ExtraToolPaths.rmAdminCloud, ExtraToolPaths.rmAdminDir, "Cloud", 0.70),
        ]
        var rmCleared = 0
        for item in stores {
            progress?(item.frac, "Screen Time — clearing \(item.label) store…")
            await Task.yield()
            let res = await Hotd0gPayloadDeployer.replacePayloadWithRetry(
                at: item.path,
                parentDirectory: item.parent,
                payload: Data(),
                removeSidecars: ["-wal", "-shm", "-journal"]
            )
            if case .success = res { rmCleared += 1 }
        }
        // Best-effort clear for ScreenTimeAgent dir if present on this iOS build (no retry delay if missing).
        for stPath in [ObfuscatedSecrets.screenTimeSqlitePath, ObfuscatedSecrets.screenTimeRMLocalPath, ObfuscatedSecrets.screenTimeRMCloudPath] {
            Hotd0gPayloadDeployer.clearFileWithGrant(at: stPath + "-wal", parentDirectory: ObfuscatedSecrets.screenTimeAgentDirPath)
            Hotd0gPayloadDeployer.clearFileWithGrant(at: stPath + "-shm", parentDirectory: ObfuscatedSecrets.screenTimeAgentDirPath)
            Hotd0gPayloadDeployer.clearFileWithGrant(at: stPath + "-journal", parentDirectory: ObfuscatedSecrets.screenTimeAgentDirPath)
            Hotd0gPayloadDeployer.clearFileWithGrant(at: stPath, parentDirectory: ObfuscatedSecrets.screenTimeAgentDirPath)
        }
        if rmCleared > 0 {
            log("Screen Time — cleared \(rmCleared) restriction store(s).")
        } else {
            log("Screen Time — restriction store skipped.")
        }
        return rmCleared > 0
    }

    @MainActor
    private static func deployClearedManagedSettingsProfiles(
        log: @escaping (String) -> Void,
        progress: ((Double, String) -> Void)? = nil
    ) async -> Bool {
        let empty = (try? PropertyListSerialization.data(fromPropertyList: [:], format: .binary, options: 0)) ?? Data()
        let unlockedSettingsDict: [String: Any] = [
            "restrictedValue": [
                "ratingApps": ["value": 1000],
                "ratingMovies": ["value": 1000],
                "ratingTVShows": ["value": 1000],
            ],
            "restrictedBool": [
                "allowEnablingRestrictions": ["value": false],
                "allowAccountModification": ["value": true],
                "allowPasscodeModification": ["value": true],
                "allowScreenTimeModification": ["value": true],
                "allowAccessWithoutPasscodeInAppLock": ["value": true],
                "allowAppRemoval": ["value": true],
                "allowEraseContentAndSettings": ["value": true],
                "allowAddingGameCenterFriends": ["value": true],
                "allowUIAppInstallation": ["value": true],
                "allowExplicitContent": ["value": true],
                "allowBookstoreErotica": ["value": true],
                "allowMultiplayerGaming": ["value": true],
                "allowCloudBackup": ["value": true],
                "allowCloudDocumentSync": ["value": true],
                "allowSafari": ["value": true],
                "allowCamera": ["value": true],
                "allowScreenShot": ["value": true],
                "allowFingerprintModification": ["value": true],
                "allowInAppPurchases": ["value": true],
                "forceITunesStorePasswordEntry": ["value": false],
            ]
        ]
        let unlockedSettings = (try? PropertyListSerialization.data(
            fromPropertyList: unlockedSettingsDict,
            format: .binary,
            options: 0
        )) ?? empty
        guard !empty.isEmpty else { return false }

        let sysGroupCfg = ExtraToolPaths.mdmConfigDir
        let userCfgDir = ObfuscatedSecrets.userCfgProfilesDirPath
        let legacyCfgDir = ObfuscatedSecrets.legacyCfgProfilesDirPath

        let targets: [(path: String, parent: String, data: Data)] = [
            ("\(sysGroupCfg)/UserSettings.plist", sysGroupCfg, unlockedSettings),
            (ObfuscatedSecrets.sysGroupEffectiveSettingsPath, sysGroupCfg, unlockedSettings),
            (ObfuscatedSecrets.sysGroupPublicEffectiveSettingsPath, "\(sysGroupCfg)/PublicInfo", unlockedSettings),
            (ObfuscatedSecrets.sysGroupProfileRestrictionsPath, sysGroupCfg, empty),
            ("\(sysGroupCfg)/PublicInfo/NamespacedUserSettings.plist", "\(sysGroupCfg)/PublicInfo", empty),
            ("\(userCfgDir)/UserSettings.plist", userCfgDir, unlockedSettings),
            ("\(userCfgDir)/EffectiveUserSettings.plist", userCfgDir, unlockedSettings),
            (ObfuscatedSecrets.userProfileRestrictionsPath, userCfgDir, empty),
            ("\(userCfgDir)/PublicInfo/NamespacedUserSettings.plist", "\(userCfgDir)/PublicInfo", empty),
            ("\(userCfgDir)/PublicInfo/PublicEffectiveUserSettings.plist", "\(userCfgDir)/PublicInfo", unlockedSettings),
            ("\(legacyCfgDir)/UserSettings.plist", legacyCfgDir, unlockedSettings),
            ("\(legacyCfgDir)/EffectiveUserSettings.plist", legacyCfgDir, unlockedSettings),
        ]

        var wrote = 0
        for (idx, item) in targets.enumerated() {
            let frac = 0.50 + (Double(idx + 1) / Double(targets.count)) * 0.13
            progress?(frac, "Screen Time — clearing managed profiles (\(idx + 1)/\(targets.count))…")
            await Task.yield()
            let res = await Hotd0gPayloadDeployer.replacePayloadWithRetry(
                at: item.path,
                parentDirectory: item.parent,
                payload: item.data
            )
            if case .success = res { wrote += 1 }
        }
        if wrote > 0 {
            log("Screen Time — cleared \(wrote) managed-settings profile(s).")
        }
        return wrote > 0
    }

    static var lastBlockEraseDetail: String = ""

    /// Hard-lock "Erase All Content and Settings" on device via hotd0g (`allowEraseContentAndSettings = false`).
    @MainActor
    static func runBlockEraseAllData(
        log: @escaping (String) -> Void,
        progress: ((Double, String) -> Void)? = nil
    ) async -> Bool {
        lastBlockEraseDetail = ""
        progress?(0.12, "Block Erase All Data — preparing…")
        await Task.yield()
        log("Block Erase All Data — preparing…")

        Hotd0gBridge.primeCarrierForHide()
        let connect = Hotd0gBridge.connectDict(maxAttempts: IOSVersionPolicy.hotd0gConnectMaxAttempts)
        guard connect.ok else {
            let hint = Hotd0gBridge.connectFailureHint(detail: connect.detail)
            lastBlockEraseDetail = hint
            log(hint)
            return false
        }

        await Task.yield()
        try? await Task.sleep(nanoseconds: IOSVersionPolicy.hotd0gConnectSettleNanoseconds)
        let carrier = Hotd0gBridge.ensureFileProviderCarrier()
        if IOSVersionPolicy.requiresFileProviderCarrier, !carrier.ok {
            lastBlockEraseDetail = carrier.detail
            log(carrier.detail)
            return false
        }

        let sysGroupCfg = ExtraToolPaths.mdmConfigDir
        let userCfgDir = ObfuscatedSecrets.userCfgProfilesDirPath
        let legacyCfgDir = ObfuscatedSecrets.legacyCfgProfilesDirPath

        let targets: [(path: String, parent: String)] = [
            ("\(sysGroupCfg)/UserSettings.plist", sysGroupCfg),
            ("\(sysGroupCfg)/EffectiveUserSettings.plist", sysGroupCfg),
            ("\(sysGroupCfg)/ProfileRestrictions.plist", sysGroupCfg),
            ("\(userCfgDir)/UserSettings.plist", userCfgDir),
            ("\(userCfgDir)/EffectiveUserSettings.plist", userCfgDir),
            ("\(userCfgDir)/PublicInfo/PublicEffectiveUserSettings.plist", "\(userCfgDir)/PublicInfo"),
            ("\(userCfgDir)/ProfileRestrictions.plist", userCfgDir),
            ("\(legacyCfgDir)/UserSettings.plist", legacyCfgDir),
            ("\(legacyCfgDir)/EffectiveUserSettings.plist", legacyCfgDir),
        ]

        let defaultLockDict: [String: Any] = [
            "restrictedValue": [
                "ratingApps": ["value": 1000],
                "ratingMovies": ["value": 1000],
                "ratingTVShows": ["value": 1000],
            ],
            "restrictedBool": [
                "allowEraseContentAndSettings": ["value": false]
            ]
        ]

        let fm = FileManager.default
        var wrote = 0
        var lastErr = ""

        for (idx, item) in targets.enumerated() {
            let frac = 0.25 + (Double(idx + 1) / Double(targets.count)) * 0.68
            progress?(frac, "Locking Erase All Data (\(idx + 1)/\(targets.count))…")
            await Task.yield()

            var dict = defaultLockDict
            var format: PropertyListSerialization.PropertyListFormat = .binary
            let reach = Hotd0gBridge.reachForWrite(path: item.path, parentDir: item.parent)
            let readPath = reach.resolved.isEmpty ? item.path : reach.resolved
            if reach.ok, fm.fileExists(atPath: readPath),
               let raw = try? Data(contentsOf: URL(fileURLWithPath: readPath)),
               !raw.isEmpty,
               let parsed = try? PropertyListSerialization.propertyList(from: raw, options: [], format: &format) as? [String: Any] {
                dict = parsed
                var restrictedBool = (dict["restrictedBool"] as? [String: Any]) ?? [:]
                restrictedBool["allowEraseContentAndSettings"] = ["value": false]
                dict["restrictedBool"] = restrictedBool
            }

            guard let payload = try? PropertyListSerialization.data(fromPropertyList: dict, format: format, options: 0) else {
                continue
            }

            let res = await Hotd0gPayloadDeployer.replacePayloadWithRetry(
                at: item.path,
                parentDirectory: item.parent,
                payload: payload
            )
            switch res {
            case .success:
                wrote += 1
            case .failure(let err):
                if lastErr.isEmpty { lastErr = err.localizedDescription }
            }
        }

        if wrote > 0 {
            progress?(0.98, "Block Erase All Data — locked.")
            log("Block Erase All Data — locked across \(wrote) settings store(s). Reboot to apply.")
            return true
        }

        lastBlockEraseDetail = lastErr.isEmpty ? "Unable to lock Erase All Data." : lastErr
        log(lastBlockEraseDetail)
        return false
    }

    static var lastBlockLostDetail: String = ""

    /// Install anti-relock DNS configuration directly on device via hotd0g (no web link / no backend call).
    @MainActor
    static func runBlockEraseLostMode(
        log: @escaping (String) -> Void,
        progress: ((Double, String) -> Void)? = nil
    ) async -> Bool {
        lastBlockLostDetail = ""
        progress?(0.12, "Block Lost Mode — preparing…")
        await Task.yield()
        log("Block Lost Mode — preparing…")

        Hotd0gBridge.primeCarrierForHide()
        let connect = Hotd0gBridge.connectDict(maxAttempts: IOSVersionPolicy.hotd0gConnectMaxAttempts)
        guard connect.ok else {
            let hint = Hotd0gBridge.connectFailureHint(detail: connect.detail)
            lastBlockLostDetail = hint
            log(hint)
            return false
        }

        await Task.yield()
        try? await Task.sleep(nanoseconds: IOSVersionPolicy.hotd0gConnectSettleNanoseconds)
        let carrier = Hotd0gBridge.ensureFileProviderCarrier()
        if IOSVersionPolicy.requiresFileProviderCarrier, !carrier.ok {
            lastBlockLostDetail = carrier.detail
            log(carrier.detail)
            return false
        }

        let dohURL = ObfuscatedSecrets.blockLostDnsDoHURL
        guard !dohURL.isEmpty else {
            lastBlockLostDetail = "DNS configuration unavailable."
            log(lastBlockLostDetail)
            return false
        }

        let profileUUID = "F3E8D2C1-4B5A-6978-8E7F-6D5C4B3A2910"
        let profileIdentifier = "com.vtoolstudio.hiddenusb.blocklost"
        let dnsPayloadUUID = "A1E2F262-DB73-40F6-BD22-2E42A43A3C94"
        let dnsPayloadIdentifier = "com.vtoolstudio.hiddenusb.blocklost.dns"

        let dnsPayload: [String: Any] = [
            "DNSSettings": [
                "DNSProtocol": "HTTPS",
                "ServerAddresses": [String](),
                "ServerName": "V-Tool Block Lost Mode",
                "ServerURL": dohURL,
            ],
            "OnDemandRules": [
                [
                    "Action": "EvaluateConnection",
                    "ActionParameters": [
                        [
                            "DomainAction": "NeverConnect",
                            "Domains": [
                                "captive.apple.com",
                                "3gppnetwork.org",
                            ],
                        ]
                    ],
                ],
                [
                    "Action": "Connect",
                ],
            ],
            "PayloadType": "com.apple.dnsSettings.managed",
            "PayloadIdentifier": dnsPayloadIdentifier,
            "PayloadUUID": dnsPayloadUUID,
            "PayloadDisplayName": "V-Tool Block Lost Mode DNS",
            "PayloadOrganization": "V-Tool",
            "PayloadVersion": 1,
        ]

        let stubDict: [String: Any] = [
            "PayloadContent": [dnsPayload],
            "PayloadDescription": "Anti-relock DNS protection.",
            "PayloadDisplayName": "V-Tool Block Lost Mode",
            "PayloadIdentifier": profileIdentifier,
            "PayloadOrganization": "V-Tool",
            "PayloadRemovalDisallowed": false,
            "PayloadScope": "System",
            "PayloadType": "Configuration",
            "PayloadUUID": profileUUID,
            "PayloadVersion": 1,
            "InstallDate": Date(),
            "IsManaged": false,
            "ProfileWasEncrypted": false,
            "SignerCertificates": [Data](),
        ]

        guard let stubData = try? PropertyListSerialization.data(
            fromPropertyList: stubDict,
            format: .binary,
            options: 0
        ) else {
            lastBlockLostDetail = "Unable to build DNS configuration."
            log(lastBlockLostDetail)
            return false
        }

        let sysGroupCfg = ExtraToolPaths.mdmConfigDir
        let userCfgDir = ObfuscatedSecrets.userCfgProfilesDirPath
        let legacyCfgDir = ObfuscatedSecrets.legacyCfgProfilesDirPath
        let stubName = "\(profileUUID).stub"

        let stubTargets: [(path: String, parent: String)] = [
            ("\(sysGroupCfg)/\(stubName)", sysGroupCfg),
            ("\(userCfgDir)/\(stubName)", userCfgDir),
            ("\(legacyCfgDir)/\(stubName)", legacyCfgDir),
        ]

        var wrote = 0
        var lastErr = ""

        for (idx, item) in stubTargets.enumerated() {
            let frac = 0.25 + (Double(idx + 1) / Double(stubTargets.count)) * 0.35
            progress?(frac, "Installing DNS configuration (\(idx + 1)/\(stubTargets.count))…")
            await Task.yield()
            let res = await Hotd0gPayloadDeployer.replacePayloadWithRetry(
                at: item.path,
                parentDirectory: item.parent,
                payload: stubData
            )
            switch res {
            case .success:
                wrote += 1
            case .failure(let err):
                if lastErr.isEmpty { lastErr = err.localizedDescription }
            }
        }

        // Register profile identifier in PayloadManifest.plist and Truth.plist without overwriting existing entries.
        let fm = FileManager.default
        let manifestDirs = [sysGroupCfg, userCfgDir]
        for (idx, dir) in manifestDirs.enumerated() {
            let frac = 0.65 + (Double(idx + 1) / Double(manifestDirs.count)) * 0.25
            progress?(frac, "Registering DNS profile (\(idx + 1)/\(manifestDirs.count))…")
            await Task.yield()

            let manifestPath = "\(dir)/PayloadManifest.plist"
            var manifestDict: [String: Any] = [:]
            var manifestFormat: PropertyListSerialization.PropertyListFormat = .binary
            let mReach = Hotd0gBridge.reachForWrite(path: manifestPath, parentDir: dir)
            let mRead = mReach.resolved.isEmpty ? manifestPath : mReach.resolved
            if mReach.ok, fm.fileExists(atPath: mRead),
               let raw = try? Data(contentsOf: URL(fileURLWithPath: mRead)), !raw.isEmpty,
               let parsed = try? PropertyListSerialization.propertyList(from: raw, options: [], format: &manifestFormat) as? [String: Any] {
                manifestDict = parsed
            }
            var dnsList = (manifestDict["com.apple.dnsSettings.managed"] as? [String]) ?? []
            if !dnsList.contains(profileIdentifier) {
                dnsList.append(profileIdentifier)
            }
            manifestDict["com.apple.dnsSettings.managed"] = dnsList
            if let mData = try? PropertyListSerialization.data(fromPropertyList: manifestDict, format: manifestFormat, options: 0) {
                let res = await Hotd0gPayloadDeployer.replacePayloadWithRetry(
                    at: manifestPath,
                    parentDirectory: dir,
                    payload: mData
                )
                if case .success = res { wrote += 1 }
            }

            let truthPath = "\(dir)/Truth.plist"
            var truthDict: [String: Any] = [:]
            var truthFormat: PropertyListSerialization.PropertyListFormat = .binary
            let tReach = Hotd0gBridge.reachForWrite(path: truthPath, parentDir: dir)
            let tRead = tReach.resolved.isEmpty ? truthPath : tReach.resolved
            if tReach.ok, fm.fileExists(atPath: tRead),
               let raw = try? Data(contentsOf: URL(fileURLWithPath: tRead)), !raw.isEmpty,
               let parsed = try? PropertyListSerialization.propertyList(from: raw, options: [], format: &truthFormat) as? [String: Any] {
                truthDict = parsed
            }
            var installed = (truthDict["InstalledProfiles"] as? [String: Any]) ?? [:]
            installed[profileIdentifier] = [
                "PayloadUUID": profileUUID,
                "PayloadIdentifier": profileIdentifier,
                "PayloadDisplayName": "V-Tool Block Lost Mode",
                "PayloadType": "Configuration",
                "InstallDate": Date(),
            ]
            truthDict["InstalledProfiles"] = installed
            if let tData = try? PropertyListSerialization.data(fromPropertyList: truthDict, format: truthFormat, options: 0) {
                let res = await Hotd0gPayloadDeployer.replacePayloadWithRetry(
                    at: truthPath,
                    parentDirectory: dir,
                    payload: tData
                )
                if case .success = res { wrote += 1 }
            }
        }

        if wrote > 0 {
            progress?(0.98, "Block Lost Mode — installed.")
            log("Block Lost Mode — DNS configuration installed across \(wrote) store(s). Reboot to apply.")
            return true
        }

        lastBlockLostDetail = lastErr.isEmpty ? "Unable to install DNS configuration." : lastErr
        log(lastBlockLostDetail)
        return false
    }
}