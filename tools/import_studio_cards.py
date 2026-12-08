r"""Compile SpellCardStudio designs & assets into optimized Godot runtime files.

Outputs:
  - assets/Puppet/Card/Studio/{frames,desc_bg,arts,titles,letters,numbers,icons,orbs}/
  - data/studio_cards.json

Usage (run with the Studio's own venv Python):
  & <studio>\.venv\Scripts\python.exe tools/import_studio_cards.py
  & <studio>\.venv\Scripts\python.exe tools/import_studio_cards.py --patch-imports

Where the Studio is (first match wins):
  --studio <dir>  >  env SPELL_CARD_STUDIO  >  SpellCardStudio folder next to the game
  >  D:\GitHub Projects\02_studio\SpellCardStudio (Banana's machine)
--out <dir>: write assets + studio_cards.json under <dir> instead of the game (dry run / compare).
"""

from __future__ import annotations

import json
import math
import os
import re
import sys
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple
from urllib.parse import unquote

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

GAME_ROOT = Path(__file__).resolve().parent.parent


def _arg_value(flag: str) -> Optional[str]:
    if flag in sys.argv:
        i = sys.argv.index(flag)
        if i + 1 < len(sys.argv):
            return sys.argv[i + 1]
    return None


def _find_studio_root() -> Path:
    candidates = [
        _arg_value("--studio"),
        os.environ.get("SPELL_CARD_STUDIO"),
        str(GAME_ROOT.parent / "SpellCardStudio"),
        r"D:\GitHub Projects\02_studio\SpellCardStudio",
    ]
    for c in candidates:
        if c and (Path(c) / "backend" / "config.py").is_file():
            return Path(c).resolve()
    sys.exit("SpellCardStudio not found: pass --studio <dir> or set SPELL_CARD_STUDIO")


STUDIO_ROOT = _find_studio_root()
_OUT_BASE = _arg_value("--out")
if _OUT_BASE:
    OUT_ROOT = Path(_OUT_BASE) / "assets" / "Puppet" / "Card" / "Studio"
    DATA_OUT = Path(_OUT_BASE) / "data" / "studio_cards.json"
    DATA_OUT.parent.mkdir(parents=True, exist_ok=True)
else:
    OUT_ROOT = GAME_ROOT / "assets" / "Puppet" / "Card" / "Studio"
    DATA_OUT = GAME_ROOT / "data" / "studio_cards.json"
print("Studio:", STUDIO_ROOT)
print("Output:", OUT_ROOT, "|", DATA_OUT)

sys.path.insert(0, str(STUDIO_ROOT))
from backend.assets_index import build_assets_catalog, measure_frame_metrics  # noqa: E402
from backend.config import UPLOADS_DIR  # noqa: E402
from backend.spells_loader import load_spells  # noqa: E402
from backend.state_store import load_state  # noqa: E402

CARD_W = 750
CARD_H = 1000
ART_WIN = (46, 47, 704, 610)  # x0, y0, x1, y1 in 750x1000 space (w=658, h=563)
ART_OUT_SIZE = (460, 394)
FRAME_OUT_SIZE = (540, 720)
DESC_BG_OUT_SIZE = (384, 196)
TITLE_OUT_H = 84
LETTER_OUT_H = 84
NUMBER_OUT_H = 96
ICON_MAX_DIM = 128
ORB_OUT_SIZE = (160, 160)

DEFAULT_ICON_MAP = {
    "damage": "damage.png",
    "burn": "burn_ignited.png",
    "weakened": "weaken_weakened.png",
    "dodge": "evasion_dodge.png",
    "thorns": "thorns.png",
    "shield": "shield.png",
    "expose": "Icon Expose.png",
    "stun": "stun_stunned.png",
    "might": "power.png",
    "heal": "heal.png",
    "vulnerable": "vulnerable.png",
    "self_hp": "damage.png",
    "self_max_hp": "heal.png",
    "marble": "Icon Infuse.png",
    "charge": "charge.png",
    "durability": "Icon Durability.png",
    "repeatable": "repeatable.png",
    "cooldown": "Icon Cooldown.png",
    "self_replace": "Icon Self-replace.png",
    "ephemeral": "Icon Ephemeral.png",
}

INLINE_CORE_ICONS = ["damage.png", "shield.png", "heal.png"]


def _safe_icon_name(raw_fname: str) -> str:
    stem = Path(raw_fname).stem.lower()
    clean = re.sub(r"[^a-z0-9]+", "_", stem).strip("_")
    return f"{clean}.png"


def _resolve_studio_url_to_path(url: str, wp: Path, up: Path) -> Optional[Path]:
    if not url:
        return None
    clean = url.split("?", 1)[0]
    if clean.startswith("/api/asset/workplace/"):
        rel = unquote(clean[len("/api/asset/workplace/"):])
        p = wp / rel
        return p if p.is_file() else None
    if clean.startswith("/api/asset/uploads/"):
        rel = unquote(clean[len("/api/asset/uploads/"):])
        p = up / rel
        return p if p.is_file() else None
    p = wp / clean
    return p if p.is_file() else None


