extends RefCounted
class_name KingdomArsenal
## Pure progression rules; UI and combat consume the same authoritative snapshot.
const IDS := ["sword", "axe", "bow", "staff"]
const MAX_RANK := 5
const MAX_LEVEL := 20
const DEFINITIONS := {
	"sword": {"name": "Меч Рассвета", "kind": "melee", "damage": 28, "reach": 76.0, "cooldown": 0.42, "stamina": 12.0, "arc": 1.52, "targets": 1, "duration": 0.28, "knockback": 8.0, "crit": 0.05},
	"axe": {"name": "Топор Корней", "kind": "cleave", "damage": 46, "reach": 92.0, "cooldown": 0.86, "stamina": 21.0, "arc": 1.8, "targets": 8, "duration": 0.55, "knockback": 30.0, "crit": 0.03},
	"bow": {"name": "Лук Ветра", "kind": "projectile", "damage": 23, "reach": 520.0, "cooldown": 0.56, "stamina": 10.0, "speed": 620.0, "duration": 0.34, "knockback": 4.0, "crit": 0.12},
	"staff": {"name": "Посох Луны", "kind": "magic", "damage": 34, "reach": 400.0, "cooldown": 0.96, "stamina": 19.0, "speed": 330.0, "duration": 0.54, "splash": 58.0, "knockback": 12.0, "crit": 0.07}
}
var definitions: Dictionary = DEFINITIONS
var ranks := {"sword": 1, "axe": 1, "bow": 1, "staff": 1}
var active_id := "sword"
var total_xp := 0

func level() -> int:
	var result := 1
	var remaining := maxi(0, total_xp)
	while result < MAX_LEVEL and remaining >= level_cost(result):
		remaining -= level_cost(result)
		result += 1
	return result

func level_cost(at_level: int) -> int:
	return 60 + (at_level - 1) * 40

func xp_in_level() -> int:
	var result := maxi(0, total_xp)
	for previous in range(1, level()):
		result -= level_cost(previous)
	return result

func xp_to_next() -> int:
	return 0 if level() == MAX_LEVEL else level_cost(level()) - xp_in_level()

func hero_stats() -> Dictionary:
	var growth := level() - 1
	return {"max_health": 100 + growth * 10, "max_stamina": 100.0 + growth * 3.0, "armor": growth, "attack": growth * 2, "critical_chance": minf(0.20, growth * 0.0075)}

func stats(id: String = "") -> Dictionary:
	if not definitions.has(id):
		id = active_id
	var result: Dictionary = definitions[id].duplicate(true)
	var rank := int(ranks[id])
	var growth := rank - 1
	result.id = id
	result.rank = rank
	result.damage += growth * (10 if id == "axe" else (8 if id == "staff" else 7)) + hero_stats().attack
	result.reach += growth * (35.0 if id == "bow" or id == "staff" else 3.0)
	result.cooldown *= 1.0 - growth * 0.045
	result.crit = minf(0.5, result.crit + hero_stats().critical_chance + growth * 0.015)
	result.critical_multiplier = 1.75 + growth * 0.05
	result.pierce = 2 if id == "bow" and rank >= 3 else 1
	if id == "staff":
		result.splash += growth * 7.0
		result.slow = 0.35 + growth * 0.05
	if id == "sword" and rank >= 3:
		result.targets = 2
	return result

func upgrade_cost(id: String = "") -> Dictionary:
	if not ranks.has(id):
		id = active_id
	var rank := int(ranks[id])
	if rank >= MAX_RANK:
		return {}
	# The first sword upgrade preserves the existing save/economy contract.
	return {"wood": 8 * rank, "stone": 6 * rank, "coins": 0 if rank == 1 else 12 * rank}

func save_state() -> Dictionary:
	return {"version": 1, "active_id": active_id, "ranks": ranks.duplicate()}

func restore(data: Dictionary, legacy_sword_rank: int = 1) -> void:
	ranks = {"sword": clampi(legacy_sword_rank, 1, MAX_RANK), "axe": 1, "bow": 1, "staff": 1}
	var saved: Variant = data.get("ranks", {})
	if saved is Dictionary:
		for id in IDS:
			ranks[id] = clampi(int(saved.get(id, ranks[id])), 1, MAX_RANK)
	var selected := str(data.get("active_id", "sword"))
	active_id = selected if IDS.has(selected) else "sword"
