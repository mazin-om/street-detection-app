import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// GPS location data
class LocationData {
  final double latitude;
  final double longitude;
  final double altitude;
  final double accuracy; // in meters
  final double heading; // 0-360 degrees (0 = North)
  final double speed; // in m/s
  final DateTime timestamp;

  LocationData({
    required this.latitude,
    required this.longitude,
    required this.altitude,
    required this.accuracy,
    required this.heading,
    required this.speed,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() {
    return {
      'latitude': latitude,
      'longitude': longitude,
      'altitude': altitude,
      'accuracy': accuracy,
      'heading': heading,
      'speed': speed,
      'timestamp': timestamp.toIso8601String(),
    };
  }
}

class LocationService extends ChangeNotifier {
  bool _isInitialized = false;
  bool _isListening = false;
  LocationData? _currentLocation;
  StreamSubscription<Position>? _positionStream;
  Position? _lastPosition;

  bool get isInitialized => _isInitialized;
  bool get isListening => _isListening;
  LocationData? get currentLocation => _currentLocation;

  /// Initialize location service and request permissions
  Future<bool> initialize() async {
    if (_isInitialized) return true;

    try {
      // Check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint('Location services are disabled');
        return false;
      }

      // Check location permissions
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          debugPrint('Location permissions are denied');
          return false;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        debugPrint('Location permissions are permanently denied');
        return false;
      }

      _isInitialized = true;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error initializing location service: $e');
      return false;
    }
  }

  /// Get current location once
  Future<LocationData?> getCurrentLocation() async {
    if (!_isInitialized) {
      bool initialized = await initialize();
      if (!initialized) return null;
    }

    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
      );

      return _positionToLocationData(position);
    } catch (e) {
      debugPrint('Error getting current location: $e');
      return null;
    }
  }

  /// Start listening to location updates
  Future<bool> startListening() async {
    if (_isListening) return true;
    if (!_isInitialized) {
      bool initialized = await initialize();
      if (!initialized) return false;
    }

    try {
      // Use Android-specific settings for maximum GPS precision
      final LocationSettings locationSettings = Platform.isAndroid
          ? AndroidSettings(
              accuracy: LocationAccuracy.best,
              distanceFilter: 0, // Update on every change for maximum precision
              intervalDuration: const Duration(seconds: 1), // Update at least every second
              forceLocationManager: false, // Use FusedLocationProviderClient for best accuracy
            )
          : const LocationSettings(
              accuracy: LocationAccuracy.best,
              distanceFilter: 0,
              timeLimit: Duration(seconds: 1),
            );

      _positionStream = Geolocator.getPositionStream(
        locationSettings: locationSettings,
      ).listen(
        (Position position) {
          _lastPosition = position;
          _currentLocation = _positionToLocationData(position);
          notifyListeners();
        },
        onError: (error) {
          debugPrint('Error in location stream: $error');
        },
      );

      _isListening = true;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error starting location listener: $e');
      return false;
    }
  }

  /// Stop listening to location updates
  void stopListening() {
    _positionStream?.cancel();
    _positionStream = null;
    _isListening = false;
    notifyListeners();
  }

  LocationData _positionToLocationData(Position position) {
    return LocationData(
      latitude: position.latitude,
      longitude: position.longitude,
      altitude: position.altitude,
      accuracy: position.accuracy,
      heading: position.heading,
      speed: position.speed,
      timestamp: position.timestamp,
    );
  }

  void dispose() {
    stopListening();
    super.dispose();
  }
}
