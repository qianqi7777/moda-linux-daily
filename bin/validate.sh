#!/usr/bin/env bash
set -euo pipefail
for sort in downloads likes last_modified; do
  jq -e '
    def count_ok: type=="number" and .>=0 and floor==.;
    .success==true and (.data.models | type=="array" and length>0 and all(.[];
       (.id|type=="string" and test("^[^[:space:]]+/[^[:space:]]+$")) and
       (.downloads|count_ok) and (.likes|count_ok) and
       ((.tasks // [])|type=="array" and all(.[];type=="string"))))
  ' "$1/$sort.json" > /dev/null || { echo "无效榜单 $sort"; exit 1; }
done
