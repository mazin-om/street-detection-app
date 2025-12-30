# Street Detection App - Requirements Table

## Hardware Requirements

| Component | Minimum | Recommended | Notes |
|------------|---------|------------|-------|
| **Device** | iPhone 6s or later | iPhone 12 Pro or later | LiDAR requires iPhone 12 Pro+ |
| **iOS Version** | iOS 14.0+ | iOS 15.0+ | ARKit scene depth requires iOS 14.0+ |
| **Camera** | Rear camera | Rear camera with autofocus | Required for video capture |
| **GPS** | Built-in GPS | High-accuracy GPS | Required for location tracking |
| **Motion Sensors** | Accelerometer, Gyroscope, Magnetometer | All sensors | Required for orientation tracking |
| **LiDAR Scanner** | Not required | iPhone 12 Pro+ | Optional, improves accuracy |
| **Storage** | 100 MB free | 500 MB free | For app and models |
| **RAM** | 2 GB | 4 GB+ | For real-time processing |
| **Network** | Wi-Fi or Cellular | Wi-Fi | For backend communication |

## Software Requirements

| Component | Version | Purpose | Required |
|-----------|---------|---------|----------|
| **iOS** | 14.0+ | Operating system | ✅ Yes |
| **Xcode** | 14.0+ | Development/build tool | ✅ Yes (for building) |
| **Flutter SDK** | 3.0.0+ | Framework | ✅ Yes |
| **CocoaPods** | Latest | iOS dependency manager | ✅ Yes |
| **Python** | 3.8+ | Backend server | ✅ Yes |
| **PyTorch** | Latest | ML framework | ✅ Yes (for YOLO) |
| **CUDA** | 11.0+ | GPU acceleration | ⚠️ Optional (CPU works) |

## Development Environment

| Tool | Version | Purpose | Required |
|------|---------|---------|----------|
| **macOS** | 12.0+ | Development OS | ✅ Yes (for iOS) |
| **Xcode Command Line Tools** | Latest | Build tools | ✅ Yes |
| **Git** | Latest | Version control | ✅ Yes |
| **Apple Developer Account** | Free/Paid | Code signing | ✅ Yes |

## App Dependencies (Flutter)

| Package | Version | Purpose | Required |
|---------|---------|---------|----------|
| **camera** | ^0.10.5+9 | Camera access | ✅ Yes |
| **geolocator** | ^12.0.0 | GPS location | ✅ Yes |
| **sensors_plus** | ^4.0.2 | Motion sensors | ✅ Yes |
| **http** | ^1.1.0 | Network requests | ✅ Yes |
| **provider** | ^6.1.1 | State management | ✅ Yes |
| **shared_preferences** | ^2.2.2 | Local storage | ✅ Yes |
| **flutter_localizations** | SDK | Internationalization | ✅ Yes |
| **intl** | ^0.20.2 | Date/number formatting | ✅ Yes |
| **cupertino_icons** | ^1.0.6 | iOS UI icons | ✅ Yes |
| **web_socket_channel** | ^2.4.0 | WebSocket support | ⚠️ Optional (not used) |

## Backend Dependencies (Python)

| Package | Version | Purpose | Required |
|---------|---------|---------|----------|
| **flask** | 3.0.0 | Web server | ✅ Yes |
| **flask-cors** | 4.0.0 | CORS support | ✅ Yes |
| **opencv-python** | 4.8.1.78 | Image processing | ✅ Yes |
| **numpy** | <2.0.0 | Numerical operations | ✅ Yes |
| **ultralytics** | >=8.0.0 | YOLO model | ✅ Yes |
| **torch** | >=2.0.0 | PyTorch | ✅ Yes (for GPU) |
| **torchvision** | >=0.15.0 | Computer vision | ✅ Yes (for GPU) |

## iOS Permissions

| Permission | Purpose | Required | User Action |
|------------|---------|----------|-------------|
| **NSCameraUsageDescription** | Video capture | ✅ Yes | Grant on first use |
| **NSLocationWhenInUseUsageDescription** | GPS coordinates | ✅ Yes | Grant on first use |
| **NSMotionUsageDescription** | Device orientation | ✅ Yes | Grant on first use |
| **NSMicrophoneUsageDescription** | Audio (if needed) | ⚠️ Optional | Not used currently |

## Features & Capabilities

| Feature | Status | Requirements | Notes |
|---------|--------|-------------|-------|
| **Camera Streaming** | ✅ Implemented | Camera permission | Real-time video capture |
| **Street Sign Detection** | ✅ Implemented | YOLO model, Backend | Uses YOLO v8 |
| **GPS Location** | ✅ Implemented | Location permission, GPS | Real-time tracking |
| **Device Orientation** | ✅ Implemented | Motion sensors | Heading, pitch, roll |
| **GPS Coordinate Calculation** | ✅ Implemented | GPS + Orientation + Depth | Calculates sign GPS |
| **LiDAR Depth** | ⚠️ Partial | iPhone 12 Pro+, ARKit setup | Needs Xcode setup |
| **Camera Calibration** | ✅ Implemented | ARKit (preferred) or default | Auto-calibration |
| **Backend Communication** | ✅ Implemented | Network connection | HTTP REST API |
| **Multi-language** | ✅ Implemented | English, Arabic | i18n support |
| **Logging** | ✅ Implemented | Local storage | Activity logs |

