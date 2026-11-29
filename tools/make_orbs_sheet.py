"""All glass orbs on one 2048x2048 sheet (for looking at only; the game files are never resized): python tools/make_orbs_sheet.py"""
import os
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ESS = os.path.join(ROOT, "assets", "Puppet", "UI", "Essence")
OUT = os.path.join(ROOT, "assets", "Workplace", "assets_orbs_2048.png")
S, COLS = 2048, 6
TOP = (2048 - 5 * (2048 // 6)) // 2
CELL = S // COLS
CARV = ["sword", "shield", "coin", "heart", "skull", "wing", "fist", "ghost"]
EL = ["fire", "water", "wind"]
rows = [["essence_fire", "essence_water", "essence_wind", "essence_any", "essence_unknown", None]]
for i in range(0, 8, 2):
    rows.append(["essence_%s_%s" % (e, c) for c in CARV[i:i + 2] for e in EL])
sheet = Image.new("RGB", (S, S), (232, 217, 184))
d = ImageDraw.Draw(sheet)
for r, row in enumerate(rows):
    for c, n in enumerate(row):
        if n is None:
            continue
        im = Image.open(os.path.join(ESS, n + ".png")).convert("RGBA")
        k = (CELL - 40) / max(im.size)
        im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
        x, y = c * CELL + (CELL - im.width) // 2, TOP + r * CELL + 8 + (CELL - 40 - im.height) // 2
        sheet.paste(im, (x, y), im)
        d.text((c * CELL + 8, TOP + r * CELL + CELL - 22), n.replace("essence_", ""), fill=(60, 40, 20))
sheet.save(OUT)
print(OUT)
