#!/usr/bin/env bash
# 魔搭官方接口
set -euo pipefail
header="$TMP/header"
install -m600 /dev/null "$header"
if [[ -s "$CONFIG" ]]; then
  jq -er '(.modelscope_token // "") | if . == "" then ""
    elif test("^[a-zA-Z0-9._-]+$") then "Authorization: Bearer " + .
    else error("令牌格式错误") end' "$CONFIG" > "$header"
fi
pages=${MS_PAGES:-1}
[[ $pages =~ ^[1-5]$ ]] || exit 64
for sort in downloads likes last_modified; do
  echo "正在请求 $sort"
  for ((p=1;p<=pages;p++)); do
    curl -fsS --connect-timeout 6 --max-time 22 --retry 2 --retry-max-time 50 \
      -H "@$header" "https://modelscope.cn/openapi/v1/models?sort=$sort&page_number=$p&page_size=50" \
      -o "$TMP/page-$sort-$p.json"
    jq -e --argjson p "$p" '.success==true and .data.page_number==$p and
      (.data.models | type=="array" and length==50)' "$TMP/page-$sort-$p.json" >/dev/null
  done
  jq -s '{success:true,data:{models:[.[].data.models[]]}}' "$TMP"/page-"$sort"-*.json > "$TMP/raw/$sort.json"
done
