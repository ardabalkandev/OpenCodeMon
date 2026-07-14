#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
APP_NAME="OpenCodeMon"

cd "$PROJECT_DIR"

echo "Generating Xcode project..."
xcodegen generate

echo "Building $APP_NAME..."
xcodebuild -project "$APP_NAME.xcodeproj" \
    -scheme "$APP_NAME" \
    -configuration Debug \
    build 2>&1 | tail -5

APP_PATH=$(find ~/Library/Developer/Xcode/DerivedData/$APP_NAME-*/Build/Products/Debug -name "$APP_NAME.app" -type d | head -1)

if [ -z "$APP_PATH" ]; then
    echo "Build failed - app bundle not found"
    exit 1
fi

echo ""
echo "Build succeeded: $APP_PATH"
echo ""
echo "To run:     open $APP_PATH"
echo "To install: cp -R \"$APP_PATH\" /Applications/"