## Network Requirements

| Component | Requirement | Purpose | Notes |
|-----------|-------------|---------|-------|
| **Backend Server** | Running on network | YOLO processing | Can be local or remote |
| **IP Address** | Accessible from iPhone | Backend connection | Configure in settings |
| **Port** | 8000 (default) | HTTP server | Configurable |
| **Protocol** | HTTP | API communication | HTTPS recommended for production |
| **Bandwidth** | 1+ Mbps | Video streaming | Depends on frame rate |

## Backend Server Requirements

| Component | Minimum | Recommended | Notes |
|-----------|---------|-------------|-------|
| **CPU** | 2 cores | 4+ cores | For YOLO inference |
| **RAM** | 4 GB | 8+ GB | Model loading |
| **GPU** | None | NVIDIA GPU with CUDA | Optional, 10x faster |
| **Storage** | 2 GB | 5+ GB | Models and dependencies |
| **Python** | 3.8+ | 3.10+ | Backend runtime |
| **OS** | Linux/macOS/Windows | Linux | Any OS with Python |

## Setup Requirements

| Step | Requirement | Status | Notes |
|------|-------------|--------|-------|
| **Flutter Installation** | Flutter SDK 3.0+ | ✅ Required | `flutter doctor` to verify |
| **Xcode Setup** | Xcode 14.0+ | ✅ Required | For iOS builds |
| **CocoaPods** | Latest version | ✅ Required | `pod install` in ios/ |
| **Python Environment** | Python 3.8+ | ✅ Required | Virtual env recommended |
| **Backend Dependencies** | pip install | ✅ Required | See requirements.txt |
| **YOLO Model** | best.pt file | ✅ Required | In backend/models/ |
| **Code Signing** | Apple Developer | ✅ Required | Free account works |
| **LiDAR Setup** | Xcode project config | ⚠️ Optional | See ENABLE_LIDAR.md |

## Accuracy Requirements

| Component | Accuracy | Notes |
|-----------|----------|-------|
| **GPS Location** | ±5-10 meters | Typical smartphone GPS |
| **Device Orientation** | ±1-2 degrees | With sensor fusion |
| **LiDAR Depth** | ±2-5 cm | At close range (<5m) |
| **Camera Calibration** | ±1% | With ARKit calibration |
| **GPS Coordinate (with LiDAR)** | ±5-10 meters | At 50m distance |
| **GPS Coordinate (without LiDAR)** | ±10-15 meters | Using default 50m depth |

## Performance Requirements

| Metric | Target | Current | Notes |
|--------|--------|---------|-------|
| **Frame Rate** | 2-5 FPS | 2 FPS | Configurable |
| **Detection Latency** | <500ms | ~200-400ms | Depends on backend |
| **GPS Update Rate** | 1 Hz | 1 Hz | Every 1 meter or 1 second |
| **Memory Usage** | <200 MB | ~150 MB | App only |
| **Battery Impact** | Moderate | Moderate | Camera + GPS + Sensors |

## Security Requirements

| Component | Requirement | Status | Notes |
|-----------|-------------|--------|-------|
| **HTTPS** | Recommended | ⚠️ HTTP only | Use HTTPS in production |
| **API Authentication** | Recommended | ❌ Not implemented | Add for production |
| **Data Encryption** | Recommended | ⚠️ Partial | Local storage encrypted |
| **Permission Handling** | Required | ✅ Implemented | iOS permission system |

## Testing Requirements

| Test Type | Requirement | Status | Notes |
|-----------|-------------|--------|-------|
| **Physical Device** | Required | ✅ Yes | Simulator doesn't have GPS/camera |
| **Network Connection** | Required | ✅ Yes | For backend communication |
| **Backend Running** | Required | ✅ Yes | For full functionality |
| **LiDAR Device** | Optional | ⚠️ iPhone 12 Pro+ | For LiDAR testing |

## Deployment Requirements

| Component | Requirement | Notes |
|-----------|-------------|-------|
| **Apple Developer Account** | Free or Paid | Free works for development |
| **Provisioning Profile** | Auto-managed | Xcode handles this |
| **Code Signing Certificate** | Auto-generated | Xcode handles this |
| **App Store** | Optional | For distribution |
| **TestFlight** | Optional | For beta testing |

## Known Limitations

| Limitation | Impact | Workaround |
|------------|--------|------------|
| **LiDAR not in Xcode project** | No real depth data | Uses default 50m depth |
| **HTTP only** | Security risk | Use HTTPS in production |
| **No authentication** | Open API | Add auth for production |
| **Default calibration** | Less accurate | Use ARKit calibration |
| **Single backend** | No redundancy | Add load balancing |

## Future Enhancements (Not Required)

| Feature | Priority | Status |
|---------|----------|--------|
| **Offline mode** | Low | ❌ Not implemented |
| **Multiple backends** | Medium | ❌ Not implemented |
| **User authentication** | Medium | ❌ Not implemented |
| **Cloud storage** | Low | ❌ Not implemented |
| **Real-time collaboration** | Low | ❌ Not implemented |
