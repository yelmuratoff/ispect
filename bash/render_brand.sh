#!/bin/bash
# Needs rsvg-convert (librsvg) and magick (ImageMagick).
set -euo pipefail

root="$(git rev-parse --show-toplevel)"
brand="$root/assets/brand"
cd "$root"

render() {
  rsvg-convert -w "$2" -h "$2" "$brand/$1.svg" -o "$3"
}

render mark 1024 "$brand/mark.png"
rsvg-convert -w 1148 "$brand/logo-plate.svg" -o "$brand/logo-plate.png"

while IFS= read -r favicon; do
  web="$(dirname "$favicon")"
  render mark-small 32 "$favicon"
  for size in 192 512; do
    render mark "$size" "$web/icons/Icon-$size.png"
    render mark-maskable "$size" "$web/icons/Icon-maskable-$size.png"
  done
done < <(git ls-files '*/web/favicon.png')

while IFS= read -r icon; do
  size="$(magick identify -format '%w' "$icon")"
  case "$icon" in
    */ios/*)
      render mark-maskable "$size" "$icon"
      magick "$icon" -alpha off -define png:exclude-chunks=date,time "$icon"
      ;;
    *) render mark "$size" "$icon" ;;
  esac
done < <(git ls-files '*/AppIcon.appiconset/*.png' '*/mipmap-*/ic_launcher.png')

while IFS= read -r icon; do
  magick "$brand/mark.png" -define icon:auto-resize=256,48,32,16 "$icon"
done < <(git ls-files '*/app_icon.ico')
