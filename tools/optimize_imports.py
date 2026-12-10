"""Optimize Godot .png.import files for VRAM & rendering speed without resizing source PNGs on disk.

Rules:
- All runtime PNGs: mipmaps/generate=true (matches default_texture_filter=2 in project.godot).
- Large non-UI sprites (Enemies, Events): compress/mode=2 (VRAM Compressed BPTC/S3TC).
- Stage and Map art: lossless, full size.
- Resolution-independent sprites (safe to cap in imported .ctex):
    * assets/Puppet/Icon/** and assets/New/Icon/**: process/size_limit=256
    * assets/Puppet/Enemies/Act*/*.png (top-level non-rig single cutouts): process/size_limit=1024
    * assets/Puppet/Events/*.png: process/size_limit=1024
- 9-slice UI frames, pixel-mapped Merchant Cart, Campfire/Apothecary layers, and *_rig/ parts keep
  process/size_limit=0 (exact pixel dimensions preserved).

Run after adding art: python tools/optimize_imports.py && Godot.exe --headless --path . --editor --quit
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "assets")


def prune_orphans() -> None:
    imp_dir = os.path.join(ROOT, ".godot", "imported")
    if not os.path.isdir(imp_dir):
        return
    keep = set()
    rx = re.compile(r'res://\.godot/imported/([^"\'\s]+)')
    for dp, dns, fns in os.walk(ASSETS):
        dns[:] = [d for d in dns if d != "Workplace"]
        if os.path.exists(os.path.join(dp, ".gdignore")):
            dns.clear()
            continue
        for fn in fns:
            if fn.endswith(".import"):
                txt = open(os.path.join(dp, fn), "r", encoding="utf-8", errors="ignore").read()
                keep.update(rx.findall(txt))
    removed = 0
    freed = 0
    kept = 0
    kept_bytes = 0
    for fn in os.listdir(imp_dir):
        p = os.path.join(imp_dir, fn)
        if not os.path.isfile(p):
            continue
        sz = os.path.getsize(p)
        if fn in keep:
            kept += 1
            kept_bytes += sz
        else:
            os.remove(p)
            removed += 1
            freed += sz
    print(f"Pruned {removed} orphaned .godot/imported files ({freed / 1048576:.1f} MB freed); remaining: {kept} files ({kept_bytes / 1048576:.1f} MB)")


def classify(rel_png: str):
    """Return (compress_mode, size_limit, mipmaps) for a runtime PNG path (forward slashes)."""
    parts = rel_png.split("/")
    # Icons drawn at 40-72px via EXPAND_IGNORE_SIZE
    if len(parts) >= 3 and parts[2] == "Icon":
        return (2, 256, True)
    # Top-level single-cutout Enemies (e.g. assets/Puppet/Enemies/Act1/winter_wyvern.png) — NOT rig subfolders
    if len(parts) == 5 and parts[1] == "Puppet" and parts[2] == "Enemies" and parts[3].startswith("Act"):
        return (2, 1024, True)
    # Event props drawn by aspect ratio
    if len(parts) >= 3 and parts[1] == "Puppet" and parts[2] == "Events":
        return (2, 1024, True)
    # Stage and map art fill the screen: lossless and full size (VRAM compression and size caps made them blurry)
    if len(parts) >= 3 and parts[2] in ("Stage", "Map"):
        return (0, 0, True)
    # Rig parts / other Enemy subfolders: keep exact size, enable mipmaps
    if len(parts) >= 3 and parts[2] == "Enemies":
        return (2, 0, True)
    # Orbs are full-size art drawn at 40-140px
    if "/Card/Studio/orbs/" in rel_png:
        return (0, 512, True)
    # UI, Card, Fx: lossless (sharp text/thin 9-slice rims), mipmaps on
    return (0, 0, True)


def patch_import(path: str, comp: int, limit: int, mips: bool) -> bool:
    txt = open(path, "r", encoding="utf-8", errors="ignore").read()
    orig = txt
    txt = re.sub(r"(?m)^compress/mode=\d+$", f"compress/mode={comp}", txt)
    txt = re.sub(r"(?m)^mipmaps/generate=(true|false)$", f"mipmaps/generate={'true' if mips else 'false'}", txt)
    txt = re.sub(r"(?m)^process/size_limit=\d+$", f"process/size_limit={limit}", txt)
    if txt != orig:
        with open(path, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(txt)
        return True
    return False


def main() -> None:
    changed = 0
    total = 0
    vram_comp = 0
    capped = 0
    for dp, dns, fns in os.walk(ASSETS):
        # Skip ignored / source folders
        dns[:] = [d for d in dns if d not in ("_Source", "_old", "_Archive", "Workplace", "_Candidates", "_Backup", "_Refs", "_Redo")]
        if os.path.exists(os.path.join(dp, ".gdignore")):
            dns.clear()
            continue
        for fn in fns:
            if not fn.endswith(".png.import"):
                continue
            full = os.path.join(dp, fn)
            rel_png = os.path.relpath(full[:-7], ROOT).replace("\\", "/")
            comp, limit, mips = classify(rel_png)
            total += 1
            if comp == 2:
                vram_comp += 1
            if limit > 0:
                capped += 1
            if patch_import(full, comp, limit, mips):
                changed += 1
    print(f"Scanned {total} runtime .png.import files: updated {changed} (VRAM compressed: {vram_comp}, size-capped: {capped}, mipmaps: {total})")
    if "--prune" in sys.argv:
        prune_orphans()


if __name__ == "__main__":
    main()
