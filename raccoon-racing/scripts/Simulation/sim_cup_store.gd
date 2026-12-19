class_name SimCupStore
extends RefCounted
## =====================================================================
##  CUP PERSISTENCE API ("endpoints").  Swap the internals freely (e.g. move
##  to a Resource or to your SaveData) as long as these signatures stay.
##  Cups live as one JSON file each in user://sim_cups/<id>.json
## =====================================================================

const DIR := "user://sim_cups"


## All saved cups, sorted by name. Unreadable files are skipped.
static func list_cups() -> Array[SimCup]:
	var cups: Array[SimCup] = []
	var dir := DirAccess.open(DIR)
	if dir == null:
		return cups
	for file_name in dir.get_files():
		if file_name.get_extension() != "json":
			continue
		var cup := _read(DIR.path_join(file_name))
		if cup != null:
			cups.append(cup)
	cups.sort_custom(func(a: SimCup, b: SimCup) -> bool:
		return a.cup_name.naturalnocasecmp_to(b.cup_name) < 0)
	return cups


## Returns null if it does not exist or cannot be read.
static func get_cup(id: String) -> SimCup:
	if not _is_valid_id(id):
		return null
	return _read(_path(id))


## Creates the file (and assigns cup.id) or overwrites the existing one.
static func save_cup(cup: SimCup) -> Error:
	if not _is_valid_id(cup.id):
		cup.id = _new_id()
	var err := DirAccess.make_dir_recursive_absolute(DIR)
	if err != OK and err != ERR_ALREADY_EXISTS:
		return err
	var file := FileAccess.open(_path(cup.id), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(cup.to_dict(), "\t"))
	return OK


static func delete_cup(id: String) -> Error:
	if not _is_valid_id(id) or not FileAccess.file_exists(_path(id)):
		return ERR_FILE_NOT_FOUND
	return DirAccess.remove_absolute(_path(id))


# ---------------------------------------------------------------- internals

static func _path(id: String) -> String:
	return DIR.path_join(id + ".json")


static func _new_id() -> String:
	return "cup_%d_%04d" % [int(Time.get_unix_time_from_system()), randi() % 10000]


## Ids become file names, so only allow a safe alphabet.
static func _is_valid_id(id: String) -> bool:
	var rx := RegEx.new()
	rx.compile("^[A-Za-z0-9_\\-]+$")
	return rx.search(id) != null


static func _read(path: String) -> SimCup:
	if not FileAccess.file_exists(path):
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return null
	var cup := SimCup.from_dict(parsed)
	cup.id = path.get_file().get_basename()  # the file name is the source of truth
	return cup
