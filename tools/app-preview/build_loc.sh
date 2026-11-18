#!/bin/zsh
# build_loc.sh <loc> [clips-dir]  -> final/<loc>.mp4
set -e
V=${0:A:h}; cd $V
loc=$1; clips=${2:-$V/clips}
./render $clips /Users/osmandemiroz/development/swiftui/life-triangle/life-triangle/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png $V/tmp_$loc.mov $V/loc/$loc.json > /dev/null
ffmpeg -v error -y -i tmp_$loc.mov -f lavfi -i anullsrc=r=44100:cl=stereo -map 0:v -map 1:a -shortest \
  -c:v libx264 -preset slow -crf 16 -profile:v high -level 4.0 -pix_fmt yuv420p -r 30 -c:a aac -b:a 256k -movflags +faststart final/$loc.mp4
rm tmp_$loc.mov
echo "$loc $(ffprobe -v error -show_entries format=duration -of csv=p=0 final/$loc.mp4)"
