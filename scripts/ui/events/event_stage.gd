class_name EventStage
extends Control
## A "?" event played on the Puppet Stage (docs: the events sheet). The event's story sits in a panel at the bottom, and its props stand on the
## floor, behind the stage's valance: the ones tied to an option light up under the mouse (all the props of one option together), say what they do in
## a little tag, and a click chooses that option. Options that have no prop (and every option of an event with no art for it yet) are plain buttons
## under the story. The choice itself is made by the caller (`picked` carries the option's index); the page after it (a "next" page, or the same
## choices again) is a new EventStage with `again` set, so its props do not walk on a second time.
## A layout entry: props [{img, x (fraction of the width), h (px), opt (label of the option it stands for), label (the tag, if not the option's
## own words), from (left / right / top), dy (px, + = nearer), always (tag stays up), fly, tag}], btns [{opt, x, y}] (an option as a button beside the
## props), night (alpha of the night shade: the sun goes, the moon comes), spot (the picture that gets a light behind it), forest (a number of cacti,
## see _make_forest, moved about after every choice), no_hud (the player's HUD stays down), center (the items and buttons stand in the middle of the
## screen), (a prop with slow: it rolls in from the right over that many seconds, with voice_in and sfx_in playing, and says voice_arrive when it stops; the items wait for it), result_on_stage (what an option did is told in the hint panel, on this same stage, with a Continue button: see show_result), flame (an item card burns while the mouse is on it), item_sfx (played when one is chosen), outro {option index: scroll_fly / lift / shell_fall}.

signal picked(i: int)
signal traded(id: String)  # the Recycler: one of the three he gave back was chosen
signal fuse_cancelled  # (An Abandoned Camp: Back was pressed while picking the two spells)
signal continued  # the result is read and Continue is pressed (see show_result)
signal item_picked(opt: int, ids: Array)  # an item shown on the stage was chosen for option `opt` (as many ids as the option needs)

const FEET_DY := 35.0
const WORLD_Z := 20  # (the props stand on the stage: under the ceiling's valance, over the stage's own pieces)
const CACTI := {"event_cactus_1": 330.0, "event_cactus_2": 170.0, "event_cactus_3": 380.0, "event_cactus_4": 210.0, "event_cactus_5": 420.0}
const NOTE := "Take the spell in the box, and drop one of yours in"
const LAYOUTS := {
	"note_to_self": {"no_hud": true, "offer_on_stage": true, "offer_keep_props": true, "item_tags": {NOTE: "Drop this spell in the box"}, "props": [
			{"img": "event_note_box", "x": 0.47, "h": 220.0, "tag": "box", "opt": NOTE},  # (the box: the user 2026-12-06; until its picture exists, the old tray and scroll)
			{"img": "event_tray", "x": 0.47, "h": 96.0, "from": "top", "opt": NOTE, "unless": "event_note_box"},
			{"img": "event_scroll", "x": 0.47, "h": 64.0, "dy": -50.0, "from": "top", "delay": 0.35, "tag": "scroll", "opt": NOTE, "unless": "event_note_box"}],
		"outro": {0: "scroll_fly", 1: "lift"}},
	"farmer_farm": {"wheat": true, "props": [{"img": "event_farmer", "x": 0.34, "h": 330.0, "from": "left"}]},  # (wheat: the whole field, as in his minigame)
	"cactus_maze": {"props": [], "forest": 20, "night": 0.62, "no_hud": true, "center": true, "result_on_stage": true,
		"result_how": {"Force your way": "shatter", "Follow the voice": "whisper"}},  # (casting a spell: no burning, the maze stays)
	"shrinking_pond": {"no_hud": true, "center": true, "result_on_stage": true, "result_how": {"Give it a spell": "pond_give"}, "item_tags": {"Give it a spell": "Give it a spell"},
		"props": [{"img": "event_pond_dry", "role": "pond", "x": 0.45, "h": 210.0, "from": "right", "opt": "Give it a spell"},
			{"img": "event_water_wisp", "role": "wisp", "x": 0.45, "h": 95.0, "dy": -34.0, "from": "right", "bob": true, "opt": "Give it a spell"}]},
	"church_of_aole": {"props": [{"img": "event_church", "x": 0.5, "h": 530.0, "dy": -20.0, "from": "right"},
			{"img": "event_priest", "x": 0.455, "h": 187.0, "dy": -18.0, "from": "left", "opt": "Stay awhile and listen"}], "sky": true, "no_hud": true},
	"flying_turtle": {"result_how": {"Help him": "turtle_help"}, "spotlight": "turtle", "no_hud": true, "center": true, "result_on_stage": true, "props": [{"img": "enemy:winged_tortoise_fallen", "role": "turtle", "x": 0.45, "h": 200.0, "from": "top", "wriggle": true, "opt": "Help him"}]},
	"turtle_falls": {"props": [], "center": true, "result_on_stage": true, "outro": {0: "shell_fall"}},
	"mystery_shack": {"offer_on_stage": true, "offer_keep_props": true, "items_center_x": true, "result_on_stage": true, "result_artifact": true, "item_tags": {"Give each of them a new toy, so they don't have to fight (give 2 artifacts)": "Give each a new toy"},
		"result_how": {"Side with the boy": "boy_wins", "Side with the girl": "girl_wins", "Give each": "toys"},
		"props": [{"img": "event_shed", "x": 0.5, "h": 430.0, "from": "top", "opt": "Give each of them a new toy, so they don't have to fight (give 2 artifacts)", "label": "Give each a new toy"},
			{"img": "event_boy", "role": "boy", "x": 0.34, "h": 260.0, "from": "left", "opt": "Side with the boy"},
			{"img": "event_girl", "role": "girl", "x": 0.66, "h": 260.0, "from": "right", "opt": "Side with the girl"}]},
	"wax_witch": {"voice_open": "witch_blood", "voice_next": true, "offer_grid": true, "center": true, "offer_on_stage": true, "offer_keep_props": true, "result_on_stage": true, "props": [{"img": "event_witch", "x": 0.5, "h": 530.0, "from": "top", "opt": "Give two drops of blood"},
			{"img": "event_cauldron", "x": 0.385, "h": 180.0, "dy": 10.0, "from": "left", "opt": "Give one drop of blood"}], "night": 0.62},
	"recycler": {"no_hud": true, "items_center_x": true, "item_tags": {"Give him a spell": "Trade this?", "Give him an artifact": "Trade this?", "Give him a bottle": "Trade this?", "Give him a ticket": "Trade this?"}, "props": [{"img": "event_recycler_happy", "role": "recycler", "x": 0.45, "h": 510.0, "from": "right", "slow": 5.0, "voice_in": "recycler_reuse", "sfx_in": "shop_cart_roll", "voice_arrive": "recycler_trade"}]},
	"overgrown_vine": {"center": true, "cards_dy": -80.0, "result_on_stage": true, "item_tags": {"Cast a spell to help the tree": "Cast this spell to help the tree"}, "props": [{"img": "event_vine_tree", "role": "tree", "x": 0.42, "h": 530.0, "from": "left"}]},
	"broken_bridge": {"night": 0.62, "result_on_stage": true, "props": [{"img": "event_bridge_stream", "role": "bridge", "x": 0.5, "h": 760.0, "floor_edge": true, "from": "top", "opt": "Jump over it"}]},
	# ---- the older "?" events (batch 2, 2026-11-01): the sheet is docs/events_batch2_plan.csv
	"well": {"night": 0.35, "center": true, "result_on_stage": true,  # (no whisper voice or floating words: the user 2026-12-05)
		"result_how": {"Drop 2 coins": "well_toss", "Drink from": "well_drink", "Jump in": "well_jump"},
		"props": [{"img": "event_well", "role": "well", "x": 0.43, "h": 400.0, "from": "top", "opt": "Jump in"}]},
	"lost_sprite": {"voice_open": "sprite_help_me", "no_hud": true, "center": true, "result_on_stage": true, "result_how": {"Help her": "sprite_help", "Refuse": "sprite_sad"},
		"props": [{"img": "event_fairy", "role": "sprite", "x": 0.463, "h": 60.0, "from": "right"},
			{"img": "event_flower", "x": 0.47, "h": 170.0, "from": "right"}]},
	"mushroom_ring": {"night": 0.5, "center": true, "result_on_stage": true, "glow": {"event_mushroom_ring": [0.55, 1.0, 0.75]},
		"result_how": {"Eat a mushroom": "mush"},
		"props": [{"img": "event_mushroom_ring", "role": "ring", "x": 0.43, "h": 250.0, "from": "top", "opt": "Eat a mushroom"}]},
	"hollow_stump": {"night": 0.3, "center": true, "result_on_stage": true,
		"result_how": {"Reach in": "reach"},
		"props": [{"img": "event_hollow_stump", "role": "stump", "x": 0.43, "h": 420.0, "from": "top", "opt": "Reach in"}]},
	"bard": {"center": true, "result_on_stage": true, "result_how": {"That is a weird": "bard_angry", "It is beautiful": "bard_song", "Pay 100": "bard_lute"},
		"props": [{"img": "event_bard", "role": "bard", "x": 0.43, "h": 300.0, "from": "top", "opt": "It is beautiful", "alt": {"Actually, I don't have that much": "Actually, I don't have that much"}}]},
	"cursed_shrine": {"night": 0.45, "center": true, "result_on_stage": true,
		"result_how": {"Pry the box": "idol_curse", "Take the coins": "idol_leaves", "Put down": "idol_gift"},
		"props": [{"img": "event_idol_seat", "role": "idol", "x": 0.43, "h": 400.0, "from": "top", "opt": "Pry the box from its mouth"}]},
	"lost_camp": {"opts_on_props": true, "night": 0.4, "no_hud": true, "center": true, "result_on_stage": true, "cursor": "event_torch", "outro": {0: "light"}, "result_how": {"Rest": "bed_toss"},
		"props": [{"img": "event_campfire_off", "role": "pit", "x": 0.37, "h": 420.0, "lit": 0.55, "from": "top", "opt": "Study by the fire", "label": "Study by the fire"},
			{"img": "event_tent", "role": "bed", "x": 0.6, "h": 175.0, "lit": 0.55, "from": "right", "opt": "Get some restless rest", "label": "Plant the torch to protect the tent"}]},
	"elemental_fishing": {"sea": true, "underwater_tail": true, "no_hud": true, "night": 0.3, "center": true, "result_on_stage": true,
		"props": [{"img": "event_fisherman", "x": 0.33, "h": 290.0, "dy": -128.0, "from": "left", "opt": "Help him fish", "alt": {"Ready": "Ready"}},
			{"img": "event_stream_wide", "x": 0.5, "w": 1960.0, "h": 150.0, "from": "right", "opt": "Help him fish", "alt": {"Ready": "Ready"}}]},
	# (the user 2026-12-06: the house comes down first, the dark brick wall behind it for depth; then the three bubble
	# orbs pop up in it, one after another, each with its glow; inside each bubble its old orb ("inner"), 30% smaller
	# than it was (90 -> 63 px), drifting on its own but never out of the bubble: _Drifter)
	"mausoleum": {"night": 0.62, "center": true, "result_on_stage": true,
		"glow": {"event_bubble_orb_red": [1.0, 0.3, 0.25], "event_bubble_orb_blue": [0.3, 0.55, 1.0], "event_bubble_orb_green": [0.35, 1.0, 0.45]},
		"result_how": {"Touch the red": "orb_red", "Touch the blue": "orb_blue", "Touch the green": "orb_green"},
		"props": [{"img": "event_mausoleum_wall", "x": 0.43, "w": 470.0, "h": 360.0, "lit": 0.42, "from": "top", "delay": 0.0},
			{"img": "event_mausoleum_frame", "x": 0.43, "h": 560.0, "from": "top", "delay": 0.0},
			{"img": "event_bubble_orb_red", "inner": "event_orb_red", "role": "orb_red", "x": 0.355, "h": 124.0, "dy": -120.0, "bob": true, "pop_round": true, "delay": 2.0, "opt": "Touch the red ball"},
			{"img": "event_bubble_orb_blue", "inner": "event_orb_blue", "role": "orb_blue", "x": 0.43, "h": 124.0, "dy": -200.0, "bob": true, "pop_round": true, "delay": 2.25, "opt": "Touch the blue ball"},
			{"img": "event_bubble_orb_green", "inner": "event_orb_green", "role": "orb_green", "x": 0.505, "h": 124.0, "dy": -120.0, "bob": true, "pop_round": true, "delay": 2.5, "opt": "Touch the green ball"}]},
	# (the user 2026-12-06: the tower grows up out of the ground; once you have climbed it, it collapses into the ground
	# and three country signposts come up, evenly spaced, each with a charcoal sketch of where it leads, like the map's.
	# Click a sign or its button: Go West, Go North, Go East)
	"watchtower": {"no_hud": true, "night": 0.3, "center": true, "result_on_stage": true, "opts_on_props": true, "opts_also_buttons": true, "no_opt_tags": true,
		"result_how": {"Go East": "watch_camp", "Go North": "watch_monster", "Go West": "watch_cart"},
		"props": [{"img": "event_watchtower", "x": 0.5, "h": 540.0, "rise": true, "delay": 0.45, "sink_on_begin": true},
			{"img": "event_sign_west", "role": "cart", "x": 0.2, "h": 300.0, "rise": true, "after_begin": true, "opt": "Go West", "sketch": "map_icon_merchant", "sketch_at": [0.62, 0.355], "sketch_px": 96.0},
			{"img": "event_sign_north", "role": "giant", "x": 0.5, "h": 300.0, "rise": true, "after_begin": true, "opt": "Go North", "sketch": "map_icon_elite", "sketch_at": [0.5, 0.5], "sketch_px": 96.0},
			{"img": "event_sign_east", "role": "camp", "x": 0.8, "h": 300.0, "rise": true, "after_begin": true, "opt": "Go East", "sketch": "map_icon_campfire", "sketch_at": [0.38, 0.355], "sketch_px": 96.0}]},
	"skipping_stones": {"no_hud": true, "center": true, "result_on_stage": true, "result_how": {"Skip": "skip"},
		"props": [{"img": "event_lake", "role": "lake", "x": 0.5, "h": 200.0, "wide": 2.0, "from": "right"}]},  # (the lake pulled out to twice its length)
}
## The maze's cacti, kept between its pages: [{img, x, h, dy, lit}]
static var _forest: Array = []
## Church of Aole: the day goes by one page at a time. Per page: [x, y (fractions of the screen), the shade's alpha, moon]
const SKY := [[0.10, 0.45, 0.0, false], [0.24, 0.24, 0.0, false], [0.42, 0.12, 0.06, false], [0.64, 0.17, 0.2, false],
		[0.84, 0.36, 0.38, false], [0.32, 0.2, 0.55, true], [0.55, 0.12, 0.64, true]]
static var _sky_step := 0
static var _sky_from := Vector2(-1, -1)  # (where the sun / moon stood on the page before, and its shade)
static var _sky_alpha := 0.0
static var _sky_moon := false

var ev: Dictionary = {}
## What the player can give (the options that ask for one of their spells, artifacts or bottles): [{opt, kind (spell / artifact / bottle), id, need, spell (the
## spell's data, for a card)}]. They stand on the stage, glowing; hovering one says what it is for, a click gives it.
var items: Array = []
var act := 1
var on_stage := false
var again := false  # the same event, its next page: the props are already there
var disabled: Array = []  # per option: true = can't be afforded
var _feet := 607.0 + FEET_DY
var _world: Control  # the props, the night, the moon: all under the stage's valance
var _props: Array = []  # {node, opt, label, img (Image for the alpha test), home (Vector2), fly, tag, ph, fi (forest index)}
var _tag: Control
var _hover := -1  # the option under the mouse
var _hover_k := -1  # the prop under the mouse
var _busy := false
var _t := 0.0
var _shell: TextureRect
var _stage: PuppetStage
var _moon: TextureRect
var _owns_night := false
var _owns_water := false  # (the fisherman's tally: the stage is still the sea, and goes back to the act when this page leaves)
var _card_node: SpellCard  # the card a result shows
var _card_after: Dictionary = {}  # what it becomes (the Water that soaks into it)
var _offered_opt := -1
var _offer_back := false  # the items on the stage are what the Recycler gives back: a click takes one
var hidden_opts: Array = []  # options that get no button (the Recycler: nothing to give of that kind)
var _arrival_pending := false
var _cart_snd: AudioStreamPlayer
var run_ref: RunState  # (An Abandoned Camp: the spells to half-cook come from here)
var edit_allowed := false  # the test room: F6 turns the layout editor on (see EventLayoutEditor)
var _camp_fuse := EventCampFuse.new(self)
var _layout_editor := EventLayoutEditor.new(self)
var continue_label := "Continue"  # ("Fight!" when the result is followed by a fight)
var result_artifact := ""  # the artifact the result gives: its card is shown with the words
var _result_text := ""
var hard_lock := false  # nothing on the stage takes a click (the wax is being dropped)
var _props_locked := false  # the options are being answered with items: the props no longer take clicks
var _offer_tag := ""
var _hint_body: RichTextLabel
var _box: PanelContainer  # the story box at the front
var _box_col: VBoxContainer
var _btn_row: HFlowContainer  # the buttons in it
var _pages: Array = []
var _page_i := 0
var _page_last: Array = []
var _opt_tags: Dictionary = {}  # option -> its tag, always up over its prop (and the prop it stands over)
## Every event starts with its scene and its opening words, and a button to begin ("begin" in its data); only then do
## the voices start, the option tags come up and the props take clicks. (A later page of the event starts at once.)
var _begun := false
var _opt_buttons: Array = []
var _late_props: Array = []  # [node, home, from] of the props with "after_begin", until the event begins
var _item_row: Control  # the spells / artifacts / bottles an option asks for: up only after its button is pressed
var _dim: ColorRect
var _choice_ui: Array = []  # the buttons and item rows: they go when the result is told
var _item_picks: Dictionary = {}  # opt -> the ids chosen so far (an option can ask for several)
var _item_views: Array = []  # {node, opt, id, tw}


## The name a spoken line is kept under: assets/Puppet/SFX/Event Voice/evv_<first 8 of the md5 of the text shown>.wav (see tools/make_event_voice.py).
static func voice_key(text: String) -> String:
	return "evv_" + text.md5_text().substr(0, 8)


## Say the line that goes with `text` (if it has a voice): the one before is cut off.
static var _line: AudioStreamPlayer

