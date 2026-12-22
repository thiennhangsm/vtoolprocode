import Foundation

/// Remote registration — Telegram + hide-status write keys are server-side (`ios-notify.php` / signed `hide-report.php`).
enum VToolServeConfig {
    enum RegistrationStyle {
        /// Primary SN registration endpoint (V-Tool)
        case vtoolPrimary
    }

    static let registrationStyle: RegistrationStyle = .vtoolPrimary
    static var vtoolCheckSerialURL: URL? { ObfuscatedSecrets.vtoolCheckSerialURL }
    static let registrationUsesHardwareSerial = true
    static let registrationAllowHardwareSerialFallback = true
    static let toolApiId = "vtool-hidden"

    static var injectedSerial: String? {
        let trimSet = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\0"))
        func normalizedInjected(_ raw: String?) -> String? {
            guard let raw else { return nil }
            let val = raw.trimmingCharacters(in: trimSet)
            guard val.count >= 6, val.count <= 32 else { return nil }
            let upper = val.uppercased()
            if upper.hasPrefix("__VTOOL_")
                || upper.hasPrefix("__X1PRO_")
                || upper.hasPrefix("{{")
                || upper.hasPrefix("${")
                || upper == "PLACEHOLDER"
                || upper == "UNKNOWN"
                || upper == "NONE" {
                return nil
            }
            let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-"))
            guard upper.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { return nil }
            return upper
        }

        let plistKeys = [
            "DeviceSerial",
            "VToolSerial",
            "SerialNumber",
            "VToolDeviceSerial",
            "X1ProSerial",
            "SN",
            "serial",
            "serial_number",
        ]
        for key in plistKeys {
            if let valid = normalizedInjected(Bundle.main.object(forInfoDictionaryKey: key) as? String) {
                return valid
            }
        }
        return nil
    }

    static let enforceRegistration = true
    /// Always verify live against Cloudflare Stealth /v1/c?service=694 (never allow stale cached SNs after cancel/block/7-day expiry).
    static let cacheAuthorizedUDID = false

    static var registrationCacheDefaultsKey: String {
        "registration.authorized.\(BuildInfo.hideStatusBrand)"
    }

    static var hideStatusAPIBase: URL { ObfuscatedSecrets.hideStatusAPIBase }

    static var hideStatusBrand: String { BuildInfo.hideStatusBrand }

    static let hideStatusReportingEnabled = true

    static var toolApiSecret: String { ObfuscatedSecrets.toolApiSecret }
}