def _resolve_icon_source(icon_ref: str, wp: Path, up: Path, theme: str = "have") -> Optional[Path]:
    if not icon_ref:
        return None
    if icon_ref.startswith("/api/"):
        return _resolve_studio_url_to_path(icon_ref, wp, up)
    if icon_ref.startswith("uploads/"):
        p = up / icon_ref[len("uploads/"):]
        if p.is_file():
            return p
    fname = Path(icon_ref).name
    fname_low = fname.lower()
    for group in (theme, "v2", "have"):
        gdir = wp / "card_icons" / group
        if not gdir.is_dir():
            continue
        direct = gdir / fname
        if direct.is_file():
            return direct
        for cand in gdir.glob("*.png"):
            if cand.name.lower() == fname_low:
                return cand
    direct = wp / icon_ref
    return direct if direct.is_file() else None


def _deep_merge(base: Dict[str, Any], ov: Dict[str, Any]) -> Dict[str, Any]:
    out = json.loads(json.dumps(base))
    for k, v in (ov or {}).items():
        if isinstance(v, dict) and isinstance(out.get(k), dict):
            out[k] = _deep_merge(out[k], v)
        else:
            out[k] = v
    return out


def _draw_cover(im: Image.Image, target_w: int, target_h: int, zoom: float = 1.0, ox: float = 0.0, oy: float = 0.0) -> Image.Image:
    iw, ih = im.size
    scale = max(target_w / max(1, iw), target_h / max(1, ih)) * max(0.1, zoom)
    dw = max(1, int(round(iw * scale)))
    dh = max(1, int(round(ih * scale)))
    resized = im.resize((dw, dh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 255))
    px = int(round((target_w - dw) * 0.5 + ox))
    py = int(round((target_h - dh) * 0.5 + oy))
    canvas.alpha_composite(resized, (px, py))
    return canvas


def _apply_radial_vignette(im: Image.Image, strength: float) -> Image.Image:
    if strength <= 0.001:
        return im
    w, h = im.size
    cx, cy = w * 0.5, h * 0.5
    r0 = w * 0.15
    r1 = w * 0.65
    vig = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = vig.load()
    span = max(1.0, r1 - r0)
    for y in range(h):
        dy = y - cy
        for x in range(w):
            dx = x - cx
            dist = math.hypot(dx, dy)
            if dist > r0:
                t = min(1.0, (dist - r0) / span)
                a = int(round(255.0 * strength * t))
                px[x, y] = (0, 0, 0, a)
    out = im.convert("RGBA")
    out.alpha_composite(vig)
    return out


def _parse_marble_cards_c(gd_path: Path) -> Dict[str, Dict[str, Any]]:
    """Parse MarbleCards.C levels directly from scripts/marbles/marble_cards.gd."""
    txt = gd_path.read_text(encoding="utf-8")
    m = re.search(r"const C := \{(.*?)\n\}", txt, re.S)
    if not m:
        return {}
    body = m.group(1)
    out: Dict[str, Dict[str, Any]] = {}
    for line in body.splitlines():
        s = line.strip()
        if not s or s.startswith("#"):
            continue
        # Strip inline GDScript comments outside quotes
        code_part = s.split("  #", 1)[0].rstrip(",")
        km = re.match(r'^"([a-z0-9_]+)":\s*(\{.*\})$', code_part)
        if not km:
            continue
        cid = km.group(1)
        val_str = km.group(2)
        val_str = re.sub(r"\bINF\b", "99", val_str)
        val_str = re.sub(r"\btrue\b", "true", val_str)
        val_str = re.sub(r"\bfalse\b", "false", val_str)
        try:
            out[cid] = json.loads(val_str)
        except Exception as exc:
            print(f"[WARN] Failed parsing MarbleCards.C[{cid}]: {exc}")
    return out


def _load_hp_spell_texts(json_path: Path) -> Dict[str, List[str]]:
    data = json.loads(json_path.read_text(encoding="utf-8"))
    fixed = {
        "lazer beam": "laser_beam",
        "flame of vengance": "flame_of_vengeance",
        "fevor of the first apostle": "fervor_of_the_first_apostle",
        "lugwid's inspiration": "ludwigs_inspiration",
        "knivel's innocent": "knivels_innocence",
        "all-out": "all_out",
        "forgery": "alchemy",
        "cleansing flame": "desperate_drop",
        "hemomancy": "embracing_the_pain",
        "crown of thorns": "flame_of_vengeance",
    }

    def id_of(name: str) -> str:
        low = name.strip().lower()
        if low in fixed:
            return fixed[low]
        s = re.sub(r"[^a-z0-9]+", "_", low.replace("'", "")).strip("_")
        return s

    out: Dict[str, List[str]] = {}
    for item in (data.get("spells", []) + data.get("more_cards", [])):
        nm = str(item.get("name", "")).strip()
        if not nm:
            continue
        sid = str(item.get("id", "")).strip() or id_of(nm)
        # Ensure id matches MarbleCards id_of for renamed cards
        cid = id_of(nm)
        lv = [str(item.get("text", "")).strip()] + [str(u).strip() for u in (item.get("upgrades") or [])]
        out[cid] = lv
        out[sid] = lv
    return out