static func speak(text: String) -> void:
	var key := voice_key(text)
	if Audio.has_sfx(key):
		say(key)
		return
	for line in SPOKEN_PARTS:  # (a page whose words change, but with one line in it that is always said: the fisherman's payment)
		if text.contains(line) and Audio.has_sfx(voice_key(line)):
			say(voice_key(line))
			return


## Lines said by their own voice file wherever they appear in a page (tools/make_event_voice.py makes them).
const SPOKEN_PARTS := ["Here, take them, you've earned them.", "And not a single fairy hurt. Bless you.", "You've earned every one of them.", "Well, thank you for trying, I suppose.", "The fairies' families will need them more than you."]


## Cut off the line being said (an option was chosen, or Continue pressed: the words are skipped, so is the voice).
static func stop_voice() -> void:
	_cut_line()
	stop_music()


static func _cut_line() -> void:
	if is_instance_valid(_line):
		Audio.stop_held(_line, 0.05)
	_line = null


## A named voice (voice_open / voice_in / voice_arrive) said as the current line, so it can be cut like the others.
static func say(key: String) -> void:
	_cut_line()
	_line = Audio.play_held(key, 2.0)


## A tune that plays over and over from the start of the event (layout "music_open") until the words are skipped, an option is chosen or the stage goes.
static var _tune: AudioStreamPlayer
var _owns_tune := false

static func play_music(key: String) -> void:
	stop_music()
	var p: AudioStreamPlayer = Audio.play_held(key, -2.0)
	if p == null:
		return
	p.finished.disconnect(p.queue_free)  # (it is not freed at its end: it starts again)
	p.finished.connect(func():
		if _tune == p and is_instance_valid(p):
			p.play()
		elif is_instance_valid(p):
			p.queue_free())
	_tune = p


static func stop_music() -> void:
	if is_instance_valid(_tune):
		Audio.stop_held(_tune, 0.15)
	_tune = null


## How long the spoken line of `text` lasts (0: it has none).
static func voice_length(text: String) -> float:
	return Audio.get_sfx_length(voice_key(text))


static func has_layout(id: String) -> bool:
	return LAYOUTS.has(id)


## How the stage plays an option's result ("burn", "shatter", "boy_wins"...): by the first words of the option's label.
static func how_for(id: String, label: String) -> String:
	var table: Dictionary = LAYOUTS.get(id, {}).get("result_how", {})
	for k: String in table:
		if label.begins_with(k):
			return String(table[k])
	return ""


## How the stage plays an option that has several outcomes: the option's word (how_for) made exact by what the words say happened.
static func how_for_result(id: String, label: String, text: String) -> String:
	var how := how_for(id, label)
	match how:
		"mush":
			return "mush_bad" if (text.contains("green mushroom") or text.contains("red mushroom")) else ("mush_great" if text.contains("golden mushroom") else "mush_good")
		"reach":
			if text.contains("bottle"):
				return "reach_bottle"
			if text.contains("coins"):
				return "reach_leaves"
			return "reach_bite" if text.contains("bites") else "reach_artifact"
		"pond_give":  # a spell with Water in its pattern fills the pond; one without leaves it dry
			return "pond_dry" if text.contains("not even WET") else "pond_wet"
		"throw":
			return "throw_fight" if text.contains("coming out") else ("throw_quiet" if text.contains("shatter") else "throw_bottles")
	return how


const HINT_TEXT_W := 412.0
const CENTER_ZOOM := 0.806  # (center: the cards, 30 % bigger than the 0.62 they had)

## center: the item cards stand just under the floor (their top edge on the top edge of the front wall), the buttons under them.
func _center_cards_y() -> float:
	return BOX_TOP - SpellCard.H * CENTER_ZOOM - 24.0 + float(LAYOUTS.get(String(ev.get("id", "")), {}).get("cards_dy", 0.0))  # (just above the story box)
const HINT_W := HINT_TEXT_W + 36.0 + 34.0  # (the paper frame's margins, as in the fight's hint panel)
## Every event tells its story in one box at the front of the stage, where the fight's own UI stands (the HUD is down):
## the words twice the size they were, the choices as buttons in the box under them. Words that don't fit come in pages.
const BOX_TEXT_W := 1000.0
const BOX_PX := 24
const BOX_BOTTOM := 1080.0 - 56.0  # (the box reaches down to here, less the buttons under it: a big box, many events tell a lot, 2026-11-12)
const BOX_PAD := [48, 30, 48, 34]  # (the board's margins round its words)
const BOX_TOP := 715.0  # (the box's top edge: 5 px under the top of the front wall, SCENE_DY + 562; the item cards stand just above it)
const HINT_Y := 170.0
const HINT_X := 1920.0 - HINT_W + 6.0  # (flush with the right edge, like the fight's hint panel)


## The events' dialogue panel (dialogue_panel from Puppet Panels.pdf: wine-red velvet in a wooden rim; the sprout and a heading): the box an event tells its story in. It stands where the fight's hint panel does,
## against the right edge under the Leaves' frame. Returns {panel, body}: `body` is the RichTextLabel (set its `text` to change the words).
static func hint_panel(title: String, text: String, px := 0, min_h := 0.0, text_w := HINT_TEXT_W) -> Dictionary:
	var p := PanelContainer.new()
	var cream := UiTheme.has_dialogue_board()
	var paper: StyleBox = UiTheme.dialogue_board(BOX_PAD) if cream else UiSkin.box("dialogue_panel", [14, 14, 14, 14], [30, 20, 30, 22])
	if paper != null:
		p.add_theme_stylebox_override("panel", paper)
		p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	else:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.43, 0.06, 0.12)
		sb.border_color = Color(0.69, 0.46, 0.24)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(14)
		sb.set_content_margin_all(14)
		p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size = Vector2(text_w + 96.0, min_h)  # (the words keep their width; the board is wider by its bigger margins)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	var who := UiTheme.label(title, 22 if px <= 0 else maxi(18, px - 4), UiTheme.BOARD_NAME if cream else Color(0.95, 0.78, 0.4))
	UiTheme.apply_header(who, "event", 22 if px <= 0 else maxi(18, px - 4))
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(who)
	var size_px := px if px > 0 else (18 if text.length() <= 350 else (16 if text.length() <= 650 else 15))  # (a long story is set smaller, so the board stays above the player's HUD)
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.custom_minimum_size = Vector2(text_w - (28.0 if px > 0 else 0.0), 0)  # (a fixed small size leaves room round the words)
	r.add_theme_font_size_override("normal_font_size", UiTheme.px(size_px))  # (Font Edit > Body text > Size %)
	r.add_theme_font_size_override("bold_font_size", UiTheme.px(size_px))
	r.add_theme_constant_override("line_separation", 2)
	r.add_theme_color_override("default_color", UiTheme.BOARD_INK if cream else Color(0.98, 0.93, 0.8))
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.text = Keywords.colorize(text.replace("\n\n", "\n") if text.length() > 500 and px < 30 else text, cream)
	v.add_child(r)
	return {"panel": p, "body": r, "col": v}


## A choice, Continue or Next in an event: the primary (gold) button of the family.
static func dialogue_button(text: String, cb: Callable, px := 24) -> Button:
	if text != "Back" and UiTheme.has_dialogue_board():
		return UiTheme.gold_button(text, cb, px)  # (the gold plaque goes with the cream board, whatever the theme's primary button is)
	return UiTheme.button(text, cb, px, "back" if text == "Back" else "primary")


## The game's own wooden panel frame (panel_wood_frame) as the background of a box drawn here; a flat dark box when the art is missing.
static func frame(pad_x := 22, pad_y := 12) -> StyleBox:
	var art := UiSkin.box("panel_wood_frame", [34, 34, 34, 34], [pad_x + 14, pad_y + 12, pad_x + 14, pad_y + 12])
	if art != null:
		return art
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.05, 0.04, 0.95)
	sb.border_color = Color(0.75, 0.58, 0.3)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


## The red debuff board as the background of a little box (the hover plaques, the bear's speech).
static func board_box(pad_x := 22, pad_y := 10) -> StyleBox:  # (pads are inside the 24 px rim of the board)
	var m: int = PuppetTopHud.DEBUFF_MARGIN
	var red := UiSkin.box("debuff_board", [m, m, m, m], [pad_x, pad_y, pad_x, pad_y])
	return red if red != null else frame(6, 0)


## The words that tell what a prop does (a little wooden plaque, like the enemies' speech).
static func make_tag(text: String, board := true) -> PanelContainer:
	var bubble := PanelContainer.new()
	bubble.add_theme_stylebox_override("panel", board_box() if board else frame(6, 0))
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UiTheme.label(text, 26, Color(1, 0.93, 0.75))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_child(l)
	return bubble


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var lay: Dictionary = LAYOUTS.get(String(ev.get("id", "")), {})
	var host := get_parent()
	if on_stage and host != null and host.has_method("get_stage") and host.get_stage() != null:
		_stage = host.get_stage()
		_feet = _stage.floor_center_y() + FEET_DY
	if not on_stage:
		var bd := Backdrop.new()
		bd.act = act
		add_child(bd)
	_world = Control.new()
	_world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if on_stage:
		_world.z_index = WORLD_Z - (PuppetStage.CEILING_Z + 2)
	add_child(_world)
	var night: float = lay.get("night", 0.0)
	if night > 0.0:
		_make_night(night)
	if lay.get("sky", false):
		_make_sky()
	if lay.get("wheat", false):  # (the Farmer's Farm: his field across the whole stage, edge to edge, from the start)
		# laid bush by bush where his minigame draws it (FarmGame.draw_wheat_row), each one growing up out of the ground
		var row: Texture2D = UiSkin.tex("event_wheat_row")
		var wheat_feet: float = _stage.floor_center_y() if _stage != null else FarmGame.FEET_Y
		if row != null:
			var w := float(row.get_width()) * FarmGame.WHEAT_H / float(row.get_height())
			var x := -w * 0.35
			var k := 0
			while x < 1920.0:
				var bush := TextureRect.new()
				bush.texture = row
				bush.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				bush.stretch_mode = TextureRect.STRETCH_SCALE
				bush.mouse_filter = Control.MOUSE_FILTER_IGNORE
				bush.size = Vector2(w, FarmGame.WHEAT_H)
				_world.add_child(bush)
				var home := Vector2(x, wheat_feet - FarmGame.WHEAT_H)
				if again:
					bush.position = home
				else:
					_walk_on(bush, home, "", 0.1 + 0.09 * k)
				x += w * 0.92
				k += 1
	var entries: Array = lay.get("props", [])
	var forest := int(lay.get("forest", 0))
	if forest > 0:
		if _forest.size() != forest or not again:
			_forest = _make_forest(forest)
		entries = []
		for fi in _forest.size():
			var f: Dictionary = _forest[fi]
			entries.append({"img": f.img, "x": f.x, "h": f.h, "dy": f.dy, "tag": "cactus", "fi": fi, "lit": f.lit})
	var sea_wait := 0.0
	if lay.get("sea", false) and _stage != null:
		_take_sea()
		if not again:
			sea_wait = PuppetStage.SWAP_LEAVE_TIME  # (the old props are still walking off: the event's own come in after them)
	var delay_n := 0
	var saved: Dictionary = EventLayoutEditor.saved_layout().get(String(ev.get("id", "")), {}) if forest == 0 else {}
	var ei := -1
	for p: Dictionary in entries:
		ei += 1
		if saved.has(str(ei)):  # (where the test room's editor left it: the new default)
			p = p.duplicate()
			p.merge(saved[str(ei)], true)
			p.erase("floor_edge")
		if p.has("unless") and _stage_tex(String(p.unless)) != null:
			continue  # (a stand-in for a picture that exists now)
		var tex: Texture2D = _stage_tex(String(p.img))
		if tex == null:
			continue  # (no art for it yet: its option shows as a button)
		var h: float = p.h
		var node := TextureRect.new()
		node.texture = tex
		node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		node.stretch_mode = TextureRect.STRETCH_SCALE
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.size = Vector2(float(p.w) if p.has("w") else tex.get_width() * h / tex.get_height() * float(p.get("wide", 1.0)), h)  # (w: stretched to that width, a river that runs from edge to edge; "wide": stretched sideways)
		node.pivot_offset = Vector2(node.size.x / 2.0, node.size.y)
		var lit: float = p.get("lit", 1.0)
		node.modulate = Color(lit, lit, lit)
		var home := Vector2(float(p.x) * 1920.0 - node.size.x / 2.0, _feet - h + float(p.get("dy", 0.0)))
		if p.get("floor_edge", false) and _stage != null:
			# the painted bottom edge of the picture (not its transparent margin) stands on the front edge of the floor
			var im: Image = tex.get_image()
			if im.is_compressed():
				im.decompress()
			var low := float(im.get_used_rect().end.y) / float(im.get_height()) * h
			home.y = _stage.floor_range().y - low
		node.position = home
		if String(lay.get("spot", "")) == String(p.img):
			_add_spot(home + node.size / 2.0, h)
		if p.has("sketch") and UiSkin.tex(String(p.sketch)) != null:  # (a charcoal sketch on it, as on the map: the Watchtower's signs)
			var spx: float = p.get("sketch_px", 96.0)
			var sk := MapBoard.sketch(UiSkin.tex(String(p.sketch)), spx, float(ei) * 3.1)
			var at: Array = p.get("sketch_at", [0.5, 0.5])
			sk.position = Vector2(float(at[0]) * node.size.x, float(at[1]) * node.size.y) - Vector2(spx, spx) / 2.0
			node.add_child(sk)
		if p.has("inner") and _stage_tex(String(p.inner)) != null:  # (a smaller picture floating inside this one: the Mausoleum's orbs in their bubbles)
			var inner := _Drifter.new()
			inner.texture = _stage_tex(String(p.inner))
			inner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			inner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
			inner.size = Vector2(63.0, 63.0)
			inner.home = (node.size - inner.size) / 2.0
			inner.reach = maxf(0.0, node.size.y * 0.44 - inner.size.y / 2.0 - 3.0)  # (the bubble's glass is 0.44 of the picture across, from its middle)
			inner.position = inner.home
			node.add_child(inner)
		var glow_node: TextureRect = null
		if lay.get("glow", {}).has(String(p.img)):
			var gc: Array = lay.glow[String(p.img)]
			glow_node = _add_spot(home + node.size / 2.0, h, Color(gc[0], gc[1], gc[2], 0.55))
		_world.add_child(node)
		# (the props are scenery: every choice is a button in the box, never a click on a prop; except a layout with
		# "opts_on_props", the Abandoned Camp, where the campfire and the tent are its two choices, tagged and clicked)
		var opt := _option_of(String(p.get("opt", ""))) if lay.get("opts_on_props", false) else -1
		_props.append({"node": node, "opt": opt, "label": String(p.get("label", p.get("opt", ""))), "img": null, "bob": p.get("bob", false), "glow": glow_node, "ei": ei, "home": home, "fly": p.get("fly", false),
			"noflip": p.get("noflip", false), "wriggle": p.get("wriggle", false), "tag": String(p.get("tag", "")), "ph": randf() * TAU, "always": p.get("always", false), "tex": tex,
			"fi": int(p.get("fi", -1)), "lit": lit, "role": String(p.get("role", "")), "sink": p.get("sink_on_begin", false)})
		if not again and float(p.get("slow", 0.0)) > 0.0:
			_arrival_pending = true
			_roll_in(node, home, p)
		elif not again and p.get("after_begin", false) and not _begun:
			node.visible = false  # (it comes on when the event begins: _begin)
			_late_props.append([node, home, String(p.get("from", "")), p.get("rise", false)])
		elif not again and p.get("rise", false):
			_rise(node, sea_wait + float(p.get("delay", 0.0)))
		elif not again and p.get("pop_round", false):
			_pop_round(node, glow_node, sea_wait + float(p.get("delay", 0.0)))
		elif not again:
			_walk_on(node, home, String(p.get("from", "")), sea_wait + float(p.get("delay", 0.12 * delay_n if forest == 0 else randf() * 0.5)))
			delay_n += 1
	_build_text(lay)
	_build_items(lay)
	if lay.get("underwater_tail", false) and again and _stage != null and _stage.is_underwater():
		_owns_water = true
	if _begun:
		_take_cursor(lay)
		_start_voices(lay)
	if _arrival_pending:
		for n in _choice_ui:
			if is_instance_valid(n):
				n.visible = false  # (they come up when he has stopped)
	if not again and not _props.is_empty():
		Audio.play("sfx_scene_prepare_short_%d" % randi_range(1, 4), -4.0)
	if _begun:
		_make_opt_tags()
	if again and String(ev.get("id", "")) == "skipping_stones" and _skips_in(String(ev.get("text", ""))) > 0:
		_busy = true  # (the stone is still skipping: its count and the next throw wait for it)
		if is_instance_valid(_box):
			_box.modulate.a = 0.0
		await _skip_hops(_skips_in(String(ev.text)))
		if is_instance_valid(_box):
			_box.create_tween().tween_property(_box, "modulate:a", 1.0, 0.25)
		_busy = false


## The event begins (its button was pressed): the voices and the music start, the option tags come up, and the box
## shows the choices.
func _begin() -> void:
	if _begun:
		return
	_begun = true
	Audio.play("ui_click", -4.0)
	_take_cursor(LAYOUTS.get(String(ev.get("id", "")), {}))
	var after := 0.0
	for r: Dictionary in _props:  # (the Watchtower: climbed, it collapses into the ground)
		if r.get("sink", false):
			_sink(r.node)
			after = 1.0
	for k in _late_props.size():  # (the props that wait for the beginning walk on now)
		var lp: Array = _late_props[k]
		(lp[0] as Control).visible = true
		if lp.size() > 3 and lp[3]:
			_rise(lp[0], after + 0.2 * k)
		else:
			_walk_on(lp[0], lp[1], String(lp[2]), after + 0.15 * k)
	_late_props.clear()
	_start_voices(LAYOUTS.get(String(ev.get("id", "")), {}))
	_make_opt_tags()


## The event's own pointer (the camp's torch): only once the event has begun, not on its opening words.
func _take_cursor(lay: Dictionary) -> void:
	if String(lay.get("cursor", "")) != "":
		WoodCursor.override_name = String(lay.cursor)
		WoodCursor.override_owner = self
	_page_text(_choice_text(), _opt_buttons)


## The words over the choices: the event's question if it has one, else its story again.
func _choice_text() -> String:
	var q := String(ev.get("prompt", ""))
	return q if q != "" else String(ev.get("text", ""))


