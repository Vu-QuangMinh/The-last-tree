extends RefCounted


func run() -> void:
	var r := MarblesRun.new()
	r.setup(77)
	r.cards = ["spark", "ludwigs_inspiration"]
	var f := MarblesFight.new()
	f.setup(r, ["ashling"])
	f.hand.clear()
	for c in "FAF":
		f._uid += 1
		f.hand.append({"c": c, "sym": "", "src": -1, "uid": f._uid, "frozen": false, "hidden": false})
	for k in 3:
		f.put(0)
	f.do_chant()
	var ci := r.cards.find("ludwigs_inspiration")
	print("can cast: ", f.can_cast(ci), " text: ", MarbleCards.card("ludwigs_inspiration").text)
	f.cast(ci, -1)
	print("after cast: usable ", f.usable(ci), " gone list ", f.ephemeral_gone)
	f.finish()
	print("run cards after the fight: ", r.cards, " backpack ", r.backpack)
	print("Firelance: ", MarbleCards.card("firelance").text, " | Alcohol: ", MarbleCards.card("alcohol").text, " | Hail: ", MarbleCards.card("hail").text)
