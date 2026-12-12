#!/usr/bin/env bash
# 按 ID 合并三个榜单，同一天保留一条
set -euo pipefail
dir="$VAR/archive/$(date -d "$DAY" +%Y/%m)"
mkdir -p "$dir"
out="models-$DAY.txt"
jq -sc '
  [to_entries[] | .key as $i | .value.data.models | to_entries[] |
    .key as $pos | .value | {id,downloads,likes, tasks:((.tasks//[])|unique),
      name:(.display_name // .id), license, last_modified, created_at,
      ranks:{(["downloads","likes","updated"][$i]):($pos+1)}}]
  | group_by(.id)[] | .[0] + {ranks:(map(.ranks)|add)}
' "$VAR/raw/$DAY"/{downloads,likes,last_modified}.json > "$TMP/models.jsonl"
: > "$TMP/$out"
while IFS= read -r row; do
  if [[ -s "$TMP/$out" ]]; then printf '%s\n' '@@MS_RECORD@@' >> "$TMP/$out"; fi
  printf '%s\n' "$row" >> "$TMP/$out"
done < "$TMP/models.jsonl"
bash "$APP/bin/verify.sh" "$TMP/$out" > "$TMP/roundtrip"
cmp "$TMP/models.jsonl" "$TMP/roundtrip"
(cd "$TMP" && sha256sum "$out" > "$out.sha256")
mv "$TMP/$out" "$TMP/$out.sha256" "$dir/"
echo "归档 $(wc -l < "$TMP/models.jsonl") 个模型，校验通过"