func _start_voices(lay: Dictionary) -> void:
	var say_in := String(lay.get("voice_open", ""))
	var voice_now: bool = again == lay.get("voice_next", false)  # ("voice_next": its voice is heard on its second page, the Wax Witch's words)
	if not again and String(lay.get("music_open", "")) != "":
		play_music(String(lay.music_open))
		_owns_tune = true
	if voice_now and say_in != "":
		say(say_in)  # (the witch's first words)
		if lay.has("voice_words"):
			_whisper_words(lay.voice_words)  # (the words of that voice rise out of what is speaking)
	elif String(ev.get("text", "")) != "":
		speak(String(ev.text))


func _make_opt_tags() -> void:
	if LAYOUTS.get(String(ev.get("id", "")), {}).get("no_opt_tags", false):
		return  # (the Watchtower's signs say where they go with their sketches)
	for r: Dictionary in _props:
		if r.always:
			_show_tag(r)
	# what each prop does is written over it all the time (not only under the mouse)
	for k in _props.size():
		var r: Dictionary = _props[k]
		var o := int(r.opt)
		if o < 0 or _opt_tags.has(o) or r.always:
			continue
		var text := String(r.label)
		if disabled.size() > o and disabled[o]:
			text += " (can't afford)"
		var tag := make_tag(text)
		tag.z_index = 3900
		tag.modulate.a = 0.0
		add_child(tag)
		_opt_tags[o] = {"tag": tag, "k": k}
		tag.create_tween().tween_property(tag, "modulate:a", 1.0, 0.3)


## The event's stage is the sea from the moment it begins (layout "sea"): the first page puts it under water, every later page takes over keeping it there.
func _take_sea() -> void:
	for sib in get_parent().get_children():
		if sib is EventStage and sib != self:
			sib._owns_water = false
	_owns_water = true
	if not _stage.is_underwater():
		_stage.set_underwater(true)


## The page that kept the sea is gone: the act's own stage comes back unless the next page (or the minigame) already took the sea over.
static func _release_water(stage, host) -> void:  # (untyped: either may already be freed when this deferred call runs)
	if not is_instance_valid(stage) or not stage.is_underwater():
		return
	if is_instance_valid(host):
		for n in host.get_children():
			if n is FishGame or (n is EventStage and n._owns_water):
				return
	stage.set_underwater(false)


func _exit_tree() -> void:
	if _owns_tune:
		stop_music()
	if _owns_water and _stage != null and is_instance_valid(_stage):
		_release_water.call_deferred(_stage, get_parent())
	if WoodCursor.override_owner == self:
		WoodCursor.override_name = ""
		WoodCursor.override_owner = null
	_layout_editor.exit_tree()
	_exit_tree_cart()
	if _owns_night and _stage != null and is_instance_valid(_stage):
		_stage.set_night(false)  # (the sun comes back; a page that follows has already taken the night over)


## The stage turns to evening: a bluish shade over it, the sun is put away and a moon rises where it was.
func _make_night(alpha: float) -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.05, 0.16, alpha)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world.add_child(shade)
	if _stage == null:
		return
	for sib in get_parent().get_children():
		if sib is EventStage and sib != self:
			sib._owns_night = false  # (an earlier page of this event: the night is mine now)
	_owns_night = true
	_stage.set_night(true)
	var tex: Texture2D = UiSkin.tex("event_moon")
	if tex != null:
		_moon = TextureRect.new()
		_moon.texture = tex
		_moon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_moon.stretch_mode = TextureRect.STRETCH_SCALE
		_moon.size = Vector2(tex.get_width() * 170.0 / tex.get_height(), 170.0)
		_moon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_world.add_child(_moon)
		_follow_sun()


