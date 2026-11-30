enum SettingsPane: String, CaseIterable, Identifiable {
    case scrolling
    case buttons
    case general
    case permissions
    case about

    var id: Self { self }

    var title: String {
        switch self {
        case .scrolling: "Scrolling"
        case .buttons: "Back & Forward"
        case .general: "General"
        case .permissions: "Permissions"
        case .about: "About"
        }
    }

    var symbol: String {
        switch self {
        case .scrolling: "arrow.up.and.down"
        case .buttons: "arrow.left.arrow.right"
        case .general: "gearshape"
        case .permissions: "lock.shield"
        case .about: "info.circle"
        }
    }
}
