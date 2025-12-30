import UIKit
import ARKit
import Flutter

/// Platform channel for accessing ARKit LiDAR depth data
class LidarChannel: NSObject, FlutterPlugin, ARSessionDelegate {
    static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "com.streetdetection/lidar",
            binaryMessenger: registrar.messenger()
        )
        let instance = LidarChannel(channel: channel)
        registrar.addMethodCallDelegate(instance, channel: channel)
    }

    var channel: FlutterMethodChannel
    var arSession: ARSession?
    var currentFrame: ARFrame?
    var isSessionRunning = false

    init(channel: FlutterMethodChannel) {
        self.channel = channel
        super.init()
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "isLidarAvailable":
            result(checkLidarAvailability())
            
        case "startSession":
            result(startARSession())
            
        case "stopSession":
            stopARSession()
            result(nil)
            
        case "getDepthAtPixel":
            let args = call.arguments as! [String: Any]
            let x = args["x"] as! Int
            let y = args["y"] as! Int
            let depth = getDepthAt(x: x, y: y)
            result(depth)
            
        case "getCameraCalibration":
            result(getCameraCalibration())
            
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    /// Check if device supports LiDAR
    func checkLidarAvailability() -> Bool {
        // Check if device supports scene reconstruction (LiDAR feature)
        if #available(iOS 14.0, *) {
            if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
                return true
            }
            // Also check for depth support
            if ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) {
                return true
            }
        }
        return false
    }

    /// Start ARKit session with depth support
    func startARSession() -> Bool {
        guard checkLidarAvailability() else {
            print("LiDAR not available on this device")
            return false
        }
        
        guard !isSessionRunning else {
            print("ARSession already running")
            return true
        }
        
        let configuration = ARWorldTrackingConfiguration()
        
        // Enable scene depth (LiDAR) - iOS 14.0+
        if #available(iOS 14.0, *) {
            if ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) {
                configuration.frameSemantics.insert(.sceneDepth)
            }
            
            // Enable scene reconstruction if available
            if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
                configuration.sceneReconstruction = .mesh
            }
        } else {
            // iOS 13.0 - LiDAR not available, but ARKit still works
            print("iOS 14.0+ required for LiDAR scene depth")
        }
        
        arSession = ARSession()
        arSession?.delegate = self
        arSession?.run(configuration)
        isSessionRunning = true
        
        print("ARSession started with LiDAR support")
        return true
    }

    /// Stop ARKit session
    func stopARSession() {
        arSession?.pause()
        arSession = nil
        isSessionRunning = false
        currentFrame = nil
        print("ARSession stopped")
    }

    /// Get depth at specific pixel coordinates
    @available(iOS 14.0, *)
    func getDepthAtSceneDepth(frame: ARFrame, x: Int, y: Int) -> Double? {
        if let sceneDepth = frame.sceneDepth {
            return getDepthFromPixelBuffer(sceneDepth.depthMap, x: x, y: y)
        }
        return nil
    }
    
    func getDepthAt(x: Int, y: Int) -> Double? {
        guard let frame = currentFrame else {
            return nil
        }
        
        // Try to get depth from scene depth (iOS 14.0+)
        if #available(iOS 14.0, *) {
            if let depth = getDepthAtSceneDepth(frame: frame, x: x, y: y) {
                return depth
            }
        }
        
        // Fallback to estimated depth if available
        if let estimatedDepth = frame.estimatedDepthData {
            return getDepthFromPixelBuffer(estimatedDepth, x: x, y: y)
        }
        
        return nil
    }

    /// Extract depth value from CVPixelBuffer at specific coordinates
    func getDepthFromPixelBuffer(_ pixelBuffer: CVPixelBuffer, x: Int, y: Int) -> Double? {
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        
        guard x >= 0 && x < width && y >= 0 && y < height else {
            return nil
        }
        
        let baseAddress = CVPixelBufferGetBaseAddress(pixelBuffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        
        // Determine pixel format
        let pixelFormat = CVPixelBufferGetPixelFormatType(pixelBuffer)
        
        if pixelFormat == kCVPixelFormatType_DepthFloat32 {
            // 32-bit float depth
            let buffer = baseAddress!.assumingMemoryBound(to: Float32.self)
            let index = y * (bytesPerRow / MemoryLayout<Float32>.size) + x
            let depth = Double(buffer[index])
            
            // Filter out invalid depth values (typically 0 or very large)
            if depth > 0 && depth < 1000 {
                return depth
            }
        } else if pixelFormat == kCVPixelFormatType_DepthFloat16 {
            // 16-bit float depth
            let buffer = baseAddress!.assumingMemoryBound(to: UInt16.self)
            let index = y * (bytesPerRow / MemoryLayout<UInt16>.size) + x
            let depthValue = buffer[index]
            
            // Convert 16-bit float to double
            // This is a simplified conversion - may need adjustment
            let depth = Double(depthValue) / 1000.0
            
            if depth > 0 && depth < 1000 {
                return depth
            }
        }
        
        return nil
    }

    /// Get camera calibration (intrinsics) from ARKit
    func getCameraCalibration() -> [String: Any]? {
        guard let frame = currentFrame else {
            return nil
        }
        
        let camera = frame.camera
        let intrinsics = camera.intrinsics
        
        // Get image dimensions
        let imageResolution = camera.imageResolution
        
        // ARKit intrinsics are in 3x3 matrix format:
        // [fx  0  cx]
        // [0  fy  cy]
        // [0   0   1]
        let fx = Double(intrinsics[0][0])
        let fy = Double(intrinsics[1][1])
        let cx = Double(intrinsics[2][0])
        let cy = Double(intrinsics[2][1])
        
        return [
            "fx": fx,
            "fy": fy,
            "cx": cx,
            "cy": cy,
            "imageWidth": Int(imageResolution.width),
            "imageHeight": Int(imageResolution.height)
        ]
    }

    // MARK: - ARSessionDelegate
    
    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        currentFrame = frame
    }
    
    func session(_ session: ARSession, didFailWithError error: Error) {
        print("ARSession failed with error: \(error.localizedDescription)")
        isSessionRunning = false
    }
    
    func sessionWasInterrupted(_ session: ARSession) {
        print("ARSession was interrupted")
    }
    
    func sessionInterruptionEnded(_ session: ARSession) {
        print("ARSession interruption ended")
        // Restart session if it was running
        if isSessionRunning {
            startARSession()
        }
    }
}
