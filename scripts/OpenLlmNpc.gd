## Open LLM-NPC client for Godot
##
## Usage:
##   1. Add OpenLlmNpc node to your scene
##   2. Configure via Inspector: base_url, state, prompts, quests, rewards
##   3. Call say("Hello!") to chat
##   4. Connect signals: response_received, quest_received, reward_received, request_failed

class_name OpenLlmNpc
extends Node

signal response_received(text: String)
signal quest_received(quest_id: String)
signal reward_received(reward_id: String)
signal request_failed(error: String)

@export var base_url: String = "http://localhost:8000"
@export var state: Dictionary = {}
@export var prompts: Dictionary = {}
@export var quests: Dictionary = {}
@export var rewards: Dictionary = {}

var context: Dictionary = {}


func say(message: String, state_change: Dictionary = {}) -> void:
	var http = HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(_on_response.bind(http))

	var body: Dictionary = {
		"message": message,
		"configuration": {
			"state": state,
			"prompts": prompts,
			"quests": quests,
			"rewards": rewards,
		},
	}
	if not context.is_empty():
		body["context"] = context
	if not state_change.is_empty():
		body["state_change"] = state_change

	http.request(
		"%s/chat" % base_url,
		["Content-Type: application/json"],
		HTTPClient.METHOD_POST,
		JSON.stringify(body)
	)


func reset() -> void:
	context = {}


func get_context() -> Dictionary:
	return context


func set_context(ctx: Dictionary) -> void:
	context = ctx


func _on_response(result: int, code: int, headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest) -> void:
	http.queue_free()

	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		var error = "OpenLlmNpc: request failed (result=%d, code=%d)" % [result, code]
		push_error(error)
		request_failed.emit(error)
		return

	var data = JSON.parse_string(body.get_string_from_utf8())
	if data == null:
		var error = "OpenLlmNpc: failed to parse response"
		push_error(error)
		request_failed.emit(error)
		return

	context = data.context
	response_received.emit(data.text)

	if data.get("quest") != null:
		quest_received.emit(data.quest)

	if data.get("reward") != null:
		reward_received.emit(data.reward)
