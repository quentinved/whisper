import GoogleMobileAds
import Observation
import OSLog
import UIKit
import UserMessagingPlatform

private let log = Logger(subsystem: "com.quentinvedrenne.whisper", category: "Ads")

/// Consent first, then the ads SDK, and only if consent allows ad requests at
/// all. Nothing may request an ad until `isReady`.
///
/// Unlike the games, Whisper never shows Apple's "allow tracking" prompt: a
/// privacy app asking to follow you across other apps would undo the trust it
/// exists for. Ads are simply not personalised by the device's ad identifier.
@MainActor
@Observable
final class AdsConsent {
    /// Consent is settled and the SDK is up. Until then no banner is drawn or asked for.
    private(set) var isReady = false

    /// This person's region requires a way back to their consent choices,
    /// which Settings then offers.
    private(set) var offersPrivacyChoices = false

    /// UI tests run without ads, so a banner never shifts what they tap.
    private static var isDisabled: Bool {
        ProcessInfo.processInfo.environment["WHISPER_DISABLE_ADS"] == "1"
    }

    func gather() async {
        guard !Self.isDisabled, !isReady else { return }
        await updateConsentInfo()
        // Cancelled when a link opened a secret meanwhile: the form waits its turn.
        guard !Task.isCancelled else { return }
        await presentFormIfRequired()
        await applyConsent()
    }

    /// Turns ads on or off to match the person's latest answer.
    private func applyConsent() async {
        offersPrivacyChoices = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
        guard ConsentInformation.shared.canRequestAds else {
            log.notice("Consent does not allow ad requests; none will be made")
            isReady = false
            return
        }
        guard !isReady else { return }
        await startAdsSDK()
        log.info("Consent settled and the ads SDK is up")
        isReady = true
    }

    /// Reopens the consent form, for the regions that require a way back to it.
    func presentPrivacyChoices() async {
        try? await ConsentForm.presentPrivacyOptionsForm(from: UIApplication.shared.frontViewController)
        await applyConsent()
    }

    private func updateConsentInfo() async {
        await withCheckedContinuation { resume in
            ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters()) { error in
                if let error {
                    log.error("Consent info did not update: \(String(describing: error), privacy: .public)")
                }
                resume.resume()
            }
        }
    }

    /// A no-op outside the regions that require a form. A failure is not
    /// fatal: what decides is `canRequestAds`, which stays false when consent
    /// was never given.
    private func presentFormIfRequired() async {
        do {
            try await ConsentForm.loadAndPresentIfRequired(from: UIApplication.shared.frontViewController)
        } catch {
            log.error("Consent form did not present: \(String(describing: error), privacy: .public)")
        }
    }

    private func startAdsSDK() async {
        // Rated 4+, so only ads rated for general audiences may appear.
        MobileAds.shared.requestConfiguration.maxAdContentRating = .general
        await withCheckedContinuation { resume in
            MobileAds.shared.start { _ in resume.resume() }
        }
    }
}
