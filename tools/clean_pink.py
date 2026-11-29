"""2026-11-30: no pink halo on the cut-outs made on magenta #FF00FF (orbs, new artifacts, status icon, tickets, shop bags). Nothing is resized or moved.
 1. the invisible pixels (alpha 0) carry the colour of their nearest solid neighbour (they held the magenta of the background, which leaked into the edge when the game shrinks the picture with mipmaps);
 2. pinkish pixels in the outer band of the shape take the colour of the nearest clean pixel further in;
 3. --pad: transparent border up to a multiple of 32 (Godot's mipmaps drop the last row of an odd-sized picture: flat bottoms). Not for tickets (stretched over a rect).
  "D:/GitHub Projects/Tachnen/.venv/Scripts/python.exe" tools/clean_pink.py [--pad] [--dry]      (originals are kept in assets/Workplace/_before_clean/)"""
import glob
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import asset_paths as AP
import make_glass_orbs as GO
import make_missing_assets as MM

ROOT = os.path.dirname(HERE)
BACKUP = os.path.join(ROOT, "assets", "Workplace", "_before_clean")


def targets():
    """[(path, may_pad)]"""
    out = []
    for n, f, p in GO.orbs():
        out.append((os.path.join(GO.ESS, f), True))
    arts = MM.objects(MM.GROUPS["artifacts"])
    for o in arts:
        i = MM._id(o["name"][len("Artifact "):])
        if i != "scholars_quill":  # (the old committed quill stays; the new one is only an option in Workplace)
            out.append((os.path.join(AP.PUPPET, "Icon", "Artifact", i + ".png"), True))
    out.append((os.path.join(AP.PUPPET, "Icon", "Effect", "status_stunned.png"), True))
    out.append((os.path.join(AP.PUPPET, "Icon", "Artifact", "hammer.png"), True))
    for b in ("shop_bag_marbles", "shop_bag_cards"):
        out.append((os.path.join(AP.PUPPET, "UI", "Misc", b + ".png"), True))
    for t in glob.glob(os.path.join(AP.PUPPET, "UI", "Misc", "ticket_*.png")):
        out.append((t, False))
    return [(p, pad) for p, pad in out if os.path.exists(p)]


def pink_mask(rgb):
    import numpy as np
    m = np.minimum(rgb[..., 0], rgb[..., 2])
    return (m - rgb[..., 1] > 14) & (m > 45) & (np.abs(rgb[..., 0] - rgb[..., 2]) < 90)  # (dark purple too, not only bright pink)


def clean(im):
    import numpy as np
    from scipy import ndimage
    from PIL import Image
    a = np.asarray(im.convert("RGBA")).copy()
    rgb = a[..., :3].astype(int)
    alpha = a[..., 3]
    solid = alpha > 128
    d = ndimage.distance_transform_edt(solid)
    band = max(6, round(max(im.size) / 90))
    pink = pink_mask(rgb)
    strict = (alpha > 0) & (rgb[..., 0] > 215) & (rgb[..., 2] > 215) & (rgb[..., 1] < 80)  # (pure background magenta anywhere: never part of the art)
    bad = (alpha > 0) & (d <= band) & pink | strict
    clean_src = (solid & (d > band) | (solid & ~pink & (d > 1.5))) & ~strict
    _, (iy, ix) = ndimage.distance_transform_edt(~clean_src, return_indices=True)
    a[bad, :3] = a[iy[bad], ix[bad], :3]
    _, (sy, sx) = ndimage.distance_transform_edt(~solid, return_indices=True)  # invisible pixels: the colour of the nearest solid one
    inv = alpha < 128
    a[inv, :3] = a[sy[inv], sx[inv], :3]
    return Image.fromarray(a, "RGBA"), int(bad.sum())


def main():
    from PIL import Image
    pad = "--pad" in sys.argv
    for path, may_pad in targets():
        im = Image.open(path).convert("RGBA")
        rel = os.path.relpath(path, AP.PUPPET)
        keep = os.path.join(BACKUP, rel)
        if not os.path.exists(keep) and "--dry" not in sys.argv:
            os.makedirs(os.path.dirname(keep), exist_ok=True)
            shutil.copy(path, keep)
        out, n = clean(im)
        if pad and may_pad:
            out = GO.pad32(out)
        if "--dry" not in sys.argv:
            out.save(path)
        print("%-44s %s -> %s  edge px fixed: %d" % (rel, im.size, out.size, n))


if __name__ == "__main__":
    main()
