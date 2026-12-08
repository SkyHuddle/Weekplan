# Weekplan app icon: production export (decided: V8, finish V8f)

> Design source, copied into the repository on 8 December 2026. Only `layers/` (the Icon Composer layer SVGs) is kept here. The three icon PNGs and the launch assets already ship in `Weekplan/Assets.xcassets`. `flat-backup/` (the superseded flat K1b set) and the export tools named below are kept outside the repository. The Xcode steps below describe how the shipped assets were added.

V8f is Slate as the icon:
- his cobalt body lit from the upper left, with a deeper core low on the right and a faint bounce light at the bottom;
- his face up and to the right, leaning back 3°;
- his mouth cut through the body, with light catching its lower edge;
- eyes with a little volume and no pupils.

It replaces the flat K1b set, which is kept unchanged in `flat-backup/`. Everything was generated from Slate's approved geometry (`pebble13.py`) by `../tools/export_v8f.py` (layers, PNGs) and `../tools/export.py` (launch assets). The PNGs were rendered in headless Chrome on the GPU at device scale 1 and exact pixel size, then checked for size and alpha.

## Files

| Path | What it is |
|---|---|
| `AppIcon.appiconset/AppIcon-default.png` | 1024 x 1024, RGB, no alpha channel, square with no rounded corners (iOS applies the mask). Rendered by stacking the seven layer files, so it matches them. No baked top highlight; the system adds the glass. |
| `AppIcon.appiconset/AppIcon-dark.png` | 1024 x 1024, RGBA with a transparent background (Apple's rule for dark icons). Slate as his own tile, leaning 3°, with the same light model at 85% brightness, the bounce, the lit cut edge and his in-app top light. The mouth is a transparent cut. |
| `AppIcon.appiconset/AppIcon-tinted.png` | 1024 x 1024, greyscale (R = G = B), opaque, on black. The same tile in grey. Midtones were lifted (gamma 0.75) so the body tints at a mid level; eyes stay white and the mouth black. |
| `AppIcon.appiconset/Contents.json` | Unchanged format: three `1024x1024` iOS entries, with dark and tinted marked by `"appearance": "luminosity"`. |
| `layers/` | Seven Icon Composer layer SVGs and their README (fills, positions, recommended groups and settings). |
| `LaunchCobalt.colorset/`, `LaunchFace.imageset/` | Unchanged from the K1b export: the cobalt `#085FF6` launch colour and the face (flat white eyes, dark mouth) at @1x, @2x and @3x. The launch face keeps flat eyes on purpose, because the launch screen is a flat colour; the icon zooms into it and the app takes over. |
| `flat-backup/` | The previous flat K1b export, complete, with its own README. |

## Adding it in Xcode

1. **Choose one route for the app icon.**
   - *Asset catalog:* drag `AppIcon.appiconset` into `Weekplan/Assets.xcassets`, then set App Icon to `AppIcon` in the target's General tab (`ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon`). The project has no app icon setting today.
   - *Icon Composer (recommended for iOS 26 and later):* import `layers/` into Icon Composer, follow `layers/README.md`, save as `AppIcon.icon` and add it to the target. Apple says an Icon Composer file replaces the asset catalog icon.
2. **Launch screen:** add `LaunchCobalt.colorset` and `LaunchFace.imageset` to the asset catalog. Set `UILaunchScreen` in `Weekplan/Info.plist` to:

```xml
<key>UILaunchScreen</key>
<dict>
    <key>UIColorName</key>
    <string>LaunchCobalt</string>
    <key>UIImageName</key>
    <string>LaunchFace</string>
    <key>UIImageRespectsSafeAreaInsets</key>
    <false/>
</dict>
```

3. **Slate in the app:** to keep icon and character one object, give the in-app Slate the same finish. Each part is cheap SwiftUI work; no shader is needed.
   - *Body light:* a `RadialGradient` fill on `PebbleTile`, centred toward the upper left, with stops `#3F88FF`, `#1868F9`, `#085FF6` and `#0338A6`.
   - *Bounce:* a `LinearGradient` overlay clipped to the tile.
   - *Cut edge:* one extra stroked `PebbleMark` under the cut, 30% `#9CC2FF`, moved down slightly.
   - *Eyes:* a gradient on the eye strokes.
   - *Animation:* the light centre can drift opposite to the lean.

## Still needs a designer's eye in Icon Composer

- Whether Icon Composer keeps the SVG radial gradient, or whether it needs rebuilding with its own gradient fill.
- How the system specular and the baked cut-edge light combine at the mouth (possibly too bright together; lower `05-cut-edge` if so).
- The eyes group's neutral shadow strength, which replaces the soft eye shadow in the page mock.
- Mono greys, especially the body falloff and the mouth hole in tinted light.
- The face position against Apple's official grid template, and a device check at 3x for 20 pt and 29 pt.

## Not verified

- **Gradient import:** whether Icon Composer imports SVG gradients (radial or linear) faithfully.
- **Glass:** how the real Liquid Glass renders on top of a baked light model. The page shows my approximation only.
- **Tinted icon:** Apple's documentation only says "grayscale". The black background follows a published example, and the gamma lift is my choice.
- **`Contents.json` against Apple:** the format matches two Xcode-generated examples and the app's own colorset; it was not checked against Apple's current format reference.
- **Launch image:** how `UIImageName` is positioned and scaled. I assumed it is centred at its own size.
- **Grid and sizes:** the exact mask and grid (from Apple's template), and the 60, 40, 29 and 20 pt display sizes (from earlier Apple guidance).

## Sources

- [Apple: Configuring your app icon using an asset catalog](https://developer.apple.com/documentation/xcode/configuring-your-app-icon)
- [Apple: Creating your app icon using Icon Composer](https://developer.apple.com/documentation/xcode/creating-your-app-icon-using-icon-composer)
- [Apple HIG: App icons](https://developer.apple.com/design/human-interface-guidelines/app-icons)
- [Apple: UILaunchScreen](https://developer.apple.com/documentation/bundleresources/information-property-list/uilaunchscreen)
