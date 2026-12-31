import UIKit

/// Test only, never in the app he installs: the plainest keyboard possible, to tell our faults from the simulator's.
final class ControlController: UIInputViewController {
    override func viewDidLoad() {
        super.viewDidLoad(); view.backgroundColor = .systemGreen
        let h = view.heightAnchor.constraint(equalToConstant: 300); h.priority = UILayoutPriority(999); h.isActive = true
    }
}
