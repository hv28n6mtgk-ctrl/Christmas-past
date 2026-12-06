#!/bin/zsh
# Builds the App Store screenshots: caption + framed app screen, at Apple's exact sizes, no alpha.
# Usage: zsh design/screenshots/make.sh <raw captures folder> <output folder>
#   The raw folder has iPhone-6.9/, iPad-13/, Duo-Outer/, Duo-Inner/, each with tree.png, ornament.png,
#   dark.png, star.png, slideshow.png, join.png (straight from `xcrun simctl io <udid> screenshot`;
#   for the Duo add --display=1 --mask=ignored for the outer screen, --display=3 for the inner).
# Needs Google Chrome. Example: zsh design/screenshots/make.sh ~/shots AppStore/Screenshots
set -e
HERE=${0:A:h}
SHOTS=${1:A}
OUT=${2:A}
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
FLATTEN=$HERE/../flatten-icon.swift
PROFILE=$(mktemp -d)

typeset -A TITLE SUB
TITLE[tree]="Your family's Christmas tree";   SUB[tree]="Every family gets its own ornament"
TITLE[ornament]="Open an ornament";           SUB[ornament]="Photos, videos, a message and a song"
TITLE[dark]="Turn on the lights together";    SUB[dark]="The first time it opens, the tree is dark"
TITLE[star]="The star holds every year";      SUB[star]="Whole-family photos from every Christmas"
TITLE[slideshow]="Play Through the Years";    SUB[slideshow]="A slideshow of every Christmas, oldest first"
TITLE[join]="Invite everyone with one link";  SUB[join]="They tap their ornament, and they're in"

urlencode() { python3 -c 'import sys, urllib.parse; print(urllib.parse.quote(sys.argv[1]))' "$1"; }

# set  source-folder  width  height  screens...
make_set() {
  local name=$1 src=$2 w=$3 h=$4; shift 4
  mkdir -p $OUT/$name
  local n=1
  for screen in "$@"; do
    local file=$(printf "%02d-%s.png" $n $screen)
    local url="file://$HERE/frame.html?img=$(urlencode "file://$SHOTS/$src/$screen.png")&title=$(urlencode "${TITLE[$screen]}")&sub=$(urlencode "${SUB[$screen]}")"
    "$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 \
      --allow-file-access-from-files --virtual-time-budget=3000 \
      --user-data-dir=$PROFILE --window-size=$w,$h \
      --screenshot=$OUT/$name/$file "$url" >/dev/null 2>&1
    swift $FLATTEN $OUT/$name/$file $OUT/$name/$file >/dev/null
    n=$((n + 1))
  done
}

make_set iPhone-6.9 iPhone-6.9 1320 2868 tree ornament dark star slideshow join
make_set iPhone-6.3 iPhone-6.9 1206 2622 tree ornament dark star slideshow join
make_set iPad-13    iPad-13    2064 2752 tree ornament dark slideshow join
make_set Duo-Outer  Duo-Outer  1398 2034 tree ornament dark star slideshow join
make_set Duo-Inner  Duo-Inner  2853 2007 tree ornament dark star slideshow join
rm -rf $PROFILE
echo done
