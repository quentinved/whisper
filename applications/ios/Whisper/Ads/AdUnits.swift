import Foundation

/// The AdMob banner units (app "Whisper" in the AdMob console). Unit ids are
/// not secrets: they ship inside the app.
///
/// A debug build asks for Google's public test unit instead, so tapping an ad
/// on your own phone can never be taken for click fraud on the live account.
enum AdUnits {
    #if DEBUG
    /// Google's test banner, the same for every app. Always fills, pays nothing.
    static let linkReady = "ca-app-pub-3940256099942544/2435281174"
    static let sendTab = "ca-app-pub-3940256099942544/2435281174"
    #else
    /// Under the buttons on "Your link is ready".
    static let linkReady = "ca-app-pub-6919645046065024/5561041649"
    /// The slim strip above the tab bar on the Send tab.
    static let sendTab = "ca-app-pub-6919645046065024/3282150636"
    #endif
}
