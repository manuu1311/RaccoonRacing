class_name SimCatalog
extends RefCounted
## Static data about selectable characters.
## NOTE: mirrors the `textures` / `names` lists of LobbyScene / MainLobby.
## If you later move those into GameData, change only this file.

const PORTRAIT_DIR := "res://Assets/Animations/CharSelection/characters/"

const CHARACTERS: Array[Dictionary] = [
	{"id": 1, "name": "Rocko", "portrait": PORTRAIT_DIR + "rockopic.png"},
	{"id": 2, "name": "Vixen", "portrait": PORTRAIT_DIR + "vixenpic.png"},
	{"id": 3, "name": "Mambo", "portrait": PORTRAIT_DIR + "mambopic.png"},
	{"id": 4, "name": "Pingo", "portrait": PORTRAIT_DIR + "pingopic.png"},
	{"id": 5, "name": "Hudson", "portrait": PORTRAIT_DIR + "hudsonpic.png"},
	{"id": 6, "name": "Banzai", "portrait": PORTRAIT_DIR + "banzaipic.png"},
]

## Easter egg (same as the lobby): a player named exactly "manu" wears a hat.
const MANU_NAME := "manu"
const MANU_NODE_NAME := "manu"
const MANU_SCENE := "res://Assets/Scenes/Screens/HUD/manu.tscn"
## The lobby shows portraits at 100x100; the hat scene is authored for that size.
const MANU_REFERENCE_SIZE := 100.0

static var _portrait_cache: Dictionary = {}


static func character_ids() -> Array[int]:
	var ids: Array[int] = []
	for c in CHARACTERS:
		ids.append(int(c["id"]))
	return ids


static func character_name(char_id: int) -> String:
	for c in CHARACTERS:
		if int(c["id"]) == char_id:
			return String(c["name"])
	return "???"


static func portrait(char_id: int) -> Texture2D:
	if _portrait_cache.has(char_id):
		return _portrait_cache[char_id] as Texture2D
	for c in CHARACTERS:
		if int(c["id"]) == char_id:
			var tex := load(String(c["portrait"])) as Texture2D
			_portrait_cache[char_id] = tex
			return tex
	return null
