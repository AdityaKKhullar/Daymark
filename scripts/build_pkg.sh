#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Daymark"
APP_BUNDLE="$PROJECT_DIR/dist/$APP_NAME.app"
VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP_BUNDLE/Contents/Info.plist")"
IDENTIFIER="$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$APP_BUNDLE/Contents/Info.plist")"
STAGE_DIR="$PROJECT_DIR/dist/pkg-stage"
COMPONENT_PLIST="$STAGE_DIR/components.plist"
COMPONENT_PKG="$STAGE_DIR/$APP_NAME-component.pkg"
DIST_XML="$STAGE_DIR/distribution.xml"
FINAL_PKG="$PROJECT_DIR/dist/$APP_NAME-$VERSION.pkg"

if [[ ! -d "$APP_BUNDLE" ]]; then
  echo "App bundle not found; running build_app.sh first..."
  "$PROJECT_DIR/scripts/build_app.sh"
fi

echo "Preparing staging directory..."
rm -rf "$STAGE_DIR" "$FINAL_PKG"
mkdir -p "$STAGE_DIR/root/Applications" "$STAGE_DIR/resources"

# Copy signed app bundle into /Applications payload (preserving symlinks & signature)
ditto "$APP_BUNDLE" "$STAGE_DIR/root/Applications/$APP_NAME.app"

# Copy EULA if present so the installer shows a native License step
LICENSE_TAG=""
if [[ -f "$PROJECT_DIR/EULA.txt" ]]; then
  cp "$PROJECT_DIR/EULA.txt" "$STAGE_DIR/resources/EULA.txt"
  LICENSE_TAG='    <license file="EULA.txt" mime-type="text/plain"/>'
fi

# Generate welcome text
cat > "$STAGE_DIR/resources/welcome.txt" << EOF
Welcome to the Daymark $VERSION Installer.

This installer will place Daymark.app in your Applications folder (/Applications).

All of your Daymark planning data is stored locally in ~/Daymark so you can back it up anytime.
EOF

# Disable relocation so macOS always installs into /Applications/Daymark.app
pkgbuild --analyze --root "$STAGE_DIR/root" "$COMPONENT_PLIST"
/usr/libexec/PlistBuddy -c "Set :0:BundleIsRelocatable false" "$COMPONENT_PLIST" 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Set :0:BundleOverwriteAction upgrade" "$COMPONENT_PLIST" 2>/dev/null || true

echo "Building component package..."
pkgbuild \
  --root "$STAGE_DIR/root" \
  --component-plist "$COMPONENT_PLIST" \
  --identifier "$IDENTIFIER" \
  --version "$VERSION" \
  --install-location "/" \
  "$COMPONENT_PKG"

# Build product archive distribution XML
cat > "$DIST_XML" << EOF
<?xml version="1.0" encoding="utf-8"?>
<installer-gui-script minSpecVersion="2">
    <title>Daymark $VERSION</title>
    <organization>com.local.daymark</organization>
    <welcome file="welcome.txt" mime-type="text/plain"/>
$LICENSE_TAG
    <options customize="never" require-scripts="false" hostArchitectures="arm64"/>
    <choices-outline>
        <line choice="default">
            <line choice="$IDENTIFIER"/>
        </line>
    </choices-outline>
    <choice id="default"/>
    <choice id="$IDENTIFIER" visible="false">
        <pkg-ref id="$IDENTIFIER"/>
    </choice>
    <pkg-ref id="$IDENTIFIER" version="$VERSION" onConclusion="none">$APP_NAME-component.pkg</pkg-ref>
</installer-gui-script>
EOF

echo "Building installer archive $FINAL_PKG..."
productbuild \
  --distribution "$DIST_XML" \
  --resources "$STAGE_DIR/resources" \
  --package-path "$STAGE_DIR" \
  "$FINAL_PKG"

rm -rf "$STAGE_DIR"

echo "Done! Created $FINAL_PKG"
ls -lh "$FINAL_PKG"
