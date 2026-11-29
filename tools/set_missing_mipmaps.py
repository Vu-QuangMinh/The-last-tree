"""Mipmaps on in the .import files of the full-size pictures made by tools/make_missing_assets.py (drawn at 32-150 px from 1000+ px pictures: aliases without mipmaps).
Run after Godot --headless --editor --quit has imported them, then run that once more."""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asset_paths as AP
import make_missing_assets as M

n = 0
for g in M.GROUPS.values():
    for o in M.objects(g):
        f = os.path.join(AP.PUPPET, *g["dest"], g["file"](o["name"][len(g["prefix"]):])) + ".import"
        if os.path.exists(f):
            s = open(f, encoding="utf-8").read()
            if "mipmaps/generate=false" in s:
                open(f, "w", encoding="utf-8").write(s.replace("mipmaps/generate=false", "mipmaps/generate=true"))
                n += 1
print(n, "import files changed")
