# Brand

How to use the ISpect logo, colors and wording in this repository and in posts about the project.

## The mark

The mark is the letter I built from five log rows. The middle row is shifted and red because it is the entry you were looking for. Keep that row red wherever color is available.

| File in `assets/brand/` | Use it for |
| --- | --- |
| `mark.svg`, `mark.png` | App icons, avatars and slides |
| `mark-small.svg` | Favicons and anything 32 px or smaller |
| `mark-maskable.svg` | Icons that the system crops, such as iOS and maskable web icons |
| `mark-mono.svg` | One-color printing and places that set the color themselves |
| `logo-plate.svg`, `logo-plate.png` | READMEs and any page whose background you do not control |
| `logo-light.svg` | A page that is always light |
| `logo-dark.svg` | A page that is always dark |

READMEs use the plate because pub.dev has its own theme switch. An image picked by `prefers-color-scheme` follows the operating system instead, so white text could end up on a white page.

Leave empty space around the mark, at least a quarter of its width on each side. Do not stretch it, turn it, recolor the rows or add effects.

## Colors

| Role | On dark | On light |
| --- | --- | --- |
| Background | `#0E0E11` | `#FFFFFF` |
| Icon tile | `#26262B` | `#1B1B1F` |
| Text | `#F5F5F7` | `#1A1A1E` |
| Links and accents | `#3B82F6` | `#2F6FE0` |
| Errors | `#FF6B6B` | `#D32F2F` |

`#FF6B6B` has a contrast of 2.78:1 on white, too low for text. Use `#D32F2F` there, at 4.98:1. Inside the mark the tile is always dark, so the row stays `#FF6B6B`.

The wordmark is set in Onest, weight 700, with the descriptor in weight 500. The logo files contain outlines, so nobody needs the font to display them.

## Wording

- Write the name as ISpect. Package names stay in lowercase code style: `ispect`, `ispectify_dio`.
- The slogan is "The whole bug, in one file." It describes the bug report, which starts with 8.0.0, so leave it out of pages about 7.x.
- The descriptor is "diagnostics for Flutter".
- Say "for internal builds". "Pre-release toolkit" sounds as if ISpect itself were unfinished.
- Name what a person sees or does: "see the failed request", "save the session as a file".
- ISpect is an independent project. Do not combine its logo with the Flutter or Dart logo, and do not suggest that Google made or endorses it.

## Change an icon

1. Edit the SVG in `assets/brand/`.
2. Install `librsvg` and `imagemagick`.
3. If `mark.svg` changed, export it to `mark.png` at 1024 px first. The Windows icons are made from that file.
4. Run `bash bash/render_brand.sh`. It renders `logo-plate.png` and the icons of the web viewer, the DevTools tab and the example apps.
5. Look at the 16 px and 32 px results before committing.

Package screenshots on pub.dev live in `packages/ispect/assets/screenshots/`. They show the interface without a logo or slogan, as [pub.dev asks](https://dart.dev/tools/pub/pubspec#screenshots). The first one becomes the thumbnail.
