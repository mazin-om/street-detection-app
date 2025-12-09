import UIKit
import Flutter

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    
    // Register LiDAR channel
    if let controller = window?.rootViewController as? FlutterViewController {
      LidarChannel.register(with: controller.engine!.registrar(forPlugin: "LidarChannel")!)
    }
    
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}


