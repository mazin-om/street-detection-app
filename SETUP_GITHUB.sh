#!/bin/bash

# GitHub Repository Setup Script
# Run this after creating the repo on GitHub

echo "=========================================="
echo "GitHub Repository Setup"
echo "=========================================="
echo ""

REPO_NAME="street-asset-detection-app"
GITHUB_USER="narjes"  # Update this with your GitHub username

echo "This script will connect your local repo to GitHub."
echo ""
echo "Repository name: $REPO_NAME"
echo "GitHub user: $GITHUB_USER"
echo ""
read -p "Press Enter to continue or Ctrl+C to cancel..."

# Add remote
echo ""
echo "Adding GitHub remote..."
git remote add origin https://github.com/$GITHUB_USER/$REPO_NAME.git

# Push to GitHub
echo ""
echo "Pushing to GitHub..."
git branch -M main
git push -u origin main

echo ""
echo "=========================================="
echo "✅ GitHub repository connected!"
echo "=========================================="
echo ""
echo "Repository URL: https://github.com/$GITHUB_USER/$REPO_NAME"

