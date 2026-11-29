"""2026-11-29: the missing art of docs plan assets/Workplace/KE_HOACH_ASSET_MOI.md: 23 artifact icons, the Stunned status icon, 17 ticket faces.
Prompts + style per group in assets/Workplace/<artifacts|status|tickets>/. Everything is drawn on flat magenta #FF00FF (the user's rule for pictures that get cut out).
  1. ImageSet --batch makes one picture per prompt line (spare accounts a2..a5; stops, changing nothing, when it cannot finish).
  2. each picture is cut out (Tachnen's BiRefNet), trimmed (NO resize: full size, the game scales) and written where the game looks for it:
     artifacts -> Icon/Artifact/<id>.png   status -> Icon/Effect/status_stunned.png   tickets -> UI/Misc/ticket_<id>.png
Run with Tachnen's python:  "D:/GitHub Projects/Tachnen/.venv/Scripts/python.exe" tools/make_missing_assets.py [--no-generate] [artifacts] [status] [tickets] [name ...]
Then Godot --headless --editor --quit (new files), tools/set_missing_mipmaps.py, Godot --headless --editor --quit again."""
import glob
import json
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import asset_paths as AP
import paths

WORK = os.path.join(os.path.dirname(HERE), "assets", "Workplace")
GROUPS = {
    "artifacts": {"set": "BtC Missing Artifacts", "dir": "artifacts", "style": "artifacts_missing_style.txt", "prompts": "artifacts_missing_prompts.txt", "ratio": "1:1",
                  "prefix": "Artifact ", "dest": ("Icon", "Artifact"), "file": lambda n: {"scholars_quill": "scholars_quill"}.get(_id(n), _id(n)) + ".png", "ref": True},
    "status": {"set": "BtC Missing Status", "dir": "status", "style": "status_missing_style.txt", "prompts": "status_missing_prompts.txt", "ratio": "1:1",
               "prefix": "Effect ", "dest": ("Icon", "Effect"), "file": lambda n: "status_" + _id(n) + ".png", "ref": False},
    "tickets": {"set": "BtC Missing Tickets", "dir": "tickets", "style": "tickets_style.txt", "prompts": "tickets_prompts.txt", "ratio": "16:9",
                "prefix": "Ticket ", "dest": ("UI", "Misc"), "file": lambda n: "ticket_" + _id(n) + ".png", "ref": False},
}
GROUPS["extras"] = {"set": "BtC Missing Extras", "dir": "extras", "style": "extras_style.txt", "prompts": "extras_prompts.txt", "ratio": "1:1", "prefix": "Item ", "dest": (),
                    "file": lambda n: {"hammer": "Icon/Artifact/hammer.png", "bag_marbles": "UI/Misc/shop_bag_marbles.png", "bag_cards": "UI/Misc/shop_bag_cards.png"}[_id(n)], "ref": True}  # (2026-11-30: hammer artifact + the two shop bags)
ACCOUNTS = ["a2", "a3", "a4", "a5"]


def _id(name):
    import re
    return re.sub(r"[^a-z0-9]+", "_", name.lower().replace("'", "")).strip("_")


def objects(g):
    out = []
    for line in open(os.path.join(WORK, g["dir"], g["prompts"]), encoding="utf-8").read().splitlines():
        if ":" in line.strip():
            name, prompt = line.split(":", 1)
            out.append({"name": name.strip(), "prompt": prompt.strip()})
    return out


