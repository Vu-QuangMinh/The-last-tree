r"""Compile SpellCardStudio designs, assets & 3-level gameplay balance into Behind The Curtain.

Delegates directly to SpellCardStudio's shared `backend.game_sync` module so CLI builds
and the in-app "Sync to Game" button share one single source of truth.

Outputs:
  - assets/Puppet/Card/Studio/{frames,desc_bg,arts,titles,letters,numbers,icons,orbs}/
  - data/studio_cards.json
  - data/spell_balance.json

Usage:
  & "D:\GitHub Projects\02_studio\SpellCardStudio\.venv\Scripts\python.exe" tools/import_studio_cards.py
  & "D:\GitHub Projects\02_studio\SpellCardStudio\.venv\Scripts\python.exe" tools/import_studio_cards.py --force
  & "D:\GitHub Projects\02_studio\SpellCardStudio\.venv\Scripts\python.exe" tools/import_studio_cards.py --patch-imports
"""

from __future__ import annotations

import sys
from pathlib import Path

GAME_ROOT = Path(__file__).resolve().parent.parent
STUDIO_ROOT = Path(r"D:\GitHub Projects\02_studio\SpellCardStudio")
if str(STUDIO_ROOT) not in sys.path:
    sys.path.insert(0, str(STUDIO_ROOT))

from backend.game_sync import patch_studio_imports, sync_studio_to_game  # noqa: E402


def main() -> None:
    if "--patch-imports" in sys.argv:
        updated, total = patch_studio_imports(GAME_ROOT / "assets" / "Puppet" / "Card" / "Studio")
        print(f"Patched {updated}/{total} Studio .png.import files")
        return

    force = "--force" in sys.argv
    res = sync_studio_to_game(force_all=force)
    print(
        f"DONE: {res['cardsCount']} cards ({res['balanceCardsCount']} gameplay defs, "
        f"{res['editedCount']} edited), rebaked {res['rebakedArts']} arts + {res['rebakedOther']} assets "
        f"in {res['elapsedMs']} ms -> {res['studioCardsPath']} & {res['spellBalancePath']}"
    )


if __name__ == "__main__":
    main()