## The priest talks from morning till night: on every page the sun climbs and sets and the moon comes, the shade deepens (the sun's own place on the stage is put away).
func _make_sky() -> void:
	_sky_step = _sky_step + 1 if again else 0
	var k: Array = SKY[mini(_sky_step, SKY.size() - 1)]
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.05, 0.16, _sky_alpha if again else 0.0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world.add_child(shade)
	create_tween().tween_property(shade, "color:a", float(k[2]), 1.4)
	var tex_name := "event_moon" if k[3] else "event_sun"
	var tex: Texture2D = UiSkin.tex(tex_name)
	if _stage != null:
		for sib in get_parent().get_children():
			if sib is EventStage and sib != self:
				sib._owns_night = false
		_owns_night = true
		var sun := _stage.sun_node()
		if tex == null and sun != null:
			tex = sun.texture
		_stage.set_night(true)
	if tex != null:
		var body := TextureRect.new()
		body.texture = tex
		body.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		body.stretch_mode = TextureRect.STRETCH_SCALE
		body.size = Vector2(tex.get_width() * 190.0 / tex.get_height(), 190.0)
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var to := Vector2(float(k[0]) * 1920.0, float(k[1]) * 1080.0) - body.size / 2.0
		body.position = to if _sky_from.x < 0.0 or not again else _sky_from - body.size / 2.0
		_world.add_child(body)
		if again and _sky_from.x >= 0.0:
			var tw := create_tween()
			tw.tween_property(body, "position", to, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if k[3] and not _sky_moon and again:
			body.modulate.a = 0.0  # (the moon rises as the sun has gone)
			create_tween().tween_property(body, "modulate:a", 1.0, 1.4)
	_sky_from = Vector2(float(k[0]) * 1920.0, float(k[1]) * 1080.0)
	_sky_alpha = float(k[2])
	_sky_moon = k[3]


func _follow_sun() -> void:
	if _moon == null or _stage == null:
		return
	var sun := _stage.sun_node()
	if sun != null:
		_moon.position = sun.global_position + Vector2(0, -65.0) - _moon.size / 2.0


## A maze of cacti: `n` of the five, any size, some far back (smaller, darker) and some near, standing between one another. [{img, x, h, dy, lit}]
func _make_forest(n: int) -> Array:
	var near_dy := 30.0  # (feet never below the front edge of the floor, never above its far edge)
	var far_dy := -55.0
	if _stage != null:
		var fr := _stage.floor_range()
		far_dy = fr.x + 30.0 - _feet
		near_dy = fr.y - 14.0 - _feet
	var names: Array = CACTI.keys()
	var out: Array = []
	var xs: Array = []
	for i in n:
		xs.append(0.06 + 0.7 * (float(i) + randf_range(0.1, 0.9)) / float(n))  # (the hint panel stands on the right)
	xs.shuffle()
	for i in n:
		var img: String = names[i % names.size()]
		var depth := randf()  # 0 = far back, 1 = near
		var k := lerpf(0.62, 1.1, depth) * randf_range(0.85, 1.15)
		out.append({"img": img, "x": xs[i], "h": minf(float(CACTI[img]) * k, 480.0), "dy": lerpf(far_dy, near_dy, depth), "lit": lerpf(0.62, 1.0, depth)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.dy) < float(b.dy))  # (far ones first: the near ones stand over them)
	return out


## The size of the item cards (the same in _build_items): as big as the row of them allows.
func _items_zoom(centered: bool) -> float:
	var n_spells := 0
	var n_others := 0
	for it: Dictionary in items:
		if it.kind == "spell":
			n_spells += 1
		else:
			n_others += 1
	return clampf(((1300.0 if centered else 1400.0) - float(n_others) * 100.0 - 40.0) / maxf(1.0, float(n_spells) * (SpellCard.W + 8.0)), 0.4, CENTER_ZOOM if centered else 0.55)


## An option that was chosen on a prop (the witch, the shed) now asks for an item: `entries` (the same as `items`) stand on the stage, glowing, and the
## props stop taking clicks. `tag` is what a hover says.
func offer_items(entries: Array, tag: String) -> void:
	_hide_tag()
	_hover = -1
	for n in _choice_ui:
		if is_instance_valid(n) and n != _btn_row:  # (the box's button row stays: the result's button goes in it)
			n.queue_free()
	_choice_ui.clear()
	for r: Dictionary in _item_views:
		if is_instance_valid(r.node):
			(r.node as Control).queue_free()
	_item_views.clear()
	_item_picks.clear()
	items = entries
	_offer_tag = tag
	_props_locked = true
	_offered_opt = int(entries[0].opt) if not entries.is_empty() else -1
	_busy = false
	_build_items(LAYOUTS.get(String(ev.get("id", "")), {}))
	for r: Dictionary in _props:
		if is_instance_valid(r.node):
			(r.node as Control).modulate = Color(r.lit, r.lit, r.lit)
			(r.node as Control).scale = Vector2.ONE


## The words of the hint panel are changed (the wax: what to click, what is sealed).
func set_hint(text: String) -> void:
	if _hint_body != null:
		if typing():
			_type_done()
		_hint_body.text = Keywords.colorize(text, UiTheme.has_dialogue_board())
		_hint_body.visible = true
		_fit_box.call_deferred()


## The Recycler takes the item `give_id` (it shrinks into him), the other items fade, and he hands back the `offer` entries (they come out of him into the row):
## a click on one emits `traded`. The words of the hint panel become `say`.
func trade(give_id: String, offer: Array, words: String) -> void:
	_busy = true
	_hide_tag()
	var rec := _prop_role("recycler")
	var mouth := Vector2(960.0, 330.0)
	if not rec.is_empty():
		var n: TextureRect = rec.node
		mouth = n.position + Vector2(n.size.x * 0.5, n.size.y * 0.5)
	var given: Control = null
	for r: Dictionary in _item_views:
		if r.id == give_id and given == null:
			given = r.node
		else:
			var f := create_tween()
			f.tween_property(r.node, "modulate:a", 0.0, 0.4)
	if given != null:
		var gp := given.get_global_rect().get_center()
		var par := given.get_parent()
		if par != null:
			par.remove_child(given)
		add_child(given)
		given.z_index = 50
		given.pivot_offset = given.size / 2.0
		given.position = gp - given.size / 2.0
		given.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Audio.play("sfx_port_pop", -2.0)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(given, "position", mouth - given.size / 2.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(given, "scale", Vector2.ONE * 0.12, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(given, "modulate:a", 0.0, 0.25).set_delay(0.4)
		await tw.finished
	for n in _choice_ui:
		if is_instance_valid(n) and n != _btn_row:  # (the box's button row stays: the result's button goes in it)
			n.queue_free()
	_choice_ui.clear()
	for r: Dictionary in _item_views:
		if is_instance_valid(r.node):
			(r.node as Control).queue_free()
	_item_views.clear()
	_page_text(words, [])  # (his words; no Back now: the item is on his cart)
	_hover = -1
	items = offer
	_offer_tag = "Take this one"
	_offer_back = true
	_props_locked = true
	_offered_opt = int(offer[0].opt) if not offer.is_empty() else -1
	_build_items(LAYOUTS.get(String(ev.get("id", "")), {}))
	await get_tree().process_frame
	await get_tree().process_frame
	var k := 0
	for r: Dictionary in _item_views:
		var v: Control = r.node
		var home := v.get_global_rect().position
		var par2 := v.get_parent()
		var final_scale := v.scale
		if par2 != null:
			par2.remove_child(v)
		add_child(v)
		v.z_index = 50
		v.pivot_offset = v.size / 2.0
		v.position = mouth - v.size / 2.0
		v.scale = Vector2.ONE * 0.12
		v.modulate.a = 0.0
		var o := create_tween().set_parallel(true)
		o.tween_callback(func(): Audio.play("shop_card_pop", -4.0)).set_delay(0.25 * k)
		var fan := (float(k) - float(_item_views.size() - 1) / 2.0)  # (-1, 0, 1: left, middle, right)
		o.tween_property(v, "position", home + Vector2(0.0, absf(fan) * 28.0), 0.55).set_delay(0.25 * k).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		o.tween_property(v, "rotation", fan * 0.09, 0.55).set_delay(0.25 * k).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		o.tween_property(v, "scale", final_scale, 0.55).set_delay(0.25 * k).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		o.tween_property(v, "modulate:a", 1.0, 0.2).set_delay(0.25 * k)
		k += 1
	await get_tree().create_timer(0.25 * k + 0.6).timeout
	_busy = false


## The Recycler's three: the one taken grows to the size a hovered card has and stays, the other two are gone.
func present(take_id: String) -> void:
	var k := minf(1.0 / _items_zoom(false), 2.2)
	var done := false
	for r: Dictionary in _item_views:
		var v: Control = r.node
		if not is_instance_valid(v):
			continue
		if r.id == take_id and not done:
			done = true
			if r.tw != null:
				(r.tw as Tween).kill()
			v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.modulate = Color.WHITE
			v.z_index = 60
			if v is SpellCard and is_instance_valid((v as SpellCard)._zoom):
				(v as SpellCard)._zoom.queue_free()  # (its hover copy goes: this is the enlarged card itself)
			var k2 := k if v is SpellCard else (1.15 if v is ArtifactCard else 1.7)
			var tw := create_tween().set_parallel(true)
			tw.tween_property(v, "scale", Vector2.ONE * k2, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(v, "rotation", 0.0, 0.4)  # (out of the fan, straight)
			tw.tween_property(v, "position:y", v.position.y - 40.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			var f := create_tween()
			f.tween_property(v, "modulate:a", 0.0, 0.3)
			f.tween_callback(v.queue_free)


## The item cards go (while something is done on one of them) ...
func hide_items(on := true) -> void:
	for r: Dictionary in _item_views:
		if is_instance_valid(r.node):
			(r.node as Control).visible = not on


func _has_items(opt: int) -> bool:
	for it: Dictionary in items:
		if int(it.opt) == opt:
			return true
	return false


## The player's spells (cards), artifacts and bottles that the options of this page ask for, standing under the stage, glowing on and off. A hover tells what
## it is for, a click gives it.
func _build_items(lay: Dictionary) -> void:
	if items.is_empty() or (_offer_tag == "" and _only_opt < 0):
		return  # (an option's things come up only when its button is pressed: _open_items)
	var y := 664.0
	if _stage != null:
		y = _stage.floor_range().y + 10.0
	var centered: bool = lay.get("center", false)
	if centered:
		y = _center_cards_y()
	var only := _only_opt
	var shown: Array = items if only < 0 else items.filter(func(it: Dictionary) -> bool: return int(it.opt) == only)
	var spells: Array = shown.filter(func(it: Dictionary) -> bool: return it.kind == "spell")
	var others: Array = shown.filter(func(it: Dictionary) -> bool: return it.kind != "spell")
	var tags: Dictionary = lay.get("item_tags", {})
	var opts: Array = ev.get("options", [])
	# one row: the spell cards, a gap, then the artifacts and bottles (so the buttons of the other options keep their place under it)
	var row: Container = HBoxContainer.new()
	row.anchor_left = 0.0
	row.anchor_right = 0.0
	row.offset_left = 20.0
	row.offset_right = 1900.0  # (every row of items is centred on the screen, whatever the layout)
	row.offset_top = y
	(row as HBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_choice_ui.append(row)
	_item_row = row
	var grid: bool = _only_opt >= 0 or _offer_back or (_offer_tag != "" and lay.get("offer_grid", false))
	if grid:
		row.queue_free()  # (they fill the screen instead, everything else dimmed: see _grid_row)
		_choice_ui.erase(row)
		row = _grid_row(spells.size() + others.size(), 60.0 if _offer_back else 12.0)
		_item_row = row
	var zoom := clampf(((1300.0 if centered else 1400.0) - float(others.size()) * 100.0 - 40.0) / maxf(1.0, float(spells.size()) * (SpellCard.W + 8.0)), 0.4, CENTER_ZOOM if centered else 0.55)
	var k := 0
	if grid:
		zoom = _grid_zoom  # (at their own size, unless too many)
	var gap_done := others.is_empty() or spells.is_empty()
	for it: Dictionary in spells + others:
		if not gap_done and it.kind != "spell":
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(32, 1)
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(gap)
			gap_done = true
		var label := String(opts[int(it.opt)].label)
		var tag_text := _offer_tag if _offer_tag != "" else String(tags.get(label, label))
		var view: Control
		if it.kind == "spell":
			var card := SpellCard.make(it.spell)
			card.zoom = zoom
			card.clicked.connect(func(_c): _item_click(it))
			view = card
		elif grid and it.kind == "artifact":
			var ac := ArtifactCard.make(Artifacts.view(String(it.id), false))  # (on their own screen: the whole card, to be read)
			ac.clicked.connect(func(): _item_click(it))
			view = ac
		else:
			view = _item_icon(it)
		row.add_child(view)
		view.mouse_entered.connect(func(): _item_hover(view, tag_text, true))
		view.mouse_exited.connect(func(): _item_hover(view, tag_text, false))
		if lay.get("flame", false) and view is SpellCard:
			view.mouse_entered.connect(func(): _burn_card(view, true))  # (the card's own hover has run first: its enlarged copy exists)
			view.mouse_exited.connect(func(): _burn_card(view, false))
		var rec := {"node": view, "opt": int(it.opt), "id": String(it.id), "tw": null}
		_item_views.append(rec)
		_pulse_item(rec, k)
		k += 1


## The Wax Witch's offer ("offer_grid"): every spell you could seal fills the screen above the box, at its own size
## (smaller only when there are too many to fit), and everything else dims.
var _grid_zoom := 1.0
var _offer_dim: ColorRect
var _only_opt := -1  # the option whose things are up (its button was pressed), or -1


func _grid_row(n: int, gap := 12.0) -> Container:
	var area := Vector2(1880.0, BOX_TOP - 150.0)
	_grid_zoom = 1.0
	while _grid_zoom > 0.4:
		var cols := maxi(1, int(area.x / (SpellCard.W * _grid_zoom + 12.0)))
		if ceilf(float(n) / float(cols)) * (SpellCard.H * _grid_zoom + 12.0) <= area.y:
			break
		_grid_zoom -= 0.05
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", int(gap))
	flow.add_theme_constant_override("v_separation", 12)
	flow.position = Vector2(20.0, 120.0)
	flow.size = Vector2(area.x, area.y)
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not is_instance_valid(_offer_dim):
		_offer_dim = ColorRect.new()
		_offer_dim.color = Color(0, 0, 0, 0.0)
		_offer_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_offer_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_offer_dim)
		if is_instance_valid(_box):
			move_child(_offer_dim, _box.get_index())  # (the box stays bright)
		_offer_dim.create_tween().tween_property(_offer_dim, "color:a", 0.6, 0.3)
	add_child(flow)
	_choice_ui.append(flow)
	return flow


## An artifact or a bottle as a small picture in a frame.
func _item_icon(it: Dictionary) -> Control:
	var box := Button.new()
	box.focus_mode = Control.FOCUS_NONE
	box.custom_minimum_size = Vector2(88, 88)
	box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	box.add_theme_stylebox_override("normal", frame(4, 4))
	box.add_theme_stylebox_override("hover", frame(4, 4))
	box.add_theme_stylebox_override("pressed", frame(4, 4))
	box.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var art: Control = UiSkin.artifact_icon(String(it.id), 72) if it.kind == "artifact" else UiSkin.icon(String(it.id), 72)
	if it.kind == "ticket":  # (a carnival ticket: the ticket itself, and what it does under the mouse)
		var tv := TicketView.make(String(it.id), 64.0)
		tv.ready.connect(func(): tv.mouse_filter = Control.MOUSE_FILTER_IGNORE)  # (the frame is what is clicked)
		box.custom_minimum_size = Vector2(maxf(88.0, tv.size.x + 24.0), 88)
		tv.position = (box.custom_minimum_size - tv.size) / 2.0
		box.add_child(tv)
		box.tooltip_text = Tickets.tooltip(String(it.id))
		art = null
	if art != null:
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
		box.add_child(art)
	elif it.kind != "ticket":
		box.text = String(it.id).replace("_", " ")
	box.pressed.connect(func(): _item_click(it))
	return box


## A card burns (the flame the enemies set on a spell, around the card and its enlarged copy) while the mouse is on it.
func _burn_card(card: SpellCard, on: bool) -> void:
	if not is_instance_valid(card) or card.ignited == on:
		return
	card.ignited = on
	card.refresh()
	if on and is_instance_valid(card._zoom):
		card._sync_zoom()


func _pulse_item(rec: Dictionary, k: int) -> void:
	var n: Control = rec.node
	var tw := n.create_tween().set_loops()
	tw.tween_property(n, "modulate", Color(1, 1, 1), 0.0).set_delay(0.12 * k)
	tw.tween_property(n, "modulate", Color(1.4, 1.32, 1.05), 0.55).set_trans(Tween.TRANS_SINE)
	tw.tween_property(n, "modulate", Color(1, 1, 1), 0.55).set_trans(Tween.TRANS_SINE)
	rec["tw"] = tw


func _item_hover(view: Control, text: String, on: bool) -> void:
	if _busy:
		return
	var rec := {}
	for r: Dictionary in _item_views:
		if r.node == view:
			rec = r
	_hide_tag()
	if rec.is_empty() or rec.get("taken", false):
		return
	if on:
		if rec.get("tw") != null:
			(rec.tw as Tween).kill()
		view.modulate = Color(1.5, 1.4, 1.1)
		Audio.play("ui_hover", -8.0)
		_tag = make_tag(text, true)
		_tag.z_index = 4000
		add_child(_tag)
		await get_tree().process_frame
		if is_instance_valid(_tag) and is_instance_valid(view):
			var src: Control = view  # (a spell card grows when it is hovered: the plaque stands above the enlarged copy, never under it)
			if view is SpellCard and is_instance_valid((view as SpellCard)._zoom):
				src = (view as SpellCard)._zoom
			var r := src.get_global_rect()
			if src != view:
				r = Rect2(src.position, src.size)  # (the enlarged copy's FINAL box: it is still growing, its scale is small this frame)
			_tag.position = Vector2(clampf(r.get_center().x - _tag.size.x / 2.0, 10.0, 1910.0 - _tag.size.x), maxf(r.position.y - _tag.size.y - 10.0, 6.0))
	else:
		_pulse_item(rec, 0)


func _item_click(it: Dictionary) -> void:
	if _busy:
		return
	if _offer_back:
		_busy = true
		_hide_tag()
		Audio.play("ui_click")
		traded.emit(String(it.id))
		return
	var opt := int(it.opt)
	var picks: Array = _item_picks.get(opt, [])
	for r: Dictionary in _item_views:
		if r.id == String(it.id) and r.opt == opt and not r.get("taken", false) and picks.size() < int(it.need):
			r["taken"] = true
			if r.tw != null:
				(r.tw as Tween).kill()
			(r.node as Control).modulate = Color(0.45, 0.45, 0.45)
			(r.node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
			picks.append(String(it.id))
			break
	_item_picks[opt] = picks
	var lay: Dictionary = LAYOUTS.get(String(ev.get("id", "")), {})
	var sfx := String(lay.get("item_sfx", ""))
	Audio.play(sfx if sfx != "" else "ui_click")
	if picks.size() >= int(it.need):
		_busy = true
		stop_voice()
		_hide_tag()
		if sfx != "":
			await get_tree().create_timer(0.9).timeout  # (the card burns for a moment)
		item_picked.emit(opt, picks)


## What the chosen option did, told on the stage itself: the choices go, the words replace the hint panel's story, (how: the cacti burn away, or break to pieces), and
## a Continue button comes up. `how`: "burn" (the cacti catch fire) or "shatter" (they break to pieces). `continued` is emitted when it is pressed.
func show_result(text: String, how := "", keep_items := false, card := {}, card_before := {}) -> void:
	_busy = true
	_result_text = text
	_hide_tag()
	_drop_opt_tags()
	if is_instance_valid(_box) and _box.modulate.a < 1.0:
		_box.create_tween().tween_property(_box, "modulate:a", 1.0, 0.25)  # (back for the result's words)
	for n in _choice_ui:
		if is_instance_valid(n) and n != _btn_row:
			n.queue_free()
	_choice_ui.clear()
	for c in _btn_row.get_children():
		c.queue_free()
	# the stage dims; the box (and what the result shows) stays bright
	if is_instance_valid(_offer_dim):
		_offer_dim.queue_free()
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.0)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	move_child(_dim, _box.get_index())
	var spot_lit := String(LAYOUTS.get(String(ev.get("id", "")), {}).get("spotlight", "")) != ""  # (the theatre light dims the stage already)
	_dim.create_tween().tween_property(_dim, "color:a", 0.0 if how == "skip" or spot_lit else 0.55, 0.35)  # (a 20+ throw is told like any other throw)  # (a 20+ throw is told like any other throw)
	if not keep_items:
		for r: Dictionary in _item_views:
			if is_instance_valid(r.node):
				(r.node as Control).queue_free()
		_item_views.clear()
	speak(text)
	if not card.is_empty():  # (a spell you learned: its card stands where the items stood)
		var c := SpellCard.make(card_before if not card_before.is_empty() else card)  # (a card that is about to change shows how it was)
		c.zoom = CENTER_ZOOM
		c.set_anchors_preset(Control.PRESET_TOP_LEFT)
		c.position = Vector2(960.0 - SpellCard.W * CENTER_ZOOM / 2.0, _center_cards_y() - 150.0)  # (up, so Continue does not cover it)
		_card_node = c
		_card_after = card if not card_before.is_empty() else {}
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
		_item_views.append({"node": c, "opt": -1, "id": "", "tw": null})
	if how == "skip" and is_instance_valid(_box):
		_box.modulate.a = 0.0  # (the count is told once the stone has stopped)
	# the words come at once, as the choice is made (the user 2026-12-06: never wait on the stage's little scene);
	# the scene plays under them, and the button to go on comes once it is over
	_page_text(text, [])
	while _outro_running and is_inside_tree():  # (the choice's farewell finishes first: the result's scene follows it)
		await get_tree().process_frame
	if how == "burn":
		await _burn_props()
	elif how == "shatter":
		Audio.play("sfx_hurt_grunt", 0.0)  # (the thorns hurt)
		await _shatter_props()
	elif how in ["boy_wins", "girl_wins", "toys"]:
		await _shed_scene(how)
	elif how.begins_with("vine_") or how.begins_with("bridge_") or how.begins_with("turtle_"):
		await _react(how)
	elif how != "":
		await _react_more(how)
	if result_artifact != "" and card.is_empty():  # (an artifact you were given: its card stands where the items stood)
		var ac := ArtifactCard.make(Artifacts.view(result_artifact, false))
		ac.set_anchors_preset(Control.PRESET_TOP_LEFT)
		ac.scale = Vector2.ONE * 0.8
		ac.position = Vector2(960.0 - ArtifactCard.W * 0.4, _center_cards_y() - 150.0)
		ac.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(ac)
		_item_views.append({"node": ac, "opt": -1, "id": "", "tw": null})
	var b := dialogue_button(continue_label, func():
		stop_voice()
		if _fly_on_continue:
			_fly_on_continue = false
			for c in _btn_row.get_children():
				if c is Button:
					(c as Button).disabled = true
			await _turtle_flies_off()
		continued.emit())
	b.custom_minimum_size = Vector2(0, 48)
	_page_last = [b]  # (the words are up already: only the button joins them, on their last page)
	if _page_i >= _pages.size() - 1:
		_btn_row.add_child(b)
		_even_buttons()
		await get_tree().process_frame
		_fit_box()
	if is_instance_valid(_box) and _box.modulate.a < 1.0:
		_box.create_tween().tween_property(_box, "modulate:a", 1.0, 0.25)


## The Whispering Well's grudge, after its words have been read: one of your spells flies up from the bottom of the screen,
## a ball of light rises out of the well and splashes onto it, and becomes a Water in its cost (`before` -> `after`).
## Then only Next is left, under the dimmed stage. Await it: the caller connects `continued` once it returns.
func curse_card(before: Dictionary, after: Dictionary) -> void:
	for c in _btn_row.get_children():
		c.queue_free()
	_hint_body.visible = false
	if is_instance_valid(_box):
		_box.create_tween().tween_property(_box, "modulate:a", 0.0, 0.25)
	# 1. the card flies up from the bottom middle
	var card := SpellCard.make(before)
	card.zoom = CENTER_ZOOM
	card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.z_index = 50
	var home := Vector2(960.0 - SpellCard.W * CENTER_ZOOM / 2.0, 330.0)
	card.position = Vector2(home.x, 1120.0)
	add_child(card)
	Audio.play("sfx_card_hit", -6.0, 1.2)
	var up := create_tween()
	up.tween_property(card, "position", home, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await up.finished
	await get_tree().create_timer(0.35).timeout
	# 2. the card as it will be, measured where it stands (its new Water slot is the last of its pattern)
	var nc := SpellCard.make(after)
	nc.zoom = CENTER_ZOOM
	nc.set_anchors_preset(Control.PRESET_TOP_LEFT)
	nc.position = home
	nc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nc.z_index = 50
	add_child(nc)
	await get_tree().process_frame
	await get_tree().process_frame
	nc.visible = false
	var slot: Control = nc._pat.get_child(nc._pat.get_child_count() - 1) if nc._pat != null and nc._pat.get_child_count() > 0 else null
	var to := slot.get_global_rect().get_center() if slot != null else nc.get_global_rect().get_center()
	var px := slot.size.x if slot != null and slot.size.x > 8.0 else 36.0
	# 3. a ball of light out of the well, up, then down onto the card, where it splashes and becomes the Water
	var well := _prop_role("well")
	var from := Vector2(960.0, 500.0)
	if not well.is_empty():
		var wn: TextureRect = well.node
		from = wn.position + Vector2(wn.size.x / 2.0, wn.size.y * 0.55)
	var ball := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.97, 0.8)
	sb.set_corner_radius_all(64)
	sb.shadow_color = Color(1.0, 0.9, 0.5, 0.8)
	sb.shadow_size = 18
	ball.add_theme_stylebox_override("panel", sb)
	ball.size = Vector2(px, px)
	ball.pivot_offset = ball.size / 2.0
	ball.position = from - ball.size / 2.0
	ball.scale = Vector2.ONE * 0.3
	ball.z_index = 60
	ball.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ball)
	Audio.play("elem_pickup", 0.0, 0.8)
	var rise := create_tween().set_parallel(true)
	rise.tween_property(ball, "position", from + Vector2(0.0, -200.0) - ball.size / 2.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	rise.tween_property(ball, "scale", Vector2.ONE * 1.4, 0.6)
	await rise.finished
	var fall := create_tween().set_parallel(true)
	fall.tween_property(ball, "position", to - ball.size / 2.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(ball, "scale", Vector2.ONE, 0.55)
	await fall.finished
	# the splash: a burst of light, the drops, and the Water is there
	Audio.play("wooden_ball_swap", -2.0)
	for k in 10:
		var drop := Panel.new()
		var ds := StyleBoxFlat.new()
		ds.bg_color = Color(0.75, 0.9, 1.0) if k % 2 == 0 else Color(1.0, 0.97, 0.8)
		ds.set_corner_radius_all(16)
		drop.add_theme_stylebox_override("panel", ds)
		drop.size = Vector2(10, 10)
		drop.position = to - drop.size / 2.0
		drop.z_index = 61
		drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(drop)
		var dir := Vector2.from_angle(TAU * k / 10.0 + randf_range(-0.2, 0.2)) * randf_range(50.0, 95.0)
		var dt := drop.create_tween().set_parallel(true)
		dt.tween_property(drop, "position", drop.position + dir, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		dt.tween_property(drop, "modulate:a", 0.0, 0.45)
		dt.chain().tween_callback(drop.queue_free)
	nc.visible = true
	card.queue_free()
	ball.queue_free()
	var pop := create_tween()
	nc.pivot_offset = nc.size / 2.0
	pop.tween_property(nc, "scale", Vector2(1.08, 1.08), 0.1)
	pop.tween_property(nc, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_item_views.append({"node": nc, "opt": -1, "id": "", "tw": null})
	await get_tree().create_timer(0.6).timeout
	# 4. only Next is left (the stage stays dim)
	if is_instance_valid(_box):
		_box.create_tween().tween_property(_box, "modulate:a", 1.0, 0.25)
	var b := dialogue_button("Next", func(): stop_voice(); continued.emit())
	b.custom_minimum_size = Vector2(0, 48)
	_page_text("", [b])


## The tree and the bridge react to what you did, right on the stage.
func _react(how: String) -> void:
	var tree := _prop_role("tree")
	var bridge := _prop_role("bridge")
	var bush := _prop_role("bush")
	match how:
		"vine_damage":  # a blast: the tree shakes, the vine is gone, and Leaves fall
			_shake_prop(tree, 0.07, 8)
			Audio.play("sfx_damage_hit", -2.0)
			_shake(8.0)
			await get_tree().create_timer(0.55).timeout
			_swap_pic(tree, "event_tree_free")
			_flash(tree, Color(1.5, 1.3, 0.9))
			Audio.play("sfx_coin_bag_spill", 0.0)  # (the same bag of coins as the bear's)
			_leaf_fall(tree, 14)
		"vine_defense":  # a barrier: the tree shakes, the vine is gone, and its fruit heals you (the hearts fly down to the HP bar)
			_shake_prop(tree, 0.04, 6)
			Audio.play("sfx_aegis_up", -2.0)
			await get_tree().create_timer(0.55).timeout
			_swap_pic(tree, "event_tree_free")
			_flash(tree, Color(0.8, 1.2, 1.5))
			_heal_flight(tree)
		"vine_utility":  # it does nothing: the tree does not move or change
			pass
		"turtle_help":  # you flip him over: he lands on his feet with a thud, shakes himself and flies off
			var turtle := _prop_role("turtle")
			if not turtle.is_empty():
				turtle["gone"] = true
				var tn: TextureRect = turtle.node
				_swap_pic(turtle, "enemy:winged_tortoise")
				tn.pivot_offset = tn.size / 2.0
				tn.rotation = PI
				var ttw := create_tween()
				ttw.tween_property(tn, "rotation", TAU, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				ttw.tween_callback(func():
					tn.rotation = 0.0
					Audio.play("wooden_ball_colide", 0.0, 0.7)
					_shake(10.0))
				await ttw.finished
				_fly_on_continue = true  # (he stays to say his piece; he flies off when you answer him: show_result's button)
		"bridge_ok":  # across: the bridge springs
			if not bridge.is_empty():
				var n2: TextureRect = bridge.node
				var tw2 := create_tween()
				tw2.tween_property(n2, "scale", Vector2(1.04, 0.97), 0.1)
				tw2.tween_property(n2, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_flash(bridge, Color(1.3, 1.25, 0.9))
			Audio.play("sfx_draw_element", 0.0)  # (the game's own Essence reward sound)
			await _reward_flight(bridge)
		"bridge_fail":  # the bog: the bridge dips and the water splashes
			_shake_prop(bridge, 0.03, 6)
			if not bridge.is_empty():
				var n3: TextureRect = bridge.node
				var tw3 := create_tween()
				tw3.tween_property(n3, "position:y", n3.position.y + 26.0, 0.15)
				tw3.tween_property(n3, "position:y", n3.position.y, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			Audio.play("sfx_water_splash", 0.0)  # (into the bog)
			_shake(10.0)
			await get_tree().create_timer(0.8).timeout
			await _soak_flight(bridge)
		"bridge_around":  # the thorns: the bush rustles
			_shake_prop(bush, 0.08, 8)
			Audio.play("sfx_bleed_tick", -4.0)
	await get_tree().create_timer(1.3).timeout


## The older "?" events (batch 2) answer what you did on the stage itself: `how` is the stage's word for it (see LAYOUTS "result_how" and how_for_result).
func _react_more(how: String) -> void:
	var well := _prop_role("well")
	var stump := _prop_role("stump")
	var idol := _prop_role("idol")
	var bard := _prop_role("bard")
	match how:
		"well_toss":  # two coins go down the well, the water clears, and its warmth comes back to you (heal)
			Audio.play("sfx_coin_bag_spill", -2.0)
			await _fly_icons("icon_amber", PuppetTopHud.TRAY.get_center(), _center_of(well) + Vector2(0, -120), 2, 38.0)
			Audio.play("sfx_water_splash", 0.0)
			_shake_prop(well, 0.02, 4)
			_flash(well, Color(0.8, 1.2, 1.5))
			await get_tree().create_timer(0.4).timeout
			await _heal_flight(well)
		"well_drink":  # it was not water
			_shake_prop(well, 0.04, 6)
			_flash(well, Color(0.6, 1.3, 0.5))
			Audio.play("sfx_hurt_grunt", -4.0)
			_shake(6.0)
		"well_jump":  # a splash, and the ghost's curses echo up the well
			_shake_prop(well, 0.03, 6)
			Audio.play("sfx_water_splash", 2.0)
			_shake(14.0)
			await get_tree().create_timer(0.6).timeout
			_shake_prop(well, 0.05, 10)
			_flash(well, Color(0.7, 1.0, 1.4))
		"pond_wet":  # the pond fills up and the wisp splashes about
			var pond := _prop_role("pond")
			_swap_pic(pond, "event_pond_full")
			Audio.play("sfx_water_splash", 0.0)
			_flash(pond, Color(0.8, 1.2, 1.5))
			_hop(_prop_role("wisp"), 3)
			await get_tree().create_timer(0.8).timeout
		"pond_dry":  # still dry: the wisp splutters
			_shake_prop(_prop_role("wisp"), 0.07, 8)
			Audio.play("sfx_hurt_grunt", -4.0, 1.3)
		"sprite_help":  # he shoots up, ready for a fight
			var sp := _prop_role("sprite")
			if not sp.is_empty():
				sp["gone"] = true
				var tw := create_tween().set_parallel(true)
				tw.tween_property(sp.node, "position:y", float((sp.node as Control).position.y) - 70.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_property(sp.node, "scale", Vector2.ONE * 1.25, 0.5)
			Audio.play("sfx_aegis_up", -2.0)
			_flash(sp, Color(1.4, 1.4, 1.6))
		"sprite_sad":  # he stops crying and drifts off, small and quiet
			var sp2 := _prop_role("sprite")
			if not sp2.is_empty():
				sp2["gone"] = true
				_run_off(sp2, 2.4, 6.0, true)
		"mush_bad", "mush_good", "mush_great":
			var ring := _prop_role("ring")
			Audio.play("event_mushroom_bite", -2.0)
			_shake_prop(ring, 0.03, 4)
			await get_tree().create_timer(0.35).timeout
			if how == "mush_bad":
				_flash(ring, Color(0.6, 1.2, 0.4))
				Audio.play("sfx_hurt_grunt", -4.0)
				_shake(8.0)
			else:
				_flash(ring, Color(1.5, 1.4, 0.8) if how == "mush_great" else Color(1.3, 1.25, 1.0))
				if how == "mush_great":
					Audio.play("sfx_aegis_up", 0.0)
				await _heal_flight(ring)
		"reach_bottle":
			Audio.play("event_stump_knock", -2.0)
			_shake_prop(stump, 0.03, 4)
			await get_tree().create_timer(0.4).timeout
			Audio.play("sfx_draw_element", -2.0)
			await _fly_icons(_bottle_tex(), _center_of(stump), PuppetTopHud.TRAY.get_center(), 1, 60.0)
		"reach_leaves":
			Audio.play("event_stump_knock", -2.0)
			_shake_prop(stump, 0.03, 4)
			Audio.play("sfx_coin_bag_spill", 0.0)
			_leaf_fall(stump, 12)
		"reach_bite":
			Audio.play("event_stump_knock", -2.0)
			_shake_prop(stump, 0.07, 8)
			_flash(stump, Color(1.5, 0.8, 0.8))
			Audio.play("event_bite", 0.0)
			Audio.play("sfx_hurt_grunt", -2.0)
			_shake(12.0)
		"reach_artifact":
			Audio.play("event_stump_knock", -2.0)
			_shake_prop(stump, 0.03, 4)
			_flash(stump, Color(1.5, 1.4, 0.8))
			Audio.play("sfx_aegis_up", 0.0)
		"throw_fight":  # something mean in there
			Audio.play("event_glass_break", -3.0)
			await get_tree().create_timer(0.35).timeout
			_shake_prop(stump, 0.08, 10)
			_flash(stump, Color(1.5, 0.7, 0.7))
			Audio.play("sfx_hurt_grunt", -2.0, 0.7)
			_shake(14.0)
		"throw_quiet":  # a long way down
			Audio.play("event_glass_break", -14.0, 0.8)
		"throw_bottles":  # three broken ones come flying back
			Audio.play("event_glass_break", -3.0)
			await get_tree().create_timer(0.4).timeout
			_shake_prop(stump, 0.05, 6)
			await _fly_icons(_bottle_tex(), _center_of(stump), PuppetTopHud.TRAY.get_center(), 3, 56.0, Color(0.7, 0.7, 0.7))
		"bard_angry":  # a sour chord
			Audio.play("event_lute_sour", 0.0)
			_shake_prop(bard, 0.07, 12)
			_flash(bard, Color(1.5, 0.8, 0.8))
			_shake(10.0)
		"bard_song":  # a little song
			_hop(bard, 2)
			await get_tree().create_timer(0.8).timeout
			await _heal_flight(bard)
		"bard_lute":  # the lute is yours
			var lute := _prop_role("lute")
			Audio.play("sfx_coin_bag_spill", 0.0)
			await _fly_icons("icon_amber", PuppetTopHud.TRAY.get_center(), _center_of(bard), 8, 36.0)
			if not lute.is_empty():
				lute["gone"] = true
				var tw2 := create_tween().set_parallel(true)
				tw2.tween_property(lute.node, "position", PuppetTopHud.TRAY.get_center() - (lute.node as Control).size / 2.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw2.tween_property(lute.node, "scale", Vector2.ONE * 0.3, 0.8)
				tw2.tween_property(lute.node, "modulate:a", 0.0, 0.3).set_delay(0.5)
		"idol_curse":  # the box comes free, and the idol's grin lights up a sickly purple: no bite, two curses
			_shake_prop(idol, 0.03, 4)
			Audio.play("wooden_ball_colide", 0.0, 0.8)
			await get_tree().create_timer(0.35).timeout
			_flash(idol, Color(1.2, 0.6, 1.5))
			Audio.play("sfx_aegis_up", -4.0, 0.6)
			_shake(6.0)
		"idol_bite", "idol_leaves":
			_shake_prop(idol, 0.05, 5)
			Audio.play("event_bite", 0.0)
			Audio.play("sfx_hurt_grunt", -3.0)
			_flash(idol, Color(1.5, 0.8, 0.8))
			_shake(14.0)
			if how == "idol_leaves":
				await get_tree().create_timer(0.5).timeout
				Audio.play("sfx_coin_bag_spill", 0.0)
				await _fly_icons("icon_amber", _center_of(idol) + Vector2(0, 90), PuppetTopHud.TRAY.get_center(), 10, 36.0)
		"idol_gift":  # the coins go into the bowl, and the jaw lets go
			Audio.play("sfx_coin_bag_spill", 0.0)
			await _fly_icons("icon_amber", PuppetTopHud.TRAY.get_center(), _center_of(idol) + Vector2(0, 90), 10, 36.0)
			await get_tree().create_timer(0.3).timeout
			_shake_prop(idol, 0.03, 4)
			_flash(idol, Color(1.4, 1.3, 0.9))
			Audio.play("wooden_ball_colide", 0.0, 1.2)
		"bed_toss":  # the torch is planted beside the tent (the pointer is the arrow again), and you sleep soundly
			_drop_torch_cursor()
			var bed := _prop_role("bed")
			_swap_pic(bed, "event_tent_torch")
			if not bed.is_empty():
				bed["lit"] = 1.0
				(bed.node as Control).modulate = Color(1.6, 1.4, 1.2)
				create_tween().tween_property(bed.node, "modulate", Color.WHITE, 0.6)
			Audio.play("wooden_ball_colide", 0.0, 0.8)
			_shake(6.0)
			Audio.play("sfx_cocoon_roll", -6.0)
			_shake_prop(bed, 0.015, 4)
			await get_tree().create_timer(0.6).timeout
			await _heal_flight(bed)
		"orb_red", "orb_blue", "orb_green":
			await _orb_touch(how)
		"watch_camp":  # smoke rises from the camp
			var camp := _prop_role("camp")
			_hop(camp, 2)
			_flash(camp, Color(1.3, 1.25, 1.0))
			Audio.play("sfx_scene_prepare_short_1", -3.0)
		"watch_monster":  # it has seen you
			var giant := _prop_role("giant")
			_shake_prop(giant, 0.03, 8)
			for i in 3:
				Audio.play("wooden_ball_colide", 2.0, 0.55)
				_shake(14.0)
				await get_tree().create_timer(0.4).timeout
		"watch_cart":  # the merchant's sign: a jingle of his cart
			var cart := _prop_role("cart")
			_hop(cart, 2)
			_flash(cart, Color(1.3, 1.25, 1.0))
			Audio.play("shop_cart_roll", -6.0)
		"skip":  # the last throw of the lake (20 skips or more: the spirit's gift)
			await _skip_hops(_skips_in(_result_text))
	await get_tree().create_timer(1.0).timeout


## The three lights: the one you touch flies into you and does its thing; the other two go out.
func _orb_touch(how: String) -> void:
	var mine := _prop_role(how)
	for r: Dictionary in _props:
		if String(r.role).begins_with("orb_"):
			r["gone"] = true
			if r.role != how:
				create_tween().tween_property(r.node, "modulate:a", 0.0, 0.6)
				if r.glow != null:
					create_tween().tween_property(r.glow, "modulate:a", 0.0, 0.6)
	if mine.is_empty():
		return
	var n: TextureRect = mine.node
	n.pivot_offset = n.size / 2.0
	if how == "orb_red":
		await _heal_flight(mine)
	elif how == "orb_blue":
		Audio.play("sfx_aegis_up", 0.0)
	else:
		Audio.play("sfx_draw_element", 0.0)
	var tw := create_tween().set_parallel(true)
	if mine.glow != null:
		tw.tween_property(mine.glow, "position", PuppetTopHud.TRAY.get_center() - (mine.glow as Control).size / 2.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(mine.glow, "modulate:a", 0.0, 0.9)
	var to := PuppetTopHud.TRAY.get_center() - n.size / 2.0
	tw.tween_property(n, "position", to, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(n, "scale", Vector2.ONE * 0.3, 0.9)
	tw.tween_property(n, "modulate:a", 0.0, 0.25).set_delay(0.7)
	await tw.finished
	_shake(6.0)


func _center_of(r: Dictionary) -> Vector2:
	if r.is_empty():
		return Vector2(960, 500)
	var n: Control = r.node
	return n.position + n.size / 2.0


## The Hollow Stump (the user 2026-12-05): the box goes away and three marbles, one of each colour, stand before the
## stump (a colour you have none of is greyed). The one you click is thrown into the hollow, the stump rumbles three
## times, and spits a marble of that colour back out, carved: `swap.call(colour)` makes it (in your bag). It then
## floats beside the stump while you read what happened. Returns the new marble.
func stump_marble(have: Array, swap: Callable) -> Dictionary:
	_busy = true
	_props_locked = true
	_hide_tag()
	_drop_opt_tags()
	var bt := _box.create_tween()
	bt.tween_property(_box, "modulate:a", 0.0, 0.25)
	bt.tween_callback(func(): _box.visible = false)
	var stump := _prop_role("stump")
	var hole := Vector2(960, 480)
	if not stump.is_empty():
		var sn: Control = stump.node
		hole = sn.position + sn.size * sn.scale * Vector2(0.5, 0.48)
	var hint := UiTheme.label("Throw a marble in", 34, Color(1, 0.92, 0.7))
	hint.add_theme_constant_override("outline_size", 10)
	hint.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.size = Vector2(1920, 50)
	hint.position = Vector2(0, 760)
	hint.z_index = 45
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)
	var px := 120.0
	var views := []
	var chosen := [""]
	var cols := ["F", "W", "A"]
	for i in 3:
		var c: String = cols[i]
		var mv := MarbleView.make({"c": c, "sym": ""}, px)
		mv.pivot_offset = Vector2(px, px) / 2.0
		mv.position = Vector2(960.0 + (i - 1) * 220.0, 900.0) - Vector2(px, px) / 2.0
		mv.z_index = 45
		mv.scale = Vector2.ZERO
		add_child(mv)
		views.append(mv)
		if c in have:
			mv.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			mv.pressed.connect(func(): if chosen[0] == "": chosen[0] = c)
			mv.mouse_entered.connect(func(): if chosen[0] == "": mv.create_tween().tween_property(mv, "scale", Vector2.ONE * 1.15, 0.12))
			mv.mouse_exited.connect(func(): if chosen[0] == "": mv.create_tween().tween_property(mv, "scale", Vector2.ONE, 0.12))
		else:
			mv.modulate = Color(0.45, 0.45, 0.45, 0.7)
			mv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mv.tooltip_text = "You have no marble of this colour"
		var tw := mv.create_tween()
		tw.tween_interval(0.12 * i + 0.2)
		tw.tween_property(mv, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	while chosen[0] == "":
		await get_tree().process_frame
	var pick: String = chosen[0]
	Audio.play("ui_click", -6.0)
	hint.create_tween().tween_property(hint, "modulate:a", 0.0, 0.2)
	var thrown: MarbleView = views[cols.find(pick)]
	for v: MarbleView in views:
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if v != thrown:
			v.create_tween().tween_property(v, "modulate:a", 0.0, 0.25)
	# the throw: a wind-up, then an arc into the hollow, shrinking as it goes in
	var from := thrown.position + Vector2(px, px) / 2.0
	var wind := thrown.create_tween()
	wind.tween_property(thrown, "scale", Vector2(1.2, 0.85), 0.12)
	wind.tween_property(thrown, "scale", Vector2.ONE, 0.08)
	await wind.finished
	Audio.play("sfx_draw_element", -4.0)
	var mid := (from + hole) / 2.0 + Vector2(0, -260)
	var fly := thrown.create_tween().set_parallel(true)
	fly.tween_method(func(v: float) -> void:
		thrown.position = from.lerp(mid, v).lerp(mid.lerp(hole, v), v) - Vector2(px, px) / 2.0, 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	fly.tween_property(thrown, "scale", Vector2.ONE * 0.35, 0.55).set_ease(Tween.EASE_IN)
	fly.tween_property(thrown, "rotation", TAU * 1.5, 0.55)
	fly.tween_property(thrown, "modulate", Color(0.4, 0.35, 0.3, 0.0), 0.15).set_delay(0.45)
	await fly.finished
	Audio.play("event_stump_knock", -6.0, 1.2)
	await get_tree().create_timer(0.35).timeout
	# rumble, grumble, rumble
	for k in 3:
		_shake_prop(stump, 0.025 + 0.012 * k, 6 + 2 * k)
		Audio.play("event_stump_knock", -6.0 + 3.0 * k, 0.75 + 0.08 * k)
		if k == 2:
			_shake(5.0)
		await get_tree().create_timer(0.5 if k < 2 else 0.6).timeout
	var m: Dictionary = swap.call(pick)
	for v: MarbleView in views:
		v.queue_free()
	hint.queue_free()
	if m.is_empty():
		_box.visible = true
		return m
	# it comes flying back out, carved, and settles beside the stump
	var back := MarbleView.make(m, px)
	back.pivot_offset = Vector2(px, px) / 2.0
	back.z_index = 45
	back.scale = Vector2.ONE * 0.3
	back.position = hole - Vector2(px, px) / 2.0
	add_child(back)
	_flash(stump, Color(1.4, 1.3, 1.0))
	Audio.play("sfx_aegis_up", -4.0)
	var rest := hole + Vector2(360, 40)
	var top := (hole + rest) / 2.0 + Vector2(0, -280)
	var out := back.create_tween().set_parallel(true)
	out.tween_method(func(v: float) -> void:
		back.position = hole.lerp(top, v).lerp(top.lerp(rest, v), v) - Vector2(px, px) / 2.0, 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	out.tween_property(back, "scale", Vector2.ONE * 1.25, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	out.tween_property(back, "rotation", -TAU, 0.6)
	await out.finished
	var bob := back.create_tween().set_loops()
	bob.tween_property(back, "position:y", back.position.y - 10.0, 0.9).set_trans(Tween.TRANS_SINE)
	bob.tween_property(back, "position:y", back.position.y, 0.9).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(0.35).timeout
	_box.visible = true
	return m


## A name of a bottle's picture that exists (the broken ones have none of their own).
func _bottle_tex() -> String:
	return "water_flask" if UiSkin.tex("water_flask") != null else "icon_heart"


## `n` small pictures fly one after another from `from` to `to` along a bent path (awaits the last of them).
func _fly_icons(tex_name: String, from: Vector2, to: Vector2, n: int, px: float, tint := Color.WHITE) -> void:
	var tex: Texture2D = UiSkin.tex(tex_name)
	if tex == null:
		return
	for i in n:
		var c := TextureRect.new()
		c.texture = tex
		c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		c.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		c.size = Vector2(px, px)
		c.pivot_offset = c.size / 2.0
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.z_index = 40
		c.modulate = Color(tint.r, tint.g, tint.b, 0.0)
		c.position = from - c.size / 2.0
		add_child(c)
		var bend := Vector2(randf_range(-140.0, 140.0), randf_range(-170.0, -40.0))
		var tw := create_tween()
		tw.tween_interval(0.1 * i)
		tw.tween_property(c, "modulate:a", 1.0, 0.06)
		tw.tween_method(func(v: float) -> void:
			var mid := (from + to) / 2.0 + bend
			c.position = from.lerp(mid, v).lerp(mid.lerp(to, v), v) - c.size / 2.0, 0.0, 1.0, 0.8).set_trans(Tween.TRANS_SINE)
		tw.tween_property(c, "modulate:a", 0.0, 0.1)
		tw.tween_callback(c.queue_free)
	await get_tree().create_timer(0.1 * n + 1.0).timeout


## How many times the stone skipped, from the lake's words (0: none told).
static func _skips_in(text: String) -> int:
	var m := RegEx.create_from_string("skips (\\d+) time").search(text)
	return int(m.get_string(1)) if m != null else 0


## Where the marks of star_end_skipping.png lie on the lake picture (fractions of its size): the stone first touches the water at SKIP_START_X and stops at SKIP_END_X, along SKIP_AT_Y.
const SKIP_START_X := 0.1363
const SKIP_END_X := 0.8620
const SKIP_AT_Y := 0.3805


## One of the three water splashes (Events/skip_splash_N) standing on the water at `at`, `h` px tall: it pops up and fades.
func _water_splash(at: Vector2, h: float) -> void:
	var tex: Texture2D = UiSkin.tex("skip_splash_%d" % randi_range(1, 3))
	if tex == null:
		return
	var sp := TextureRect.new()
	sp.texture = tex
	sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sp.stretch_mode = TextureRect.STRETCH_SCALE
	sp.size = Vector2(tex.get_width() * h / tex.get_height(), h)
	sp.pivot_offset = Vector2(sp.size.x / 2.0, sp.size.y)  # (it grows from the water)
	sp.position = at - Vector2(sp.size.x / 2.0, sp.size.y * 0.92)
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp.z_index = 29
	sp.scale = Vector2(0.4, 0.2)
	sp.modulate.a = 0.0
	add_child(sp)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(sp, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(sp, "modulate:a", 1.0, 0.06)
	tw.chain().tween_property(sp, "modulate:a", 0.0, 0.32).set_delay(0.12)
	tw.chain().tween_callback(sp.queue_free)


## The stone leaves the pile and skips over the lake `n` times (a plink for each), then sinks (20 or more: it reaches the far shore).
func _skip_hops(n: int) -> void:
	var lake := _prop_role("lake")
	var from_pile := _prop_role("pile")
	var tex: Texture2D = UiSkin.tex("event_flat_stone")
	if n <= 0 or lake.is_empty() or tex == null:
		return
	var ln: Control = lake.node
	var stone := TextureRect.new()
	stone.texture = tex
	stone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stone.stretch_mode = TextureRect.STRETCH_SCALE
	stone.size = Vector2(tex.get_width() * 30.0 / tex.get_height(), 30.0)
	stone.pivot_offset = stone.size / 2.0
	stone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stone.z_index = 30
	var surface := ln.position.y + ln.size.y * SKIP_AT_Y  # (the marks painted on star_end_skipping.png: where the stone first touches the water and where it ends)
	var x0 := _center_of(from_pile).x if not from_pile.is_empty() else ln.position.x
	var x1 := ln.position.x + ln.size.x * SKIP_END_X
	var start := Vector2(x0, (from_pile.node as Control).position.y if not from_pile.is_empty() else surface)
	stone.position = start - stone.size / 2.0
	add_child(stone)
	Audio.play("sfx_steal_miss", -8.0, 1.6)
	var hop_t := clampf(2.4 / float(n), 0.09, 0.32)
	var lx0 := ln.position.x + ln.size.x * SKIP_START_X
	for j in n:
		var a := Vector2(lerpf(lx0, x1, float(j) / float(n)), surface) if j > 0 else start
		var b := Vector2(lerpf(lx0, x1, float(j + 1) / float(n)), surface)
		var h := lerpf(70.0, 12.0, float(j) / float(maxi(1, n - 1)))
		var tw := create_tween()
		tw.tween_method(func(v: float) -> void:
			var p := a.lerp(b, v)
			stone.position = Vector2(p.x, p.y - sin(v * PI) * h) - stone.size / 2.0, 0.0, 1.0, hop_t)
		await tw.finished
		Audio.play("event_skip_plink", -6.0, lerpf(0.9, 1.5, float(j) / float(maxi(1, n - 1))))
		_water_splash(b, lerpf(48.0, 26.0, float(j) / float(maxi(1, n - 1))))
	Audio.play("sfx_water_splash", -8.0, 1.4)  # (it sinks, however far it went: nothing special for 20 or more)
	create_tween().tween_property(stone, "modulate:a", 0.0, 0.4)
	await get_tree().create_timer(0.4).timeout
	stone.queue_free()


## The Flying Turtle (the user 2026-12-06): the house lights are down and a spotlight follows him the whole event
## (the fight's StageLight, its beam from the flies), until he is gone.
func _follow_spot() -> void:
	var role := String(LAYOUTS.get(String(ev.get("id", "")), {}).get("spotlight", ""))
	if role == "":
		return
	if not is_instance_valid(_spot_light):  # (its own: the fight's is under the stage's drapes, which it could not dim)
		_spot_light = StageLight.new()
		_spot_light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_spot_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_spot_light)
		move_child(_spot_light, _world.get_index() if is_instance_valid(_world) and _world.get_parent() == self else 0)  # (behind him, over the stage)
	var sl := _spot_light
	var r := _prop_role(role)
	if sl == null or r.is_empty() or not is_instance_valid(r.node):
		return
	var n: Control = r.node
	var at: Vector2 = sl.get_global_transform_with_canvas().affine_inverse() * (n.get_global_transform_with_canvas() * (n.size / 2.0))
	if at.x < -200.0 or at.x > 2120.0 or at.y < -300.0:
		return  # (gone: the lights come back up by themselves)
	sl.focus([Vector3(at.x, at.y, maxf(n.size.x, n.size.y) * 0.62)], 0.3)


var _fly_on_continue := false
var _spot_light: StageLight


## "You're welcome, I guess?": only now he takes off, up and away off the stage (the spotlight after him); the event
## ends once he is out of sight.
func _turtle_flies_off() -> void:
	var turtle := _prop_role("turtle")
	if turtle.is_empty() or not is_instance_valid(turtle.node):
		return
	var tn: TextureRect = turtle.node
	Audio.play("sfx_throw_whoosh", -4.0, 0.8)
	var tw := create_tween()
	tw.tween_property(tn, "position:y", tn.position.y - 40.0, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(tn, "position", Vector2(1920.0 + 200.0, -tn.size.y - 120.0), 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tw.finished
	await get_tree().create_timer(0.3).timeout


## The flying turtle drops to the floor (and stays there): a thud, a small bounce.
func _land(r: Dictionary) -> void:
	if r.is_empty():
		return
	r["landed"] = true
	var n: TextureRect = r.node
	n.rotation = 0.0
	var ground := _feet - n.size.y
	var tw := create_tween()
	tw.tween_property(n, "position:y", ground, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		Audio.play("wooden_ball_colide", 0.0, 0.7)  # (the "cộp")
		_shake(10.0))
	tw.tween_property(n, "position:y", ground - 26.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "position:y", ground, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): Audio.play("wooden_ball_colide", -6.0, 0.9))


## Hearts fly from the prop down to the HP bar, one after the other; the heal sound comes as they arrive.
func _heal_flight(r: Dictionary) -> void:
	var tex: Texture2D = UiSkin.tex("icon_heart")
	if r.is_empty() or tex == null:
		Audio.play("sfx_heal", 0.0)
		return
	var src: TextureRect = r.node
	var from := src.position + Vector2(src.size.x * 0.5, src.size.y * 0.4)
	var to := PuppetTopHud.TRAY.get_center()
	for i in 7:
		var h := TextureRect.new()
		h.texture = tex
		h.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		h.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.size = Vector2(46, 46)
		h.pivot_offset = h.size / 2.0
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.z_index = 40
		h.modulate.a = 0.0
		h.position = from - h.size / 2.0
		add_child(h)
		var bend := Vector2(randf_range(-160.0, 160.0), randf_range(-140.0, 40.0))
		var tw := create_tween()
		tw.tween_interval(0.12 * i)
		tw.tween_property(h, "modulate:a", 1.0, 0.08)
		tw.tween_method(func(v: float) -> void:
			var mid := (from + to) / 2.0 + bend
			var p := from.lerp(mid, v).lerp(mid.lerp(to, v), v)  # (a bent path)
			h.position = p - h.size / 2.0
			h.scale = Vector2.ONE * lerpf(1.0, 0.5, v), 0.0, 1.0, 0.8).set_trans(Tween.TRANS_SINE)
		tw.tween_property(h, "modulate:a", 0.0, 0.12)
		tw.tween_callback(h.queue_free)
	await get_tree().create_timer(0.12 * 7 + 0.6).timeout
	Audio.play("sfx_heal", 0.0)


## A drop of Water leaves the river of the picture, flies into the soaked card and settles in its new place at the end of the pattern.
## The middle of the painted river of the bridge picture (not of its transparent frame).
func _river_point(river: Dictionary) -> Vector2:
	var rn: TextureRect = river.node
	var im: Image = (river.tex as Texture2D).get_image()
	if im.is_compressed():
		im.decompress()
	var used := im.get_used_rect()
	var sx := rn.size.x / float(im.get_width())
	var sy := rn.size.y / float(im.get_height())
	return rn.position + Vector2((used.position.x + used.size.x * 0.5) * sx, (used.position.y + used.size.y * 0.74) * sy)


## The reward: an Any Essence leaves the river, flies straight up, swells and fades away.
func _reward_flight(river: Dictionary) -> void:
	if river.is_empty():
		return
	var from := _river_point(river)
	var orb := ElementIcon.make("?", 70.0)
	orb.size = Vector2(70, 70)
	orb.pivot_offset = orb.size / 2.0
	orb.z_index = 60
	orb.position = from - orb.size / 2.0
	orb.scale = Vector2.ONE * 0.5
	add_child(orb)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(orb, "position", (from + Vector2(0.0, -330.0)) - orb.size / 2.0, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(orb, "scale", Vector2.ONE * 3.2, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(orb, "modulate:a", 0.0, 0.45).set_delay(0.65)
	await tw.finished
	orb.queue_free()


func _soak_flight(river: Dictionary) -> void:
	if _card_node == null or _card_after.is_empty() or river.is_empty():
		return
	var old := _card_node
	var nc := SpellCard.make(_card_after)
	nc.zoom = old.zoom
	nc.set_anchors_preset(Control.PRESET_TOP_LEFT)
	nc.position = old.position
	nc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(nc)
	await get_tree().process_frame
	await get_tree().process_frame
	nc.visible = false  # (shown when the Water arrives; its slot was measured while it was laid out)
	if not is_instance_valid(old) or not is_instance_valid(nc):
		return
	var slot: Control = nc._pat.get_child(nc._pat.get_child_count() - 1) if nc._pat != null and nc._pat.get_child_count() > 0 else null
	var to := slot.get_global_rect().get_center() if slot != null else nc.get_global_rect().get_center()
	var px := slot.size.x if slot != null and slot.size.x > 8.0 else 36.0
	var from := _river_point(river)
	var orb := ElementIcon.make("W", px * 1.5)
	orb.size = Vector2(px * 1.5, px * 1.5)
	orb.pivot_offset = orb.size / 2.0
	orb.z_index = 60
	orb.position = from - orb.size / 2.0
	orb.scale = Vector2.ONE * 0.4
	add_child(orb)
	Audio.play("elem_pickup", 0.0)
	# first straight up out of the river, growing; then across to its place in the card
	var top := from + Vector2(0.0, -230.0)
	var up := create_tween().set_parallel(true)
	up.tween_property(orb, "position", top - orb.size / 2.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	up.tween_property(orb, "scale", Vector2.ONE * 1.3, 0.55)
	await up.finished
	var tw := create_tween().set_parallel(true)
	tw.tween_property(orb, "position", to - orb.size / 2.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(orb, "scale", Vector2.ONE, 0.7)
	await tw.finished
	Audio.play("wooden_ball_swap", -2.0)
	nc.visible = true
	old.queue_free()
	_card_node = nc
	orb.queue_free()
	var pop := create_tween()
	nc.pivot_offset = nc.size / 2.0
	pop.tween_property(nc, "scale", Vector2(1.06, 1.06), 0.1)
	pop.tween_property(nc, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _flash(r: Dictionary, col: Color) -> void:
	if r.is_empty():
		return
	var n: TextureRect = r.node
	var tw := create_tween()
	tw.tween_property(n, "modulate", col, 0.12)
	tw.tween_property(n, "modulate", Color(r.lit, r.lit, r.lit), 0.5)


func _shake_prop(r: Dictionary, amp: float, times: int) -> void:
	if r.is_empty():
		return
	var n: TextureRect = r.node
	n.pivot_offset = Vector2(n.size.x / 2.0, n.size.y)
	var tw := create_tween()
	for i in times:
		tw.tween_property(n, "rotation", amp * (1.0 if i % 2 == 0 else -1.0), 0.05)
	tw.tween_property(n, "rotation", 0.0, 0.06)


## Leaves (the painted amber leaf) fall off a prop.
func _leaf_fall(r: Dictionary, n: int) -> void:
	var tex: Texture2D = UiSkin.tex("icon_amber")
	if r.is_empty() or tex == null:
		return
	var src: TextureRect = r.node
	for i in n:
		var c := TextureRect.new()
		c.texture = tex
		c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		c.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		c.size = Vector2(34, 34)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.position = src.position + Vector2(randf_range(0.1, 0.9) * src.size.x, randf_range(0.05, 0.4) * src.size.y)
		_world.add_child(c)
		var tw := create_tween().set_parallel(true)
		var fall_to := _feet + randf_range(-6.0, 30.0)
		tw.tween_property(c, "position", Vector2(c.position.x + randf_range(-60.0, 60.0), fall_to), randf_range(0.7, 1.2)).set_delay(randf() * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(c, "rotation", randf_range(-6.0, 6.0), 1.0)
		tw.tween_property(c, "modulate:a", 0.0, 0.4).set_delay(1.4)


func _prop_tagged(tag: String) -> Dictionary:
	for r: Dictionary in _props:
		if String(r.tag) == tag:
			return r
	return {}


## A card standing on the stage (an offered item) drops into the prop tagged `tag` (A Note to Yourself: into the box).
func drop_item_into(tag: String, id: String) -> void:
	var box := _prop_tagged(tag)
	if box.is_empty():
		return
	var to := _center_of(box) + Vector2(0, -(box.node as Control).size.y * 0.2)
	for r: Dictionary in _item_views:
		var n: Control = r.node
		if String(r.id) != id or not is_instance_valid(n):
			continue
		var gp := n.get_global_rect().get_center()
		var par := n.get_parent()
		if par != null:
			par.remove_child(n)
		add_child(n)
		n.z_index = 50
		n.pivot_offset = n.size / 2.0
		n.position = gp - n.size / 2.0
		var mid := (gp + to) / 2.0 + Vector2(0, -220)
		var tw := create_tween().set_parallel(true)
		tw.tween_method(func(v: float) -> void:
			n.position = gp.lerp(mid, v).lerp(mid.lerp(to, v), v) - n.size / 2.0, 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE)
		tw.tween_property(n, "scale", Vector2.ONE * 0.15, 0.6).set_ease(Tween.EASE_IN)
		tw.tween_property(n, "modulate:a", 0.0, 0.15).set_delay(0.45)
		await tw.finished
		n.queue_free()
		_item_views.erase(r)
		_shake_prop(box, 0.03, 4)
		Audio.play("wooden_ball_colide", -2.0, 1.1)
		await get_tree().create_timer(0.3).timeout
		return


func _prop_role(role: String) -> Dictionary:
	for r: Dictionary in _props:
		if r.role == role:
			return r
	return {}


## Whispers: the words of a voice line rise out of the prop that speaks it (the well), one phrase at a time as it is
## said: yellow, drifting slowly up and swaying, each letter bending on a wave (a lure), then fading away fast.
## `spec`: {from: the prop's role, at: [[seconds into the voice, words], ...]}.
const WHISPER_LIFE := 2.6  # seconds a phrase floats
const WHISPER_COL := Color(1.0, 0.86, 0.3)
var _whispers: Array = []  # {node, age, x0, y0, ph}


func _whisper_words(spec: Dictionary) -> void:
	var t0 := Time.get_ticks_msec()
	for w in spec.get("at", []):
		var due := int(float(w[0]) * 1000.0)
		while Time.get_ticks_msec() - t0 < due:
			await get_tree().process_frame
			if not is_inside_tree() or _busy:
				return  # (an option was chosen: the voice is cut, so are its words)
		var src := _prop_role(String(spec.get("from", "")))
		if src.is_empty():
			return
		var n: TextureRect = src.node
		var home: Vector2 = src.home  # (where it stands once it has come on: the first words come while it is still dropping in)
		_whisper(String(w[1]), Vector2(home.x + n.size.x / 2.0, home.y + n.size.y * 0.55))  # (out of its opening)


func _whisper(text: String, at: Vector2) -> void:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_OFF
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override("normal_font_size", 34)
	r.add_theme_color_override("default_color", WHISPER_COL)
	r.add_theme_constant_override("outline_size", 8)
	r.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.0, 0.85))
	r.text = "[wave amp=26.0 freq=3.0 connected=1]%s[/wave]" % text  # (every letter bends on a slow wave)
	r.z_index = 3800
	r.modulate.a = 0.0
	add_child(r)
	await get_tree().process_frame
	if not is_instance_valid(r):
		return
	r.size = r.get_combined_minimum_size()
	r.pivot_offset = r.size / 2.0
	_whispers.append({"node": r, "age": 0.0, "x0": at.x, "y0": at.y, "ph": randf() * TAU})


## The whispers drift up out of the well, swaying and swelling, then fade away fast.
func _move_whispers(d: float) -> void:
	for k in range(_whispers.size() - 1, -1, -1):
		var w: Dictionary = _whispers[k]
		var r: RichTextLabel = w.node
		if not is_instance_valid(r):
			_whispers.remove_at(k)
			continue
		w.age = float(w.age) + d
		var a: float = w.age
		var ph: float = w.ph
		r.position = Vector2(float(w.x0) + sin(a * 2.1 + ph) * 34.0, float(w.y0) - a * 62.0) - r.size / 2.0  # (slowly up, swaying side to side)
		r.rotation = sin(a * 1.6 + ph) * 0.10  # (it leans one way, then the other)
		r.scale = Vector2.ONE * (0.85 + 0.25 * minf(a / WHISPER_LIFE, 1.0)) * Vector2(1.0 + 0.05 * sin(a * 3.3 + ph), 1.0 - 0.05 * sin(a * 3.3 + ph))  # (it swells, and breathes)
		var fade_in := minf(a / 0.35, 1.0)
		var fade_out := clampf((WHISPER_LIFE - a) / 0.55, 0.0, 1.0)  # (then it is gone, fast)
		r.modulate.a = fade_in * fade_out
		if a >= WHISPER_LIFE:
			r.queue_free()
			_whispers.remove_at(k)


## A figure changes its picture (same height, same standing place).
## A prop's picture: an event picture by name, or "enemy:<id>" for a fight enemy's own picture (Enemies/Act1), cropped
## to what is drawn on it (the enemy pictures are square with room around the body), so `h` is the body's height.
static func _stage_tex(img: String) -> Texture2D:
	if not img.begins_with("enemy:"):
		return UiSkin.tex(img)
	var path := "res://assets/Puppet/Enemies/Act1/%s.png" % img.substr(6)
	if not ResourceLoader.exists(path):
		return null
	var full: Texture2D = load(path)
	var at := AtlasTexture.new()
	at.atlas = full
	var im := full.get_image()
	if im.is_compressed():
		im.decompress()
	at.region = Rect2(im.get_used_rect())
	return at


func _swap_pic(r: Dictionary, img: String, flip := false) -> void:
	var tex: Texture2D = _stage_tex(img)
	if r.is_empty() or tex == null:
		return
	var n: TextureRect = r.node
	var cx := n.position.x + n.size.x / 2.0
	n.texture = tex
	n.size = Vector2(tex.get_width() * n.size.y / tex.get_height(), n.size.y)
	n.pivot_offset = Vector2(n.size.x / 2.0, n.size.y)
	n.position.x = cx - n.size.x / 2.0
	n.flip_h = flip


## A figure hops (or runs, bobbing) off the left edge of the stage.
func _run_off(r: Dictionary, secs: float, bob: float, right := false) -> void:
	if r.is_empty():
		return
	var n: TextureRect = r.node
	var x0 := n.position.x
	var y0 := n.position.y
	var x1 := 1920.0 + 80.0 if right else -n.size.x - 80.0
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void:
		n.position = Vector2(lerpf(x0, x1, v), y0 - absf(sin(v * 16.0)) * bob), 0.0, 1.0, secs).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _hop(r: Dictionary, times: int) -> void:
	if r.is_empty():
		return
	var n: TextureRect = r.node
	var y0 := n.position.y
	var tw := create_tween()
	for i in times:
		tw.tween_property(n, "position:y", y0 - 34.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(n, "position:y", y0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## The twins, as the story goes: the boy won (the girl runs off wailing, he is pleased), the girl won (the boy stomps off furious, she holds the candy out), or
## both are pleased with their toys.
func _shed_scene(how: String) -> void:
	var boy := _prop_role("boy")
	var girl := _prop_role("girl")
	match how:
		"boy_wins":  # (she cries and runs off to the right: the picture looks left, so it is flipped; he is pleased)
			_swap_pic(girl, "event_girl_crying", true)
			_swap_pic(boy, "event_boy_happy")
			Audio.play("sfx_scene_prepare_short_3", -4.0)
			_run_off(girl, 1.8, 22.0, true)
			_hop(boy, 3)
		"girl_wins":  # (he turns furious and stomps off to the left; she holds out the candy)
			_swap_pic(boy, "event_boy_angry")
			_swap_pic(girl, "event_girl_candy")
			Audio.play("sfx_scene_prepare_short_1", -4.0)
			_run_off(boy, 2.0, 12.0)
			_hop(girl, 2)
		_:
			_swap_pic(boy, "event_boy_happy")
			_swap_pic(girl, "event_girl_candy")  # (each has a toy: he is pleased, she holds her candy out)
			_hop(boy, 3)
			_hop(girl, 3)
	await get_tree().create_timer(2.1).timeout


## Forcing a way through: every cactus breaks into pieces (one after the other, left to right), the stage shakes.
func _shatter_props() -> void:
	var cacti := _props.filter(func(r: Dictionary) -> bool: return r.tag == "cactus")
	cacti.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.home.x) < float(b.home.x))
	for r: Dictionary in cacti:
		var n: TextureRect = r.node
		n.pivot_offset = n.size / 2.0
		var tw := create_tween()
		tw.tween_property(n, "rotation", 0.08, 0.05)
		tw.tween_property(n, "rotation", -0.08, 0.05)
		PuppetShatter.spawn_picture(_world, n.texture, Rect2(n.position, n.size), n.position.y + n.size.y)
		n.visible = false
		_shake(8.0)
		await get_tree().create_timer(0.07).timeout
	await get_tree().create_timer(1.4).timeout


## Every cactus catches fire (one after the other), glows, chars and is gone, with flames rising off it.
func _burn_props() -> void:
	Audio.play("fire", -2.0)
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.width = 64
	g.height = 64
	var gg := Gradient.new()
	gg.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	g.gradient = gg
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(1.0, 0.9, 0.35, 0.95), Color(1.0, 0.4, 0.08, 0.75), Color(0.25, 0.05, 0.0, 0.0)])
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var cacti := _props.filter(func(r: Dictionary) -> bool: return r.tag == "cactus")
	cacti.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.home.x) < float(b.home.x))  # (the fire runs across the maze)
	var tw := create_tween().set_parallel(true)
	var last := 0.0
	for k in cacti.size():
		var n: TextureRect = cacti[k].node
		var t0 := 0.07 * k
		var fl := CPUParticles2D.new()
		fl.emitting = false
		fl.amount = 34
		fl.lifetime = 0.8
		fl.texture = g
		fl.material = add
		fl.color_ramp = ramp
		fl.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		fl.emission_rect_extents = Vector2(n.size.x * 0.32, 6.0)
		fl.direction = Vector2(0, -1)
		fl.spread = 22.0
		fl.gravity = Vector2(0, -240)
		fl.initial_velocity_min = 60.0
		fl.initial_velocity_max = 150.0
		fl.scale_amount_min = 0.7
		fl.scale_amount_max = 1.5
		fl.position = n.position + Vector2(n.size.x / 2.0, n.size.y * 0.8)
		_world.add_child(fl)
		tw.tween_callback(func(): fl.emitting = true).set_delay(t0)
		tw.tween_property(n, "modulate", Color(1.5, 0.75, 0.3), 0.35).set_delay(t0)
		tw.tween_property(n, "modulate", Color(0.12, 0.08, 0.08), 0.45).set_delay(t0 + 0.35)
		tw.tween_property(n, "modulate:a", 0.0, 0.45).set_delay(t0 + 0.8)
		tw.tween_callback(func(): fl.emitting = false).set_delay(t0 + 1.0)
		tw.tween_callback(fl.queue_free).set_delay(t0 + 1.9)
		last = maxf(last, t0 + 1.25)
	await get_tree().create_timer(last + 0.3).timeout


## The index of the option with these words, -1 if this page has none (the props of an earlier page stay, quietly).
func _option_of(label: String) -> int:
	if label == "":
		return -1
	var opts: Array = ev.get("options", [])
	for i in opts.size():
		if String(opts[i].label) == label:
			return i
	return -1


func _add_spot(at: Vector2, h: float, col := Color(1, 0.95, 0.75, 0.6)) -> TextureRect:
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.width = 256
	g.height = 256
	var grad := Gradient.new()
	grad.colors = PackedColorArray([col, Color(col.r, col.g, col.b, 0.0)])
	g.gradient = grad
	var s := TextureRect.new()
	s.texture = g
	s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var side := maxf(h * 1.6, 300.0)
	s.size = Vector2(side, side)
	s.position = at - s.size / 2.0
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = m
	_world.add_child(s)
	return s


## A prop rolls in from the right edge, slowly, to its place: its first line is said and its cart rolls while it comes, its second when it stops. Then the items come up.
func _roll_in(node: Control, home: Vector2, p: Dictionary) -> void:
	node.position.x = 1920.0 + 40.0
	var secs := float(p.slow)
	var voice := String(p.get("voice_in", ""))
	if voice != "":
		say(voice)
	var cart := String(p.get("sfx_in", ""))
	if cart != "":
		_cart_snd = Audio.play_held(cart, -3.0)
	var tw := create_tween()
	tw.tween_property(node, "position:x", home.x, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw.finished
	if not is_inside_tree():
		return
	Audio.stop_held(_cart_snd, 0.3)
	_arrival_pending = false
	var arrive := String(p.get("voice_arrive", ""))
	if arrive != "":
		say(arrive)
	for n in _choice_ui:
		if is_instance_valid(n):
			n.visible = true


## A prop walks on from the side (or is let down from above) and settles, before the first frame it is already off its place.
## How an event's props and people come on (the user 2026-12-06, as the props of a fight: PuppetStage._come_in): a short
## one pops up from its feet like the cut-out of a pop-up book; a tall one (and every person) is let down from the flies on
## strings, bobs on them, and the strings are pulled back up. ("from" in the layouts no longer matters.)
const POP_MAX_H := 190.0
## Plants always grow up out of the ground, however tall (the user 2026-12-06: the cacti, the farmer's wheat): never let down on strings.
const GROWS := ["cactus", "wheat", "bush", "tree", "mushroom", "flower"]
const PEOPLE := ["bard", "priest", "witch", "farmer", "fisherman", "boy", "girl", "merchant", "recycler", "fairy", "wind_sprite", "deer", "water_wisp"]


## A prop grows up out of the ground (from its feet) after `delay`, with a little overshoot and a rumble.
func _rise(node: Control, delay: float) -> void:
	node.pivot_offset = Vector2(node.size.x / 2.0, node.size.y)
	var sc := node.scale
	node.scale = Vector2(sc.x, 0.0)
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func(): Audio.play("sfx_scene_prepare_short_1", -8.0, 1.1))
	tw.tween_property(node, "scale:y", sc.y, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A prop collapses into the ground: it shudders, then sinks squashed into the floor and is gone.
func _sink(node: Control) -> void:
	node.pivot_offset = Vector2(node.size.x / 2.0, node.size.y)
	var x0 := node.position.x
	var tw := create_tween()
	for i in 4:
		tw.tween_property(node, "position:x", x0 + (7.0 if i % 2 == 0 else -7.0), 0.05)
	tw.tween_property(node, "position:x", x0, 0.05)
	tw.tween_callback(func():
		Audio.play("wooden_ball_colide", 0.0, 0.6)
		_shake(10.0))
	tw.tween_property(node, "scale", Vector2(node.scale.x * 1.08, 0.0), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): node.visible = false)


## A picture drifting inside another (the Mausoleum's orb in its bubble): it wanders round its home on two slow waves of
## its own, never further than `reach` from it, so it always stays inside.
class _Drifter extends TextureRect:
	var home := Vector2.ZERO
	var reach := 0.0
	var _t := randf() * 10.0
	var _ph := Vector2(randf() * TAU, randf() * TAU)

	func _process(d: float) -> void:
		_t += d
		var off := Vector2(sin(_t * 1.1 + _ph.x) + 0.4 * sin(_t * 2.3 + _ph.y), cos(_t * 0.8 + _ph.y) + 0.4 * sin(_t * 1.9 + _ph.x)) / 1.4
		if off.length() > 1.0:
			off = off.normalized()
		position = home + off * reach


## A floating thing (the Mausoleum's bubble orbs) pops into being from its middle after `delay`, its glow fading in with it.
func _pop_round(node: Control, glow: Control, delay: float) -> void:
	node.pivot_offset = node.size / 2.0
	var sc := node.scale
	node.scale = Vector2.ZERO
	var tw := create_tween().set_parallel()
	tw.tween_property(node, "scale", sc, 0.45).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): Audio.play("elem_pickup", -6.0, 1.3)).set_delay(delay)
	if glow != null:
		var a := glow.modulate.a
		glow.modulate.a = 0.0
		tw.tween_property(glow, "modulate:a", a, 0.6).set_delay(delay)


func _walk_on(node: Control, home: Vector2, _from: String, delay: float) -> void:
	node.position = home
	var tex_path := ""
	if node is TextureRect and (node as TextureRect).texture != null:
		tex_path = (node as TextureRect).texture.resource_path.get_file()
	var person := PEOPLE.any(func(w: String) -> bool: return tex_path.contains(w))
	var grows := GROWS.any(func(w: String) -> bool: return tex_path.contains(w))
	if grows or (node.size.y < POP_MAX_H and not person):
		node.pivot_offset = Vector2(node.size.x / 2.0, node.size.y)
		var sc := node.scale
		node.scale = Vector2(sc.x * (0.55 if grows else 1.0), 0.0)
		var pop := create_tween().set_parallel()
		var up := 0.6 if grows else 0.45  # (a plant shoots up out of the ground like a sprout, thin at first, then fills out)
		pop.tween_property(node, "scale:y", sc.y, up).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if grows:
			pop.tween_property(node, "scale:x", sc.x, up * 1.2).set_delay(delay + 0.08).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		return
	# let down on strings
	var from := -node.size.y - 80.0 - home.y
	node.position.y = home.y + from
	var strings := Node2D.new()
	strings.z_index = node.z_index
	var par := node.get_parent()
	if par != null:
		par.add_child(strings)
		par.move_child(strings, node.get_index())
	var xs := [0.0] if node.size.x < node.size.y * 0.8 else [-node.size.x * 0.3, node.size.x * 0.3]
	var k := [1.0]  # (how far down the strings reach: 1 = to the prop, 0 = gone up into the flies)
	strings.draw.connect(func() -> void:
		if k[0] <= 0.0 or not is_instance_valid(node):
			return
		for dx: float in xs:
			var at := node.position + Vector2(node.size.x / 2.0 + dx, node.size.y * 0.04)
			var top := Vector2(at.x, RopeRig.TOP_Y)
			var end := top.lerp(at, k[0])
			strings.draw_line(top, end, RopeRig.STRING_COLOR, RopeRig.STRING_W + 0.6, true)
			strings.draw_circle(end, 3.0, RopeRig.STRING_COLOR))
	var fall := PuppetStage.DROP_FALL + PuppetStage.DROP_BOB
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		if is_instance_valid(node):
			node.position.y = home.y + PuppetStage._fall(t, from)
		strings.queue_redraw(), 0.0, fall, fall).set_delay(delay)
	tw.tween_method(func(v: float) -> void:
		k[0] = v
		strings.queue_redraw(), 1.0, 0.0, PuppetStage.ROPE_UP).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(strings.queue_free)


func _build_text(_lay: Dictionary) -> void:
	# the story is told in the box at the front of the stage (where the fight's UI stands); the choices are buttons in it
	var hp := hint_panel(String(ev.get("title", "")), "", BOX_PX, 0.0, BOX_TEXT_W)
	var panel: PanelContainer = hp.panel
	_hint_body = hp.body
	_box = panel
	if on_stage:
		panel.z_index = maxi(_world.z_index, 0) + 100  # (above the night's shade: the box and its buttons keep their own colours)
	_box_col = hp.col
	add_child(panel)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_btn_row = HFlowContainer.new()
	_btn_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_btn_row.add_theme_constant_override("h_separation", 40)
	_btn_row.add_theme_constant_override("v_separation", 10)
	_btn_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn_row.top_level = true  # (outside the frame: under it, placed by place_box)
	_box.add_child(_btn_row)
	_choice_ui.append(_btn_row)
	if not again:
		panel.modulate.a = 0.0
		create_tween().tween_property(panel, "modulate:a", 1.0, 0.4).set_delay(0.3)
	# every option is a button in the box; one that can't be taken (too few Leaves, no bottle to throw...) is silently left out
	var opts: Array = ev.get("options", [])
	var buttons: Array = []
	for i in opts.size():
		if hidden_opts.has(i) or (disabled.size() > i and disabled[i]) or (_prop_for(i) and not _layout().get("opts_also_buttons", false)):
			continue
		buttons.append(_button(i, 0.0))
	_opt_buttons = buttons
	if again or String(ev.get("begin", "")) == "":
		_begun = true
		_page_text(String(ev.get("text", "")), buttons)
	else:
		var go := dialogue_button(String(ev.begin), _begin)
		go.custom_minimum_size = Vector2(0, 48)
		_page_text(String(ev.get("text", "")), [go])


func _layout() -> Dictionary:
	return LAYOUTS.get(String(ev.get("id", "")), {})


func _prop_for(i: int) -> bool:
	for r: Dictionary in _props:
		if int(r.opt) == i:
			return true
	return false


func _button(i: int, w: float) -> Button:
	var opts: Array = ev.get("options", [])
	var label := String(opts[i].label)
	var b := dialogue_button(label, _pressed_option.bind(i))
	b.custom_minimum_size = Vector2(maxf(w, 0.0), 48)  # (as wide as its words)
	if opts[i].get("leave", false):
		b.set_meta("leave", true)  # (a way out, on every page of a long text too: "That's enough, old man")
	if is_way_out(opts[i]):
		b.set_meta("out", true)  # (laid last, on the right: _show_page)
	return b


## A way out of an event ("That's enough, old man", "Walk away", "Leave ..."): always the right-most button, so going on
## is always on the left and clicking quickly through a long talk never leaves it by mistake (the user 2026-12-06).
static func is_way_out(opt: Dictionary) -> bool:
	var l := String(opt.get("label", "")).to_lower()
	return opt.get("leave", false) or l.begins_with("walk away") or l.begins_with("leave") or l.begins_with("that's enough") or l.begins_with("no way")


## A button in the box: an option that asks for one of your things opens their row first, any other is chosen.
func _pressed_option(i: int) -> void:
	if _has_items(i):
		_open_items(i)
	else:
		_choose(i)


## An option that asks for one of your things (a spell, an artifact, a bottle): its row comes up under the stage, the
## box says what to pick, and Back returns to the choices.
func _open_items(i: int) -> void:
	if _busy:
		return
	Audio.play("ui_click", -4.0)
	_drop_item_views()
	_only_opt = i
	_build_items(LAYOUTS.get(String(ev.get("id", "")), {}))
	var opts: Array = ev.get("options", [])
	var back := dialogue_button("Back", _close_items)
	back.custom_minimum_size = Vector2(0, 48)
	_page_text("%s: pick one below." % String(opts[i].label), [back])


func _drop_item_views() -> void:
	for r: Dictionary in _item_views:
		if is_instance_valid(r.node):
			(r.node as Control).queue_free()
	_item_views.clear()
	_item_picks.clear()
	if is_instance_valid(_item_row):
		_choice_ui.erase(_item_row)
		_item_row.queue_free()


func _close_items() -> void:
	if _busy:
		return
	Audio.play("ui_click", -4.0)
	_drop_item_views()
	_only_opt = -1
	if is_instance_valid(_offer_dim):
		_offer_dim.queue_free()
	_page_text(_choice_text() if String(ev.get("begin", "")) != "" else String(ev.get("text", "")), _opt_buttons)


## The words in the box, a page at a time (as many lines as the big box holds); the last page has `last` under it (the choices, or
## the button after a result). The earlier pages have a "Go on..." button.
func _page_text(text: String, last: Array) -> void:
	_pages = _paginate(text)
	_page_i = 0
	_page_last = last
	_show_page()


func _show_page() -> void:
	for c in _btn_row.get_children():
		_btn_row.remove_child(c)
		if not (c in _page_last):
			c.queue_free()
	_hint_body.text = Keywords.colorize(String(_pages[_page_i]), UiTheme.has_dialogue_board()) if not _pages.is_empty() else ""
	_hint_body.visible = not _pages.is_empty() and String(_pages[_page_i]) != ""
	_type_in()
	if _page_i < _pages.size() - 1:
		var more := dialogue_button("Go on...", func():
			_page_i += 1
			Audio.play("ui_click", -6.0)
			_show_page())
		more.custom_minimum_size = Vector2(0, 48)
		_btn_row.add_child(more)  # (going on always on the left, the way out on the right: quick clicks never leave by mistake)
		for b in _page_last:
			if is_instance_valid(b) and b.has_meta("leave"):
				_btn_row.add_child(b)
	else:
		for leaving in [false, true]:  # (the ways out last, on the right: "That's enough, old man", "Walk away")
			for b in _page_last:
				if is_instance_valid(b) and b.has_meta("out") == leaving:
					_btn_row.add_child(b)
		_even_buttons()
	await get_tree().process_frame
	_fit_box()


## The words type themselves in, a letter at a time (the user, 2026-12-05); the buttons come once they are all there.
## Any key or click while they type finishes them at once (see _input).
const TYPE_CPS := 55.0  # letters a second
var _typing: Tween


func _type_in() -> void:
	if _typing != null and _typing.is_valid():
		_typing.kill()
	_hint_body.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING  # (the box is laid out for all of its words from the start)
	var n := _hint_body.get_total_character_count()
	if n <= 0 or not _hint_body.visible:
		_type_done()
		return
	_hint_body.visible_characters = 0
	_btn_row.visible = false
	_typing = create_tween()
	_typing.tween_property(_hint_body, "visible_characters", n, n / TYPE_CPS)
	_typing.finished.connect(_type_done)


func typing() -> bool:
	return _typing != null and _typing.is_valid() and _typing.is_running()


func _type_done() -> void:
	if _typing != null and _typing.is_valid():
		_typing.kill()
	_typing = null
	_hint_body.visible_characters = -1
	if is_instance_valid(_btn_row) and not _btn_row.visible:
		_btn_row.visible = true
		_btn_row.modulate.a = 0.0
		_btn_row.create_tween().tween_property(_btn_row, "modulate:a", 1.0, 0.15)
		_fit_box.call_deferred()


## The choices stand evenly: all as wide as the widest, when they fit on one line (otherwise each keeps its own width).
func _even_buttons() -> void:
	var bs: Array = _btn_row.get_children().filter(func(c: Node) -> bool: return c is Button)
	if bs.size() < 2:
		return
	var w := 0.0
	for b: Button in bs:
		b.custom_minimum_size.x = 0.0
		w = maxf(w, b.get_combined_minimum_size().x)
	w += 40.0  # (a little air around the words)
	var gap := float(_btn_row.get_theme_constant("h_separation"))
	if w * bs.size() + gap * (bs.size() - 1) > BOX_TEXT_W:
		return
	for b: Button in bs:
		b.custom_minimum_size.x = w


## The box hangs from BOX_TOP and grows downwards with its words; the buttons stand under it, outside the frame.
func _fit_box() -> void:
	place_box(_box, _btn_row)


static func _abs_z(c: CanvasItem) -> int:
	var z := 0
	var n: Node = c
	while n is CanvasItem:
		z += (n as CanvasItem).z_index
		if not (n as CanvasItem).z_as_relative:
			break
		n = n.get_parent()
	return z


static func place_box(box: Control, row: Control) -> void:
	if not is_instance_valid(box):
		return
	box.custom_minimum_size.y = maxf(0.0, BOX_BOTTOM - _rows_h(row) - 12.0 - BOX_TOP)  # (down to the bottom of the screen, the buttons under it)
	box.reset_size()
	box.size.x = BOX_TEXT_W + 96.0
	box.position = Vector2(960.0 - box.size.x / 2.0, BOX_TOP)
	if is_instance_valid(row):
		row.z_as_relative = false  # (a top-level node does not follow its parent's z: it takes the box's own place in the drawing order, over every dim and shade)
		row.z_index = _abs_z(box)
		row.reset_size()
		row.size.x = BOX_TEXT_W + 96.0
		row.global_position = Vector2(960.0 - row.size.x / 2.0, BOX_TOP + box.size.y + 12.0)


## How tall the buttons under the box stand (one row of 48 px buttons, more when they wrap).
static func _rows_h(row: Control) -> float:
	if not is_instance_valid(row):
		return 0.0
	var bs: Array = row.get_children().filter(func(c: Node) -> bool: return c is Control and (c as Control).visible)
	if bs.is_empty():
		return 0.0
	var rows := 1
	var x := 0.0
	var h := 48.0
	for b: Control in bs:
		var w := b.get_combined_minimum_size().x
		h = maxf(h, b.get_combined_minimum_size().y)
		if x > 0.0 and x + 40.0 + w > BOX_TEXT_W + 96.0:
			rows += 1
			x = w
		else:
			x += (40.0 if x > 0.0 else 0.0) + w
	return rows * h + (rows - 1) * 10.0


## Splits words into pages that fill the box (BOX_TOP down to BOX_BOTTOM, a row of buttons under it): by paragraph, then by sentence.
func _paginate(text: String) -> Array:
	if text.strip_edges() == "":
		return [""]
	var font: Font = _hint_body.get_theme_font("normal_font")
	var title_h := font.get_height(UiTheme.px(maxi(18, BOX_PX - 4))) + 4.0
	var max_h := BOX_BOTTOM - 48.0 - 12.0 - BOX_TOP - float(BOX_PAD[1]) - float(BOX_PAD[3]) - title_h - 6.0
	var fits := func(t: String) -> bool:
		return font.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, BOX_TEXT_W - 28.0, UiTheme.px(BOX_PX)).y <= max_h
	var pieces: Array = []
	for para in text.split("\n", false):
		var re := RegEx.new()
		re.compile("[^.!?…]+[.!?…]+[\"'”’)]*\\s*|[^.!?…]+$")
		var sents: Array = []
		for m in re.search_all(String(para)):
			sents.append(m.get_string().strip_edges())
		if sents.is_empty():
			sents = [String(para)]
		pieces.append(sents)
	var pages: Array = []
	var cur := ""
	for p_i in pieces.size():
		var sents: Array = pieces[p_i]
		for s_i in sents.size():
			var s: String = sents[s_i]
			var join := ("\n" if s_i == 0 else " ") if cur != "" else ""
			var tryt: String = cur + join + s
			if cur != "" and not fits.call(tryt):
				pages.append(cur)
				cur = s
			else:
				cur = tryt
	if cur != "":
		pages.append(cur)
	return pages


func _exit_tree_cart() -> void:
	Audio.stop_held(_cart_snd, 0.1)


func _process(d: float) -> void:
	_t += d
	_follow_spot()
	_move_whispers(d)
	for o in _opt_tags:  # (the option tags follow their props: they walk on, bob and fly)
		var e: Dictionary = _opt_tags[o]
		if is_instance_valid(e.tag) and int(e.k) < _props.size():
			var n: TextureRect = _props[int(e.k)].node
			var tg: Control = e.tag
			var at := Vector2(n.position.x + n.size.x / 2.0 - tg.size.x / 2.0, n.position.y - tg.size.y - 8.0)
			tg.position = Vector2(clampf(at.x, 10.0, 1910.0 - tg.size.x), maxf(at.y, 120.0))
	if _hover_k >= 0 and _hover_k < _props.size() and is_instance_valid(_tag) and _props[_hover_k].fly:
		_place_tag(_props[_hover_k])  # (the flying turtle moves: his words follow him)
	_follow_sun()
	if _layout_editor.active:
		return
	for r: Dictionary in _props:
		var n: TextureRect = r.node
		if _busy and not r.fly:
			continue
		if r.fly:
			if r.get("landed", false):
				continue
			var x: float = 780.0 + sin(_t * 0.55) * 400.0  # (clear of the hint panel on the right)
			n.flip_h = cos(_t * 0.55) < 0.0 and not bool(r.noflip)
			n.position = Vector2(x - n.size.x / 2.0, 250.0 + sin(_t * 1.7) * 28.0)
			n.rotation = sin(_t * 1.7) * 0.05
		elif r.wriggle and not r.get("gone", false):
			n.rotation = sin(_t * 7.0) * 0.16 + sin(_t * 2.9) * 0.07  # (on his back, legs kicking: he cannot get up)
		elif r.bob and not r.get("gone", false) and (_t > 1.6 or again):
			n.position.y = float(r.home.y) + sin(_t * 1.6 + float(r.ph)) * 14.0  # (floats: the sprite, the lights)
		elif int(r.opt) >= 0 or r.tag == "cactus":
			n.rotation = sin(_t * 1.3 + float(r.ph)) * 0.012  # (rocks a hair on its base, like the other puppets)


func _gui_input(e: InputEvent) -> void:
	if _layout_editor.active:
		_layout_editor.handle_mouse(e)
		return
	if _busy or not _begun:
		return
	if e is InputEventMouseMotion:
		var k := _prop_at(e.position)
		if _blocked(k):
			k = -1
		_set_hover(k)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var i := _prop_at(e.position)
		if _blocked(i):
			return
		if i >= 0 and not _usable(i):
			Audio.play("ui_click", -10.0, 0.7)
		elif i >= 0:
			_choose(int(_props[i].opt))


func start_fuse(text: String) -> void:
	_camp_fuse.start(text)


func _drop_torch_cursor() -> void:
	if WoodCursor.override_owner == self:
		WoodCursor.override_name = ""
		WoodCursor.override_owner = null


func _input(e: InputEvent) -> void:
	if typing() and not _layout_editor.active:
		var key: bool = e is InputEventKey and e.pressed and not e.echo and not e.is_action("ui_cancel")  # (Esc still pauses)
		var click: bool = e is InputEventMouseButton and e.pressed
		if key or click:
			_type_done()
			get_viewport().set_input_as_handled()
			return
	if _layout_editor.handle_key(e):
		get_viewport().set_input_as_handled()


## A prop that takes no click now: once items are offered, every prop (the wax) or, where the layout keeps them, just the one whose option they answer (the shed).
func _blocked(k: int) -> bool:
	if k < 0:
		return false
	if hard_lock:
		return true
	if not _props_locked:
		return false
	var keep: bool = LAYOUTS.get(String(ev.get("id", "")), {}).get("offer_keep_props", false)
	return not keep or int(_props[k].opt) == _offered_opt


func _usable(i: int) -> bool:
	var o: int = _props[i].opt
	return o >= 0 and not (disabled.size() > o and disabled[o])


## The topmost prop (tied to an option) whose painted part is under `at`; -1 if none.
func _prop_at(at: Vector2, any := false) -> int:
	for k in range(_props.size() - 1, -1, -1):
		var r: Dictionary = _props[k]
		if int(r.opt) < 0 and not any:
			continue
		var n: TextureRect = r.node
		var rect := Rect2(n.position, n.size)
		if not rect.has_point(at):
			continue
		if r.img == null:
			var im: Image = (r.tex as Texture2D).get_image()
			if im.is_compressed():
				im.decompress()
			r.img = im
		var im2: Image = r.img
		var u := (at - n.position) / n.size
		if im2.get_pixel(clampi(int(u.x * im2.get_width()), 0, im2.get_width() - 1), clampi(int(u.y * im2.get_height()), 0, im2.get_height() - 1)).a > 0.15:
			return k
	return -1


## The mouse is over prop `k` (-1: none). Every prop of its option lights up together; the tag stands over the prop under the mouse.
func _set_hover(k: int) -> void:
	var o: int = _props[k].opt if k >= 0 else -1
	_hover_k = k
	if o == _hover:
		if k >= 0 and is_instance_valid(_tag):
			_place_tag(_props[k])
		return
	for j in _props.size():
		if _hover >= 0 and int(_props[j].opt) == _hover:
			_glow(j, false)
	if _hover >= 0 and not _any_always():
		_hide_tag()
	_hover = o
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if k >= 0 else Control.CURSOR_ARROW
	if k >= 0:
		for j in _props.size():
			if int(_props[j].opt) == o:
				_glow(j, true)
		_show_tag(_props[k])
		Audio.play("ui_hover", -8.0)


func _any_always() -> bool:
	for r: Dictionary in _props:
		if r.always:
			return true
	return false


func _glow(k: int, on: bool) -> void:
	var n: TextureRect = _props[k].node
	var tw := create_tween().set_parallel(true)
	var base: float = _props[k].lit
	var lit := Color(1.22, 1.16, 1.0) if _usable(k) else Color(0.7, 0.7, 0.7)
	tw.tween_property(n, "modulate", lit if on else Color(base, base, base), 0.1)
	tw.tween_property(n, "scale", Vector2.ONE * (1.05 if on else 1.0), 0.1)


func _show_tag(r: Dictionary) -> void:
	_hide_tag()
	if _opt_tags.has(int(r.opt)):
		return  # (its words are up already)
	var text: String = r.label
	var o: int = r.opt
	if o >= 0 and disabled.size() > o and disabled[o]:
		text += " (can't afford)"
	_tag = make_tag(text)
	_tag.z_index = 4000
	add_child(_tag)
	await get_tree().process_frame
	if is_instance_valid(_tag):
		_place_tag(r)


func _place_tag(r: Dictionary) -> void:
	var n: TextureRect = r.node
	var at := Vector2(n.position.x + n.size.x / 2.0 - _tag.size.x / 2.0, n.position.y - _tag.size.y - 8.0)
	_tag.position = Vector2(clampf(at.x, 10.0, 1910.0 - _tag.size.x), maxf(at.y, 120.0))


func _drop_opt_tags() -> void:
	for o in _opt_tags:
		var tg = _opt_tags[o].tag
		if is_instance_valid(tg):
			tg.queue_free()
	_opt_tags.clear()


func _hide_tag() -> void:
	if is_instance_valid(_tag):
		_tag.queue_free()
	_tag = null


func _shake(n: float) -> void:
	var host := get_parent()
	if host != null and host.has_method("_shake"):
		host._shake(n)


## An option is chosen (by a prop or a button): its little farewell, then `picked`.
func _choose(i: int) -> void:
	if _busy:
		return
	_busy = true
	stop_voice()
	_hide_tag()
	_drop_opt_tags()
	var lay: Dictionary = LAYOUTS.get(String(ev.get("id", "")), {})
	var kind := String(lay.get("outro", {}).get(i, ""))
	if int(lay.get("forest", 0)) > 0:
		kind = "shuffle"
	if how_for(String(ev.get("id", "")), String(ev.get("options", [])[i].label)) == "whisper":
		Audio.play("sfx_cactus_whisper", 0.0)  # (every time the voice is followed: at the click, not after the cacti have moved)
	_outro_running = true
	_run_outro(kind)  # (the farewell plays on: the next words come at once, show_result)
	picked.emit(i)


var _outro_running := false


func _run_outro(kind: String) -> void:
	await _outro(kind)
	_outro_running = false


func _outro(kind: String) -> void:
	var tw: Tween = null
	match kind:
		"scroll_fly":
			var box := _prop_tagged("box")
			if not box.is_empty():  # (A Note to Yourself's box: its lid rattles open)
				_shake_prop(box, 0.04, 6)
				_flash(box, Color(1.4, 1.3, 1.0))
				Audio.play("wooden_ball_colide", 0.0, 0.9)
				await get_tree().create_timer(0.4).timeout
				return
			tw = create_tween().set_parallel(true)
			for r: Dictionary in _props:
				var n: TextureRect = r.node
				if r.tag == "scroll":
					n.pivot_offset = n.size / 2.0
					tw.tween_property(n, "position", Vector2(960.0, 1100.0) - n.size / 2.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
					tw.tween_property(n, "scale", Vector2.ONE * 4.0, 0.7)
					tw.tween_property(n, "modulate:a", 0.0, 0.7).set_delay(0.3)
				else:
					tw.tween_property(n, "modulate:a", 0.0, 0.4)
			Audio.play("sfx_steal", -4.0)
		"light":  # the torch goes into the campfire: the pointer is the arrow again, the fire burns
			_drop_torch_cursor()
			var pit := _prop_role("pit")
			_swap_pic(pit, "event_campfire_lit")
			if not pit.is_empty():
				pit["lit"] = 1.0
				(pit.node as Control).modulate = Color(1.6, 1.4, 1.2)
				create_tween().tween_property(pit.node, "modulate", Color.WHITE, 0.6)
			Audio.play("sfx_card_ignite", -2.0)
			await get_tree().create_timer(0.8).timeout
			return
		"lift":
			tw = create_tween().set_parallel(true)
			for r: Dictionary in _props:
				var n: TextureRect = r.node
				tw.tween_property(n, "position:y", n.position.y - 1000.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			Audio.play("sfx_scene_prepare_short_2", -4.0)
		"shuffle":
			var cacti := _props.filter(func(r: Dictionary) -> bool: return r.tag == "cactus")
			for k in cacti.size():
				var n: TextureRect = cacti[k].node
				var sh := create_tween()
				for j in 6:
					sh.tween_property(n, "rotation", (0.07 if j % 2 == 0 else -0.07), 0.06)
				sh.tween_property(n, "rotation", 0.0, 0.05)
			var rustle := Audio.play_held("sfx_cocoon_roll", -6.0)  # (it is cut off when the cacti have stopped moving)
			await get_tree().create_timer(0.45).timeout
			var xs: Array = _forest.map(func(f: Dictionary) -> float: return float(f.x))
			xs.shuffle()  # (every cactus moves to another place)
			for fi in _forest.size():
				_forest[fi].x = xs[fi]
			tw = create_tween().set_parallel(true)
			for r: Dictionary in cacti:
				var n: TextureRect = r.node
				tw.tween_property(n, "position:x", float(_forest[int(r.fi)].x) * 1920.0 - n.size.x / 2.0, 0.4).set_trans(Tween.TRANS_SINE)
			await tw.finished
			Audio.stop_held(rustle, 0.08)
			tw = null
		"shell_fall":
			var tex: Texture2D = UiSkin.tex("event_turtle_shell")
			if tex != null:
				_shell = TextureRect.new()
				_shell.texture = tex
				_shell.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				_shell.stretch_mode = TextureRect.STRETCH_SCALE
				_shell.size = Vector2(tex.get_width() * 170.0 / tex.get_height(), 170.0)
				_shell.pivot_offset = _shell.size / 2.0
				_shell.z_index = 20
				_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
				tw = create_tween().set_parallel(true)
				var tray := PuppetTopHud.TRAY
				var target := tray.get_center() - _shell.size / 2.0
				_shell.position = Vector2(target.x, -300.0)
				add_child(_shell)
				tw.tween_property(_shell, "position:y", target.y, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw.tween_property(_shell, "rotation", TAU, 0.6)
				await tw.finished
				Audio.play("sfx_player_hit", 2.0)
				Audio.play("wooden_ball_colide", 0.0, 0.7)
				_shake(22.0)
				var out := create_tween()
				out.tween_property(_shell, "modulate:a", 0.0, 0.3).set_delay(0.15)
				await out.finished
				_shell.queue_free()
			return
		_:
			return
	if tw != null:
		await tw.finished
