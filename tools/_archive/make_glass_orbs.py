"""2026-11-30: the Essence orbs as hand-made GLASS marbles with a small figure inside (the user's request), on flat magenta #FF00FF.
29 orbs: Fire / Water / Wind (flame, drop, spiral), 8 carvings x 3 colours, Any (star), Unknown (question mark).
  python tools/make_glass_orbs.py [--write-prompts] [--no-generate] [--install] [--ref <picture>] [names ...]     (Tachnen's python)
  1. ImageSet --batch (spare accounts a2..a5) -> raw pictures in set "BtC Glass Orbs".
  2. cut (BiRefNet) + magenta rim cleanup + trim, NO resize -> assets/Workplace/orbs/out/<file>.png  (for the user's check)
  3. --install: copies them to assets/Puppet/UI/Essence/ (the wooden ones are kept as assets/Puppet/UI/_Source/Essence/<name>_wood.png), mipmaps on in the .import files."""
import glob
import json
import os
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import asset_paths as AP
import paths
import make_missing_assets as MM

WORK = os.path.join(os.path.dirname(HERE), "assets", "Workplace", "orbs")
SET = "BtC Glass Orbs"
ESS = os.path.join(AP.PUPPET, "UI", "Essence")
GLASS = {"F": ("Fire", "fire", "deep ruby-red glass (a rich saturated red, clearly red and not orange)"),
         "W": ("Water", "water", "deep sea-blue glass (ocean blue, a rich cobalt with a touch of aqua)"),
         "A": ("Wind", "wind", "jade-green glass leaning slightly towards blue-teal (a leaf green with a hint of blue, never yellow-green)")}
PLAIN = {"F": ("one bold simple flame shape with a wide rounded base, three wavy tongues curling to one side and a sharp pointed tip", "glowing yellow-cream glass"),
         "W": ("one bold simple water-drop shape, round at the bottom and pointed at the top", "pale aqua-white milky glass"),
         "A": ("one single spiral shaped like a cinnamon roll or a snail shell seen from above: ONE thick band that starts in the middle and winds outward in a single continuous curve for two turns, so each turn is joined to the next and the outer end is a free open tail, clearly a spiral and NOT separate concentric rings and NOT closed circles", "pale mint-white milky glass")}
CARVED = {"sword": "one small straight sword pointing up with a crossguard and a round pommel",
          "shield": "one small heater-shaped shield with a plain cross on it",
          "coin": "one round coin seen from the front with a raised rim and a small star in the middle",
          "heart": "one plump heart",
          "skull": "one small skull with two round eye holes and a row of teeth",
          "wing": "one single feathered wing spread upward, with three layers of feathers",
          "fist": "one clenched fist seen from the front, thumb across the fingers",
          "ghost": "one small ghost like a sheet with two round empty eyes and a wavy bottom edge"}


def orbs():
    """[(object name, output file, prompt)]"""
    out = []
    for c, (word, low, glass) in GLASS.items():
        fig, mat = PLAIN[c]
        out.append(("Orb " + word, "essence_%s.png" % low, "One single perfectly round hand-made glass marble of %s, with %s made of %s floating suspended in the exact centre inside the glass." % (glass, fig, mat)))
    out.append(("Orb Any", "essence_any.png", "One single perfectly round hand-made glass marble made of three bands of ruby-red glass, sea-blue glass and jade-green glass twisting together like a classic swirl marble, with one bold five-pointed star made of milky white glass floating suspended in the exact centre inside the glass, one point straight up."))
    out.append(("Orb Unknown", "essence_unknown.png", "One single perfectly round hand-made glass marble of dark smoky grey glass that cannot be seen into, with one bold question mark made of golden-yellow glass floating suspended in the exact centre inside the glass."))
    for sym, fig in CARVED.items():
        for c, (word, low, glass) in GLASS.items():
            mat = "golden-yellow glass" if sym == "coin" else "milky cream-white glass"
            out.append(("Orb %s %s" % (word, sym.capitalize()), "essence_%s_%s.png" % (low, sym), "One single perfectly round hand-made glass marble of %s, with %s made of %s floating suspended in the exact centre inside the glass, bold and large, about 45 percent of the marble's width." % (glass, fig, mat)))
    return out


def rim_clean(im, band=5, depth=9):
    """The glass takes the magenta of the background into its very edge (a purple outline): the outer `band` px get the colour of the glass `depth` px further in. Nothing is resized or moved."""
    import numpy as np
    from scipy import ndimage
    from PIL import Image
    a = np.asarray(im.convert("RGBA")).copy()
    alpha = a[..., 3] > 8
    d = ndimage.distance_transform_edt(alpha)
    _, (iy, ix) = ndimage.distance_transform_edt(d < depth, return_indices=True)
    ring = alpha & (d <= band)
    a[ring, :3] = a[iy[ring], ix[ring], :3]
    return Image.fromarray(a, "RGBA")


