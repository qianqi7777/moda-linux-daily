#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
export MS_BASE="$root/site" FIXTURE="$root/input"
mkdir "$FIXTURE"
fixture(){
  for name in downloads likes last_modified; do
    printf '{"success":true,"data":{"models":[{"id":"A/one","tasks":["a","a"],"downloads":%s,"likes":10},{"id":"B/two","tasks":["b"],"downloads":30,"likes":%s}]}}\n' "$1" "$2" > "$FIXTURE/$name.json"
  done
}
run(){ TEST_DAY="$1" bash bin/run.sh test; }
fixture 100 20
run 2026-01-31
a="$MS_BASE/public/2026/01/31/models-2026-01-31.txt"
bash bin/verify.sh "$a" >/dev/null
jq -e '.models|length==2 and .[0].heat==null' "$MS_BASE/var/reports/2026-01-31.json"
run 2026-01-31
[[ $(wc -l < "$a") == 3 ]]
cp "$a" "$root/corrupt"; echo bad >> "$root/corrupt"
if bash bin/verify.sh "$root/corrupt" >/dev/null 2>&1; then exit 1; fi
fixture 125 30
run 2026-02-01
jq -e '.coverage==2 and .models[0].heat==60 and .models[1].heat==40 and .models[0].days==2' "$MS_BASE/var/reports/2026-02-01.json"
run 2026-02-03
jq -e '.coverage==3 and .models[0].heat==null and .models[0].weekly==60 and .models[0].scoredDays==1' "$MS_BASE/var/reports/2026-02-03.json"
echo '{}' > "$FIXTURE/likes.json"
if run 2026-02-04; then exit 1; fi
jq -e 'length==3' "$MS_BASE/public/dates.json"
flock "$MS_BASE/var/state/main.lock" bash -c 'bash bin/run.sh test; test $? = 75'
python3 tests/test_mail.py
# 模拟部署后的符号链接入口，确认未显式设置路径时仍复用已验证的数据目录。
release="$root/deployed/releases/0123456789012345678901234567890123456789"
today=$(TZ=Asia/Shanghai date +%F)
mkdir -p "$release" "$root/deployed/var/raw/$today"
cp -r bin lib web "$release/"
cp "$MS_BASE/var/raw/2026-01-31/"* "$root/deployed/var/raw/$today/"
ln -s "$release" "$root/deployed/current"
env -u MS_BASE HOME="$root" bash "$root/deployed/current/bin/run.sh" refresh
test -s "$root/deployed/public/dates.json"
echo '离线测试通过'
