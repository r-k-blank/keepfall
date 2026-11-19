class_name PACharacterRoles
extends RefCounted

const ORDER: Array[String] = ["builder", "sword", "archer"]
const DATA: Dictionary = {
	"builder": {"name": "Constructor", "speed": 106.0, "damage": 1, "reach": 39.0, "duration": 0.32, "impact": 0.14, "enemy_health": 4},
	"sword": {"name": "Spadasin", "speed": 112.0, "damage": 2, "reach": 45.0, "duration": 0.38, "impact": 0.14, "enemy_health": 5},
	"archer": {"name": "Arcaș", "speed": 120.0, "damage": 1, "reach": 32.0, "duration": 0.20, "impact": 0.10, "enemy_health": 3},
}

static func valid(role: String) -> bool:
	return DATA.has(role)

static func canonical(role: String) -> String:
	if role == "guard":
		return "sword"
	return role if valid(role) else "builder"

static func stats(role: String) -> Dictionary:
	return DATA[canonical(role)]
