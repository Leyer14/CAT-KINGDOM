extends Control
## Explicit standalone test room; none of these fixture grants run in the campaign.
const PackState = preload("res://pack/pack_state.gd")
const Workshop = preload("res://pack/pack_workshop.gd")
var state: RefCounted
var workshop: Control
var _launcher: PanelContainer
var _message: Label
var _modal_shade: ColorRect
var _encounter := 0
var save_path := "user://pack_workshop_demo_v1.json"

func _ready() -> void:
	state = PackState.new()
	_seed_fixture()
	workshop = Workshop.new()
	workshop.bind_state(state)
	workshop.refresh_context({"health": 60, "stamina": 45})
	add_child(workshop)
	workshop.close_requested.connect(_toggle_launcher)
	workshop.action_performed.connect(_on_action)
	_build_launcher()
	workshop.selected_uid = _find("moonblade")
	workshop._refresh()

func _find(item: String) -> int:
	for value in state.snapshot().entries:
		if value.item == item:
			return int(value.uid)
	return 0

func _seed_fixture() -> void:
	state.execute("award_gold", {"count": 380})
	var fixture := {"wood": 24, "stone": 18, "ore": 22, "crystal": 12, "herb": 15, "leather": 18, "berry": 8, "potion": 3, "tonic": 2, "sword": 1, "iron_sword": 1, "moonblade": 1, "hood": 1, "vest": 1, "boots": 1, "charm": 1}
	for key in fixture:
		state.execute("pickup", {"item": key, "count": int(fixture[key])})
	for key in ["sword", "hood", "vest", "boots"]:
		state.execute("equip", {"uid": _find(key)})

func _build_launcher() -> void:
	_modal_shade = ColorRect.new()
	_modal_shade.color = Color("#08151fc9")
	_modal_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_shade.hide()
	add_child(_modal_shade)
	_launcher = PanelContainer.new()
	_launcher.theme = workshop.theme
	_launcher.position = Vector2(220, 94)
	_launcher.custom_minimum_size = Vector2(520, 350)
	_launcher.add_theme_stylebox_override("panel", workshop._style("#172c35", "#d7b67c", 3))
	add_child(_launcher)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_launcher.add_child(box)
	var title := Label.new()
	title.text = "ИСПЫТАТЕЛЬНАЯ КОМНАТА МАСТЕРСКОЙ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_message = Label.new()
	_message.text = "Автономная демонстрация; не сохранение кампании."
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_message)
	var actions := {
		"Открыть рюкзак [I]": _toggle_launcher,
		"Победить волка — новый трофей": _demo_wolf,
		"Открыть деревенский сундук (один раз)": _demo_chest.bind("village:chest:1", "chest"),
		"Открыть древний сундук (один раз)": _demo_chest.bind("ruins:chest:1", "ancient"),
		"Сохранить [F5]": _save,
		"Загрузить [F9]": _load,
		"Закрыть приложение": func(): get_tree().quit()
	}
	for text in actions:
		var button := Button.new()
		button.text = text
		button.custom_minimum_size = Vector2(0, 32)
		button.pressed.connect(actions[text])
		box.add_child(button)
	_launcher.hide()

func _toggle_launcher() -> void:
	_launcher.visible = not _launcher.visible
	_modal_shade.visible = _launcher.visible
	if _launcher.visible:
		_launcher.get_child(0).get_child(2).grab_focus()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F5:
			_save()
		elif event.physical_keycode == KEY_F9:
			_load()
		elif _launcher.visible and event.physical_keycode in [KEY_I, KEY_ESCAPE]:
			_toggle_launcher()

func _demo_wolf() -> void:
	_encounter += 1
	# A real world supplies a unique persistent death-instance token.
	var token := "demo:wolf:%d" % _encounter
	while token in state.snapshot().claimed:
		_encounter += 1
		token = "demo:wolf:%d" % _encounter
	var result: Dictionary = state.execute("loot", {"token": token, "source": "wolf"})
	_message.text = result.message
	_launcher.hide()
	_modal_shade.hide()
	workshop._set_mode("loot")

func _demo_chest(token: String, source: String) -> void:
	var result: Dictionary = state.execute("open_chest", {"token": token, "source": source})
	_message.text = result.message
	if result.ok:
		_launcher.hide()
		_modal_shade.hide()
		workshop._set_mode("loot")

func _on_action(_action: String, result: Dictionary) -> void:
	if result.ok and result.has("effects"):
		workshop.context.health += int(result.effects.get("heal", 0))
		workshop.context.stamina += int(result.effects.get("stamina", 0))
		workshop._refresh()

func _save() -> void:
	# The module save is separate from legacy cat_kingdom.save. Vitals are demo-only.
	var result: Dictionary = state.save_to(save_path)
	_message.text = result.message
	workshop._status.text = result.message

func _load() -> void:
	var result: Dictionary = state.load_from(save_path)
	_message.text = result.message
	workshop._status.text = result.message
