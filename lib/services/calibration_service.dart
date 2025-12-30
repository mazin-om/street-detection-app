import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Camera calibration parameters
class CameraCalibration {
  final double fx; // Focal length X (pixels)
  final double fy; // Focal length Y (pixels)
  final double cx; // Principal point X (pixels)
  final double cy; // Principal point Y (pixels)
  final int imageWidth;
  final int imageHeight;

  CameraCalibration({
    required this.fx,
    required this.fy,
    required this.cx,
    required this.cy,
    required this.imageWidth,
    required this.imageHeight,
  });

  Map<String, dynamic> toJson() {
    return {
      'fx': fx,
      'fy': fy,
      'cx': cx,
      'cy': cy,
      'imageWidth': imageWidth,
      'imageHeight': imageHeight,
    };
  }

  factory CameraCalibration.fromJson(Map<String, dynamic> json) {
    return CameraCalibration(
      fx: (json['fx'] as num).toDouble(),
      fy: (json['fy'] as num).toDouble(),
      cx: (json['cx'] as num).toDouble(),
      cy: (json['cy'] as num).toDouble(),
      imageWidth: json['imageWidth'] as int,
      imageHeight: json['imageHeight'] as int,
    );
  }

  /// Create default calibration based on image dimensions
  /// This is a rough estimate - should be calibrated properly
  factory CameraCalibration.defaultFor(int width, int height) {
    // Default focal length estimate: typically fx ≈ width for iPhone cameras
    double fx = width.toDouble();
    double fy = width.toDouble(); // Assuming square pixels
    double cx = width / 2.0;
    double cy = height / 2.0;

    return CameraCalibration(
      fx: fx,
      fy: fy,
      cx: cx,
      cy: cy,
      imageWidth: width,
      imageHeight: height,
    );
  }
}

class CalibrationService {
  static const String _calibrationKey = 'camera_calibration';

  /// Load saved calibration from storage
  static Future<CameraCalibration?> loadCalibration() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final calibrationJson = prefs.getString(_calibrationKey);
      
      if (calibrationJson == null) return null;

      final Map<String, dynamic> json = jsonDecode(calibrationJson);
      return CameraCalibration.fromJson(json);
    } catch (e) {
      debugPrint('Error loading calibration: $e');
      return null;
    }
  }

  /// Save calibration to storage
  static Future<bool> saveCalibration(CameraCalibration calibration) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final calibrationJson = jsonEncode(calibration.toJson());
      return await prefs.setString(_calibrationKey, calibrationJson);
    } catch (e) {
      debugPrint('Error saving calibration: $e');
      return false;
    }
  }

  /// Delete saved calibration
  static Future<bool> deleteCalibration() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.remove(_calibrationKey);
    } catch (e) {
      debugPrint('Error deleting calibration: $e');
      return false;
    }
  }

  /// Get or create default calibration for given image dimensions
  static Future<CameraCalibration> getCalibrationFor(
    int imageWidth,
    int imageHeight,
  ) async {
    // Try to load saved calibration
    final saved = await loadCalibration();
    
    // If saved calibration matches image dimensions, use it
    if (saved != null &&
        saved.imageWidth == imageWidth &&
        saved.imageHeight == imageHeight) {
      return saved;
    }

    // Otherwise, create default calibration
    final defaultCal = CameraCalibration.defaultFor(imageWidth, imageHeight);
    
    // Save default calibration for future use
    await saveCalibration(defaultCal);
    
    return defaultCal;
  }

  /// Get calibration from ARKit (if available)
  /// This provides accurate camera intrinsics from ARKit
  static Future<CameraCalibration?> getCalibrationFromARKit(
    dynamic lidarService,
  ) async {
    try {
      if (lidarService == null) return null;
      
      final calibrationData = await lidarService.getCameraCalibration();
      if (calibrationData == null) return null;

      final calibration = CameraCalibration(
        fx: (calibrationData['fx'] as num).toDouble(),
        fy: (calibrationData['fy'] as num).toDouble(),
        cx: (calibrationData['cx'] as num).toDouble(),
        cy: (calibrationData['cy'] as num).toDouble(),
        imageWidth: calibrationData['imageWidth'] as int,
        imageHeight: calibrationData['imageHeight'] as int,
      );

      // Save ARKit calibration for future use
      await saveCalibration(calibration);
      
      return calibration;
    } catch (e) {
      debugPrint('Error getting ARKit calibration: $e');
      return null;
    }
  }
}
