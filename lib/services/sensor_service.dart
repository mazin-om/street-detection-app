import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Device orientation data (Euler angles)
class OrientationData {
  final double heading; // 0-360 degrees (0 = North, positive = clockwise)
  final double pitch; // -90 to +90 degrees (positive = up)
  final double roll; // -180 to +180 degrees (positive = right tilt)
  final DateTime timestamp;

  OrientationData({
    required this.heading,
    required this.pitch,
    required this.roll,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() {
    return {
      'heading': heading,
      'pitch': pitch,
      'roll': roll,
      'timestamp': timestamp.toIso8601String(),
    };
  }
}

class SensorService extends ChangeNotifier {
  bool _isListening = false;
  OrientationData? _currentOrientation;
  
  StreamSubscription<AccelerometerEvent>? _accelerometerSubscription;
  StreamSubscription<GyroscopeEvent>? _gyroscopeSubscription;
  StreamSubscription<MagnetometerEvent>? _magnetometerSubscription;

  // Complementary filter for orientation estimation
  double _pitch = 0.0;
  double _roll = 0.0;
  double _heading = 0.0;
  double _alpha = 0.98; // Complementary filter coefficient

  bool get isListening => _isListening;
  OrientationData? get currentOrientation => _currentOrientation;

  /// Start listening to sensor updates
  Future<bool> startListening() async {
    if (_isListening) return true;

    try {
      // Listen to accelerometer for pitch and roll
      _accelerometerSubscription = accelerometerEventStream().listen(
        (AccelerometerEvent event) {
          _updateOrientationFromAccelerometer(event);
        },
        onError: (error) {
          debugPrint('Error in accelerometer stream: $error');
        },
      );

      // Listen to magnetometer for heading
      _magnetometerSubscription = magnetometerEventStream().listen(
        (MagnetometerEvent event) {
          _updateHeadingFromMagnetometer(event);
        },
        onError: (error) {
          debugPrint('Error in magnetometer stream: $error');
        },
      );

      // Listen to gyroscope for better orientation tracking
      _gyroscopeSubscription = gyroscopeEventStream().listen(
        (GyroscopeEvent event) {
          // Can be used for more advanced filtering if needed
        },
        onError: (error) {
          debugPrint('Error in gyroscope stream: $error');
        },
      );

      _isListening = true;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error starting sensor listener: $e');
      return false;
    }
  }

  /// Stop listening to sensor updates
  void stopListening() {
    _accelerometerSubscription?.cancel();
    _gyroscopeSubscription?.cancel();
    _magnetometerSubscription?.cancel();
    _accelerometerSubscription = null;
    _gyroscopeSubscription = null;
    _magnetometerSubscription = null;
    _isListening = false;
    notifyListeners();
  }

  void _updateOrientationFromAccelerometer(AccelerometerEvent event) {
    // Calculate pitch and roll from accelerometer
    // Using atan2 for better angle calculation
    double ax = event.x;
    double ay = event.y;
    double az = event.z;

    // Calculate pitch (rotation around Y axis)
    double pitchAcc = atan2(-ax, sqrt(ay * ay + az * az)) * 180 / pi;

    // Calculate roll (rotation around X axis)
    double rollAcc = atan2(ay, az) * 180 / pi;

    // Apply complementary filter
    _pitch = _alpha * _pitch + (1 - _alpha) * pitchAcc;
    _roll = _alpha * _roll + (1 - _alpha) * rollAcc;

    _updateCurrentOrientation();
  }

  void _updateHeadingFromMagnetometer(MagnetometerEvent event) {
    // Calculate heading from magnetometer
    // This is a simplified version - in practice, you'd need to account for
    // pitch and roll to get accurate heading
    double mx = event.x;
    double my = event.y;

    // Calculate heading (0 = North, positive = clockwise)
    double headingRad = atan2(my, mx);
    double headingDeg = headingRad * 180 / pi;

    // Normalize to 0-360
    _heading = (headingDeg + 360) % 360;

    _updateCurrentOrientation();
  }

  void _updateCurrentOrientation() {
    _currentOrientation = OrientationData(
      heading: _heading,
      pitch: _pitch,
      roll: _roll,
      timestamp: DateTime.now(),
    );
    notifyListeners();
  }

  void dispose() {
    stopListening();
    super.dispose();
  }
}
