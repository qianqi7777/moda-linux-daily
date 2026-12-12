#!/usr/bin/env bash
# 静态 HTML 与历史文件索引。仅发布允许的文件
set -euo pipefail
folder=$(date -d "$DAY" +%Y/%m/%d)
archive="$VAR/archive/${folder%/*}/models-$DAY.txt"
dest="$PUBLIC/$folder"
mkdir -p "$dest"
chmod 755 "$PUBLIC" "$PUBLIC/${folder:0:4}" "$PUBLIC/${folder%/*}" "$dest"
publish() {
  install -m644 "$1" "$TMP/stage"
  mv -fT "$TMP/stage" "$2"
}
publish "$archive" "$dest/models-$DAY.txt"
publish "$archive.sha256" "$dest/models-$DAY.txt.sha256"
publish "$TMP/report.json" "$dest/report.json"
publish "$TMP/report.json" "$VAR/reports/$DAY.json"
find "$VAR/reports" -maxdepth 1 -name '????-??-??.json' -printf '%f\n' | sort -r |
 jq -Rs 'split("\n") | map(select(length>0)|rtrimstr(".json"))' > "$TMP/dates"
publish "$TMP/dates" "$PUBLIC/dates.json"
for file in app.js style.css index.html; do
  publish "$APP/web/$file" "$PUBLIC/$file"
done
echo "发布成功 $folder"
