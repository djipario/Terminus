import UIKit

// The upstream Demo uses SwiftUI's @main App. This build machine only has the
// Command Line Tools, whose Swift toolchain does not ship SwiftUIMacros. This
// UIKit entry point provides the same single-window Demo app without macros.
@main
enum DemoApp {
    static func main() {
        UIApplicationMain(
            CommandLine.argc,
            CommandLine.unsafeArgv,
            nil,
            NSStringFromClass(AppDelegate.self))
    }
}

final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions:
            [UIApplication.LaunchOptionsKey: Any]?)
        -> Bool
    {
        return true
    }
}

/// UIKit apps linked against the iOS 27 SDK must use the UIScene lifecycle
/// (Apple TN3187); without a scene delegate the app will not launch.
final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions)
    {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = UINavigationController(
            rootViewController: DemoViewController())
        window.makeKeyAndVisible()
        self.window = window
    }
}
