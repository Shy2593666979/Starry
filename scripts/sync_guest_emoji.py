"""Export the mobile emoji catalog and original artwork for guest chat."""
import json
import re
import shutil
from pathlib import Path

apps = Path(__file__).resolve().parents[1] / "apps"
mobile = apps / "mobile"
ui = apps / "web/guest/assets/emoji"
catalog = (mobile / "lib/features/stickers/emoji_catalog.dart").read_text(encoding="utf8")
rows = re.findall(r"ChatEmoji\('([^']+)', '([^']+)', '([^']+)'\)", catalog)
if not rows or len(rows) != len(set(label for _, label, _ in rows)):
    raise ValueError("Invalid emoji catalog")
ui.mkdir(parents=True, exist_ok=True)
for asset, _, _ in rows:
    filename = asset + ".webp"
    shutil.copyfile(mobile / "assets/chat_emoji" / filename, ui / filename)
(ui / "faces.json").write_text(json.dumps(rows, ensure_ascii=False), encoding="utf8")
print(len(rows))
