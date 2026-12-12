#!/usr/bin/env bash
set -euo pipefail
history=()
for n in {6..1}; do
  file="$VAR/reports/$(date -d "$DAY -$n day" +%F).json"
  if [[ -s $file ]]; then history+=("$file"); fi
done
yesterday=$(date -d "$DAY -1 day" +%F)
jq -n --arg yesterday "$yesterday" --slurpfile today "$TMP/models.jsonl" \
  ' [inputs] as $h | INDEX(($h[]|select(.date==$yesterday)|.models[]);.id) as $prev |
   $today | map(. as $m | $prev[.id] as $p |
     . + {days:(1+([$h[]|select(any(.models[];.id==$m.id))]|length)),
          delta:(if $p then .downloads-$p.downloads else null end),
          likeDelta:(if $p then .likes-$p.likes else null end),
          up:(if $p.ranks.downloads and .ranks.downloads then $p.ranks.downloads-.ranks.downloads else null end),
          trend:([$h[]| {date,rank:([.models[]|select(.id==$m.id)|.ranks.downloads][0]),
            heat:([.models[]|select(.id==$m.id)|.heat][0])}])})' \
   "${history[@]}" < /dev/null > "$TMP/rows.json"
jq -r 'to_entries[]|select(.value.delta!=null)|[.key,.value.delta,.value.likeDelta]|@tsv' "$TMP/rows.json" |
  awk -f "$APP/lib/rank.awk" > "$TMP/score.tsv"
jq --rawfile scores "$TMP/score.tsv" --arg day "$DAY" --arg time "$(cat "$VAR/raw/$DAY/time")" \
   --argjson coverage "$((${#history[@]}+1))" '
  ($scores|split("\n")|map(select(length>0)|split("\t")|{key:.[0],value:(.[1]|tonumber)})|from_entries) as $s |
  {date:$day, collected:$time, coverage:$coverage,
   tasks:([.[]|.tasks[]]|group_by(.)|map({name:.[0],count:length})|sort_by(-.count,.name)),
   models:(to_entries|map(.value + {heat:$s[.key|tostring]} |
     ([.trend[].heat,.heat] | map(select(.!=null))) as $v |
     . + {scoredDays:($v|length), weekly:(if ($v|length)>0 then
       (($v|add)*100/($v|length)|round)/100 else null end)}))}' "$TMP/rows.json" > "$TMP/report.json"
