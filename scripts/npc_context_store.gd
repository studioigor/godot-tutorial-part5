extends Node

var _contexts: Dictionary = {} # npc_id -> Dictionary

func get_context(npc_id: String) -> Dictionary:
	var v: Variant = _contexts.get(npc_id) # ЯВНО Variant, без вывода типа через :=
	if typeof(v) == TYPE_DICTIONARY:
		return (v as Dictionary).duplicate(true)
	return {}

func set_context(npc_id: String, ctx: Dictionary) -> void:
	_contexts[npc_id] = ctx.duplicate(true)

func has(npc_id: String) -> bool:
	return _contexts.has(npc_id)

func clear() -> void:
	_contexts.clear()
