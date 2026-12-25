import Foundation

extension Xcode {
    public enum DeviceFamily: String {
        case iphone = "1"
        case ipad = "2"
        case appletv = "3"
        case applewatch = "4"
        case homepod = "5"
        case mac = "6"
        case applevision = "7"

        public var code: String {
            switch self {
            case .iphone: return "iphone"
            case .ipad: return "ipad"
            case .appletv: return "tv"
            case .applewatch: return "watch"
            case .homepod: return "homepod"
            case .mac: return "mac"
            case .applevision: return "vision"
            }
        }

        static func parse(_ rawValue: String?) -> [Self] {
            rawValue?
                .split { $0 == "," || $0 == " " }
                .map(String.init)
                .compactMap(Self.init(rawValue:)) ?? []
        }
    }
}
