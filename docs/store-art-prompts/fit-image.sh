#!/usr/bin/env bash
# Fit a generated image to an exact App Store size.
#
#   fit-image.sh WIDTH HEIGHT jpeg|png IN OUT
#
# Centre-crops IN to WIDTH:HEIGHT, resizes it to exactly WIDTH x HEIGHT, and saves it
# with no alpha channel, because App Store Connect rejects images that have one.
# Universal 5244 x 2950 assets must be png; everything else can be jpeg.
#
#   fit-image.sh 1179 2556 jpeg shot-ja-03.png ja-03.jpg     # screenshot
#   fit-image.sh 3840 1646 jpeg header-ja.png header-ja.jpg  # product page header
#   fit-image.sh 3840 2560 jpeg search-ja.png search-ja.jpg  # search results
#   fit-image.sh 5244 2950 png universal.png universal-final.png
set -euo pipefail

if [ $# -ne 5 ]; then
  sed -n '2,13p' "$0"; exit 64
fi
W=$1 H=$2 FMT=$3 IN=$4 OUT=$5
case "$FMT" in jpeg|png) ;; *) echo "format must be jpeg or png" >&2; exit 64;; esac

read -r SW SH < <(sips -g pixelWidth -g pixelHeight "$IN" | awk '/pixelWidth/{w=$2} /pixelHeight/{h=$2} END{print w, h}')
# Largest centred crop with the target aspect ratio.
read -r CW CH < <(python3 -c "
w, h, W, H = $SW, $SH, $W, $H
print(*((round(h * W / H), h) if w * H > h * W else (w, round(w * H / W))))")

TMPD=$(mktemp -d)
trap 'rm -rf "$TMPD"' EXIT
# Going through JPEG drops any alpha channel.
sips -s format jpeg -s formatOptions 100 --cropToHeightWidth "$CH" "$CW" "$IN" --out "$TMPD/fit.jpg" >/dev/null
sips -z "$H" "$W" "$TMPD/fit.jpg" >/dev/null
if [ "$FMT" = png ]; then
  sips -s format png "$TMPD/fit.jpg" --out "$OUT" >/dev/null
else
  sips -s format jpeg -s formatOptions 92 "$TMPD/fit.jpg" --out "$OUT" >/dev/null
fi

sips -g pixelWidth -g pixelHeight -g hasAlpha "$OUT" | awk -v f="$OUT" '
  /pixelWidth/{w=$2} /pixelHeight/{h=$2} /hasAlpha/{a=$2}
  END{printf "%s: %s x %s, alpha: %s (from a %s x %s crop of the source)\n", f, w, h, a, "'"$CW"'", "'"$CH"'"}'
