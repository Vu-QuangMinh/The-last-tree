"""2026-12-08: 3 option looks for the split HUD pieces in assets/Workplace/hud_redesign/code_exported (the full HUD mock is skipped).
Each piece's code picture is set on magenta (long/thin ones in a 21:9 or 9:21 frame) and sent to AnyImageSet as layout reference.
Results: cut out (AnyPNG BiRefNet + magenta key), pink rim cleaned, trimmed, NO resize -> hud_redesign/option_1..3/<piece>.png
Run with AnyPNG's python:  "D:/GitHub Projects/01_workers/AnyPNG/.venv/Scripts/python.exe" tools/make_hud_options.py [--no-generate] [--redo name ...]"""
import glob
import json
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "_archive"))
import paths
from PIL import Image

WORK = os.path.join(os.path.dirname(HERE), "assets", "Workplace", "hud_redesign")
SRC = os.path.join(WORK, "code_exported")
SET = "BtC HUD Options"
ACCOUNTS = ["a3", "a4", "a5"]

PIECES = {  # name: (ratio, description, keeps an icon)
    "backpack_board": ("3:2", "a flat rectangular board panel with a thin trim border", False),
    "backpack_button": ("5:4", "a square button tile with a brown leather satchel icon in the middle", True),
    "card_slot_portrait": ("3:4", "an empty portrait-shaped recessed slot that holds a card, stitched border", False),
    "carnival_bag_tray": ("21:9", "a long rounded recessed tray, empty inside", False),
    "carnival_btn_chant": ("16:9", "a rectangular button plate with a red rim and a golden face, face left blank", False),
    "carnival_btn_wood": ("16:9", "a rectangular wooden button plate with rounded corners, face left blank", False),
    "carnival_chant_cup": ("1:1", "a round deep bowl seen straight from above, empty", False),
    "carnival_console_plank": ("21:9", "a wide plank board, the base of the bottom HUD console, thin trim strip along the top edge", False),
    "carnival_debuff_ring": ("1:1", "a plain round ring frame, hollow centre", False),
    "carnival_hp_cap": ("1:1", "a round medallion with a red heart in the middle", True),
    "carnival_hp_upper": ("21:9", "a long thin rounded tube frame for a health bar, empty inside, small diamond stud at the right end", False),
    "carnival_slot_body": ("4:3", "a small slot machine cabinet front: red frame, dark empty window in the middle, a strip at the top, a coin slit at the bottom", False),
    "carnival_slot_clamp": ("9:21", "a tall narrow vertical clamp bar", False),
    "carnival_slot_funnel": ("21:9", "a wide open hopper, trapezoid, wide at the top and narrow at the bottom", False),
    "carnival_sunk_panel": ("16:9", "a rectangular recessed panel, empty dark inset", False),
    "enemy_hp_bar": ("21:9", "a long thin rectangular frame for an enemy health bar, inner area empty", False),
}
OPTIONS = {
    1: "hand-carved dark walnut wood with worn edges and chisel marks, aged dull brass trim and small brass nails",
    2: "weathered grey-brown oak with rough saw marks and cracks, hand-forged black iron bands and rivets, a little twine lashing",
    3: "hand-carved wood with faded, chipped folk-art paint (old red, ochre, cream), raw wood showing through, simple carved trim",
}
COMMON = ("A real handmade prop from an old puppet theatre: rustic, rough, slightly aged, antique. Front view, no perspective, "
          "soft even light, no glossy shine. Isolated on a flat pure magenta (#FF00FF) background, no shadow. "
          "The object has no magenta or pink. No text.")


def ratio_of(r):
    w, h = r.split(":")
    return int(w) / int(h)


