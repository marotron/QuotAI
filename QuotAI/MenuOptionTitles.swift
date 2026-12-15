import QuotAICore

/// Picker labels shared by Settings → Display / Account and the menu bar dropdown pins.
extension QuotaViewLayout {
    var pickerTitle: String {
        switch self {
        case .list: return "List"
        case .cards: return "Cards"
        }
    }
}

extension IconLook {
    var pickerTitle: String {
        switch self {
        case .bars: return "Bars"
        case .rings: return "Rings"
        }
    }
}

extension IconColorMode {
    var pickerTitle: String {
        switch self {
        case .monochrome: return "Monochrome"
        case .byLevel: return "Color"
        }
    }
}

extension MenuBarTextSize {
    var pickerTitle: String {
        switch self {
        case .small: return "Small"
        case .large: return "Large"
        }
    }
}

extension RingIcon.DealBesideStyle {
    var pickerTitle: String {
        switch self {
        case .text: return "Show timeout"
        case .tagOnly: return "Show only tag"
        case .tagOneValue: return "Show tag + one value"
        case .verticalTag: return "Show tag + two values"
        }
    }
}

extension RingIcon.WaitMotifStyle {
    var pickerTitle: String {
        switch self {
        case .mugCountdown: return "Mug + countdown"
        case .mugOnly: return "Mug only"
        case .ordinaryDial: return "Ordinary dial"
        }
    }
}

extension RingCenterContent {
    var pickerTitle: String {
        switch self {
        case .none: return "Nothing"
        case .remaining: return "Time to reset"
        case .icon: return "Icon"
        }
    }
}

extension MenuPinDensity {
    var pickerTitle: String {
        switch self {
        case .compact: return "Compact"
        case .normal: return "Normal"
        }
    }
}

/// Grey section headers in the dropdown (same wording family as Settings → Menu pins).
extension MenuPinGroup {
    var headerTitle: String {
        switch self {
        case .actions: return "Actions"
        case .display: return "Menu bar · Display"
        case .besideMeter: return "Menu bar · Beside meter"
        case .blink: return "Alerts"
        }
    }
}

enum RefreshChoiceTitle {
    static func title(minutes: Int) -> String {
        minutes == 60 ? "every 1 hour" : "every \(minutes) min"
    }
}
