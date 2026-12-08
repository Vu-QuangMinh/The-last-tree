import glob, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

SRC = r"D:\GitHub Projects\03_games\Behind The Curtain\assets\Workplace\asset_board_options"
MIN_AREA = int(sys.argv[1]) if len(sys.argv) > 1 else 300
GAP = 1
SMALL_H = 50


def key(im):
    a = np.asarray(im.convert("RGBA")).copy()
    rgb = a[..., :3].astype(float)
    s = np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1]  # magenta spill: R and B above G
    f = np.clip((s - 8) / 200.0, 0, 1)  # share of magenta mixed in
    f[f > 0.85] = 1
    keep = 1 - f
    mag = np.array([255.0, 0, 255.0])
    col = (rgb - f[..., None] * mag) / np.maximum(keep, 1e-3)[..., None]  # unmix the colour
    col = np.clip(col, 0, 255)
    solid = keep > 0.04
    edge = solid & (ndi.distance_transform_edt(solid) <= 6)
    # leftover pink on the rim: pull R and B down to G
    sp = np.clip(np.minimum(col[..., 0], col[..., 2]) - col[..., 1], 0, None) * edge
    col[..., 0] -= sp
    col[..., 2] -= sp
    a[..., :3] = col.round().astype(np.uint8)
    a[..., 3] = np.where(solid, keep * 255, 0).round().astype(np.uint8)
    a[a[..., 3] <= 8] = 0
    return a


for f in sorted(glob.glob(os.path.join(SRC, "option_*.*"))):
    name = os.path.splitext(os.path.basename(f))[0]
    out = os.path.join(SRC, name)
    os.makedirs(out, exist_ok=True)
    for old in glob.glob(os.path.join(out, "*.png")):
        os.remove(old)
    a = key(Image.open(f))
    solid = a[..., 3] > 8
    lab, n = ndi.label(ndi.binary_dilation(solid, iterations=GAP))
    lab = np.where(solid, lab, 0)
    # small things (letters, dots) on one line merge into one piece
    sls = ndi.find_objects(lab)
    parent = list(range(n + 1))
    def root(i):
        while parent[i] != i:
            i = parent[i]
        return i
    small = [i for i, s in enumerate(sls, 1) if s is not None and s[0].stop - s[0].start < SMALL_H]
    for i in small:
        for j in small:
            if i < j:
                a1, a2 = sls[i - 1], sls[j - 1]
                vov = min(a1[0].stop, a2[0].stop) - max(a1[0].start, a2[0].start)
                hgap = max(a1[1].start, a2[1].start) - min(a1[1].stop, a2[1].stop)
                if vov > 0 and hgap < 30:
                    parent[root(j)] = root(i)
    lab = np.array([root(i) for i in range(n + 1)])[lab]
    objs = []
    for i, sl in enumerate(ndi.find_objects(lab), 1):
        if sl is None:
            continue
        sub = lab[sl] == i
        if sub.sum() < MIN_AREA:
            continue
        h = sub.shape[0]
        cuts = [0]
        if h >= SMALL_H:
            prof = ndi.binary_fill_holes(sub).sum(0)
            neck = prof < 0.75 * prof.max()
            x0 = 0
            while x0 < len(prof):
                if neck[x0]:
                    x1 = x0
                    while x1 < len(prof) and neck[x1]:
                        x1 += 1
                    mid = (x0 + x1) // 2
                    if mid - cuts[-1] >= 0.6 * h and len(prof) - mid >= 0.6 * h and x0 > 0 and x1 < len(prof):
                        cuts.append(mid)
                    x0 = x1
                else:
                    x0 += 1
        cuts.append(sub.shape[1])
        for c0, c1 in zip(cuts, cuts[1:]):
            part = np.zeros_like(sub)
            part[:, c0:c1] = sub[:, c0:c1]
            ys, xs = np.nonzero(part)
            psl = (slice(sl[0].start + ys.min(), sl[0].start + ys.max() + 1), slice(sl[1].start + xs.min(), sl[1].start + xs.max() + 1))
            objs.append((psl[0].start, psl[1].start, psl, part[ys.min():ys.max() + 1, xs.min():xs.max() + 1]))
    # reading order: rows by top (band of 40 px), then left
    objs.sort(key=lambda o: (o[0] // 40, o[1]))
    for k, (y, x, sl, sub) in enumerate(objs, 1):
        piece = a[sl].copy()
        piece[~sub] = 0
        Image.fromarray(piece, "RGBA").save(os.path.join(out, "%02d_x%d_y%d.png" % (k, x, y)))
    print(name, len(objs), "objects")
