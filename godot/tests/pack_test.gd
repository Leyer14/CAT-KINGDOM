extends SceneTree
const Pack = preload("res://pack/pack_state.gd")
const Catalog = preload("res://pack/pack_catalog.gd")
var checks := 0
var failures := 0
func check(condition: bool, message: String) -> void:
	checks += 1
	if condition:
		print("PACK OK: " + message)
	else:
		failures += 1
		printerr("PACK FAIL: " + message)
func uid(pack: RefCounted, item: String, index: int = 0) -> int:
	for value in pack.snapshot().entries:
		if value.item == item:
			if index == 0: return int(value.uid)
			index -= 1
	return 0
func give(pack: RefCounted, item: String, amount: int = 1) -> void:
	check(pack.execute("pickup", {"item": item, "count": amount}).ok, "award " + item)
func gold(pack: RefCounted, amount: int = 10000) -> void:
	check(pack.execute("award_gold", {"count": amount}).ok, "award gold")
func unchanged(pack: RefCounted, action: String, args: Dictionary, message: String) -> void:
	var before: Dictionary = pack.snapshot()
	check(not pack.execute(action, args).ok, message + " rejected")
	check(pack.snapshot() == before, message + " is atomic")
func _initialize() -> void:
	var pack = Pack.new(3)
	give(pack, "wood", 198)
	check(pack.snapshot().entries.size() == 2 and pack.count("wood") == 198, "stack limit splits 198 into two 99 stacks")
	give(pack, "wood", 1)
	unchanged(pack, "pickup", {"item": "stone", "count": 1}, "full inventory")
	unchanged(pack, "pickup", {"item": "wood", "count": 99}, "partial stack merge rollback")
	for args in [{"item": "wood", "count": 0}, {"item": "wood", "count": -2}, {"item": "missing"}, {"item": "wood", "count": 999999}]:
		unchanged(pack, "pickup", args, "invalid pickup")
	var snap: Dictionary = pack.snapshot()
	snap.entries.clear()
	check(pack.count("wood") == 199, "snapshot cannot mutate inventory")
	pack = Pack.new()
	give(pack, "sword", 2)
	var first := uid(pack, "sword")
	var second := uid(pack, "sword", 1)
	check(first != second, "equipment instances have distinct UIDs")
	check(pack.execute("equip", {"uid": first}).ok, "equip weapon")
	check(pack.stats().attack == 8, "equipment contributes stats")
	check(pack.execute("equip", {"uid": first}).ok and pack.stats().attack == 8, "repeated equip does not double stats")
	check(pack.execute("equip", {"uid": second}).ok and pack.stats().attack == 8, "slot swap keeps both instances")
	unchanged(pack, "sell", {"uid": second}, "selling equipped item")
	unchanged(pack, "drop", {"uid": second}, "dropping equipped item")
	check(pack.execute("unequip", {"slot": "weapon"}).ok and pack.stats().attack == 0, "unequip removes bonuses")
	give(pack, "vest")
	give(pack, "charm")
	check(pack.execute("equip", {"uid": uid(pack, "vest")}).ok, "equip body armor")
	check(pack.execute("equip", {"uid": uid(pack, "charm")}).ok, "equip talisman")
	check(pack.stats() == {"attack": 3, "defense": 8}, "armor and talisman bonuses aggregate")
	give(pack, "berry", 3)
	var berry := uid(pack, "berry")
	unchanged(pack, "use", {"uid": berry, "health": 100}, "full health consumable")
	var used: Dictionary = pack.execute("use", {"uid": berry, "health": 90, "max_health": 100})
	check(used.ok and used.effects.heal == 10 and pack.count("berry") == 2, "healing clamps and consumes exactly one")
	give(pack, "tonic")
	used = pack.execute("use", {"uid": uid(pack, "tonic"), "health": 100, "stamina": 12, "max_stamina": 80})
	check(used.ok and used.effects.stamina == 50 and used.effects.heal == 0, "stamina tonic effects are returned to caller")
	unchanged(pack, "use", {"uid": uid(pack, "sword")}, "non-consumable use")
	gold(pack)
	give(pack, "ore", 60)
	give(pack, "stone", 60)
	give(pack, "crystal", 30)
	var before: Dictionary = pack.snapshot()
	check(pack.quote("upgrade", {"uid": first}).ok and pack.snapshot() == before, "quote never mutates")
	for level in range(1, 6):
		check(pack.execute("upgrade", {"uid": first}).ok and pack.entry(first).level == level, "weapon upgrade +%d" % level)
	check(pack.entry(second).level == 0, "upgrading does not affect duplicate weapon")
	check(pack.execute("equip", {"uid": first}).ok and pack.stats().attack == 26, "upgraded weapon stats include talisman")
	unchanged(pack, "upgrade", {"uid": first}, "maximum weapon level")
	var armor := uid(pack, "vest")
	check(pack.execute("upgrade", {"uid": armor}).ok and pack.stats().defense == 10, "armor upgrade increases protection")
	unchanged(pack, "upgrade", {"uid": uid(pack, "charm")}, "talisman upgrade")
	check(pack.execute("unequip", {"slot": "weapon"}).ok, "unequip upgraded item")
	var dropped: Dictionary = pack.execute("drop", {"uid": first})
	check(dropped.ok and not pack.snapshot().drops.is_empty(), "drop creates persistent ground pickup")
	check(pack.execute("collect", {"token": dropped.drop_id}).ok, "collect dropped equipment")
	check(pack.entry(uid(pack, "sword", 1)).level == 5, "drop/pickup preserves upgrade")
	unchanged(pack, "collect", {"token": dropped.drop_id}, "duplicate collection")
	pack = Pack.new(3)
	give(pack, "herb", 6)
	give(pack, "berry", 4)
	give(pack, "stone", 99)
	gold(pack)
	unchanged(pack, "craft", {"item": "potion"}, "craft capacity rollback after payment")
	pack = Pack.new(2)
	give(pack, "herb", 3)
	give(pack, "berry", 2)
	gold(pack)
	check(pack.execute("craft", {"item": "potion"}).ok, "craft can reuse fully consumed material slots")
	check(pack.count("herb") == 0 and pack.count("berry") == 0 and pack.count("potion") == 1 and pack.snapshot().gold == 9996, "craft exact bill and output")
	unchanged(pack, "craft", {"item": "moonmail"}, "insufficient crafting materials")
	unchanged(pack, "craft", {"item": "bogus"}, "unknown recipe")
	pack = Pack.new()
	gold(pack)
	for key in Catalog.RECIPES:
		for material in Catalog.RECIPES[key].cost:
			give(pack, material, int(Catalog.RECIPES[key].cost[material]))
		check(pack.execute("craft", {"item": key}).ok and pack.count(key) > 0, "recipe " + key)
	pack = Pack.new()
	unchanged(pack, "buy", {"item": "berry"}, "purchase without gold")
	gold(pack)
	check(pack.execute("buy", {"item": "potion", "count": 6}).ok and pack.snapshot().shop.potion == 0 and pack.count("potion") == 6, "finite stock purchase")
	unchanged(pack, "buy", {"item": "potion"}, "exhausted merchant stock")
	var coins: int = pack.snapshot().gold
	check(pack.execute("sell", {"uid": uid(pack, "potion"), "count": 2}).ok and pack.count("potion") == 4 and pack.snapshot().gold == coins + 28, "sell exact quantity at half value")
	unchanged(pack, "sell", {"uid": uid(pack, "potion"), "count": 9}, "overselling")
	pack = Pack.new(1)
	give(pack, "wood", 99)
	gold(pack)
	unchanged(pack, "buy", {"item": "berry"}, "full bag purchase does not charge or deplete stock")
	for source in Catalog.LOOT:
		var action := "open_chest" if source in ["chest", "ancient"] else "loot"
		var result: Dictionary = pack.execute(action, {"token": source + ":1", "source": source})
		check(result.ok and pack.snapshot().drops.has(source + ":1"), "loot profile " + source)
		unchanged(pack, action, {"token": source + ":1", "source": source}, "one-time loot " + source)
		unchanged(pack, "collect", {"token": source + ":1"}, "full bag retains loot " + source)
	var clean = Pack.new()
	check(clean.restore(pack.snapshot()).ok, "restore accepts capacity/ground loot/claims/stock")
	check(clean.execute("drop", {"uid": uid(clean, "wood"), "count": 99}).ok, "free bag space")
	# Capacity one cannot fit the multi-item contents; verify it still remains.
	unchanged(clean, "collect", {"token": "wolf:1"}, "multi-item pickup is all-or-nothing")
	var seeded_a = Pack.new(30, 998)
	var seeded_b = Pack.new(30, 998)
	seeded_a.quote("loot", {"token": "preview", "source": "boss"})
	seeded_a.execute("loot", {"token": "boss:1", "source": "boss"})
	seeded_b.execute("loot", {"token": "boss:1", "source": "boss"})
	check(seeded_a.snapshot() == seeded_b.snapshot(), "seeded loot and quotes deterministic")
	check(seeded_a.execute("collect", {"token": "boss:1"}).ok, "boss loot pickup")
	unchanged(seeded_a, "loot", {"token": "boss:1", "source": "boss"}, "claimed corpse after pickup")
	unchanged(seeded_a, "open_chest", {"token": "bad", "source": "boss"}, "chest/corpse profile mismatch")
	var save := "user://pack_unit_test.json"
	check(seeded_a.save_to(save).ok and seeded_a.save_to(save).ok, "safe write with backup")
	var loaded = Pack.new()
	check(loaded.load_from(save).ok and loaded.snapshot() == seeded_a.snapshot(), "JSON save roundtrip")
	check(FileAccess.file_exists(save + ".bak"), "previous save backup exists")
	var valid: Dictionary = loaded.snapshot()
	var corruptions: Array = [{}, {"version": 99}]
	for key in valid:
		var malformed := valid.duplicate(true)
		malformed[key] = null
		corruptions.append(malformed)
	for patch in [{"capacity": 0}, {"gold": -1}, {"gold": 1.5}, {"entries": [{"uid": 1, "item": "bogus", "count": 1, "level": 0}]}, {"claimed": ["a", "a"]}, {"shop": {}}, {"rng": "nonsense"}, {"equipped": {"weapon": 9999}}, {"drops": {"a": {"entries": null, "gold": 1}}}]:
		var malformed := valid.duplicate(true)
		malformed.merge(patch, true)
		corruptions.append(malformed)
	for malformed in corruptions:
		check(not loaded.restore(malformed).ok and loaded.snapshot() == valid, "corrupt restore rejected without mutation")
	var file := FileAccess.open(save, FileAccess.WRITE)
	file.store_string("{truncated")
	file.close()
	check(not loaded.load_from(save).ok and loaded.snapshot() == valid, "truncated file preserves live state")
	check(not loaded.load_from("user://no_such_pack_save.json").ok, "missing file is explicit failure")
	for path in [save, save + ".bak", save + ".tmp"]:
		DirAccess.remove_absolute(path)
	# Every item definition has a real icon, valid rarity and stacking contract.
	for key in Catalog.ITEMS:
		var definition: Dictionary = Catalog.ITEMS[key]
		check(int(definition.rarity) in range(5) and int(definition.icon) in range(20) and definition.stack > 0, "catalog invariants " + key)
	# Deterministic command/property exercise catches rollback and save invariant drift.
	var fuzz = Pack.new(12, 1234)
	var random := RandomNumberGenerator.new()
	random.seed = 99
	gold(fuzz, 50000)
	var item_ids: Array = Catalog.ITEMS.keys()
	for n in range(250):
		var entries: Array = fuzz.snapshot().entries
		var id := int(entries[random.randi_range(0, entries.size() - 1)].uid) if not entries.is_empty() else 99999
		var operations := ["pickup", "buy", "craft", "equip", "unequip", "sell", "drop", "upgrade", "use", "collect"]
		var action: String = operations[random.randi_range(0, operations.size() - 1)]
		var args := {"item": item_ids[random.randi_range(0, item_ids.size() - 1)], "uid": id, "count": random.randi_range(-1, 4), "slot": "weapon", "token": "not-present", "health": 60}
		var prior: Dictionary = fuzz.snapshot()
		var result: Dictionary = fuzz.execute(action, args)
		check((result.ok or prior == fuzz.snapshot()) and Pack.new().restore(fuzz.snapshot()).ok, "transaction invariant fuzz %d" % n)
	print("PACK TEST: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)
