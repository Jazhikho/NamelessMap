class_name TileRevealEventResolver
extends RefCounted

var _selector: WeightedSelectionSystem


func setup(events: Array) -> void:
	_selector = WeightedSelectionSystem.new()
	_selector.set_entries(events)


## Rolls one event eligible for the arrival biome (generic events always eligible).
## Wonder and choice events use REVEAL_SPECIAL_EVENT_CHANCE (~once per seven reveals).
## Parameters:
##   rng: Random number generator.
##   biome: Biome id at arrival cell.
## Returns: Event dictionary or empty.
func roll(rng: RandomNumberGenerator, biome: String) -> Dictionary:
	if _selector == null:
		return {}
	if rng.randf() < GameContent.REVEAL_SPECIAL_EVENT_CHANCE:
		var special: Dictionary = _roll_special(rng, biome)
		if not special.is_empty():
			return special
	return _roll_normal(rng, biome)


func _roll_special(rng: RandomNumberGenerator, biome: String) -> Dictionary:
	if rng.randf() < 0.5:
		var wonder: Dictionary = _roll_kind(rng, biome, "wonder")
		if not wonder.is_empty():
			return wonder
	var choice: Dictionary = _roll_kind(rng, biome, "choice")
	if not choice.is_empty():
		return choice
	return _roll_kind(rng, biome, "wonder")


func _roll_kind(rng: RandomNumberGenerator, biome: String, kind: String) -> Dictionary:
	var filter: Callable = func(e: Dictionary) -> bool:
		if String(e.get("kind", "")) != kind:
			return false
		return _biome_matches(e, biome)
	return _selector.pick(rng, filter, true)


func _roll_normal(rng: RandomNumberGenerator, biome: String) -> Dictionary:
	var filter: Callable = func(e: Dictionary) -> bool:
		var kind: String = String(e.get("kind", ""))
		if kind == "wonder" or kind == "choice":
			return false
		return _biome_matches(e, biome)
	return _selector.pick(rng, filter, true)


func _biome_matches(e: Dictionary, biome: String) -> bool:
	var bs: Variant = e.get("biomes", [])
	if not (bs is Array):
		return true
	var ba: Array = bs as Array
	if ba.is_empty():
		return true
	return ba.has(biome)
