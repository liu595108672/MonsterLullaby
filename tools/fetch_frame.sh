#!/bin/zsh
# 取帧：下载生成图 -> 抠图 -> 落到 raw/<key>/<name>.png
# 用法：tools/fetch_frame.sh <key> <name> <url> [<key> <name> <url> ...]
set -e
cd "${0:A:h}/.."
while [ $# -ge 3 ]; do
  key=$1; name=$2; url=$3; shift 3
  dir="assets/sprites/anim/raw/$key"
  mkdir -p "$dir"
  curl -sL "$url" -o "/tmp/_frame_src.png"
  res=$(mediakit-cli image remove-image-background --image-url "/tmp/_frame_src.png" --scene general 2>/dev/null \
        | grep '"image_url"' | head -1 | sed 's/.*"image_url": *"\([^"]*\)".*/\1/')
  if [ -z "$res" ]; then
    echo "FAIL $key/$name"
    continue
  fi
  curl -sL "$res" -o "$dir/$name.png"
  echo "ok $key/$name $(sips -g pixelWidth -g pixelHeight "$dir/$name.png" | tail -2 | tr -d ' \n')"
done