def circle_cut(src):
    """A marble is a perfect sphere: find it on the magenta (everything that is not magenta, biggest piece), fit the circle, cut by it (a hair inside, so no magenta glass edge). No resize."""
    import numpy as np
    from scipy import ndimage
    from PIL import Image, ImageDraw, ImageFilter
    im = Image.open(src).convert("RGBA")
    a = np.asarray(im.convert("RGB")).astype(int)
    far = np.sqrt((a[..., 0] - 255) ** 2 + a[..., 1] ** 2 + (a[..., 2] - 255) ** 2) > 90
    far = ndimage.binary_opening(far, iterations=3)
    lab, n = ndimage.label(far)
    big = lab == (1 + int(np.argmax(ndimage.sum(far, lab, range(1, n + 1)))))
    ys, xs = np.where(big)
    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    cx, cy = (x0 + x1) / 2.0, (y0 + y1) / 2.0
    r = ((x1 - x0) + (y1 - y0)) / 4.0
    r -= max(2.0, r * 0.035)
    k = 4
    m = Image.new("L", (im.width * k, im.height * k), 0)
    ImageDraw.Draw(m).ellipse([(cx - r) * k, (cy - r) * k, (cx + r) * k, (cy + r) * k], fill=255)
    m = m.resize(im.size, Image.LANCZOS)
    im.putalpha(m)
    return im.crop((int(cx - r) - 1, int(cy - r) - 1, int(cx + r) + 2, int(cy + r) + 2)), (x1 - x0, y1 - y0)


def pad32(im):
    """Godot's mipmaps drop the last row of a picture with an odd size at every level: the bottom of the marble came out flat (2026-11-30). Transparent padding (nothing resized) up to a multiple of 32 keeps the chain even."""
    from PIL import Image
    w, h = (-(-v // 32) * 32 for v in im.size)
    if (w, h) == im.size:
        return im
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.paste(im, ((w - im.width) // 2, (h - im.height) // 2))
    return out


def generate(objs, ref, redo):
    status = os.path.join(tempfile.gettempdir(), "btc_glass_status.json")
    spec = {"set_name": SET, "style": open(os.path.join(WORK, "orbs_style.txt"), encoding="utf-8").read().strip(), "ratio": "1:1",
            "objects": [{"name": n, "prompt": p} for n, f, p in objs], "status_path": status, "retries": 1,
            "redo": [n for n, f, p in objs] if redo else [], "accounts": MM.ACCOUNTS}
    if ref:
        spec["style_ref"] = ref
    sp = os.path.join(tempfile.gettempdir(), "btc_glass_spec.json")
    json.dump(spec, open(sp, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    code = subprocess.call([os.path.join(paths.IMAGESET, ".venv", "Scripts", "python.exe"), "main.py", "--batch", sp, "--background"], cwd=paths.IMAGESET)
    st = json.load(open(status, encoding="utf-8"))
    print("ImageSet:", st.get("state"), st.get("done"), "/", st.get("total"), st.get("errors"))
    return code == 0 or st.get("state") == "done"


def install():
    n = 0
    for name, f, p in orbs():
        src = os.path.join(WORK, "out", f)
        if not os.path.exists(src):
            continue
        dst = os.path.join(ESS, f)
        keep = os.path.join(AP.PUPPET, "UI", "_Source", "Essence", f.replace(".png", "_wood.png"))
        if os.path.exists(dst) and not os.path.exists(keep):
            os.makedirs(os.path.dirname(keep), exist_ok=True)
            shutil.copy(dst, keep)
        shutil.copy(src, dst)
        imp = dst + ".import"
        if os.path.exists(imp):
            s = open(imp, encoding="utf-8").read()
            if "mipmaps/generate=false" in s:
                open(imp, "w", encoding="utf-8").write(s.replace("mipmaps/generate=false", "mipmaps/generate=true"))
        n += 1
    print(n, "orbs installed (run Godot --headless --editor --quit, set mipmaps again if a new file has none, run it once more)")


def main():
    args = sys.argv[1:]
    ref = args[args.index("--ref") + 1] if "--ref" in args else None
    names = [a for i, a in enumerate(args) if not a.startswith("--") and not (i and args[i - 1] == "--ref")]
    objs = [o for o in orbs() if not names or any(w.lower() == o[0].lower() for w in names)]
    if "--write-prompts" in args:
        open(os.path.join(WORK, "orbs_prompts.txt"), "w", encoding="utf-8").write("\n".join("%s: %s" % (n, p) for n, f, p in orbs()) + "\n")
        return
    if "--pad" in args:  # (the pictures already in out/)
        for n, f, p in orbs():
            fp = os.path.join(WORK, "out", f)
            if os.path.exists(fp):
                from PIL import Image
                pad32(Image.open(fp).convert("RGBA")).save(fp)
        return install()
    if "--install" in args:
        return install()
    if "--no-generate" not in args and not generate(objs, ref, redo=bool(names)):
        print("  ImageSet did not finish: only what exists is imported.")
    import import_puppet_ui as ui
    os.makedirs(os.path.join(WORK, "out"), exist_ok=True)
    found = {}
    for n, f, p in objs:
        pics = []
        for root in (paths.IMAGESET, paths.IMAGESET_OUT):
            pics += glob.glob(os.path.join(glob.escape(os.path.join(root, "output", SET)), glob.escape(n) + "_*.png"))
        if not pics:
            print("  (no picture yet)", n)
            continue
        im, box = circle_cut(max(pics, key=os.path.getmtime))
        if abs(box[0] - box[1]) > 0.08 * max(box):
            print("  !! not round (%s): a hand or a piece sticks out, make it again" % (box,))
        im = rim_clean(im, band=max(6, im.width // 60), depth=max(12, im.width // 40))
        im = pad32(im)
        im.save(os.path.join(WORK, "out", f))
        print("  %-22s -> out/%s %s  magenta px left: %d" % (n, f, im.size, MM.magenta_left(im)))


if __name__ == "__main__":
    main()
