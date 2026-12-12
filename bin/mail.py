"""逐个投递，已发送记录不保存明文地址。"""
import hashlib
import json
import os
import smtplib
import ssl
import sys
from email.message import EmailMessage
from email.utils import formatdate, make_msgid
from pathlib import Path

def deliver(cfg, report, state, smtp=smtplib.SMTP_SSL):
    recipients = list(dict.fromkeys(cfg["recipients"]))
    if not recipients or not cfg["smtp_user"] or not cfg["smtp_password"]:
        raise ValueError("邮件配置不完整")
    failures = 0
    for address in recipients:
        digest = hashlib.sha256(address.encode()).hexdigest()
        marker = state / ("sent-" + report["date"] + "-" + digest)
        if marker.exists():
            continue
        try:
            msg = EmailMessage()
            msg["Subject"] = "魔搭模型日报 · " + report["date"]
            msg["From"], msg["To"] = cfg["smtp_user"], address
            msg["Date"], msg["Message-ID"] = formatdate(localtime=True), make_msgid()
            msg.set_content(report["summary"] + "\n\n关键词：" + "、".join(report["keywords"]) +
                            "\n\n完整榜单与归档：" + (cfg.get("site_url") or "请查看本地日报"))
            with smtp(cfg["smtp_host"], int(cfg.get("smtp_port", 465)),
                      timeout=15, context=ssl.create_default_context()) as client:
                client.login(cfg["smtp_user"], cfg["smtp_password"])
                client.send_message(msg)
                marker.touch()
        except Exception as exc:
            print("邮件投递失败", type(exc).__name__)
            failures += 1
    return failures

if __name__ == "__main__":
    path = Path(os.environ["CONFIG"])
    cfg = json.loads(path.read_text(encoding="utf-8-sig")) if path.exists() else {}
    if sys.argv[1] != "daily" or cfg.get("send_enabled") is not True:
        print("跳过实发邮件")
    else:
        report = json.loads((Path(os.environ["TMP"]) / "report.json").read_text())
        if deliver(cfg, report, Path(os.environ["VAR"]) / "state"):
            sys.exit(1)
        print("邮件投递完成")
