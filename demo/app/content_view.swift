import UIKit

/// UIKit equivalent of the upstream SwiftUI ContentView. The phase labels,
/// button states and post-completion suspend/exit behavior are unchanged.
final class DemoViewController: UIViewController {
    private enum Phase: Int {
        case idle = 0
        case kaslr = 1
        case exploit = 2
        case find = 3
        case remote = 4        // remotecall'ing... (1/3)
        case done = 5
        case failed = 6
        case remote2 = 7       // remotecall'ing... (2/3)
        case remote3 = 8       // remotecall'ing... (3/3)
    }

    private var phase: Phase = .idle {
        didSet { updateButton() }
    }
    private let runButton = UIButton(type: .system)
    private var didAutoRun = false

    private var statusTitle: String {
        switch phase {
        case .idle: return "do it"
        case .failed: return "failed — reboot and try again"
        case .kaslr: return "defeating kASLR..."
        case .exploit: return "running exploit..."
        case .find: return "finding SpringBoard..."
        case .remote: return "remotecalling... (1/3)"
        case .remote2: return "remotecalling... (2/3)"
        case .remote3: return "remotecalling... (3/3)"
        case .done: return "done!"
        }
    }

    private var isEnabled: Bool {
        phase == .idle || phase == .done || phase == .failed
    }

    private var isBlue: Bool {
        phase == .idle || phase == .done
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Demo"
        navigationItem.largeTitleDisplayMode = .never
        view.backgroundColor = .systemBackground

        runButton.setTitle(statusTitle, for: .normal)
        runButton.titleLabel?.font = .systemFont(ofSize: 17)
        runButton.addTarget(self, action: #selector(runButtonTapped),
                            for: .touchUpInside)
        runButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(runButton)

        NSLayoutConstraint.activate([
            runButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            runButton.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            runButton.leadingAnchor.constraint(
                greaterThanOrEqualTo: view.leadingAnchor, constant: 20),
        ])
        updateButton()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if CommandLine.arguments.contains("--auto-run") && !didAutoRun {
            didAutoRun = true
            // Give the first frame a moment to render before starting.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self.run()
            }
        }
    }

    private func updateButton() {
        runButton.setTitle(statusTitle, for: .normal)
        runButton.isEnabled = isEnabled
        runButton.setTitleColor(isBlue ? .systemBlue : .label,
                                for: .normal)
    }

    @objc private func runButtonTapped() {
        run()
    }

    private func run() {
        guard isEnabled else { return }
        phase = .kaslr
        // Long exploit phases: keep the display from sleeping mid-run.
        UIApplication.shared.isIdleTimerDisabled = true
        RemoteCallRun { [weak self] newPhase in
            DispatchQueue.main.async {
                guard let strongSelf = self else { return }
                if let mapped = Phase(rawValue: Int(newPhase.rawValue)) {
                    strongSelf.phase = mapped
                    if mapped == .failed {
                        UIApplication.shared.isIdleTimerDisabled = false
                    } else if mapped == .done {
                        // Drop to the Home Screen so the SpringBoard overlay
                        // is what remains on screen, then exit the app.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                            UIApplication.shared.perform(
                                NSSelectorFromString("suspend"))
                            DispatchQueue.main.asyncAfter(
                                deadline: .now() + 0.5) {
                                exit(0)
                            }
                        }
                    }
                }
            }
        }
    }
}
