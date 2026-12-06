import UIKit

@UIApplicationMain
final class AppDelegate: UIResponder, UIApplicationDelegate {

    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // iOS 12 target: no scenes, the app delegate owns the window.
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = CameraViewController()
        window.makeKeyAndVisible()
        self.window = window
        return true
    }
}
