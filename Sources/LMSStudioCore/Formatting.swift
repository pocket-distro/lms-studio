import Foundation

public enum LMSFormat {
    public static func bytes(_ count: UInt64) -> String {
        let gib = Double(count) / 1_073_741_824.0
        if gib >= 1.0 {
            return String(format: "%.1f GB", gib)
        }
        let mib = Double(count) / 1_048_576.0
        if mib >= 1.0 {
            return String(format: "%.0f MB", mib)
        }
        let kib = Double(count) / 1_024.0
        return String(format: "%.0f KB", max(kib, 0))
    }

    public static func idleDuration(_ seconds: UInt64) -> String {
        if seconds == 0 { return "Just now" }
        if seconds < 60 { return "\(seconds)s idle" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes)m idle" }
        let hours = minutes / 60
        return "\(hours)h \(minutes % 60)m idle"
    }

    public static func timeoutLabel(_ seconds: UInt64) -> String {
        if seconds == 0 { return "Never" }
        if seconds < 60 { return "\(seconds)s" }
        let minutes = seconds / 60
        if minutes == 1 { return "1 min" }
        return "\(minutes) min"
    }
}
