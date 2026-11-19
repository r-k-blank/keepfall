class_name PACharacterAssets
extends RefCounted
## One asset selection shared by the game, offline baker and cache regressions.
static func sources(role: String) -> Dictionary:
	return {
		"base": "res://game/assets/%s-atlas-v3.png" % role,
		"motion": "res://game/assets/%s-motion-v5.png" % role if role in ["sword", "archer"] else "",
		"run": "res://game/assets/%s-run-v6.png" % role if role in ["archer", "builder"] else "",
		"cache": "res://game/assets/%s-visual-v6.res" % role,
		"row_facing": [1, 1, -1] if role == "sword" else [1, 1, 1],
	}