def _sync_clean_effect_for_level(base_clean: str, l0_text: str, lv_text: str, p0: Dict[str, Any], plv: Dict[str, Any]) -> str:
    if not base_clean:
        # Check if upgrade introduced an "all enemies" clause or special clause not in L0
        if plv.get("all") and not p0.get("all"):
            return "All enemies."
        return ""
    res = base_clean
    # Update x / y / d / shield / heal / burn / self / sweak / svuln / sburn numbers inside cleanEffect
    for key in ("x", "y", "sweak", "svuln", "sburn", "d", "shield", "heal", "burn", "next", "power", "thorns", "dodge"):
        v0 = p0.get(key)
        vlv = plv.get(key)
        if v0 is not None and vlv is not None and v0 != vlv:
            res = re.sub(rf"(?<!\d){re.escape(str(v0))}(?!\d)", str(vlv), res, count=1)
    # Handle self-debuff removal at higher levels (e.g. Alcohol L2 drops Burn; Cold Feet L2 drops Vulnerable; Freeze L2 drops self-stun)
    if p0.get("sweak") and not plv.get("sweak"):
        res = re.sub(r"\s*Gain \d+ Weakened\.?", "", res, flags=re.I).strip()
    if p0.get("svuln") and not plv.get("svuln"):
        res = re.sub(r"\s*Gain \d+ Vulnerable\.?", "", res, flags=re.I).strip()
    if p0.get("sburn") and not plv.get("sburn"):
        res = re.sub(r"\s*Gain \d+ Burn\.?", "", res, flags=re.I).strip()
    if p0.get("y") and not plv.get("y") and "Freeze" in l0_text or (p0.get("y") and not plv.get("y") and "stun" in res.lower()):
        res = re.sub(r"\s*Stun yourself[^.]*\.?", "", res, flags=re.I).strip()
    if plv.get("all") and not p0.get("all") and "all enemies" not in res.lower():
        res = (res + " All enemies.").strip()
    # If lv_text has a clear single-number change and base_clean was identical to l0_text, use lv_text directly
    if base_clean.strip().rstrip(".") == l0_text.strip().rstrip(".") and lv_text:
        return lv_text.strip()
    return res.strip()


def _format_slot_value(kind: str, plv: Dict[str, Any], orig_val: str) -> Optional[str]:
    """Compute updated slot value string for a given slot kind and MarbleCards level dict."""
    if kind == "damage":
        if "d" in plv:
            d = int(plv["d"])
            hits = int(plv.get("hits", 1))
            if hits > 1:
                return f"{d}x{hits}"
            return str(d)
        return orig_val
    if kind == "burn":
        if "burn" in plv:
            return f"+{int(plv['burn'])}"
        if "sburn" in plv:
            return f"+{int(plv['sburn'])}"
        return ""
    if kind == "weakened":
        return f"+{int(plv['weak'])}" if "weak" in plv else (f"+{int(plv['sweak'])}" if "sweak" in plv else "")
    if kind == "dodge":
        return f"+{int(plv['dodge'])}" if "dodge" in plv else ""
    if kind == "thorns":
        return f"+{int(plv['thorns'])}" if "thorns" in plv else ""
    if kind == "shield":
        return f"+{int(plv['shield'])}" if "shield" in plv else orig_val
    if kind == "expose":
        return f"+{int(plv['expose'])}" if "expose" in plv else ""
    if kind == "stun":
        if "stun" in plv:
            return f"+{int(plv['stun'])}"
        return ""
    if kind == "might":
        return f"+{int(plv['power'])}" if "power" in plv else ""
    if kind == "heal":
        return f"+{int(plv['heal'])}" if "heal" in plv else ""
    if kind == "vulnerable":
        if "vuln" in plv:
            return f"+{int(plv['vuln'])}"
        if "svuln" in plv:
            return f"+{int(plv['svuln'])}"
        return ""
    if kind == "self_hp":
        if "self" in plv:
            return f"-{int(plv['self'])}"
        if "lose" in plv:
            return f"-{int(plv['lose'])}"
        return ""
    if kind == "self_max_hp":
        if "x" in plv:
            return f"-{int(plv['x'])}"
        return orig_val
    if kind == "marble":
        return f"+{int(plv['next'])}" if "next" in plv else orig_val
    if kind == "charge":
        return str(int(plv["at"])) if "at" in plv else ""
    if kind == "durability":
        return str(int(plv["dur"])) if "dur" in plv else ""
    if kind == "cooldown":
        return str(int(plv["cd"])) if "cd" in plv else ""
    if kind == "repeatable":
        if "rep" in plv:
            rv = int(plv["rep"])
            return "INF" if rv >= 99 else str(rv)
        return ""
    return orig_val


