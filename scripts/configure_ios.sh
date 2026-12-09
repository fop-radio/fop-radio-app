#!/usr/bin/env bash
# Adds the Info.plist keys and Podfile platform the app needs. Runs after
# `flutter create --platforms=ios` on the CI macOS runner (or locally).
set -euo pipefail

PLIST="ios/Runner/Info.plist"
PB=/usr/libexec/PlistBuddy
APP_NAME="${APP_NAME:-Radio}"

set_key() { # key type value
  $PB -c "Delete :$1" "$PLIST" 2>/dev/null || true
  $PB -c "Add :$1 $2 $3" "$PLIST"
}

set_key CFBundleDisplayName string "$APP_NAME"

# Background audio for the RSAS stream and podcasts (audio_service)
$PB -c "Delete :UIBackgroundModes" "$PLIST" 2>/dev/null || true
$PB -c "Add :UIBackgroundModes array" "$PLIST"
$PB -c "Add :UIBackgroundModes:0 string audio" "$PLIST"

# SIP studio caller (flutter_webrtc). Camera is never used, but the WebRTC
# framework references it, so App Store review expects the key.
set_key NSMicrophoneUsageDescription string "Your microphone is used when you call the studio live."
set_key NSCameraUsageDescription string "The camera is not used. This app only makes audio calls."

# Allow http:// media streams (many Icecast/RSAS servers) without opening
# arbitrary loads for everything else.
$PB -c "Delete :NSAppTransportSecurity" "$PLIST" 2>/dev/null || true
$PB -c "Add :NSAppTransportSecurity dict" "$PLIST"
$PB -c "Add :NSAppTransportSecurity:NSAllowsArbitraryLoadsForMedia bool true" "$PLIST"
$PB -c "Add :NSAppTransportSecurity:NSAllowsArbitraryLoadsInWebContent bool true" "$PLIST"

# flutter_webrtc needs iOS 13+
if [ -f ios/Podfile ]; then
  sed -i '' -E "s/^#? *platform :ios, '[0-9.]+'/platform :ios, '13.0'/" ios/Podfile
  if ! grep -q "^platform :ios" ios/Podfile; then
    { echo "platform :ios, '13.0'"; cat ios/Podfile; } > ios/Podfile.tmp && mv ios/Podfile.tmp ios/Podfile
  fi
fi

echo "iOS configuration applied."
