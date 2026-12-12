from pathlib import Path
import sys
import tempfile
from unittest.mock import MagicMock
sys.path.insert(0, "bin")
from mail import deliver

with tempfile.TemporaryDirectory() as state:
    config = dict(recipients=["a@example.org", "b@example.org", "a@example.org"],
                  smtp_user="test@example.org", smtp_password="mock", smtp_host="localhost")
    report = dict(date="2026-01-01", summary="模拟日报", keywords=["测试"])
    fake = MagicMock()
    for n in range(2):
        assert deliver(config, report, Path(state), fake) == 0
    assert fake.return_value.__enter__.return_value.send_message.call_count == 2
