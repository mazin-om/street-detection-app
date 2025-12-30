#!/bin/bash

# Quick build script for iPhone deployment
# Run this AFTER completing the Xcode setup steps

echo "🚀 Building and deploying to iPhone..."
echo ""

# Check if we're in the right directory
if [ ! -f "pubspec.yaml" ]; then
    echo "❌ Error: Must run from project root directory"
    exit 1
fi

# Check if device is connected
echo "📱 Checking for connected devices..."
DEVICES=$(flutter devices | grep -i iphone || echo "")

if [ -z "$DEVICES" ]; then
    echo "⚠️  No iPhone detected. Please:"
    echo "   1. Connect your iPhone via USB"
    echo "   2. Trust the computer on your iPhone"
    echo "   3. Unlock your iPhone"
    echo ""
    echo "Available devices:"
    flutter devices
    exit 1
fi

echo "✅ iPhone detected"
echo ""

# Check if Xcode setup is complete
if [ ! -f "ios/Runner/LidarChannel.swift" ]; then
    echo "❌ Error: LidarChannel.swift not found"
    exit 1
fi

echo "📦 Building Flutter app..."
flutter clean
flutter pub get

echo ""
echo "🔨 Building iOS app..."
flutter build ios --release

echo ""
echo "✅ Build complete!"
echo ""
echo "Next steps:"
echo "1. Open Xcode: open ios/Runner.xcworkspace"
echo "2. Select your iPhone as the target device"
echo "3. Click the Play button (▶️) to run"
echo ""
echo "Or run directly with: flutter run --release"

