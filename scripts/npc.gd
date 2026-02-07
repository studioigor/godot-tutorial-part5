extends Node2D

@export var npc_name: String = "NPC"
@export var quest_to_give: QuestResource
@export var quest_done_key: String = "quest_done"

@onready var interact_area: Area2D = $InteractArea
@onready var marker: Label = $QuestMarker
@onready var npc: OpenLlmNpc = $OpenLlmNpc

@onready var chat_panel: PanelContainer = $CanvasLayer/ChatPanel
@onready var chat_log: RichTextLabel = $CanvasLayer/ChatPanel/VBox/ChatLog
@onready var thinking_label: Label = $CanvasLayer/ChatPanel/VBox/ThinkingLabel
@onready var input_field: LineEdit = $CanvasLayer/ChatPanel/VBox/HBox/InputField
@onready var send_button: Button = $CanvasLayer/ChatPanel/VBox/HBox/SendButton

var _player_nearby: bool = false
var _is_waiting: bool = false


func _ready() -> void:
	chat_panel.visible = false
	thinking_label.visible = false

	# Восстановление контекста LLM при создании/пересоздании ноды
	_restore_llm_context()

	_update_marker()

	interact_area.body_entered.connect(_on_body_entered)
	interact_area.body_exited.connect(_on_body_exited)

	npc.response_received.connect(_on_response_received)
	npc.request_failed.connect(_on_request_failed)
	npc.quest_received.connect(_on_quest_received)
	npc.reward_received.connect(_on_reward_received)

	send_button.pressed.connect(_send_message)
	input_field.text_submitted.connect(_on_text_submitted)


func _exit_tree() -> void:
	# Сохраняем, когда нода уходит из дерева (удаление/смена сцены/пересоздание)
	_save_llm_context()


func _unhandled_input(event: InputEvent) -> void:
	if _player_nearby and (not chat_panel.visible) and event.is_action_pressed("ui_select"):
		chat_panel.visible = true
		_update_marker()
		input_field.grab_focus()
		get_tree().paused = true
		get_viewport().set_input_as_handled()
		return

	if chat_panel.visible and event.is_action_pressed("ui_cancel"):
		chat_panel.visible = false
		get_tree().paused = false
		_update_marker()
		get_viewport().set_input_as_handled()
		return


func _update_marker() -> void:
	marker.visible = _player_nearby and (not chat_panel.visible) and _has_quest_to_offer()


func _has_quest_to_offer() -> bool:
	if quest_to_give == null:
		return false
	if GM.has_completed(quest_to_give.id):
		return false
	if GM.active_quest != null:
		return false
	return true


func _on_body_entered(body: Node) -> void:
	if body != null and body.is_in_group("player"):
		_player_nearby = true
		_update_marker()


func _on_body_exited(body: Node) -> void:
	if body != null and body.is_in_group("player"):
		_player_nearby = false
		_update_marker()


func _on_text_submitted(_text: String) -> void:
	_send_message()


func _send_message() -> void:
	var text: String = input_field.text.strip_edges()
	if text.is_empty() or _is_waiting:
		return

	# Автопринятие квеста
	if _has_quest_to_offer():
		GM.set_active_quest(quest_to_give)

	chat_log.append_text("[color=cyan]Вы:[/color] %s\n" % text)
	input_field.clear()

	_is_waiting = true
	thinking_label.visible = true

	var state_change: Dictionary = _get_state_change()
	npc.say(text, state_change)


func _get_state_change() -> Dictionary:
	if quest_to_give == null:
		return {}
	if GM.active_quest == null:
		return {}
	if GM.active_quest.id != quest_to_give.id:
		return {}
	if GM.active_progress == null or (not GM.active_progress.is_completed()):
		return {}
	return {quest_done_key: true}


func _on_response_received(text: String) -> void:
	_is_waiting = false
	thinking_label.visible = false
	chat_log.append_text("[color=yellow]%s:[/color] %s\n" % [npc_name, text])

	# Сохраняем после каждого ответа (на случай если ноду удалят позже)
	_save_llm_context()

	input_field.grab_focus()


func _on_request_failed(_error: String) -> void:
	_is_waiting = false
	thinking_label.visible = false
	chat_log.append_text("[color=red]Не могу сейчас ответить...[/color]\n")

	# Тоже можно сохранить (иногда внутреннее состояние меняется даже при ошибке)
	_save_llm_context()

	input_field.grab_focus()


func _on_quest_received(_quest_id: String) -> void:
	if _has_quest_to_offer():
		GM.set_active_quest(quest_to_give)

	_save_llm_context()
	_update_marker()


func _on_reward_received(reward_id: String) -> void:
	# ВАЖНО: завершение делаем через GameManager
	# Завершаем только если этот NPC связан с активным квестом
	if quest_to_give == null:
		return
	if GM.active_quest == null:
		return
	if GM.active_quest.id != quest_to_give.id:
		return

	GM.on_llm_reward_received(reward_id)

	_save_llm_context()
	_update_marker()


# -----------------------------
# LLM context persistence
# -----------------------------

func _context_key() -> String:
	# По твоему запросу: сохраняем по npc_name
	return npc_name


func _restore_llm_context() -> void:
	if npc == null:
		return

	var key: String = _context_key()
	var saved: Dictionary = NpcContextStore.get_context(key)
	if not saved.is_empty():
		npc.set_context(saved)


func _save_llm_context() -> void:
	if npc == null:
		return

	var key: String = _context_key()

	var v: Variant = npc.get_context() # Variant, ожидаем Dictionary
	if typeof(v) == TYPE_DICTIONARY:
		NpcContextStore.set_context(key, v as Dictionary)
