#!/usr/bin/python3
"""受限部署入口。管理员持有本脚本，部署账号没有 sudo 权限。"""
import fcntl
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
from pathlib import Path

root = Path("/srv/model-daily")
os.umask(0o027)
request = os.environ.get("SSH_ORIGINAL_COMMAND", "")
if not re.fullmatch(r"deploy [a-f0-9]{40}", request):
    sys.exit("仅允许部署指定版本")
version = request.split()[1]
lock = (root / "var/state/deploy.lock").open("a")
fcntl.flock(lock, fcntl.LOCK_EX)
releases = root / "releases"
with tempfile.TemporaryDirectory(dir=releases) as temp:
    dest = Path(temp) / version
    dest.mkdir()
    size = 0
    with tarfile.open(fileobj=sys.stdin.buffer, mode="r|gz") as tar:
        for item in tar:
            size += item.size
            if size > 5_000_000:
                sys.exit("发布包过大")
            if item.isdir():
                continue
            if not item.isfile() or not re.fullmatch(r"(bin|lib|web)/[\w-]+\.(sh|py|awk|js|css|html)", item.name):
                sys.exit("包内路径不符合白名单")
            path = dest / item.name
            path.parent.mkdir(exist_ok=True)
            with path.open("xb") as out:
                shutil.copyfileobj(tar.extractfile(item), out)
    for name in ["bin/run.sh", "web/index.html", "web/style.css", "web/app.js"]:
        if not (dest / name).is_file():
            sys.exit("发布包不完整")
    final = releases / version
    if not final.exists():
        dest.rename(final)
    env = dict(PATH="/usr/local/bin:/usr/bin:/bin", HOME="/home/dailybot", LANG="C.UTF-8")
    subprocess.run(["bash", str(final / "bin/run.sh"), "refresh"], env=env, check=True, timeout=420)
    link = Path(temp) / "next"
    link.symlink_to(final)
    link.replace(releases / "active")
    for old in sorted([p for p in releases.iterdir() if re.fullmatch("[a-f0-9]{40}", p.name)
                       and p != final], key=lambda p: p.stat().st_mtime, reverse=True)[3:]:
        shutil.rmtree(old)
print("已发布", version)