def _build_levels_for_card(
    spell_id: str,
    l0_slots: List[Dict[str, str]],
    l0_clean: str,
    mc_entry: Optional[Dict[str, Any]],
    hp_texts: List[str],
    icon_registry: Dict[str, str],
) -> List[Dict[str, Any]]:
    """Build [L0, L1, L2] slot + cleanEffect definitions for a card."""
    def clean_slot(s: Dict[str, str]) -> Dict[str, str]:
        if not s or (not s.get("value") and not s.get("icon")):
            return {}
        return {"kind": s.get("kind", ""), "icon": s.get("icon", ""), "value": s.get("value", "")}

    base_slots = [clean_slot(s) for s in l0_slots]
    levels: List[Dict[str, Any]] = [{"slots": base_slots, "cleanEffect": l0_clean}]
    if not mc_entry or "L" not in mc_entry:
        return levels * 3

    l_list: List[Dict[str, Any]] = mc_entry["L"]
    p0 = l_list[0] if l_list else {}
    l0_txt = hp_texts[0] if hp_texts else ""

    for lv_idx in (1, 2):
        plv = l_list[lv_idx] if lv_idx < len(l_list) else p0
        lv_txt = hp_texts[lv_idx] if lv_idx < len(hp_texts) else l0_txt
        new_slots: List[Dict[str, str]] = []
        used_kinds = set()
        for idx, bslot in enumerate(base_slots):
            if not bslot:
                new_slots.append({})
                continue
            kind = bslot.get("kind", "")
            orig_val = bslot.get("value", "")
            # Special case: self_hp vs damage, or self-burn vs burn, or self-stun vs stun
            if idx == 2 and kind == "burn" and "sburn" in p0:
                val = f"+{int(plv['sburn'])}" if "sburn" in plv else ""
            elif idx == 2 and kind == "stun" and "y" in p0:
                val = "+1" if "y" in plv else ""
            elif idx == 2 and kind == "vulnerable" and "svuln" in p0:
                val = f"+{int(plv['svuln'])}" if "svuln" in plv else ""
            elif kind in ("self_replace", "ephemeral"):
                val = orig_val
            else:
                val = _format_slot_value(kind, plv, orig_val)
            if val is None:
                val = orig_val
            if val == "" and kind not in ("self_replace", "ephemeral"):
                new_slots.append({})
            else:
                new_slots.append({"kind": kind, "icon": bslot.get("icon", ""), "value": val})
                used_kinds.add(kind)

        # Check for NEW stats unlocked only at L1/L2 (e.g. Mist L1 adds vuln, Moth to Flame L1 adds burn, Adam's Resolve L1 adds heal, Insight of the Pianist L1 adds rep, Fervor/Flagellum add thorns/power)
        additions = [
            (0, "burn", "burn", lambda v: f"+{int(v)}"),
            (0, "thorns", "thorns", lambda v: f"+{int(v)}"),
            (0, "d", "damage", lambda v: str(int(v))),
            (1, "shield", "shield", lambda v: f"+{int(v)}"),
            (1, "power", "might", lambda v: f"+{int(v)}"),
            (2, "heal", "heal", lambda v: f"+{int(v)}"),
            (2, "vuln", "vulnerable", lambda v: f"+{int(v)}"),
            (3, "rep", "repeatable", lambda v: "INF" if int(v) >= 99 else str(int(v))),
            (3, "dur", "durability", lambda v: str(int(v))),
            (3, "cd", "cooldown", lambda v: str(int(v))),
        ]
        for target_idx, pkey, kind, fmt in additions:
            if pkey in plv and pkey not in p0 and kind not in used_kinds and not new_slots[target_idx]:
                # Only auto-add if the card already uses slot badges (or it's a meta/combat stat added on upgrade)
                if any(new_slots) or target_idx == 3 or spell_id in ("mist", "moth_to_flame", "adams_resolve", "fervor_of_the_first_apostle", "flagellum_of_the_first_apostle", "stick_and_carrot", "carrot_and_stick"):
                    icon_fname = icon_registry.get(kind, "")
                    new_slots[target_idx] = {"kind": kind, "icon": icon_fname, "value": fmt(plv[pkey])}
                    used_kinds.add(kind)

        clean_lv = _sync_clean_effect_for_level(l0_clean, l0_txt, lv_txt, p0, plv)
        # If Stick and Carrot / Carrot and Stick had d=0 or shield=0 at L0 and gained d=3/5 or shield=3/7 at L1/L2
        if spell_id == "stick_and_carrot" and int(plv.get("d", 0)) > 0 and not new_slots[0]:
            new_slots[0] = {"kind": "damage", "icon": icon_registry.get("damage", ""), "value": str(int(plv["d"]))}
        if spell_id == "carrot_and_stick" and int(plv.get("shield", 0)) > 0 and not new_slots[1]:
            new_slots[1] = {"kind": "shield", "icon": icon_registry.get("shield", ""), "value": f"+{int(plv['shield'])}"}
        levels.append({"slots": new_slots, "cleanEffect": clean_lv})

    return levels


