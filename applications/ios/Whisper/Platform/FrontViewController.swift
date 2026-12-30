import UIKit

extension UIApplication {
    /// The view controller in front of everything else in the active scene: the
    /// only one UIKit lets present something new. Google's consent form goes on
    /// it, so it lands over any sheet rather than behind it.
    var frontViewController: UIViewController? {
        let scene = connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        var front = scene?.keyWindow?.rootViewController
        while let presented = front?.presentedViewController { front = presented }
        return front
    }
}
