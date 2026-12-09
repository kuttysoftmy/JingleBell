import Foundation
import ServiceManagement

@MainActor
public protocol LaunchAtLoginManaging {
    var isEnabled: Bool { get }
    func setEnabled(_ enabled: Bool) -> Result<Bool, Error>
}

public enum LaunchAtLoginError: LocalizedError {
    case requiresAppBundle
    case systemRejected(String)

    public var errorDescription: String? {
        switch self {
        case .requiresAppBundle:
            return "Launch at Login requires running from the signed JingleBell.app bundle."
        case .systemRejected(let detail):
            return "macOS Login Items error: \(detail)"
        }
    }
}

@MainActor
public final class LaunchAtLoginManager: LaunchAtLoginManaging {
    public init() {}

    public var isEnabled: Bool {
        guard Bundle.main.bundlePath.hasSuffix(".app") else { return false }
        return SMAppService.mainApp.status == .enabled
    }

    public func setEnabled(_ enabled: Bool) -> Result<Bool, Error> {
        guard Bundle.main.bundlePath.hasSuffix(".app") else {
            return .failure(LaunchAtLoginError.requiresAppBundle)
        }
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
            return .success(SMAppService.mainApp.status == .enabled)
        } catch {
            return .failure(LaunchAtLoginError.systemRejected(error.localizedDescription))
        }
    }
}
