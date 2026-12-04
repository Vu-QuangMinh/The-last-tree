class_name PuppetLayout
extends RefCounted
## From tools/export_puppet_hud.py, since moved by hand to page 2 of Chant UI for puppet.pdf (BAG_AT, MACHINE_SHIFT): do not rerun the exporter over it.
## Puppet Stage theme. Absolute positions are px of the 1920 x 1080 screen; the Essence and the machine are relative to the Bag strip's top-left.

const FRAME_CHANT := Vector2(858.0, 90.0)
const FRAME_BAG := Vector2(858.0, 90.0)
const BAG_AT := Vector2(742.6, 967.0)  # the Bag strip's top-left on the screen (page 2 of Chant UI for puppet.pdf)
const MACHINE_SHIFT := Vector2(-25.8, -2.3)  # page 2 has the machine this far from where Slot_machine.pdf has it (SlotMachine.local adds it)
const CHANT_AT := Vector2(0.0, -92.0)  # the Chant strip's top-left, from the Bag strip's
const CAP := Vector2(62, 62)  # 3-slice margins of the two long strips (pt)
const RING_X0 := 18.1  # chant strip: left edge of the first ring (the ring pictures are 86.5 pt boxes with the ring in the middle)
const RING_STEP := 60.1
const RING_CY := 44.7  # chant strip: the rings' centre row
const BTN_CHANT := Rect2(683.6, 17.8, 92.5, 52.5)  # (Clear first, then Chant, then Pass: the user 2026-12-03)  # chant strip: the buttons
const BTN_CLEAR := Rect2(620.8, 29.0, 52.8, 30.0)
const BTN_PASS := Rect2(784.8, 29.0, 52.8, 30.0)
const REST_X := 18.1  # bag strip: left edge of the leftmost resting Essence
const AXIS_Y := 45.0  # the row the Essence roll along
const REST_STEP := 60.1
const REST_END := 643.8  # the resting Essence end before this x (the Pipe's left end)
const PIPE_LEFT := 639.8  # where the Pipe (the tube out of the machine) starts, from the Bag strip's left

# the left part of the HUD, absolute
const HP_BAR := Rect2(70.0, 878.0, 342.0, 34.0)
const HEART_AT := Vector2(72.0, 923.0)  # top-left of the heart (28 px)
const HP_TEXT_AT := Vector2(126.0, 924.0)  # top-left of the "HP 37 / 50" text
const SHIELD_AT := Vector2(246.0, 923.0)  # top-left of the shield picture (28 px)
const SHIELD_TEXT_AT := Vector2(288.0, 924.0)
const MENU := Rect2(59.0, 1000.0, 131.0, 46.0)
const BOTTLES := Rect2(468.7, 875.0, 279.0, 87.0)  # the bottles' frame; the bottles are 52 px squares side by side, 8 px in
const ARTIFACTS := Rect2(213.5, 970.6, 534.0, 87.0)  # the artifacts' frame: ten slots
const ART_X0 := 14.0  # first artifact slot: x from the frame's left
const ART_STEP := 50.5
const ART_PX := 48.0
