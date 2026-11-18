#!/bin/zsh
# Cuts the screen clips for the v3 edit at 990x2150 (sharp enough for 1.4x punch-ins).
# Internal cuts inside one scene are soft 0.3 s cross-fades.
set -e
V=${0:A:h}
R=$V/../rec/tr
mkdir -p $V/clips-tr
cd $V/clips-tr
enc=(-c:v libx264 -preset medium -crf 14 -pix_fmt yuv420p -r 30 -an)
X=0.3

raw() {  # raw <out> <src> <start> <dur> <speed>
  ffmpeg -v error -y -i $2 -vf "fps=30,trim=start=$3:duration=$4,setpts=(PTS-STARTPTS)/$5,fps=30,scale=990:2150:flags=lanczos,setsar=1" $enc $1.mp4
}
dur() { ffprobe -v error -show_entries format=duration -of csv=p=0 $1.mp4 }
xjoin() {  # xjoin <out> <a> <b>   (0.3 s dissolve)
  local off=$(( $(dur $2) - X ))
  ffmpeg -v error -y -i $2.mp4 -i $3.mp4 -filter_complex "[0:v]settb=1/30[a];[1:v]settb=1/30[b];[a][b]xfade=transition=fade:duration=$X:offset=${off}[o]" -map "[o]" $enc $1.mp4
}

raw 1-scan   $R/scan.mp4 2.6 3.4 1
raw roomA    $R/room.mp4 6.8 2.7 1
raw roomB    $R/room.mp4 13.0 1.9 1
xjoin 2-room roomA roomB
raw shakeA   $R/shake.mp4 49.0 8.8 1.6
raw shakeB   $R/shake.mp4 68.6 3.1 1.2
xjoin 3-shake shakeA shakeB
raw coverA   $R/cover.mp4 2.6 2.4 1
raw coverB   $R/cover.mp4 22.7 4.0 2
xjoin 4-cover coverA coverB
raw fixA     $R/fix.mp4 13.8 1.8 1
raw fixB     $R/fix.mp4 29.4 2.6 1
xjoin 5-fix fixA fixB
raw 6-quake  $R/quake.mp4 2.3 3.3 1
for f in 1-scan 2-room 3-shake 4-cover 5-fix 6-quake; do echo "$f $(dur $f)"; done
