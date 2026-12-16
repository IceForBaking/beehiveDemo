class_name BeeNameData
extends RefCounted

const FIRST_SYLLABLES: Array[String] = [
	"Ма", "Бо", "Со", "Го", "Лю", "Ти", "Ка", "Ми", "Ро", "Ва"
]
const SECOND_SYLLABLES: Array[String] = [
	"ша", "ря", "ня", "ся", "ти", "ка", "ми", "на", "ра", "ля"
]

static func generate_name() -> String:
	if FIRST_SYLLABLES.is_empty() or SECOND_SYLLABLES.is_empty():
		return ""
	var first := FIRST_SYLLABLES[randi() % FIRST_SYLLABLES.size()]
	var second := SECOND_SYLLABLES[randi() % SECOND_SYLLABLES.size()]
	return first + second

static func merge_names(name_a: String, name_b: String) -> String:
	if name_a.is_empty() or name_b.is_empty():
		return generate_name()
	return _get_first_syllable(name_a) + _get_second_syllable(name_b)

static func _get_first_syllable(bee_name: String) -> String:
	for syllable in FIRST_SYLLABLES:
		if bee_name.begins_with(syllable):
			return syllable
	return bee_name.substr(0, 2)

static func _get_second_syllable(bee_name: String) -> String:
	for syllable in SECOND_SYLLABLES:
		if bee_name.ends_with(syllable):
			return syllable
	return bee_name.substr(2)
