#!/usr/bin/env bash
set -e

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$DIR"

echo "🔨 Building CivitaiStatus (Release)..."
swift build -c release --disable-sandbox

echo "📦 Packaging CivitaiStatus.app..."
rm -rf CivitaiStatus.app
mkdir -p CivitaiStatus.app/Contents/MacOS
mkdir -p CivitaiStatus.app/Contents/Resources

cp .build/release/CivitaiStatus CivitaiStatus.app/Contents/MacOS/
cp CivitaiStatus/Info.plist CivitaiStatus.app/Contents/

echo "✍️ Signing application bundle..."
codesign --force --deep --sign - --entitlements CivitaiStatus/CivitaiStatus.entitlements CivitaiStatus.app

echo "✅ Successfully built: $DIR/CivitaiStatus.app"
echo "You can launch it with: open CivitaiStatus.app"
