import UIKit

/// The ornament screens hide the navigation bar to draw their own header, which normally turns off
/// iOS's swipe-from-the-left-edge to go back. This keeps the swipe working.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}
