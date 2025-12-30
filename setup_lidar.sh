#!/bin/bash

# Script to set up LiDAR integration for iOS
# This script helps ensure the LidarChannel.swift file is properly configured

echo "Setting up LiDAR integration..."

# Check if we're in the right directory
if [ ! -f "pubspec.yaml" ]; then
    echo "Error: Must run from project root directory"
    exit 1
fi

# Check if LidarChannel.swift exists
if [ ! -f "ios/Runner/LidarChannel.swift" ]; then
    echo "Error: LidarChannel.swift not found"
    exit 1
fi

echo "✓ LidarChannel.swift found"

# Check if AppDelegate.swift has the registration
if grep -q "LidarChannel.register" ios/Runner/AppDelegate.swift; then
    echo "✓ AppDelegate.swift has LiDAR channel registration"
else
    echo "⚠ Warning: AppDelegate.swift may need LiDAR channel registration"
fi

echo ""
echo "Next steps:"
echo "1. Open the project in Xcode:"
echo "   open ios/Runner.xcworkspace"
echo ""
echo "2. In Xcode, add LidarChannel.swift to the project:"
echo "   - Right-click on 'Runner' folder in Project Navigator"
echo "   - Select 'Add Files to Runner...'"
echo "   - Select ios/Runner/LidarChannel.swift"
echo "   - Make sure 'Copy items if needed' is UNCHECKED"
echo "   - Make sure 'Runner' target is CHECKED"
echo "   - Click 'Add'"
echo ""
echo "3. Verify ARKit framework is linked:"
echo "   - Select Runner target"
echo "   - Go to 'Build Phases'"
echo "   - Under 'Link Binary With Libraries', ensure ARKit.framework is present"
echo "   - If not, click '+' and add ARKit.framework"
echo ""
echo "4. Set minimum iOS deployment target to 14.0 or higher:"
echo "   - Select Runner target"
echo "   - Go to 'General' tab"
echo "   - Set 'iOS Deployment Target' to 14.0 or higher"
echo ""
echo "5. Build and run on a physical device with LiDAR (iPhone 12 Pro or later)"
