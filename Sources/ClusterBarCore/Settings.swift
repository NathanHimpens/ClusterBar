import Foundation
import Observation

/// Refresh interval options
public enum RefreshInterval: Int, CaseIterable, Identifiable, Sendable {
    case manual = 0
    case fiveMinutes = 5
    case tenMinutes = 10
    case fifteenMinutes = 15
    case thirtyMinutes = 30
    
    public var id: Int { rawValue }
    
    public var displayName: String {
        switch self {
        case .manual: return "Manual"
        case .fiveMinutes: return "5 minutes"
        case .tenMinutes: return "10 minutes"
        case .fifteenMinutes: return "15 minutes"
        case .thirtyMinutes: return "30 minutes"
        }
    }
    
    public var timeInterval: TimeInterval? {
        switch self {
        case .manual: return nil
        default: return TimeInterval(rawValue * 60)
        }
    }
}

/// App settings stored in UserDefaults
@MainActor
@Observable
public final class SettingsStore {
    public static let shared = SettingsStore()
    
    private let defaults = UserDefaults.standard
    
    private enum Keys {
        static let refreshInterval = "refreshInterval"
    }
    
    public var refreshInterval: RefreshInterval {
        didSet {
            defaults.set(refreshInterval.rawValue, forKey: Keys.refreshInterval)
            NotificationCenter.default.post(name: .refreshIntervalChanged, object: nil)
        }
    }
    
    private init() {
        let savedInterval = defaults.integer(forKey: Keys.refreshInterval)
        self.refreshInterval = RefreshInterval(rawValue: savedInterval) ?? .tenMinutes
    }
}

public extension Notification.Name {
    static let refreshIntervalChanged = Notification.Name("refreshIntervalChanged")
}
