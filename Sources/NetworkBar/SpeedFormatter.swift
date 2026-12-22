import Foundation

enum SpeedFormatter {
    static func string(_ bytesPerSecond: Double) -> String {
        format(bytesPerSecond, unitSuffix: "/s")
    }

    /// 坐标轴刻度用：不带 /s，节省横向空间
    static func short(_ bytesPerSecond: Double) -> String {
        format(bytesPerSecond, unitSuffix: "")
    }

    private static func format(_ bytesPerSecond: Double, unitSuffix: String) -> String {
        let value: Double
        let unit: String
        switch bytesPerSecond {
        case ..<1024:
            value = bytesPerSecond
            unit = "B"
        case ..<1_048_576:
            value = bytesPerSecond / 1024
            unit = "KB"
        case ..<1_073_741_824:
            value = bytesPerSecond / 1_048_576
            unit = "MB"
        default:
            value = bytesPerSecond / 1_073_741_824
            unit = "GB"
        }
        let digits = value >= 100 ? 0 : 1
        return String(format: "%.\(digits)f %@%@", value, unit, unitSuffix)
    }
}
