#!/usr/bin/env python3
"""Render a SQL result (as printed by `mariadb -t`) into a terminal-style PNG.
usage: python3 tools/make_snapshot.py <database> <query-file-or-sql> <out.png> [caption]
"""
import subprocess, sys, os
from PIL import Image, ImageDraw, ImageFont

db, src, out = sys.argv[1:4]
caption = sys.argv[4] if len(sys.argv) > 4 else ""
sql = open(src).read() if os.path.exists(src) else src
cli = "mariadb" if subprocess.call("which mariadb >/dev/null 2>&1", shell=True) == 0 else "mysql"
res = subprocess.run([cli, "-uroot", "-t", db], input=sql, capture_output=True, text=True)
text = (res.stdout or res.stderr).rstrip("\n").split("\n")
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf"
S = int(os.environ.get("SCALE", "2"))          # 2x = crisp in PDFs / retina screens
f, fb = ImageFont.truetype(FONT, 15*S), ImageFont.truetype(BOLD, 15*S)
lh, pad, bar = 22*S, 20*S, 36*S
w = max(int(f.getlength(l)) for l in text) + 2 * pad
h = bar + 2 * pad + lh * (len(text) + (2 if caption else 0))
img = Image.new("RGB", (max(w, 520*S), h), "#1E1F29")
d = ImageDraw.Draw(img)
d.rectangle([0, 0, img.width, bar], fill="#2D2F3D")
for i, c in enumerate(("#FF5F56", "#FFBD2E", "#27C93F")): d.ellipse([(14 + i * 22)*S, 11*S, (26 + i * 22)*S, 23*S], fill=c)
d.text((100*S, 9*S), f"mysql> {db}", font=f, fill="#9AA0B5")
y = bar + pad
if caption:
    d.text((pad, y), "-- " + caption, font=fb, fill="#6EE7B7"); y += lh * 2
for l in text:
    head = l.startswith("|") and y == bar + pad + (lh * 3 if caption else lh)
    color = "#F8F8F2" if l.startswith("|") else "#6272A4"
    d.text((pad, y), l, font=f, fill=color); y += lh
img.save(out)
print("wrote", out)
