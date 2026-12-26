extends SceneTree
const Pack = preload("res://pack/pack_state.gd")
const Rules = preload("res://farm/farm_rules.gd")
var checks := 0
var failures := 0

func check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FARM FAIL: " + description)
	else:
		print("FARM OK: " + description)

func rejected(pack: RefCounted, action: String, args: Dictionary, label: String) -> void:
	var before: Dictionary = pack.snapshot()
	check(not pack.execute(action, args).ok and before == pack.snapshot(), label)

func run_cycle(pack: RefCounted, crop: String, index: int) -> void:
	var seeds: int = pack.count("seed_" + crop)
	var amount: int = pack.count(crop)
	var level := int(pack.snapshot().farm.level)
	check(pack.execute("farm_plant", {"plot": index, "crop": crop}).ok and pack.count("seed_" + crop) == seeds - 1, crop + ": exactly one seed consumed")
	rejected(pack, "farm_plant", {"plot": index, "crop": crop}, crop + ": occupied plot cannot consume another seed")
	check(pack.execute("farm_tick", {"minutes": 300.0}).ok and pack.snapshot().farm.plots[index].age == 0.0, crop + ": dry seeds never grow")
	var water: int = pack.snapshot().farm.water
	check(pack.execute("farm_water", {"plot": index}).ok and pack.snapshot().farm.water == water - 1, crop + ": one water consumed")
	rejected(pack, "farm_water", {"plot": index}, crop + ": repeated watering has no cost")
	check(pack.execute("farm_tick", {"minutes": 1.25}).ok and is_equal_approx(pack.snapshot().farm.plots[index].age, 1.25), crop + ": fractional active time retained")
	var restored = Pack.new()
	check(restored.restore(JSON.parse_string(JSON.stringify(pack.snapshot()))).ok and restored.snapshot() == pack.snapshot(), crop + ": JSON roundtrip keeps exact growth/economy")
	rejected(pack, "farm_harvest", {"plot": index}, crop + ": immature crop cannot be harvested")
	for stage in range(1, 4):
		var target := Rules.duration(crop, level) * float(stage) / 3.0 + 0.001
		var elapsed: float = pack.snapshot().farm.plots[index].age
		check(pack.execute("farm_tick", {"minutes": target - elapsed}).ok and Rules.stage(pack.snapshot().farm.plots[index], level) == stage, crop + ": authored growth stage %d" % stage)
	check(pack.execute("farm_harvest", {"plot": index}).ok and pack.count(crop) == amount + int(Rules.CROPS[crop].yield) + (1 if level == 2 else 0), crop + ": yield enters real pack")
	check(pack.snapshot().farm.plots[index].crop == "", crop + ": harvest resets plot")
	rejected(pack, "farm_harvest", {"plot": index}, crop + ": harvest cannot replay")

