# Setup LiDAR in Xcode - Step by Step

## Overview
To enable LiDAR functionality, you need to add the Swift file to your Xcode project and link the ARKit framework.

## Step 1: Open Xcode Project

1. **Open the workspace** (NOT the .xcodeproj):
   ```bash
   open ios/Runner.xcworkspace
   ```
   ⚠️ **Important**: Must open `.xcworkspace`, not `.xcodeproj`

2. **Wait for Xcode to fully load** (may take a moment)

## Step 2: Find Project Navigator

**Project Navigator** is the left sidebar in Xcode that shows all your files.

1. **If you don't see it**:
   - Go to menu: **View → Navigators → Show Project Navigator**
   - Or press **Cmd + 1** (Command + 1)
   - Or click the folder icon in the top-left toolbar

2. **You should see**:
   - A sidebar on the left with a folder structure
   - Top item should be "Runner" (blue folder icon)
   - This is the Project Navigator

## Step 3: Add LidarChannel.swift to Project

1. **In Xcode Project Navigator** (left sidebar):
   - Find the **"Runner"** folder (blue folder icon)
   - Right-click on **"Runner"** folder
   - Select **"Add Files to Runner..."**

2. **Navigate to the file**:
   - In the file picker, navigate to: `ios/Runner/LidarChannel.swift`
   - Select the file `LidarChannel.swift`

3. **IMPORTANT Settings**:
   - ✅ **CHECK** "Runner" under "Add to targets" section
   - ❌ **UNCHECK** "Copy items if needed" (file already exists in project)
   - Make sure "Create groups" is selected (not "Create folder references")

4. **Click "Add"**

5. **Verify**:
   - You should see `LidarChannel.swift` appear in the Runner folder
   - If you see a **red file icon**, the path is wrong - delete it and re-add

## Step 3: Link ARKit Framework

1. **Select the Runner target**:
   - Click on **"Runner"** project (blue icon at top of Project Navigator)
   - Under **"TARGETS"** section, select **"Runner"**

2. **Go to Build Phases**:
   - Click on **"Build Phases"** tab at the top

3. **Add ARKit framework**:
   - Expand **"Link Binary With Libraries"** section
   - Click the **"+"** button at the bottom
   - In the search box, type: **"ARKit"**
   - Select **"ARKit.framework"**
   - Click **"Add"**

4. **Verify**:
   - You should see `ARKit.framework` in the list
   - Make sure it's set to **"Required"** (not "Optional")

## Step 5: Set iOS Deployment Target

1. **Still in Runner target settings**:
   - Go to **"General"** tab (if not already there)

2. **Set minimum deployment**:
   - Find **"Minimum Deployments"** section
   - Set **"iOS"** to **"13.0"** or higher (your current minimum)
   - **Note**: ARKit scene depth (LiDAR) requires iOS 14.0+, but the app will work on iOS 13.0+ without LiDAR
   - If you want LiDAR support, set to **"14.0"** or higher

## Step 6: Enable LiDAR Registration

1. **Open AppDelegate.swift**:
   - In Project Navigator, find: `Runner/AppDelegate.swift`
   - Double-click to open

2. **Uncomment the LiDAR registration**:
   - Find these lines (around line 12-17):
   ```swift
   // Register LiDAR channel for ARKit depth and camera calibration
   // UNCOMMENT AFTER adding LidarChannel.swift to Xcode project (see ENABLE_LIDAR.md):
   // if let controller = window?.rootViewController as? FlutterViewController {
   //   let registrar = controller.engine.registrar(forPlugin: "LidarChannel")
   //   LidarChannel.register(with: registrar)
   // }
   ```

3. **Uncomment them** (remove the `//`):
   ```swift
   // Register LiDAR channel for ARKit depth and camera calibration
   if let controller = window?.rootViewController as? FlutterViewController {
     let registrar = controller.engine.registrar(forPlugin: "LidarChannel")
     LidarChannel.register(with: registrar)
   }
   ```

