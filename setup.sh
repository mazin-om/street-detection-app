#!/bin/bash

# Complete Project Setup Script

set -e

echo "=========================================="
echo "Street Detection App - Setup"
echo "=========================================="
echo ""

PROJECT_ROOT="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
cd "$PROJECT_ROOT"

# Check Flutter
echo "Checking Flutter..."
if ! command -v flutter &> /dev/null; then
    echo "❌ Flutter not found. Install from https://flutter.dev"
    exit 1
fi
echo "✓ Flutter installed"

# Setup Flutter
echo ""
echo "Setting up Flutter..."
flutter pub get
flutter gen-l10n
echo "✓ Flutter ready"

# Setup Backend
echo ""
echo "Setting up Backend..."

if ! command -v python3 &> /dev/null; then
    echo "❌ Python 3 not found. Install Python 3.8+"
    exit 1
fi

cd backend

# Create virtual environment
if [ -d "venv" ]; then
    rm -rf venv
fi
python3 -m venv venv
source venv/bin/activate

# Install dependencies
pip install --upgrade pip > /dev/null
pip install -r requirements.txt > /dev/null

echo "✓ Backend ready"

cd ..

echo ""
echo "=========================================="
echo "✅ Setup complete!"
echo "=========================================="
echo ""
echo "To start:"
echo "  1. Backend: cd backend && source venv/bin/activate && python server.py"
echo "  2. App: flutter run"
echo ""
