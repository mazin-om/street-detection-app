#!/bin/bash

# Xcode Setup Script
# Run this after installing Xcode

echo "=========================================="
echo "Setting up Xcode for iOS Development"
echo "=========================================="
echo ""

# Accept Xcode license
echo "1. Accepting Xcode license..."
echo "   (You'll need to enter your password)"
sudo xcodebuild -license accept

# Run first launch
echo ""
echo "2. Running Xcode first launch setup..."
sudo xcodebuild -runFirstLaunch

# Install CocoaPods
echo ""
echo "3. Installing CocoaPods..."
sudo gem install cocoapods

# Install iOS dependencies
echo ""
echo "4. Installing iOS dependencies..."
cd ios
pod install
cd ..

echo ""
echo "=========================================="
echo "✅ Xcode setup complete!"
echo "=========================================="
echo ""
echo "You can now run: flutter run"

