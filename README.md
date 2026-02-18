# Street Detection App

Flutter iOS app for real-time street sign detection using live camera feed.

## Features

- Live camera streaming
- Video streaming to backend GPU
- Dashboard with navigation
- Stream monitoring page
- Logs page
- Bilingual support (Arabic/English)

## Quick Start

### 1. Setup

```bash
chmod +x setup.sh
./setup.sh
```

This installs Flutter dependencies and sets up the Python backend environment.

### 2. Start Backend

```bash
cd backend
source venv/bin/activate
python server.py
```

Server runs on `http://localhost:8000`

### 3. Run App

```bash
flutter run
```

## Configuration

### Backend URL

**iOS Simulator:** Uses `localhost:8000` (default)

**Physical Device:** Update `lib/services/stream_service.dart` line 18:
```dart
static const String backendUrl = 'http://YOUR_IP:8000/api/stream';
```

## Project Structure

```
street_detection/
├── lib/              # Flutter app
│   ├── pages/       # Dashboard, Stream, Logs
│   ├── services/    # Stream, Log, Language services
│   └── l10n/        # Localization (Arabic/English)
├── backend/         # Python server
│   ├── server.py    # Backend server
│   └── requirements.txt
└── setup.sh         # Setup script
```

## Requirements

- Flutter SDK 3.0.0+ ✅
- **Xcode** (for iOS) - **Need to install from App Store**
- **CocoaPods** - Install after Xcode: `sudo gem install cocoapods`
- Python 3.8+ ✅
- iOS Simulator or Device

### iOS Setup Steps:

1. **Install Xcode from Mac App Store** (large download, ~15GB)
   
2. **After Xcode is installed, configure it:**
   ```bash
   sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
   sudo xcodebuild -runFirstLaunch
   ```

3. **Install CocoaPods:**
   ```bash
   sudo gem install cocoapods
   ```

4. **Install iOS dependencies:**
   ```bash
   cd ios
   pod install
   cd ..
   ```

5. **Open iOS Simulator:**
   - Open Xcode → Preferences → Components → Download iOS Simulator
   - Or run: `open -a Simulator`

## Backend Endpoints

- `POST /api/stream` - Receive video frames
- `GET /api/stats` - Server statistics
- `GET /api/health` - Health check
