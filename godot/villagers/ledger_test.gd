extends SceneTree
const Ledger = preload("res://villagers/ledger.gd")
const Pack = preload("res://pack/pack_state.gd")
var failures := 0
var checks := 0

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("VILLAGE LEDGER FAIL: " + message)
	else:
		print("VILLAGE LEDGER OK: " + message)

func context(day := 1, working := true) -> Dictionary:
	return {"day": day, "working": working, "health": 30, "max_health": 100, "stamina": 25.0, "max_stamina": 100.0}

func stock(pack: RefCounted) -> void:
	for item in ["stone", "wood", "ore", "berry", "herb", "crystal"]:
		pack.execute("pickup", {"item": item, "count": 40})
	pack.execute("set_gold", {"count": 500})

func _initialize() -> void:
	var ledger := Ledger.new()
	var pack := Pack.new()
	stock(pack)
	check(not ledger.transact("ghost", "accept", pack, context()).ok, "unknown resident rejected")
	check(not ledger.transact("borey", "claim", pack, context()).ok, "cannot claim before accepting")
	var detached := ledger.snapshot()
	detached.people.borey.stage = 2
	check(ledger.person("borey").stage == 0, "snapshots do not leak mutable ownership")
	for id in ["borey", "leya", "sova"]:
		check(ledger.transact(id, "accept", pack, context()).ok, id + " accepts first personal quest")
		check(not ledger.transact(id, "accept", pack, context()).ok, id + " cannot accept twice")
		var result: Dictionary = ledger.transact(id, "claim", pack, context())
		check(result.ok and result.xp == 18 and ledger.person(id).stage == 1, id + " first delivery pays once")
		var after: Dictionary = pack.snapshot()
		check(not ledger.transact(id, "claim", pack, context()).ok and pack.snapshot() == after, id + " repeated claim is inert")
		check(ledger.transact(id, "accept", pack, context()).ok, id + " accepts second quest")
		check(not ledger.transact(id, "claim", pack, context()).ok, id + " landmark requirement enforced")
		var point: String = preload("res://villagers/catalog.gd").PEOPLE[id].landmark
		check(ledger.visit(point) and not ledger.visit(point), id + " unique exploration recorded")
		result = ledger.transact(id, "claim", pack, context())
		check(result.ok and result.xp == 28 and ledger.person(id).stage == 2, id + " second delivery completes story")
		check(ledger.service_price(id) < int(preload("res://villagers/catalog.gd").PEOPLE[id].gold), id + " completed story unlocks permanent discount")
		check(ledger.transact(id, "daily_accept", pack, context()).ok, id + " daily accepted")
		check(ledger.transact(id, "daily_claim", pack, context()).ok, id + " daily paid")
		after = pack.snapshot()
		check(not ledger.transact(id, "daily_claim", pack, context()).ok and pack.snapshot() == after, id + " daily cannot pay twice")
		check(not ledger.transact(id, "daily_accept", pack, context()).ok, id + " completed daily cannot restart")
		check(ledger.daily_status(id, 2) == "none", id + " new day resets availability")
		check(not ledger.transact(id, "daily_claim", pack, context(2)).ok, id + " yesterday cannot be claimed today")
		check(ledger.transact(id, "daily_accept", pack, context(2)).ok, id + " tomorrow can be accepted")
	var original := ledger.snapshot()
	var restored := Ledger.new()
	check(restored.restore(original) and restored.snapshot() == original, "all personal/daily/bond/exploration fields round-trip")
	for bad in [null, {}, {"version": 3}, {"version": 1, "visited": "no", "people": {}}]:
		check(not restored.restore(bad) and restored.snapshot() == original, "malformed root is rejected without mutation")
	for field in ["stage", "bond", "daily_day", "rest_day"]:
		for bad in [-1, 0.5, "2", NAN, 2000000001]:
			var corrupt := original.duplicate(true)
			corrupt.people.borey[field] = bad
			check(not restored.restore(corrupt) and restored.snapshot() == original, "reject malformed " + field + ": " + str(bad))
	var before: Dictionary = pack.snapshot()
	check(not ledger.transact("leya", "service", pack, context(2, false)).ok and pack.snapshot() == before, "services require workplace/hours")
	var small := Pack.new(2)
	small.execute("pickup", {"item": "stone", "count": 10})
	small.execute("pickup", {"item": "wood", "count": 10})
	small.execute("set_gold", {"count": 100})
	before = small.snapshot()
	check(not ledger.transact("borey", "service", small, context()).ok and small.snapshot() == before, "full-bag service rolls back materials and gold")
	var empty := Pack.new()
	before = empty.snapshot()
	check(not ledger.transact("leya", "service", empty, context()).ok and empty.snapshot() == before, "missing materials leave inventory untouched")
	var gold_before := int(pack.snapshot().gold)
	var ore_before := pack.count("ore")
	check(ledger.transact("borey", "service", pack, context()).ok and pack.count("ore") == ore_before + 2 and int(pack.snapshot().gold) == gold_before - 5, "smith service uses authoritative inventory and discounted price")
	var potions := pack.count("potion")
	check(ledger.transact("leya", "service", pack, context()).ok and pack.count("potion") == potions + 1, "herbalist produces usable catalog potion")
	var full := context()
	full.health = 100
	full.stamina = 100.0
	check(not ledger.transact("sova", "service", pack, full).ok and ledger.person("sova").rest_day == 0, "full-health rest does not consume daily use")
	check(ledger.transact("sova", "service", pack, context()).ok and ledger.person("sova").rest_day == 1, "tower rest claimed once today")
	before = pack.snapshot()
	check(not ledger.transact("sova", "service", pack, context()).ok and pack.snapshot() == before, "repeated tower rest does not charge")
	check(ledger.transact("sova", "service", pack, context(2)).ok, "tower rest renews tomorrow")
	var capped := Pack.new()
	stock(capped)
	capped.execute("set_gold", {"count": 2000000000})
	var fresh := Ledger.new()
	fresh.transact("borey", "accept", capped, context())
	before = capped.snapshot()
	check(not fresh.transact("borey", "claim", capped, context()).ok and capped.snapshot() == before and fresh.person("borey").stage == 0, "gold cap failure rolls back payment and quest stage")
	print("VILLAGE LEDGER: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
