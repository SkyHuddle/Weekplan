# Weekplan app icon V8f: layers for Icon Composer

V8f ("Lit and alive") is K1b with a real light model: Slate's body lit from the upper left with a deeper core low on the right, a faint bounce light along the bottom, light catching the lower edge of his cut, and eyes with a little volume. Seven SVG files on the full 1024 x 1024 px canvas (origin top left), unmasked. Every shape is a plain filled path with no masks, strokes, filters or transforms. Gradients are ordinary SVG gradients. Stacked in this order they match `Weekplan/Assets.xcassets/AppIcon.appiconset/AppIcon-default.png` in the app within 2/255 per channel (checked).

| Order (back to front) | File | What it is | Fill |
|---|---|---|---|
| 1 | `01-background.svg` | Full canvas, seen only through the mouth. | `#05070D` |
| 2 | `02-mouth-inside.svg` | The inside of the cut. A lit lower lip (`#2F6FE8`) under a dark slot moved 9 px up. The body hides everything outside the hole. | `#2F6FE8`, slot gradient `#000208` to `#0A1C46` |
| 3 | `03-body-with-mouth-cut.svg` | Slate's body, with the mouth cut out as a hole. Radial light centred at (250, 190), radius 1100 px. | stops 0 `#3F88FF`, 0.36 `#1868F9`, 0.60 `#085FF6`, 1 `#0338A6` |
| 4 | `04-body-bounce.svg` | Bounce light along the bottom edge (same hole). | `#5E9BFF`, 34% at the bottom to 0% at y = 760 |
| 5 | `05-cut-edge.svg` | Light on the lower edge of the cut, about 10 px wide, hugging the hole. | `#9CC2FF` at 30% |
| 6 | `06-eye-left.svg` | Left eye pill, white to a cool tone at the bottom. | `#FFFFFF` (top half) to `#D3E2FF` |
| 7 | `07-eye-right.svg` | Right eye pill, same. | same |

## Positions (px on the 1024 canvas)

Unchanged from K1b:

- **Left eye:** centre about (412, 378). The pill is 157 x 234 px before the 3° anticlockwise turn.
- **Right eye:** centre about (676, 364), same size.
- **Mouth (the hole):** a slot from about (552, 576) to (651, 557), 58 px thick.

## Recommended Icon Composer setup

- **Groups**
  - *Group 1 "Inside":* `01` and `02`. Liquid Glass off; this is the dark you see through the cut.
  - *Group 2 "Body":* `03`, `04`, `05`. Specular Automatic, translucency off (Slate is solid), blur off, neutral shadow. If the system's edge light and `05` together make the mouth edge too bright, lower `05` to 20% or turn it off; the system may light the cut's edge by itself, as it does on other icons with cut-outs.
  - *Group 3 "Eyes":* `06`, `07`. Mode Individual, specular Automatic. Turn on the group's neutral shadow: it replaces the soft eye shadow in the page mock, which is not in these files.
- **Body gradient**
  - The body's radial gradient is in the SVG.
  - If Icon Composer flattens it on import, rebuild it with Icon Composer's gradient fill: from `#3F88FF` at the upper left to `#0338A6` at the lower right, then check the middle still reads as cobalt `#085FF6`.
  - I could not test whether Icon Composer imports SVG gradients.
- **Appearances**
  - *Dark:* scale the body colours to about 80% brightness (the asset catalog dark PNG uses 85%), background `#000000`, eyes white.
  - *Mono:* eyes white; body a grey falling from about 46% to 26% white toward the lower right (the light model survives as a grey falloff); `05` off; the mouth stays a hole.
- **Not baked:** no top-edge highlight and no sheen. The edge light comes from the system glass, as Apple advises.