func _initialize() -> void:
	var pack = Pack.new(120)
	check(Rules.cells().size() == 44 and Rules.cells()[0] == Vector2i(6, 57) and Rules.cells()[43] == Vector2i(20, 60), "exact authored field coordinates")
	check(Rules.valid(pack.snapshot().farm) and Rules.unlocked(0) == 10, "fresh farm has ten starter ridges")
	var old: Dictionary = pack.snapshot()
	old.erase("farm")
	check(pack.restore(old).ok and pack.snapshot().farm == Rules.initial(), "pre-farm version-one packs migrate without new items or money")
	rejected(pack, "farm_plant", {"plot": 0, "crop": "carrot"}, "cannot plant without a real inventory seed")
	check(pack.execute("farm_kit").ok and pack.count("seed_carrot") == 3 and pack.count("seed_wheat") == 3 and pack.count("seed_tomato") == 3, "one-time gift contains nine seeds")
	rejected(pack, "farm_kit", {}, "starter kit cannot be replayed")
	pack.execute("set_gold", {"count": 1000})
	for crop: String in Rules.CROPS:
		var before := int(pack.snapshot().gold)
		check(pack.execute("farm_buy_seed", {"crop": crop}).ok and pack.snapshot().gold == before - int(Rules.CROPS[crop].seed_price), crop + ": seed purchase charges exact price")
		run_cycle(pack, crop, 0)
		check(pack.execute("craft", {"item": "seed_" + crop}).ok and pack.count("seed_" + crop) >= 2, crop + ": harvest can renew seeds with no gold")
	check(pack.execute("craft", {"item": "farm_ration"}).ok and pack.count("farm_ration") == 1, "wheat and carrot make a real usable ration")
	var ration_uid := 0
	for value in pack.snapshot().entries:
		if value.item == "farm_ration":
			ration_uid = int(value.uid)
	var used: Dictionary = pack.execute("use", {"uid": ration_uid, "health": 40, "max_health": 100, "stamina": 20, "max_stamina": 100})
	check(used.ok and used.effects.heal == 40 and used.effects.stamina == 25 and pack.count("farm_ration") == 0, "farm food uses established consumable effects")
	var wheat_uid := 0
	for value in pack.snapshot().entries:
		if value.item == "wheat":
			wheat_uid = int(value.uid)
	var sale_gold := int(pack.snapshot().gold)
	check(pack.execute("sell", {"uid": wheat_uid, "count": 1}).ok and pack.snapshot().gold == sale_gold + 3, "farm harvest sells through existing pack economy")
	var quoted: Dictionary = pack.snapshot()
	check(pack.quote("farm_buy_seed", {"crop": "carrot"}).ok and pack.snapshot() == quoted, "farm affordability quote has no side effects")
	for bad in [-1, 10, 44, 1.5, null, "0"]:
		rejected(pack, "farm_plant", {"plot": bad, "crop": "carrot"}, "invalid or locked plot rejected: " + str(bad))
	for bad in [-1.0, 0.0, INF, NAN, 1441.0, "10"]:
		rejected(pack, "farm_tick", {"minutes": bad}, "bad time rejected: " + str(bad))
	rejected(pack, "farm_buy_seed", {"crop": "missing"}, "unknown seed purchase is atomic")
	rejected(pack, "farm_upgrade", {}, "missing upgrade materials cannot spend gold")
	for id in ["wood", "stone", "ore"]:
		pack.execute("pickup", {"item": id, "count": 99})
	for level in range(2):
		var before: Dictionary = pack.snapshot()
		var cost: Dictionary = Rules.UPGRADE_COSTS[level]
		var old_wood := pack.count("wood")
		check(pack.execute("farm_upgrade").ok and pack.snapshot().farm.level == level + 1 and pack.snapshot().gold == before.gold - cost.gold and pack.count("wood") == old_wood - cost.materials.wood, "upgrade %d charges exactly once and expands fields" % (level + 1))
		check(Rules.unlocked(int(pack.snapshot().farm.level)) == [20, 44][level], "upgrade unlocks authored ridges")
	rejected(pack, "farm_upgrade", {}, "maximum upgrade has no further charge")
	pack.execute("farm_refill")
	run_cycle(pack, "carrot", 43)
	check(Rules.duration("carrot", 2) < Rules.duration("carrot", 0), "farm improvements genuinely accelerate growth")
	var saved: Dictionary = pack.snapshot()
	var restored = Pack.new()
	check(restored.restore(saved).ok and restored.snapshot() == saved, "upgrades, crops, water and pack survive reload exactly once")
	var detached: Dictionary = pack.snapshot()
	detached.farm.plots[0].crop = "pumpkin"
	check(pack.snapshot() == saved, "farm snapshots are detached")
	for key in saved.farm:
		var invalid := saved.duplicate(true)
		invalid.farm[key] = null
		check(not restored.restore(invalid).ok and restored.snapshot() == saved, "null farm field rejected without mutation: " + key)
	for patch in [{"level": 3}, {"water": -1}, {"water": 17}, {"harvests": 0.5}, {"plots": []}, {"kit_claimed": 1}]:
		var invalid := saved.duplicate(true)
		invalid.farm.merge(patch, true)
		check(not restored.restore(invalid).ok and restored.snapshot() == saved, "malformed farm rejected: " + str(patch))
	for patch in [{"crop": "unknown"}, {"age": NAN}, {"age": -1}, {"age": INF}, {"age": 301}, {"watered": 1}, {"age": 1.0, "crop": ""}, {"crop": "carrot", "age": 20.0, "watered": false}]:
		var invalid := saved.duplicate(true)
		invalid.farm.plots[0].merge(patch, true)
		check(not restored.restore(invalid).ok and restored.snapshot() == saved, "malformed plot rejected")
	# Full-bag failures roll back ALL outputs: no lost kit, gold or harvest.
	var full = Pack.new(1)
	full.execute("pickup", {"item": "wood", "count": 99})
	full.execute("set_gold", {"count": 50})
	rejected(full, "farm_buy_seed", {"crop": "carrot"}, "full bag seed purchase refunds gold")
	rejected(full, "farm_kit", {}, "full bag starter kit remains claimable")
	var partial = Pack.new(2)
	rejected(partial, "farm_kit", {}, "partially fitting kit rolls back every seed and the claim flag")
	var crop_full = Pack.new(1)
	crop_full.execute("pickup", {"item": "seed_carrot", "count": 2})
	crop_full.execute("farm_plant", {"plot": 0, "crop": "carrot"})
	crop_full.execute("farm_water", {"plot": 0})
	crop_full.execute("farm_tick", {"minutes": 90.0})
	rejected(crop_full, "farm_harvest", {"plot": 0}, "full bag leaves ripe crop on field")
	# Empty reservoir, repeat refill and exhausted seeds are also safe.
	var thirsty = Pack.new()
	thirsty.execute("pickup", {"item": "seed_carrot", "count": 10})
	for i in range(9):
		thirsty.execute("farm_plant", {"plot": i, "crop": "carrot"})
		if i < 8:
			check(thirsty.execute("farm_water", {"plot": i}).ok, "water charge %d" % i)
	rejected(thirsty, "farm_water", {"plot": 8}, "empty can cannot water")
	check(thirsty.execute("farm_refill").ok and thirsty.snapshot().farm.water == 8, "barrel refills can without currency")
	rejected(thirsty, "farm_refill", {}, "full can refill is a no-op")
	check(thirsty.execute("farm_water", {"plot": 8}).ok, "refilled can resumes growth")
	# Native ConfigFile and atomic pack JSON storage, including corrupt disk restore.
	var path := "user://farm-roundtrip.json"
	check(pack.save_to(path).ok, "atomic pack save writes farm with inventory")
	var from_disk = Pack.new()
	check(from_disk.load_from(path).ok and from_disk.snapshot() == pack.snapshot(), "disk reload preserves farm and pack exactly")
	var cfg := ConfigFile.new()
	cfg.set_value("pack", "state", pack.snapshot())
	cfg.save("user://farm-config.save")
	var read := ConfigFile.new()
	read.load("user://farm-config.save")
	check(Pack.new().restore(read.get_value("pack", "state")).ok, "campaign ConfigFile serializes farm state")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{truncated")
	file.close()
	rejected(from_disk, "farm_tick", {"minutes": -1}, "invalid commands after loading remain atomic")
	var prior: Dictionary = from_disk.snapshot()
	check(not from_disk.load_from(path).ok and from_disk.snapshot() == prior, "corrupt disk data cannot erase live crops or items")
	print("FARM TEST: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)
