#!/usr/bin/env bash
# 管理员首次安装。参数为专用于 GitHub Actions 的 ed25519 公钥文件
set -euo pipefail
pubkey=$(realpath "$1")
cd "$(dirname "$0")"
[[ $EUID == 0 && $(date +%z) == +0800 ]] || exit 64
ssh-keygen -l -f "$pubkey" >/dev/null
for cmd in jq curl flock python3 nginx awk; do command -v "$cmd"; done
base=/srv/model-daily
# 示例只适用于空白机器，避免覆盖现有用户、密钥和站点。
for name in dailybot dailydev1 dailydev2 dailydev3 dailydev4 dailydev5; do
  if id "$name" &>/dev/null; then echo "用户已存在，停止安装"; exit 1; fi
done
[[ ! -e $base && ! -e /home/dailybot && ! -e /etc/cron.d/model-daily ]]
[[ ! -e /etc/nginx/snippets/model-daily.conf && ! -e /usr/local/bin/model-daily-receive ]]
if getent group dailyteam >/dev/null; then exit 1; fi
getent group dailyteam >/dev/null || groupadd dailyteam
for member in dailydev1 dailydev2 dailydev3 dailydev4 dailydev5; do
  if ! id "$member" &>/dev/null; then
    useradd -m -s /bin/bash -G dailyteam "$member"
  else
    id -nG "$member" | grep -qw dailyteam || exit 1
  fi
done
if ! id dailybot &>/dev/null; then
  useradd -m -s /bin/bash -U dailybot
fi
[[ $(id -gn dailybot) == dailybot && $(getent passwd dailybot|cut -d: -f6) == /home/dailybot ]]
install -d -m 751 "$base"
install -d -m 2770 -o root -g dailyteam "$base/work"
install -d -o dailybot -g dailybot -m 750 "$base"/{releases,var,var/state}
install -d -o dailybot -g dailybot -m 700 "$base/private"
install -d -o dailybot -g dailybot -m 755 "$base/public"
# current 为管理员固定入口，实际指针在 releases 下，由 dailybot 切换
if [[ ! -L "$base/current" ]]; then ln -s releases/active "$base/current"; fi
install -o root -m 755 receiver.py /usr/local/bin/model-daily-receive
install -d -m 755 -o root -g root /home/dailybot /home/dailybot/.ssh
printf 'restrict,command="/usr/local/bin/model-daily-receive" %s\n' "$(cat "$pubkey")" > /home/dailybot/.ssh/authorized_keys
chmod 644 /home/dailybot/.ssh/authorized_keys
install -m644 model-daily.conf /etc/nginx/snippets/model-daily.conf
printf '%s\n' 'SHELL=/bin/bash' 'PATH=/usr/local/bin:/usr/bin:/bin' \
 '40 7 * * * dailybot /bin/bash /srv/model-daily/current/bin/run.sh daily' > /etc/cron.d/model-daily
chmod 644 /etc/cron.d/model-daily
echo "请在选定的 HTTPS server 块内引用 /etc/nginx/snippets/model-daily.conf 并检查配置。"
