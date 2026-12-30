import Foundation

/// Turns an AdMob failure into a line for the log.
///
/// Codes are read off the `NSError` rather than through the SDK's `RequestError`
/// enum, whose Swift names were renamed across a major version. The domain and
/// the numbers are stable.
enum AdTrouble {
    /// The AdMob error domain, `GADErrorDomain`.
    private static let domain = "com.google.admob"

    static func words(for error: Error) -> String {
        let error = error as NSError
        guard error.domain == domain else {
            return "\(error.domain) \(error.code): \(error.localizedDescription)"
        }
        return "\(name(of: error.code)) (\(error.code)): \(error.localizedDescription)"
    }

    /// `GADErrorCode` spelled out. Unlisted codes are reported by number.
    private static func name(of code: Int) -> String {
        switch code {
        case 0: "invalid request: no ad unit id, or no root view controller"
        case 1: "no fill: the request was valid, AdMob had nothing to serve"
        case 2: "network error"
        case 3: "server error"
        case 5: "timed out"
        case 11: "internal error"
        case 12: "invalid argument"
        case 20: "GADApplicationIdentifier missing from Info.plist"
        default: "unrecognised"
        }
    }
}
