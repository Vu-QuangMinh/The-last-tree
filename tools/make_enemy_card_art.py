"""Enemy card pictures: assets/Puppet/Card/Enemy/enemy_card_{style,prompts}.txt -> AnyImageSet -> magenta unmixed, trimmed,
NO resize -> SpellCardStudio/assets/workplace/enemy_art/<Name>.png.
  "D:/GitHub Projects/01_workers/AnyPNG/.venv/Scripts/python.exe" tools/make_enemy_card_art.py [--no-generate] [--redo "Name" ...]"""
import glob
import json
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import paths
import numpy as np
from PIL import Image
from scipy import ndimage

SRC = os.path.join(os.path.dirname(HERE), "assets", "Puppet", "Card", "Enemy")
OUT = r"D:\GitHub Projects\02_studio\SpellCardStudio\assets\workplace\enemy_art"
SET = "BtC Enemy Cards"
ACCOUNTS = os.environ.get("BTC_ACCOUNTS", "b,a3,a4").split(",")


def objects():
    style = open(os.path.join(SRC, "enemy_card_style.txt"), encoding="utf-8").read().strip()
    lines = open(os.path.join(SRC, "enemy_card_prompts.txt"), encoding="utf-8").read().splitlines()
    pairs = [ln.split(":", 1) for ln in lines if ":" in ln]
    return {n.strip(): "Create an image.\nSubject: %s.\n\n%s" % (p.strip(), style) for n, p in pairs}


def newest(name):
    found = []
    for root in (paths.IMAGESET, paths.IMAGESET_OUT):
        for ext in ("png", "jpg"):
            found += glob.glob(os.path.join(glob.escape(os.path.join(root, "output", SET)), glob.escape(name) + "_*." + ext))
    found.sort(key=os.path.getmtime)
    return found[-1] if found else None


def generate(objs, redo, passes=3):
    """One picture per account, each chunk a fresh ImageSet run (a Gemini session goes bad after ~1 picture)."""
    status = os.path.join(tempfile.gettempdir(), "btc_enemycard_status.json")
    spec_path = os.path.join(tempfile.gettempdir(), "btc_enemycard_spec.json")
    redo = set(redo)
    for _ in range(passes):
        todo = [n for n in objs if n in redo or not newest(n)]
        if not todo:
            return
        for i in range(0, len(todo), len(ACCOUNTS)):
            chunk = todo[i:i + len(ACCOUNTS)]
            spec = {"set_name": SET, "style": "", "ratio": "3:4", "raw": True, "watermark": True, "status_path": status,
                    "objects": [{"name": n, "prompt": objs[n]} for n in chunk], "retries": 0,
                    "redo": [n for n in chunk if n in redo], "accounts": ACCOUNTS}
            json.dump(spec, open(spec_path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
            code = subprocess.call([os.path.join(paths.IMAGESET, ".venv", "Scripts", "python.exe"), "main.py", "--batch", spec_path, "--background"], cwd=paths.IMAGESET)
            st = json.load(open(status, encoding="utf-8"))
            print("chunk", chunk, "->", code, st.get("done"), "/", st.get("total"), flush=True)
            redo -= set(st.get("files") or {})
            if code == 3:
                print("QUOTA", flush=True)
                return


def cut(path):
    a = np.asarray(Image.open(path).convert("RGB")).astype(float)
    f = np.clip((np.minimum(a[..., 0], a[..., 2]) - a[..., 1] - 8) / 200.0, 0, 1)
    f[f > 0.85] = 1.0
    alpha = 1.0 - f
    key = np.array([255.0, 0.0, 255.0])
    rgb = np.clip((a - f[..., None] * key) / np.maximum(alpha, 1e-3)[..., None], 0, 255)
    edge = (alpha > 0) & (ndimage.distance_transform_edt(alpha > 0.95) <= 6)
    for c in (0, 2):
        rgb[..., c] = np.where(edge, np.minimum(rgb[..., c], rgb[..., 1] + 20), rgb[..., c])
    out = Image.fromarray(np.dstack([rgb, alpha * 255]).astype(np.uint8), "RGBA")
    box = out.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    return out.crop(box) if box else out


def main():
    objs = objects()
    redo = sys.argv[sys.argv.index("--redo") + 1:] if "--redo" in sys.argv else []
    if "--no-generate" not in sys.argv:
        generate(objs, redo)
    os.makedirs(OUT, exist_ok=True)
    missing = []
    for name in objs:
        p = newest(name)
        if not p:
            missing.append(name)
            continue
        cut(p).save(os.path.join(OUT, name + ".png"))
    print("cut", len(objs) - len(missing), "/", len(objs), "missing:", missing)


if __name__ == "__main__":
    main()
