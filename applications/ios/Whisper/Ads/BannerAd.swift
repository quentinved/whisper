import GoogleMobileAds
import OSLog
import SwiftUI
import UIKit

private let log = Logger(subsystem: "com.quentinvedrenne.whisper", category: "Ads")

/// An AdMob banner that takes no room until an ad actually arrives, so a
/// failed load or no fill leaves the screen exactly as it was drawn. Draws
/// nothing at all until consent is settled.
struct AdBanner: View {
    let unit: String

    @Environment(AdsConsent.self) private var ads
    @State private var height: CGFloat = 0

    var body: some View {
        if ads.isReady {
            BannerAd(unit: unit) { filled in
                withAnimation(.easeOut(duration: 0.25)) { height = filled }
            }
            .frame(height: height)
            .accessibilityLabel("Advertisement")
        }
    }
}

/// The AdMob banner, sized by the network rather than by a guess.
private struct BannerAd: UIViewRepresentable {
    let unit: String
    /// Told the height actually filled: zero until an ad arrives, and again if one fails.
    let filled: (CGFloat) -> Void

    func makeUIView(context: Context) -> BannerHost {
        BannerHost(unit: unit, report: filled)
    }

    func updateUIView(_ host: BannerHost, context: Context) {}

    /// The width comes from the proposal, not the view's bounds: with no ad the
    /// strip has no height, is never laid out, and `layoutSubviews` would never
    /// see a width.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView host: BannerHost, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0 else { return nil }
        host.prepare(width: width)
        return CGSize(width: width, height: host.filledHeight)
    }

    /// An off-screen banner that keeps requesting ads breaks AdMob's policy, so
    /// leaving the screen tears it down.
    static func dismantleUIView(_ host: BannerHost, coordinator: ()) {
        host.stop()
    }
}

/// Holds the banner and reports the height that was actually filled. Nothing
/// is reserved up front.
private final class BannerHost: UIView, BannerViewDelegate, AdSizeDelegate {
    /// Inline adaptive ads go up to 150 points, which is too much of a screen
    /// whose job is a link.
    private static let maxHeight: CGFloat = 60

    private let unit: String
    private let report: (CGFloat) -> Void
    private var banner: BannerView?
    private var wantedWidth: CGFloat = 0
    private var loadedWidth: CGFloat = 0

    private(set) var filledHeight: CGFloat = 0

    init(unit: String, report: @escaping (CGFloat) -> Void) {
        self.unit = unit
        self.report = report
        super.init(frame: .zero)
        clipsToBounds = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        banner?.center = CGPoint(x: bounds.midX, y: bounds.midY)
    }

    /// A tap on the ad opens from the controller that owns this view, so it
    /// needs a window first. The request waits for one.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        loadIfNeeded()
    }

    func prepare(width: CGFloat) {
        wantedWidth = width
        loadIfNeeded()
    }

    func stop() {
        banner?.removeFromSuperview()
        banner = nil
        loadedWidth = 0
        filledHeight = 0
        report(0)
    }

    private func loadIfNeeded() {
        guard window != nil, wantedWidth > 0, abs(wantedWidth - loadedWidth) > 1 else { return }
        load(width: wantedWidth)
    }

    private func load(width: CGFloat) {
        loadedWidth = width
        banner?.removeFromSuperview()
        let banner = BannerView(adSize: inlineAdaptiveBanner(width: width, maxHeight: Self.maxHeight))
        banner.adUnitID = unit
        banner.rootViewController = owningViewController ?? UIApplication.shared.frontViewController
        banner.delegate = self
        // An inline adaptive ad may come back shorter than requested, reported there.
        banner.adSizeDelegate = self
        addSubview(banner)
        self.banner = banner
        banner.load(Request())
    }

    private var owningViewController: UIViewController? {
        var responder = next
        while let current = responder {
            if let controller = current as? UIViewController { return controller }
            responder = current.next
        }
        return nil
    }

    // MARK: BannerViewDelegate

    func bannerViewDidReceiveAd(_ bannerView: BannerView) {
        // `adSize` is the size asked for, not the one delivered.
        fill(bannerView, height: bannerView.intrinsicContentSize.height)
    }

    func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
        // On screen a failed load and no banner at all look the same, so the log says which.
        log.error("Banner did not load: \(AdTrouble.words(for: error), privacy: .public)")
        filledHeight = 0
        report(0)
    }

    // MARK: AdSizeDelegate

    func adView(_ bannerView: BannerView, willChangeAdSizeTo size: AdSize) {
        fill(bannerView, height: size.size.height)
    }

    /// Takes the ad at its reported height, falling back to the requested one.
    /// A view with no intrinsic height reports -1, not zero.
    private func fill(_ bannerView: BannerView, height: CGFloat) {
        let actual = height > 0 ? height : bannerView.adSize.size.height
        filledHeight = min(actual, Self.maxHeight)
        bannerView.frame.size = CGSize(width: bannerView.adSize.size.width, height: filledHeight)
        setNeedsLayout()
        report(filledHeight)
    }
}
