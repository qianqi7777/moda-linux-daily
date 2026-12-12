#!/usr/bin/env bash
set -euo pipefail
if [[ -f "$1.sha256" ]]; then
  (cd "$(dirname "$1")" && sha256sum --status -c "$(basename "$1").sha256")
fi
awk 'NR%2==0 {if($0!="@@MS_RECORD@@")exit 1; next} {print} END{if(NR%2==0)exit 1}' "$1" |
  jq -esc 'if length>0 and all(.[]; .id|type=="string") and (unique_by(.id)|length)==length
    then .[] else error("归档为空或 ID 重复") end'