def make_ref():
    """Style reference on magenta: the Air Emblem picture (made on black) cut out and set on a magenta square (only the reference, not a game picture)."""
    dst = os.path.join(tempfile.gettempdir(), "btc_missing_ref.png")
    if os.path.exists(dst):
        return dst
    import import_puppet_ui as ui
    from PIL import Image
    src = glob.glob(os.path.join(AP.PUPPET, "Icon", "Artifact", "Artifact Air Emblem_*.png"))[0]
    im = ui.cut(src)
    n = max(im.size) + 200
    c = Image.new("RGBA", (n, n), (255, 0, 255, 255))
    c.alpha_composite(im, ((n - im.width) // 2, (n - im.height) // 2))
    c.convert("RGB").save(dst)
    return dst


def generate(key, g, objs, redo):
    status = os.path.join(tempfile.gettempdir(), "btc_missing_%s_status.json" % key)
    spec = {"set_name": g["set"], "style": open(os.path.join(WORK, g["dir"], g["style"]), encoding="utf-8").read().strip(), "ratio": g["ratio"], "objects": objs,
            "status_path": status, "retries": 1, "redo": [o["name"] for o in objs] if redo else [], "accounts": ACCOUNTS}
    if g["ref"]:
        spec["style_ref"] = make_ref()
    spec_path = os.path.join(tempfile.gettempdir(), "btc_missing_%s_spec.json" % key)
    json.dump(spec, open(spec_path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    code = subprocess.call([os.path.join(paths.IMAGESET, ".venv", "Scripts", "python.exe"), "main.py", "--batch", spec_path, "--background"], cwd=paths.IMAGESET)
    st = json.load(open(status, encoding="utf-8"))
    print("ImageSet %s:" % key, st.get("state"), st.get("done"), "/", st.get("total"), st.get("errors"))
    return code == 0 or st.get("state") == "done"


def newest(g, name):
    found = []
    for root in (paths.IMAGESET, paths.IMAGESET_OUT):
        found += glob.glob(os.path.join(glob.escape(os.path.join(root, "output", g["set"])), glob.escape(name) + "_*.png"))
    found.sort(key=os.path.getmtime)
    return found[-1] if found else None


def magenta_left(im):
    import numpy as np
    a = np.asarray(im.convert("RGBA")).astype(int)
    m = (a[..., 3] > 40) & (a[..., 0] > 190) & (a[..., 2] > 190) & (a[..., 1] < 90)
    return int(m.sum())


def decontaminate(im):
    """Magenta spill on the rim of a cut-out (a band of 4 px inside the edge): those pixels take the colour of the nearest clean pixel. Nothing is resized or moved."""
    import numpy as np
    from scipy import ndimage
    a = np.asarray(im.convert("RGBA")).copy()
    alpha = a[..., 3] > 8
    edge = ndimage.distance_transform_edt(alpha) <= 4
    rgb = a[..., :3].astype(int)
    bad = alpha & edge & ((np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1]) > 28) & (rgb[..., 2] > 110)
    if bad.any():
        _, (iy, ix) = ndimage.distance_transform_edt(bad | ~alpha, return_indices=True)
        a[bad, :3] = a[iy[bad], ix[bad], :3]
    from PIL import Image
    return Image.fromarray(a, "RGBA")


def main():
    args =[a for a in sys.argv[1:] if not a.startswith("--")]
    keys = [a for a in args if a in GROUPS] or list(GROUPS)
    only = [a for a in args if a not in GROUPS]
    import import_puppet_ui as ui
    for key in keys:
        g = GROUPS[key]
        objs = [o for o in objects(g) if not only or any(w.lower() in o["name"].lower() for w in only)]
        if "--no-generate" not in sys.argv and not generate(key, g, objs, redo=bool(only)):
            print("  ImageSet did not finish for %s: only what exists is imported." % key)
        for o in objs:
            src = newest(g, o["name"])
            if src is None:
                print("  (no picture yet)", o["name"])
                continue
            im = decontaminate(ui.cut(src))
            dst =os.path.join(AP.PUPPET, *g["dest"], g["file"](o["name"][len(g["prefix"]):]))
            im.save(dst)
            print("  %-26s -> %s %s  magenta px left: %d" % (o["name"], os.path.relpath(dst, AP.PUPPET), im.size, magenta_left(im)))


if __name__ == "__main__":
    main()
