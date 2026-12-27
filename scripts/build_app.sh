#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Daymark"
APP_BUNDLE="$PROJECT_DIR/dist/$APP_NAME.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RESOURCES_DIR="$CONTENTS/Resources"

# Prefer full Xcode or an SDK that does not require the missing SwiftUIMacros plugin in CLT.
if [[ -z "${SDKROOT:-}" ]]; then
  if [[ -d "/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk" ]] && [[ ! -f "/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/libSwiftUIMacros.dylib" ]]; then
    export SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
    echo "Using SDKROOT=$SDKROOT (avoids missing SwiftUIMacros in CLT 27.3 SDK)"
  fi
fi

echo "Building $APP_NAME (release)..."
cd "$PROJECT_DIR"
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)/$APP_NAME"
if [[ ! -f "$BIN_PATH" ]]; then
  echo "Error: executable not found at $BIN_PATH" >&2
  exit 1
fi

echo "Creating app bundle at $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$RESOURCES_DIR/Fonts"
cp "$BIN_PATH" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"

if [[ -d "$PROJECT_DIR/Resources/Fonts" ]]; then
  cp "$PROJECT_DIR/Resources/Fonts/"*.otf "$RESOURCES_DIR/Fonts/"
  echo "Bundled $(ls "$RESOURCES_DIR/Fonts/"*.otf | wc -l | tr -d ' ') font files."
fi

# Generate minimalist paper-sage app icon (.icns) using AppKit via swift
ICONSET_DIR="$PROJECT_DIR/dist/AppIcon.iconset"
rm -rf "$ICONSET_DIR"
mkdir -p "$ICONSET_DIR"

swift - "$ICONSET_DIR" << 'SWIFT_EOF'
import AppKit

let outDir = URL(fileURLWithPath: CommandLine.arguments[1])

func renderIcon(size: Int) -> Data? {
    let s = CGFloat(size)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext

    // Inset rounded square (macOS icon proportion)
    let inset = s * 0.08
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = rect.width * 0.225
    let path = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Soft subtle outer shadow
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -s * 0.015), blur: s * 0.03, color: NSColor.black.withAlphaComponent(0.18).cgColor)
    cg.addPath(path)
    cg.setFillColor(NSColor(red: 0.975, green: 0.972, blue: 0.960, alpha: 1.0).cgColor)
    cg.fillPath()
    cg.restoreGState()

    // Clip to rounded square
    cg.saveGState()
    cg.addPath(path)
    cg.clip()

    // Warm paper subtle top-to-bottom gradient
    let colors = [
        NSColor(red: 0.988, green: 0.986, blue: 0.978, alpha: 1.0).cgColor,
        NSColor(red: 0.945, green: 0.940, blue: 0.924, alpha: 1.0).cgColor
    ] as CFArray
    let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
    cg.drawLinearGradient(grad, start: CGPoint(x: s / 2, y: rect.maxY), end: CGPoint(x: s / 2, y: rect.minY), options: [])

    // Calm sage header bookmark bar
    let barRect = CGRect(x: rect.minX, y: rect.maxY - rect.height * 0.23, width: rect.width, height: rect.height * 0.23)
    cg.setFillColor(NSColor(red: 0.18, green: 0.42, blue: 0.38, alpha: 1.0).cgColor)
    cg.fill(barRect)

    // Minimal notebook lines
    let lineColor = NSColor(red: 0.18, green: 0.42, blue: 0.38, alpha: 0.16).cgColor
    cg.setStrokeColor(lineColor)
    cg.setLineWidth(max(1.0, s * 0.016))
    cg.setLineCap(.round)
    for idx in 0..<3 {
        let y = rect.minY + rect.height * (0.56 - CGFloat(idx) * 0.16)
        cg.move(to: CGPoint(x: rect.minX + rect.width * 0.34, y: y))
        cg.addLine(to: CGPoint(x: rect.maxX - rect.width * (idx == 2 ? 0.28 : 0.18), y: y))
        cg.strokePath()
    }

    // Minimal checkboxes / dot marks
    for idx in 0..<3 {
        let cy = rect.minY + rect.height * (0.56 - CGFloat(idx) * 0.16)
        let r = rect.width * 0.048
        let cx = rect.minX + rect.width * 0.22
        let dotRect = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
        if idx == 0 {
            cg.setFillColor(NSColor(red: 0.18, green: 0.42, blue: 0.38, alpha: 1.0).cgColor)
            cg.fillEllipse(in: dotRect)
        } else {
            cg.setStrokeColor(NSColor(red: 0.18, green: 0.42, blue: 0.38, alpha: 0.48).cgColor)
            cg.setLineWidth(max(1.0, s * 0.014))
            cg.strokeEllipse(in: dotRect)
        }
    }

    cg.restoreGState()

    // Crisp hairline border
    cg.addPath(path)
    cg.setStrokeColor(NSColor.black.withAlphaComponent(0.08).cgColor)
    cg.setLineWidth(max(1.0, s * 0.008))
    cg.strokePath()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, px) in specs {
    if let data = renderIcon(size: px) {
        try data.write(to: outDir.appendingPathComponent(name))
    }
}
SWIFT_EOF

iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"
rm -rf "$ICONSET_DIR"

cat > "$CONTENTS/Info.plist" << 'PLIST_EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>Daymark</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.local.daymark</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Daymark</string>
    <key>CFBundleDisplayName</key>
    <string>Daymark</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.2027</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>ATSApplicationFontsPath</key>
    <string>Fonts</string>
    <key>NSHumanReadableCopyright</key>
    <string>© Aditya Khullar 2027.
Use of this software is subject to the End User License Agreement.</string>
    <key>NSUserNotificationAlertStyle</key>
    <string>alert</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
PLIST_EOF

echo "Signing $APP_BUNDLE (ad-hoc, bound Info.plist & resources)..."
codesign --force --deep --sign - --identifier "com.local.daymark" "$APP_BUNDLE"

echo "Registering with LaunchServices..."
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP_BUNDLE" || true

codesign -dv "$APP_BUNDLE" 2>&1 | grep -E "Identifier=|Signature=|Info.plist=|Sealed Resources=" || true
echo "Done! Built $APP_BUNDLE"
