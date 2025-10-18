import Foundation

/// A simple settings manager to persist user preferences in `UserDefaults`.
///
/// The browser currently supports two preferences:
///  * `askWhereToSave`: Whether the user should be prompted for a save location
///    when a download finishes.  If `false`, downloads are automatically saved
///    to the default location.
///  * `defaultDownloadLocation`: The default storage location (local vs iCloud)
///    used when `askWhereToSave` is disabled.
class SettingsManager {
    static let shared = SettingsManager()

    private enum Keys {
        static let askWhereToSave = "askWhereToSave"
        static let defaultLocation = "defaultDownloadLocation"
    }

    /// Location of the default download destination.
    enum DownloadLocation: String, CaseIterable {
        case local  = "local"   // On My iPhone
        case iCloud = "icloud"  // iCloud Drive
    }

    private let defaults: UserDefaults

    private init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // Register sensible defaults.  By default we save to iCloud and ask
        // the user each time.  Users can modify these values via the API.
        defaults.register(defaults: [
            Keys.askWhereToSave: false,
            Keys.defaultLocation: DownloadLocation.iCloud.rawValue
        ])
    }

    /// Whether to prompt the user for a save location on each download.
    var askWhereToSave: Bool {
        get { defaults.bool(forKey: Keys.askWhereToSave) }
        set { defaults.set(newValue, forKey: Keys.askWhereToSave) }
    }

    /// The default location to save downloads when not prompting the user.
    var defaultDownloadLocation: DownloadLocation {
        get {
            let raw = defaults.string(forKey: Keys.defaultLocation)
            return DownloadLocation(rawValue: raw ?? DownloadLocation.iCloud.rawValue) ?? .iCloud
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.defaultLocation) }
    }
}