#!/usr/bin/env bash
# 调度与并发控制
set -Eeuo pipefail
umask 027
export TZ=Asia/Shanghai LC_ALL=C.UTF-8
APP=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$APP"
# 发布目录形如 <站点根>/releases/<提交号>，由实际脚本位置推导根目录。
default_base="$HOME/.local/share/model-daily"
if [[ $APP =~ ^(.+)/releases/[0-9a-f]{40}$ ]]; then
  default_base=${BASH_REMATCH[1]}
fi
export APP BASE="${MS_BASE:-$default_base}"
export VAR="$BASE/var" PUBLIC="$BASE/public" CONFIG="$BASE/private/settings.json"
DAY=$(date +%F)
mode=${1:-daily}
case "$mode" in
  daily|refresh) ;;
  test) [[ -n ${MS_BASE:-} && "$BASE" != "$default_base" && -d ${FIXTURE:-} ]] || exit 64
        DAY=$(date -d "${TEST_DAY:-$DAY}" +%F) ;;
  *) exit 64 ;;
esac
mkdir -p "$VAR"/{raw,state,archive,reports,logs} "$PUBLIC"
if [[ $mode == refresh && ! -d "$VAR/raw/$DAY" ]] && (( 10#$(date +%H%M) < 740 )); then
  previous=$(date -d "$DAY -1 day" +%F)
  if [[ -d $VAR/raw/$previous ]]; then DAY=$previous; fi
fi
exec 9>"$VAR/state/main.lock"
flock -n 9 || { echo "已有任务运行，跳过"; exit 75; }
exec > >(tee -a "$VAR/logs/$DAY.log") 2>&1
TMP=$(mktemp -d "$VAR/work.XXXXXXXX")
export TMP DAY
finish() {
  local rc=$?
  rm -rf -- "$TMP"
  echo "$(date -Iseconds) 结束 mode=$mode rc=$rc 用时 ${SECONDS}s"
}
trap finish EXIT
trap 'echo "出错 行号=$LINENO"' ERR
echo "$(date -Iseconds) 启动 mode=$mode 日期=$DAY 版本=$(basename "$APP")"
if [[ $mode != test && $(df -Pm "$BASE" | awk 'END {print $4}') -lt 300 ]]; then
  echo '空间不足 300 MB，保留旧站点'; exit 1
fi
if [[ ! -d $VAR/raw/$DAY ]]; then
  mkdir "$TMP/raw"
  if [[ $mode == test ]]; then
    cp "$FIXTURE"/{downloads,likes,last_modified}.json "$TMP/raw/"
  else
    bash "$APP/bin/fetch.sh"
  fi
  bash "$APP/bin/validate.sh" "$TMP/raw"
  date -Iseconds > "$TMP/raw/time"
  mv -T "$TMP/raw" "$VAR/raw/$DAY"
else
  bash "$APP/bin/validate.sh" "$VAR/raw/$DAY"
  echo '复用当日快照'
fi
bash "$APP/bin/archive.sh"
bash "$APP/bin/analyze.sh"
python3 "$APP/bin/summary.py" "$mode"
bash "$APP/bin/publish.sh"
python3 "$APP/bin/mail.py" "$mode"
if [[ $mode == daily ]]; then
  find "$VAR/logs" -type f -name '*.log' -mtime +29 -delete
  find "$VAR/raw" -mindepth 1 -maxdepth 1 -type d -name '????-??-??' -mtime +13 -exec rm -rf -- {} +
  find "$VAR/state" -name 'sent-*' -type f -mtime +89 -delete
fi
