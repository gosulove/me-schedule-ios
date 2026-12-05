import SwiftUI
import UIKit

/// Keeps the system swipe-back gesture working on screens that hide the navigation bar.
struct SwipeBackEnabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Holder { Holder() }
    func updateUIViewController(_ uiViewController: Holder, context: Context) {}

    final class Holder: UIViewController {
        private weak var savedDelegate: UIGestureRecognizerDelegate?

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let recognizer = navigationController?.interactivePopGestureRecognizer else { return }
            savedDelegate = recognizer.delegate
            recognizer.delegate = nil
            recognizer.isEnabled = true
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            navigationController?.interactivePopGestureRecognizer?.delegate = savedDelegate
        }
    }
}
