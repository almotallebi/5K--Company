class_name Rules
## Balance data, read once from data/rules.json.
static var _d: Dictionary = {}

static func ints(v: Variant) -> Variant:
	## JSON turns every number into a float. Whole numbers go back to integers.
	match typeof(v):
		TYPE_FLOAT:
			return int(v) if v == floorf(v) and absf(v) < 9.0e15 else v
		TYPE_ARRAY:
			for i in v.size(): v[i] = ints(v[i])
		TYPE_DICTIONARY:
			for k in v: v[k] = ints(v[k])
	return v

static func d() -> Dictionary:
	if _d.is_empty():
		_d = ints(JSON.parse_string(FileAccess.get_file_as_string("res://data/rules.json")))
	return _d

static func unit(k: String) -> Dictionary: return d().units[k]
static func tech(k: String) -> Dictionary: return d().techs[k]
static func building(k: String) -> Dictionary: return d().buildings[k]
static func terrain(k: String) -> Dictionary: return d().terrain[k]
static func civ(k: String) -> Dictionary: return d().civs[k]