def patch_studio_imports() -> None:
    """Patch ONLY assets/Puppet/Card/Studio/**/*.png.import without touching any other files."""
    if not OUT_ROOT.is_dir():
        print("[WARN] Studio output directory missing:", OUT_ROOT)
        return
    updated = 0
    total = 0
    for imp in sorted(OUT_ROOT.rglob("*.png.import")):
        total += 1
        rel = imp.relative_to(OUT_ROOT).as_posix()
        comp = 2 if rel.startswith("arts/") else 0
        txt = imp.read_text(encoding="utf-8", errors="ignore")
        orig = txt
        txt = re.sub(r"(?m)^compress/mode=\d+$", f"compress/mode={comp}", txt)
        txt = re.sub(r"(?m)^mipmaps/generate=(true|false)$", "mipmaps/generate=true", txt)
        txt = re.sub(r"(?m)^process/size_limit=\d+$", "process/size_limit=0", txt)
        if txt != orig:
            imp.write_text(txt, encoding="utf-8", newline="\n")
            updated += 1
    print(f"Patched {updated}/{total} Studio .png.import files in {OUT_ROOT}")


def main() -> None:
    if "--patch-imports" in sys.argv:
        patch_studio_imports()
        return

    state = load_state()
    paths = state["paths"]
    wp = Path(paths["workplace_dir"])
    up = UPLOADS_DIR
    gc = state["globalConfig"]
    card_overrides = state.get("cardOverrides", {})

    spells = load_spells(paths["spells_xlsx"], wp, up)
    assets = build_assets_catalog(wp, paths["fonts_dir"], up)
    mc_map = _parse_marble_cards_c(GAME_ROOT / "scripts" / "marbles" / "marble_cards.gd")
    hp_texts = _load_hp_spell_texts(GAME_ROOT / "data" / "HP_spell_new.json")

    for sub in ("frames", "desc_bg", "arts", "titles", "letters", "numbers", "icons", "orbs"):
        (OUT_ROOT / sub).mkdir(parents=True, exist_ok=True)

    # 1. Export Frames (wood / iron / brass x 1..5) + record frameShiftX
    frame_shift_x: Dict[str, float] = {}
    frame_count = 0
    for family, mat_title in (("wood", "Wood"), ("iron", "Iron"), ("brass", "Brass")):
        for sockets in range(1, 6):
            src = wp / "card_frame_v2" / f"{mat_title}_Frame_{sockets}_v2.png"
            if not src.is_file():
                continue
            meta = measure_frame_metrics(src)
            obbox = tuple(meta["obbox"])
            aw = meta.get("artWindow") or {"x0": 0.075, "x1": 0.925}
            shift = ((float(aw["x0"]) + float(aw["x1"])) * 0.5 - 0.5) * CARD_W
            frame_shift_x[f"{family}_{sockets}"] = round(shift, 2)

            with Image.open(src) as im_raw:
                im = im_raw.convert("RGBA").crop(obbox).resize(FRAME_OUT_SIZE, Image.Resampling.LANCZOS)
                im.save(OUT_ROOT / "frames" / f"frame_{family}_{sockets}.png", format="PNG", optimize=True)
                frame_count += 1
    print(f"Exported {frame_count} frames -> {OUT_ROOT / 'frames'}")

    # 2. Export Description Backgrounds (Offensive / Defensive / Utility)
    desc_bg_map = {
        "offensive": gc.get("descBg", {}).get("Offensive", "Description BG Red.png"),
        "defensive": gc.get("descBg", {}).get("Defensive", "Description BG Blue.png"),
        "utility": gc.get("descBg", {}).get("Utility", "Description BG Grey.png"),
    }
    desc_bright = float(gc.get("descBg", {}).get("brightness", 0.92))
    desc_vig = float(gc.get("descBg", {}).get("vignette", 0.35))
    for key, fname in desc_bg_map.items():
        src = wp / fname
        if not src.is_file():
            continue
        with Image.open(src) as im_raw:
            cov = _draw_cover(im_raw.convert("RGBA"), DESC_BG_OUT_SIZE[0], DESC_BG_OUT_SIZE[1], zoom=1.02)
            cov = ImageEnhance.Brightness(cov).enhance(desc_bright)
            cov = _apply_radial_vignette(cov, desc_vig)
            cov.save(OUT_ROOT / "desc_bg" / f"desc_bg_{key}.png", format="PNG", optimize=True)
    print(f"Exported 3 desc_bg textures -> {OUT_ROOT / 'desc_bg'}")

    # 3. Export Orbs (plain + any + unknown)
    orb_files = [
        "essence_fire_plain.png",
        "essence_water_plain.png",
        "essence_wind_plain.png",
        "essence_any.png",
        "essence_unknown.png",
    ]
    orb_count = 0
    for fn in orb_files:
        src = wp / "orbs" / "out" / fn
        if src.is_file():
            with Image.open(src) as im_raw:
                im = im_raw.convert("RGBA").resize(ORB_OUT_SIZE, Image.Resampling.LANCZOS)
                im.save(OUT_ROOT / "orbs" / fn, format="PNG", optimize=True)
                orb_count += 1
    print(f"Exported {orb_count} plain orbs -> {OUT_ROOT / 'orbs'}")

    # 4. Export Numbers (wood_white) & Letters (wood_white)
    num_dir = wp / "card_numbers" / "wood_white"
    num_count = 0
    if num_dir.is_dir():
        for src in sorted(num_dir.glob("*.png")):
            with Image.open(src) as im_raw:
                im = im_raw.convert("RGBA")
                w, h = im.size
                nw = max(1, int(round(w * (NUMBER_OUT_H / max(1, h)))))
                im.resize((nw, NUMBER_OUT_H), Image.Resampling.LANCZOS).save(
                    OUT_ROOT / "numbers" / src.name, format="PNG", optimize=True
                )
                num_count += 1
    print(f"Exported {num_count} number glyphs -> {OUT_ROOT / 'numbers'}")

    let_dir = wp / "card_letters" / "wood_white"
    let_count = 0
    if let_dir.is_dir():
        for src in sorted(let_dir.glob("*.png")):
            with Image.open(src) as im_raw:
                im = im_raw.convert("RGBA")
                w, h = im.size
                nw = max(1, int(round(w * (LETTER_OUT_H / max(1, h)))))
                im.resize((nw, LETTER_OUT_H), Image.Resampling.LANCZOS).save(
                    OUT_ROOT / "letters" / src.name, format="PNG", optimize=True
                )
                let_count += 1
    print(f"Exported {let_count} letter glyphs -> {OUT_ROOT / 'letters'}")

    # 5. Export Icons (theme="have", fallback="v2")
    icon_theme = str(gc.get("stats", {}).get("iconTheme", "have"))
    exported_icons: Dict[str, str] = {}  # source_ref_lower -> exported filename

    def ensure_icon(icon_ref: str) -> str:
        if not icon_ref:
            return ""
        src = _resolve_icon_source(icon_ref, wp, up, theme=icon_theme)
        if src is None:
            return ""
        safe = _safe_icon_name(src.name)
        if safe not in exported_icons:
            with Image.open(src) as im_raw:
                im = im_raw.convert("RGBA")
                if max(im.size) > ICON_MAX_DIM:
                    im.thumbnail((ICON_MAX_DIM, ICON_MAX_DIM), Image.Resampling.LANCZOS)
                im.save(OUT_ROOT / "icons" / safe, format="PNG", optimize=True)
            exported_icons[safe] = str(src.name)
        return safe

    kind_icon_registry: Dict[str, str] = {}
    for kind, fname in DEFAULT_ICON_MAP.items():
        kind_icon_registry[kind] = ensure_icon(fname)
    for fn in INLINE_CORE_ICONS:
        ensure_icon(fn)

    # 6. Export 99 Titles + 99 Composited Art Windows + Build Metadata
    title_dir = wp / "card_titles" / "wood_white"
    art_w = ART_WIN[2] - ART_WIN[0]
    art_h = ART_WIN[3] - ART_WIN[1]
    art_count = 0
    title_count = 0
    cards_meta: Dict[str, Any] = {}

    for sp in spells:
        sid = sp["id"]
        ov = card_overrides.get(sid, {})
        cfg = _deep_merge(gc, ov)
        rarity = sp.get("rarity", "Common")
        fam = str(cfg.get("frames", {}).get(rarity, {}).get("family", "wood"))
        code = str(sp.get("code", "")).upper()
        sockets = max(1, min(5, len(code) if code else 3))
        shift_x = frame_shift_x.get(f"{fam}_{sockets}", 0.0)

        # Export title plate
        has_title = False
        t_src = title_dir / f"{sid}.png"
        if t_src.is_file():
            with Image.open(t_src) as im_raw:
                im = im_raw.convert("RGBA")
                w, h = im.size
                nw = max(1, int(round(w * (TITLE_OUT_H / max(1, h)))))
                im.resize((nw, TITLE_OUT_H), Image.Resampling.LANCZOS).save(
                    OUT_ROOT / "titles" / f"{sid}.png", format="PNG", optimize=True
                )
            has_title = True
            title_count += 1

        # Composite BG + Art into canonical artWin
        has_art = False
        bg_path = _resolve_studio_url_to_path(sp.get("matchedBg", ""), wp, up)
        art_path = _resolve_studio_url_to_path(sp.get("matchedArt", ""), wp, up)
        if bg_path or art_path:
            canvas = Image.new("RGBA", (CARD_W, CARD_H), (18, 14, 12, 255))
            if bg_path:
                with Image.open(bg_path) as bg_raw:
                    bg_cfg = cfg.get("art", {})
                    bg_cov = _draw_cover(
                        bg_raw.convert("RGBA"),
                        art_w,
                        art_h,
                        zoom=float(bg_cfg.get("bgZoom", 1.0)),
                        ox=float(bg_cfg.get("bgOffsetX", 0.0)),
                        oy=float(bg_cfg.get("bgOffsetY", 0.0)),
                    )
                    bg_cov = ImageEnhance.Brightness(bg_cov).enhance(float(bg_cfg.get("bgBrightness", 0.95)))
                    canvas.alpha_composite(bg_cov, (ART_WIN[0], ART_WIN[1]))

            if art_path:
                with Image.open(art_path) as art_raw:
                    art_im = art_raw.convert("RGBA")
                    bbox = art_im.getbbox()
                    if bbox:
                        art_im = art_im.crop(bbox)
                    a_cfg = cfg.get("art", {})
                    ax = float(a_cfg.get("x", 375.0)) + shift_x
                    ay = float(a_cfg.get("y", 385.0))
                    a_scale = float(a_cfg.get("scale", 0.85))
                    a_rot = float(a_cfg.get("rotation", 0.0))
                    a_shadow = float(a_cfg.get("shadow", 18.0))

                    base_max = min(art_w, art_h) * 0.88
                    ratio = min(base_max / max(1, art_im.width), base_max / max(1, art_im.height)) * a_scale
                    dw = max(1, int(round(art_im.width * ratio)))
                    dh = max(1, int(round(art_im.height * ratio)))
                    art_scaled = art_im.resize((dw, dh), Image.Resampling.LANCZOS)
                    if abs(a_rot) > 0.01:
                        art_scaled = art_scaled.rotate(-a_rot, resample=Image.Resampling.BICUBIC, expand=True)
                        dw, dh = art_scaled.size

                    # Soft drop shadow matching renderer.js (rgba(0,0,0,0.62), blur=shadow, dy=8)
                    if a_shadow > 0.5:
                        pad = int(math.ceil(a_shadow * 2.0)) + 12
                        sh_alpha = Image.new("L", (dw + pad * 2, dh + pad * 2), 0)
                        sh_alpha.paste(art_scaled.getchannel("A"), (pad, pad))
                        sh_alpha = sh_alpha.filter(ImageFilter.GaussianBlur(radius=a_shadow * 0.5))
                        sh_alpha = sh_alpha.point(lambda v: int(v * 0.62))
                        sh_rgba = Image.new("RGBA", sh_alpha.size, (0, 0, 0, 0))
                        sh_rgba.putalpha(sh_alpha)
                        sx = int(round(ax - dw * 0.5)) - pad
                        sy = int(round(ay - dh * 0.5)) - pad + 8
                        canvas.alpha_composite(sh_rgba, (sx, sy))

                    px = int(round(ax - dw * 0.5))
                    py = int(round(ay - dh * 0.5))
                    canvas.alpha_composite(art_scaled, (px, py))

            cropped = canvas.crop(ART_WIN).convert("RGB").resize(ART_OUT_SIZE, Image.Resampling.LANCZOS)
            cropped.save(OUT_ROOT / "arts" / f"{sid}.png", format="PNG", optimize=True)
            has_art = True
            art_count += 1

        # Resolve L0 slots + icons
        l0_slots: List[Dict[str, str]] = []
        for idx, skey in enumerate(("slot1Stat", "slot2Stat", "slot3Stat", "slot4Stat")):
            st_dict = sp.get(skey) or {}
            s_ov = cfg.get("stats", {}).get(f"slot{idx + 1}", {})
            icon_ref = s_ov.get("customIcon") or st_dict.get("icon") or ""
            val = str(st_dict.get("value") or "").strip()
            kind = str(st_dict.get("kind") or "").strip()
            icon_file = ensure_icon(icon_ref) if icon_ref else ""
            if val or icon_file:
                l0_slots.append({"kind": kind, "icon": icon_file, "value": val})
            else:
                l0_slots.append({})

        l0_clean = str(sp.get("cleanEffect") or "").strip()
        levels = _build_levels_for_card(sid, l0_slots, l0_clean, mc_map.get(sid), hp_texts.get(sid, []), kind_icon_registry)

        # Normalize spark's stale name.y=605 to 633 so SPARK sits centered inside the wooden name bar
        name_y = float(cfg.get("name", {}).get("y", 633.0))
        if sid == "spark" and name_y < 625.0:
            name_y = 633.0

        cards_meta[sid] = {
            "name": sp["name"],
            "category": sp.get("category", "Utility"),
            "rarity": rarity,
            "code": code,
            "hasArt": has_art,
            "hasTitle": has_title,
            "orbs": {
                "x": float(cfg.get("orbs", {}).get("x", 375.0)),
                "y": float(cfg.get("orbs", {}).get("y", 51.0)),
                "size": float(cfg.get("orbs", {}).get("size", 68.0)),
                "gap": float(cfg.get("orbs", {}).get("gap", 6.0)),
            },
            "nameLayout": {
                "x": float(cfg.get("name", {}).get("x", 375.0)),
                "y": name_y,
                "center": bool(cfg.get("name", {}).get("center", True)),
            },
            "levels": levels,
        }

    # Add ghost_of_the_well (added in commit 066bc54, not yet in spells_4slots.xlsx)
    if "ghost_of_the_well" not in cards_meta and "ghost_of_the_well" in mc_map:
        heal_icon = kind_icon_registry.get("heal", ensure_icon("heal.png"))
        cards_meta["ghost_of_the_well"] = {
            "name": "Ghost of the Well",
            "category": "Defensive",
            "rarity": "Unique",
            "code": "WA",
            "hasArt": False,
            "hasTitle": False,
            "orbs": {"x": 375.0, "y": 49.0, "size": 68.0, "gap": 13.0},
            "nameLayout": {"x": 375.0, "y": 633.0, "center": True},
            "levels": [
                {"slots": [{}, {}, {"kind": "heal", "icon": heal_icon, "value": "+3"}, {}], "cleanEffect": "Gain 3 Weakened."},
                {"slots": [{}, {}, {"kind": "heal", "icon": heal_icon, "value": "+5"}, {}], "cleanEffect": "Gain 2 Weakened."},
                {"slots": [{}, {}, {"kind": "heal", "icon": heal_icon, "value": "+7"}, {}], "cleanEffect": ""},
            ],
        }

    manifest = {
        "version": 1,
        "canvas": [CARD_W, CARD_H],
        "artWin": [ART_WIN[0], ART_WIN[1], art_w, art_h],
        "descCenter": [135, 686, 480, 244],
        "tubeLeft": [68, 688, 48, 242],
        "tubeRight": [634, 688, 48, 242],
        "frameShiftX": frame_shift_x,
        "socketDefaults": {
            "1": [375.0, 50.0, 68.0, 6.0],
            "2": [375.0, 49.0, 68.0, 13.0],
            "3": [375.0, 51.0, 68.0, 13.0],
            "4": [375.0, 51.0, 68.0, 6.0],
            "5": [375.0, 51.0, 68.0, 6.0],
        },
        "kindIcons": kind_icon_registry,
        "global": {
            "name": {
                "x": 375.0,
                "y": 633.0,
                "maxWidth": float(gc.get("name", {}).get("maxWidth", 590.0)),
                "fontSize": float(gc.get("name", {}).get("fontSize", 36.0)),
                "minFontSize": float(gc.get("name", {}).get("minFontSize", 20.0)),
                "letterGap": float(gc.get("name", {}).get("letterGap", -2.0)),
            },
            "description": {
                "x": 375.0,
                "y": 803.0,
                "width": 452.0,
                "height": 116.0,
                "fontSize": 26.0,
                "minFontSize": 16.0,
                "color": str(gc.get("description", {}).get("color", "#F6F1E6")),
                "strokeColor": str(gc.get("description", {}).get("strokeColor", "#14100d")),
            },
            "stats": {
                "numberGap": float(gc.get("stats", {}).get("numberGap", -2.0)),
                "slot1": gc.get("stats", {}).get("slot1", {"x": 202, "y": 728, "iconSize": 62, "fontSize": 52, "gap": 6}),
                "slot2": gc.get("stats", {}).get("slot2", {"x": 368, "y": 726, "iconSize": 62, "fontSize": 52, "gap": 6}),
                "slot3": gc.get("stats", {}).get("slot3", {"x": 539, "y": 727, "iconSize": 62, "fontSize": 52, "gap": 6}),
                "slot4": gc.get("stats", {}).get("slot4", {"x": 195, "y": 887, "iconSize": 62, "fontSize": 52, "gap": 6}),
            },
        },
        "cards": cards_meta,
    }

    DATA_OUT.write_text(json.dumps(manifest, indent="\t", ensure_ascii=False) + "\n", encoding="utf-8")
    total_mb = sum(p.stat().st_size for p in OUT_ROOT.rglob("*.png")) / (1024 * 1024)
    print(
        f"DONE: {art_count} arts, {title_count} titles, {len(exported_icons)} icons, "
        f"{len(cards_meta)} cards in {DATA_OUT} | Total PNG size: {total_mb:.1f} MB"
    )


if __name__ == "__main__":
    main()
