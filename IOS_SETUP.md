# iOS Setup Instructions

You need to set up iOS development tools to run the app on an iOS Simulator or device.

## Step 1: Install Xcode

1. Open the **Mac App Store**
2. Search for "Xcode"
3. Click **Get** or **Install** (it's free but large, ~15GB)
4. Wait for installation to complete (this may take a while)

## Step 2: Configure Xcode

After Xcode is installed, run these commands:

```bash
sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
sudo xcodebuild -runFirstLaunch
```

## Step 3: Install CocoaPods

CocoaPods is required for iOS dependencies:

```bash
sudo gem install cocoapods
```

## Step 4: Install iOS Dependencies

```bash
cd ios
pod install
cd ..
```

## Step 5: Open iOS Simulator

**Option A: From Xcode**
- Open Xcode
- Xcode → Open Developer Tool → Simulator

**Option B: From Terminal**
```bash
open -a Simulator
```

**Option C: From Flutter**
```bash
flutter emulators --launch apple_ios_simulator
```

## Step 6: Run the App

Once the simulator is open:

```bash
flutter run
```

## Troubleshooting

**If simulator doesn't appear:**
- Make sure Xcode is fully installed
- Try: `xcrun simctl list devices` to see available simulators
- In Xcode: Preferences → Components → Download iOS Simulator runtime

**If pod install fails:**
- Make sure CocoaPods is installed: `pod --version`
- Try: `cd ios && pod deintegrate && pod install`

