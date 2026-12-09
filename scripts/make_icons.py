#!/usr/bin/env python3
"""Build app-icon source images from the station logo in the CMS.

Usage: python make_icons.py https://cms.example.com

Writes:
  assets/icon/icon.png             1024x1024, logo on white (iOS, web, legacy Android)
  assets/icon/icon_foreground.png  1024x1024, logo inside Android's adaptive-icon
                                   safe zone on transparent (white background is
                                   added by flutter_launcher_icons)
Exits non-zero if no logo is set, so the build keeps Flutter's default icon.
"""
import io
import json
import pathlib
import sys
import urllib.request

from PIL import Image

base = sys.argv[1].rstrip("/") if len(sys.argv) > 1 else ""
if not base:
    sys.exit("CMS base URL missing")

with urllib.request.urlopen(f"{base}/items/app_global_config?fields=station_logo", timeout=20) as r:
    logo_id = (json.load(r).get("data") or {}).get("station_logo")
if not logo_id:
    sys.exit("No station_logo set in the CMS; keeping the default icon.")
if isinstance(logo_id, dict):
    logo_id = logo_id.get("id")

with urllib.request.urlopen(f"{base}/assets/{logo_id}?format=png&width=1024&height=1024&fit=inside", timeout=30) as r:
    logo = Image.open(io.BytesIO(r.read())).convert("RGBA")

# Trim transparent margins so the logo is sized consistently.
bbox = logo.getchannel("A").getbbox()
if bbox:
    logo = logo.crop(bbox)


def place(canvas_bg, scale):
    size = 1024
    canvas = Image.new("RGBA", (size, size), canvas_bg)
    target = int(size * scale)
    w, h = logo.size
    ratio = min(target / w, target / h)
    img = logo.resize((max(1, int(w * ratio)), max(1, int(h * ratio))), Image.LANCZOS)
    canvas.alpha_composite(img, ((size - img.width) // 2, (size - img.height) // 2))
    return canvas


out = pathlib.Path("assets/icon")
out.mkdir(parents=True, exist_ok=True)
place((255, 255, 255, 255), 0.82).convert("RGB").save(out / "icon.png")
# Adaptive icons crop to a circle/squircle: keep the logo within ~60%.
place((255, 255, 255, 0), 0.60).save(out / "icon_foreground.png")
print(f"Icons written from logo {logo_id}")
