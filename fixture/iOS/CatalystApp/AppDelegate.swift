import CatalystKit
import UIKit

// MARK: - AppDelegate

/// An application built for Mac Catalyst: it links UIKit from the `iOSSupport`
/// frameworks, and shows what its library was compiled for.
@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(
        _: UIApplication,
        configurationForConnecting session: UISceneSession,
        options _: UIScene.ConnectionOptions)
        -> UISceneConfiguration
    {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

// MARK: - SceneDelegate

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo _: UISceneSession,
        options _: UIScene.ConnectionOptions)
    {
        guard let scene = scene as? UIWindowScene else { return }

        let label = UILabel()
        label.text = CatalystKit.environment

        let controller = UIViewController()
        controller.view.addSubview(label)

        let window = UIWindow(windowScene: scene)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        self.window = window
    }
}
