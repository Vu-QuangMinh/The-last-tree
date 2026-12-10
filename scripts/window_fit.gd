class_name WindowFit
extends RefCounted
## Fits the game window to the screen it is on (2026-12-05): the game always draws at its 1920x1080
## design size and is scaled to the window (project.godot: stretch canvas_items, aspect keep), so only
## the window itself has to fit the screen. Settings (SaveManager): "display_mode" = "fullscreen" or
## "windowed", "window_size" = [w, h] (missing = the recommended size for the screen).
## Fullscreen is borderless at the screen's own resolution; the window sizes are for windowed mode.

const MODE_KEY := "display_mode"
const SIZE_KEY := "window_size"
const FULLSCREEN := "fullscreen"
const WINDOWED := "windowed"
## 16:9 window sizes offered in Settings (only those that fit the current screen are listed).
const SIZES: Array[Vector2i] = [
	Vector2i(960, 540), Vector2i(1024, 576), Vector2i(1280, 720), Vector2i(1366, 768),
	Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3200, 1800),
	Vector2i(3840, 2160),
]
const TITLE_BAR := 40  # (room left for the window's title bar and border)
const RECOMMEND_SHARE := 0.85  # the recommended window takes at most this share of the usable area
const MIN_SIZE := Vector2i(640, 360)


## Display settings only mean something in a real desktop window: not the web build, not a headless test,
## and not the editor's Game tab (there the editor sizes the embedded window; resizing it ourselves crops the game).
static func supported() -> bool:
	return not OS.has_feature("web") and DisplayServer.get_name() != "headless" and not Engine.is_embedded_in_editor()


static func screen() -> int:
	return DisplayServer.window_get_current_screen()


## The screen's area without the taskbar, in physical pixels.
static func usable(s: int = -1) -> Rect2i:
	return DisplayServer.screen_get_usable_rect(screen() if s < 0 else s)


## The screen's scale: the OS scale where Godot reports one (macOS, Wayland), else the DPI over 96 (Windows "150%" -> 1.5).
static func scale(s: int = -1) -> float:
	var i := screen() if s < 0 else s
	var sc := DisplayServer.screen_get_scale(i)
	if is_equal_approx(sc, 1.0):
		var dpi := DisplayServer.screen_get_dpi(i)
		if dpi > 0:
			sc = maxf(1.0, dpi / 96.0)
	return sc


## Does a window of this size (plus its title bar) fit inside the usable area?
static func fits(sz: Vector2i, area: Rect2i) -> bool:
	return sz.x <= area.size.x and sz.y + TITLE_BAR <= area.size.y


## The window sizes that fit the screen, smallest first. Never empty: on a tiny screen it is the largest 16:9 that fits.
static func sizes_for(area: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for sz in SIZES:
		if fits(sz, area):
			out.append(sz)
	if out.is_empty():
		out.append(largest_16_9(area.size - Vector2i(0, TITLE_BAR)))
	return out


static func largest_16_9(room: Vector2i) -> Vector2i:
	var w := mini(room.x, int(room.y * 16.0 / 9.0))
	return Vector2i(maxi(w, MIN_SIZE.x), maxi(int(w * 9.0 / 16.0), MIN_SIZE.y))


## The biggest listed size that leaves some of the screen free (RECOMMEND_SHARE), else the smallest that fits.
static func recommended(area: Rect2i) -> Vector2i:
	var all := sizes_for(area)
	var best := all[0]
	for sz in all:
		if sz.x <= area.size.x * RECOMMEND_SHARE and sz.y <= area.size.y * RECOMMEND_SHARE:
			best = sz
	return best


static func mode_setting() -> String:
	return String(SaveManager.setting(MODE_KEY, FULLSCREEN))


## The saved window size if it still fits this screen (a size saved on a bigger screen is ignored), else the recommended one.
static func window_size_for(area: Rect2i) -> Vector2i:
	var saved = SaveManager.setting(SIZE_KEY, null)
	if saved is Array and (saved as Array).size() == 2:
		var sz := Vector2i(int(saved[0]), int(saved[1]))
		if sz.x >= MIN_SIZE.x and sz.y >= MIN_SIZE.y and fits(sz, area):
			return sz
	return recommended(area)


## Puts the window in the saved mode on the screen it is on now. The windowed size is set even before
## going fullscreen, so leaving fullscreen (F11) never brings back a window bigger than the screen.
static func apply() -> void:
	if not supported():
		return
	DisplayServer.window_set_min_size(MIN_SIZE)
	if mode_setting() == WINDOWED:
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		place_windowed()
	else:
		if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
			place_windowed()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


## A slow start (>5 s without a frame) makes Windows swap in a "Not Responding" ghost; when the game
## wakes up, Windows puts the window back where it first opened, as a misplaced window. Re-fit it.
static func reassert() -> void:
	if supported() and mode_setting() == FULLSCREEN and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		apply()


## Sizes the (windowed) window for its screen and centres it in the usable area.
static func place_windowed() -> void:
	var area := usable()
	var sz := window_size_for(area)
	DisplayServer.window_set_size(sz)
	var room := area.size - sz - Vector2i(0, TITLE_BAR)
	DisplayServer.window_set_position(area.position + Vector2i(maxi(room.x / 2, 0), TITLE_BAR + maxi(room.y / 2, 0)))


static func set_mode(mode: String) -> void:
	SaveManager.set_setting(MODE_KEY, mode)
	apply()


## F11: fullscreen <-> windowed, saved like the Settings choice.
static func toggle() -> void:
	if not supported():
		return  # (in the editor's Game tab, use its own full screen button)
	set_mode(WINDOWED if mode_setting() == FULLSCREEN else FULLSCREEN)


static func set_window_size(sz: Vector2i) -> void:
	SaveManager.set_setting(SIZE_KEY, [sz.x, sz.y])
	apply()


## Moves the game to another screen (Settings, when there is more than one) and fits it there.
static func move_to_screen(s: int) -> void:
	if not supported() or s < 0 or s >= DisplayServer.get_screen_count():
		return
	var full := DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED
	if full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_current_screen(s)
	apply()


## "2560 x 1440, 150%" for a screen.
static func describe(s: int) -> String:
	var r := DisplayServer.screen_get_size(s)
	return "%d x %d, %d%%" % [r.x, r.y, roundi(scale(s) * 100)]
