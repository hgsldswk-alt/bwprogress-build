import Foundation

enum Launch {
    static let freePeriod = false
    static let arguments = ProcessInfo.processInfo.arguments
    static let testing = arguments.contains("-ui-testing")
    static let proID = "com.hgsldswk.bodyweightprogression.pro"
    static let trialID = "com.hgsldswk.bodyweightprogression.trial"

    static func isFree(arguments: [String]) -> Bool {
        freePeriod && !arguments.contains { ["-paid-mode", "-paywall", "-expired"].contains($0) }
    }
    static var isFree: Bool { isFree(arguments: arguments) }
}