4. **Save the file** (Cmd + S)

## Step 7: Build and Test

1. **Clean build folder** (optional but recommended):
   - In Xcode menu: **Product → Clean Build Folder** (Shift + Cmd + K)

2. **Build the project**:
   - Click the **Play button (▶️)** or press **Cmd + R**
   - Or use Flutter:
     ```bash
     flutter clean
     flutter build ios --release
     flutter install --device-id=YOUR_DEVICE_ID
     ```

3. **Verify LiDAR is working**:
   - Open the app on your iPhone
   - Go to Stream page
   - Expand the Status panel
   - Check "LiDAR Status" - should show "Available" (green) if device supports it

## Troubleshooting

### Error: "Cannot find 'LidarChannel' in scope"
**Problem**: Swift file not added to project or target not checked
**Solution**: 
- Make sure `LidarChannel.swift` is in the Runner folder
- Right-click file → "Get Info" → Check "Runner" is in "Target Membership"

### Error: "No such module 'ARKit'"
**Problem**: ARKit framework not linked
**Solution**: 
- Go to Build Phases → Link Binary With Libraries
- Make sure `ARKit.framework` is listed and set to "Required"

### Error: "Scene depth requires iOS 14.0"
**Problem**: Deployment target too low
**Solution**: 
- Set iOS Deployment Target to 14.0 or higher in General tab

### LiDAR Status shows "Not Available"
**Possible reasons**:
1. **Device doesn't have LiDAR** - Only iPhone 12 Pro, 13 Pro, 14 Pro, 15 Pro (and later Pro models) have LiDAR
2. **iOS version too old** - Need iOS 14.0+ for scene depth (but app works on iOS 13.0+ without LiDAR)
3. **ARKit not initialized** - Wait a moment after starting stream
4. **LidarChannel.swift not in Xcode project** - Follow Step 3 above

### Build succeeds but LiDAR still not working
**Check**:
- Is `LidarChannel.swift` actually in the Xcode project? (should see it in file list)
- Is ARKit.framework linked? (check Build Phases)
- Is registration code uncommented in AppDelegate.swift?
- Try a clean build: Product → Clean Build Folder

## Visual Guide

### Project Navigator Should Show:
```
Runner/
  ├── AppDelegate.swift
  ├── Info.plist
  ├── LidarChannel.swift  ← Should be here
  ├── Assets.xcassets/
  └── ...
```

### Build Phases Should Show:
```
Link Binary With Libraries
  ├── Pods_Runner.framework
  └── ARKit.framework  ← Should be here
```

## Quick Checklist

- [ ] Opened `Runner.xcworkspace` (not .xcodeproj)
- [ ] Added `LidarChannel.swift` to Runner folder
- [ ] Checked "Runner" target when adding file
- [ ] Unchecked "Copy items if needed"
- [ ] Linked `ARKit.framework` in Build Phases
- [ ] Set iOS Deployment Target to 14.0+
- [ ] Uncommented registration code in AppDelegate.swift
- [ ] Cleaned build folder
- [ ] Built and tested on device

## After Setup

Once LiDAR is set up:
- ✅ App will automatically detect LiDAR availability
- ✅ ARKit session will start when streaming begins
- ✅ Camera calibration will use ARKit intrinsics (more accurate)
- ✅ Depth data will be captured for each detection
- ✅ GPS coordinates will be more accurate (especially at close range)

## Device Compatibility

LiDAR is available on:
- ✅ iPhone 12 Pro / 12 Pro Max
- ✅ iPhone 13 Pro / 13 Pro Max
- ✅ iPhone 14 Pro / 14 Pro Max
- ✅ iPhone 15 Pro / 15 Pro Max
- ✅ iPhone 16 Pro / 16 Pro Max
- ❌ iPhone 12 / 13 / 14 / 15 (non-Pro models)
- ❌ iPhone 11 and earlier

If your device doesn't have LiDAR, the app will still work but use default depth estimation (50m).
