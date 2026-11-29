"""Refresh offline station labels and coordinates from the sibling web checkout."""
import json
import os
from pathlib import Path

root = Path(__file__).resolve().parents[1]
source = Path(os.getenv("WEB_DATA", root.parent / "project_meetup/data"))
target = root / "assets/data/station-names.json"
# Retain retired IDs so existing trips and links still resolve.
names = json.loads(target.read_text())
for region in ("kanto", "kansai", "kyushu", "seoul", "busan"):
    stations = json.loads((source / f"stations-{region}.json").read_text())
    index = json.loads((source / f"stations-{region}-search-index.json").read_text())
    labels = {entry["id"]: entry for entry in index}
    for station in stations:
        sid = station["id"]
        entry = labels[sid]
        record = names.setdefault(sid, {})
        native = "ko" if region in ("seoul", "busan") else "ja"
        record.update({native: station["name"], "lat": station["lat"], "lng": station["lng"]})
        for locale, key in (("en", "nameEn"), ("ko", "nameKo"), ("ja", "nameJa"),
                            ("zh", "nameZh"), ("zh-TW", "nameZhTw")):
            if entry.get(key):
                record[locale] = entry[key]

target.write_text(json.dumps(names, ensure_ascii=False, separators=(",", ":")) + "\n")
