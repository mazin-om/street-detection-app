import UIKit
import Flutter

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    
    // Register LiDAR channel for ARKit depth and camera calibration
    // UNCOMMENT AFTER adding LidarChannel.swift to Xcode project (see ENABLE_LIDAR.md):
    if let controller = window?.rootViewController as? FlutterViewController,
       let registrar = controller.engine.registrar(forPlugin: "LidarChannel") {
        LidarChannel.register(with: registrar)
    }
    
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}