def make_ref(name, ratio):
    """Code picture centred on a magenta canvas of the target ratio (only padding, nothing scaled)."""
    dst = os.path.join(tempfile.gettempdir(), "btc_hudopt_ref_%s.png" % name)
    im = Image.open(os.path.join(SRC, name + "_code.png")).convert("RGBA")
    w, h = im.size
    k = ratio_of(ratio)
    cw = max(w, round(h * k))
    ch = round(cw / k)
    pad = max(8, min(cw, ch) // 10)
    c = Image.new("RGBA", (cw + 2 * pad, ch + 2 * pad), (255, 0, 255, 255))
    c.alpha_composite(im, ((c.width - w) // 2, (c.height - h) // 2))
    c.convert("RGB").save(dst)
    return dst


def prompt(name, opt):
    ratio, desc, icon = PIECES[name]
    long_note = ""
    if ratio == "21:9":
        long_note = " The piece is long and thin: it spans the full width of the image, centred; above and below it is only magenta."
    if ratio == "9:21":
        long_note = " The piece is tall and thin: it spans the full height of the image, centred; left and right of it is only magenta."
    keep = "keep the icon, redrawn in the same material" if icon else "add no icons"
    return ("Image 1 is a rough layout of one game HUD piece: %s. Redraw it as %s. Keep the same shape, proportions and empty areas; %s. %s%s Aspect ratio %s."
            % (desc, OPTIONS[opt], keep, COMMON, long_note, ratio))


def obj_name(opt, name):
    return "o%d %s" % (opt, name)


def generate(redo, passes=4):
    """Small chunks (one picture per account), each a fresh ImageSet run: a Gemini session goes bad after ~1 picture."""
    status = os.path.join(tempfile.gettempdir(), "btc_hudopt_status.json")
    spec_path = os.path.join(tempfile.gettempdir(), "btc_hudopt_spec.json")
    redo = set(o for o in (obj_name(p, n) for p in OPTIONS for n in PIECES) if any(r in (o, o.split(" ", 1)[1]) for r in redo))
    for _ in range(passes):
        todo = [(p, n) for p in OPTIONS for n in PIECES if obj_name(p, n) in redo or not newest(obj_name(p, n))]
        if not todo:
            return
        for i in range(0, len(todo), len(ACCOUNTS)):
            objs = [{"name": obj_name(p, n), "prompt": prompt(n, p),
                     "refs": [{"label": "layout", "kind": "extra", "desc": "", "images": [make_ref(n, PIECES[n][0])]}]} for p, n in todo[i:i + len(ACCOUNTS)]]
            spec = {"set_name": SET, "style": "", "ratio": "1:1", "raw": True, "watermark": True, "objects": objs, "status_path": status,
                    "retries": 0, "redo": [o["name"] for o in objs if o["name"] in redo], "accounts": ACCOUNTS}
            json.dump(spec, open(spec_path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
            code = subprocess.call([os.path.join(paths.IMAGESET, ".venv", "Scripts", "python.exe"), "main.py", "--batch", spec_path, "--background"], cwd=paths.IMAGESET)
            st = json.load(open(status, encoding="utf-8"))
            print("chunk", [o["name"] for o in objs], "->", code, st.get("done"), "/", st.get("total"), flush=True)
            redo -= {o["name"] for o in objs if o["name"] in (st.get("files") or {})}
            if code == 3:
                print("QUOTA", flush=True)
                return


def newest(name):
    found = []
    for root in (paths.IMAGESET, paths.IMAGESET_OUT):
        for ext in ("png", "jpg"):
            found += glob.glob(os.path.join(glob.escape(os.path.join(root, "output", SET)), glob.escape(name) + "_*." + ext))
    found.sort(key=os.path.getmtime)
    return found[-1] if found else None


def cut(path):
    import numpy as np
    import import_puppet_ui as ui
    from make_missing_assets import decontaminate
    im = ui.cut(path)  # BiRefNet + trim
    a = np.asarray(im).copy()
    rgb = a[..., :3].astype(int)
    key = (rgb[..., 0] > 170) & (rgb[..., 2] > 170) & (np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1] > 90)
    a[key, 3] = 0  # magenta still inside holes (ring centre etc.)
    im = decontaminate(Image.fromarray(a, "RGBA"))
    box = im.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    return im.crop(box) if box else im


def main():
    args = sys.argv[1:]
    redo = [a for a in args if not a.startswith("--")]
    if "--no-generate" not in args:
        generate(redo)
    for opt in OPTIONS:
        out = os.path.join(WORK, "option_%d" % opt)
        os.makedirs(out, exist_ok=True)
        for name in PIECES:
            src = newest(obj_name(opt, name))
            if not src:
                print("  (missing)", obj_name(opt, name))
                continue
            im = cut(src)
            im.save(os.path.join(out, name + ".png"))
            print("  option_%d/%s.png %s" % (opt, name, im.size))


if __name__ == "__main__":
    main()
