#!/bin/zsh
# Cuts the screen clips for the v3 edit at 990x2150 (sharp enough for 1.4x punch-ins).
# Internal cuts inside one scene are soft 0.3 s cross-fades.
set -e
V=${0:A:h}
R=$V/../rec
mkdir -p $V/clips
cd $V/clips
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

raw 1-scan   $R/take6.mp4 2.0 3.4 1      # onboarding LiDAR scan sweep
raw roomA    $R/take8.mp4 1.6 2.7 1      # scanned room, 3D model rotating
raw roomB    $R/take8.mp4 9.5 1.9 1      # detected objects
xjoin 2-room roomA roomB
raw shakeA   $R/take3.mp4 32.0 8.8 1.6   # countdown end + toppling
raw shakeB   $R/take3.mp4 51.6 3.1 1.2   # results
xjoin 3-shake shakeA shakeB
raw coverA   $R/take4.mp4 1.8 2.4 1      # "You have a protection spot"
raw coverB   $R/take4.mp4 23.8 4.0 2     # plan filters
xjoin 4-cover coverA coverB
raw fixA     $R/take5.mp4 13.0 1.8 1     # High -> Low with the plan done
raw fixB     $R/take5.mp4 18.9 2.6 1     # tick -> 100 %
xjoin 5-fix fixA fixB
raw 6-quake  $R/take2.mp4 33.0 3.3 1     # Earthquake Mode
for f in 1-scan 2-room 3-shake 4-cover 5-fix 6-quake; do echo "$f $(dur $f)"; done
