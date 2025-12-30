import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

/// Service for accessing LiDAR depth data from ARKit
class LidarService {
  static const MethodChannel _channel = MethodChannel('com.streetdetection/lidar');

  /// Check if LiDAR is available on this device
  Future<bool> isLidarAvailable() async {
    try {
      final result = await _channel.invokeMethod('isLidarAvailable')
          .timeout(const Duration(milliseconds: 500), onTimeout: () => false);
      if (result == null) return false;
      return result as bool? ?? false;
    } on PlatformException catch (e) {
      // Platform channel not registered - LiDAR not set up
      // This is expected if LidarChannel.swift isn't in Xcode project
      debugPrint('LiDAR platform channel not available: ${e.message}');
      return false;
    } catch (e) {
      // Any other error - LiDAR not available
      debugPrint('LiDAR check error: $e');
      return false;
    }
  }

  /// Get depth at a specific pixel coordinate
  /// Returns depth in meters, or null if unavailable
  Future<double?> getDepthAtPixel(int x, int y) async {
    try {
      final result = await _channel.invokeMethod('getDepthAtPixel', {
        'x': x,
        'y': y,
      });
      return result != null ? (result as num).toDouble() : null;
    } catch (e) {
      debugPrint('Error getting LiDAR depth at pixel ($x, $y): $e');
      return null;
    }
  }

  /// Get depth at the center of a bounding box
  /// bbox: [x1, y1, x2, y2] normalized (0-1)
  /// imageWidth, imageHeight: Image dimensions in pixels
  Future<double?> getDepthAtBboxCenter(
    List<double> bbox,
    int imageWidth,
    int imageHeight,
  ) async {
    try {
      // Calculate center pixel
      final centerX = ((bbox[0] + bbox[2]) / 2.0 * imageWidth).round();
      final centerY = ((bbox[1] + bbox[3]) / 2.0 * imageHeight).round();
      
      // Get depth at center
      return await getDepthAtPixel(centerX, centerY);
    } catch (e) {
      debugPrint('Error getting LiDAR depth at bbox center: $e');
      return null;
    }
  }

  /// Start ARKit session for depth tracking
  Future<bool> startSession() async {
    try {
      final result = await _channel.invokeMethod('startSession')
          .timeout(const Duration(milliseconds: 500), onTimeout: () => false);
      if (result == null) return false;
      return result as bool? ?? false;
    } on PlatformException catch (e) {
      // Platform channel not registered
      debugPrint('LiDAR session platform channel not available: ${e.message}');
      return false;
    } catch (e) {
      debugPrint('LiDAR session error: $e');
      return false;
    }
  }

  /// Stop ARKit session
  Future<void> stopSession() async {
    try {
      await _channel.invokeMethod('stopSession');
    } catch (e) {
      debugPrint('Error stopping LiDAR session: $e');
    }
  }

  /// Get camera calibration from ARKit
  /// Returns camera intrinsics (fx, fy, cx, cy) from ARKit
  Future<Map<String, dynamic>?> getCameraCalibration() async {
    try {
      final result = await _channel.invokeMethod('getCameraCalibration')
          .timeout(const Duration(milliseconds: 500), onTimeout: () => null);
      if (result == null) return null;
      return Map<String, dynamic>.from(result);
    } on PlatformException catch (e) {
      // Platform channel not registered
      debugPrint('Camera calibration platform channel not available: ${e.message}');
      return null;
    } catch (e) {
      debugPrint('Error getting camera calibration: $e');
      return null;
    }
  }
}
