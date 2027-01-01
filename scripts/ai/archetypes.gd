extends Resource

## AI Archetype definitions with specific behaviors

class_name AIArchetype

@export var id: String = ""
@export var name: String = ""
@export var name_en: String = ""
@export var description: String = ""
@export var manja_id: String = "manja_70"
@export var personality: String = "patangbaaz"
@export var aggression: float = 0.5
@export var skill: float = 0.5
@export var preferred_altitude: float = 100.0
@export var attack_frequency: float = 1.0
@export var evade_threshold: float = 0.3
@export var thermal_usage: float = 0.5
@export var taunt_chance: float = 0.0
@export var unlock_rank: int = 0
@export var reward_xp: int = 100
@export var reward_manja_xp: int = 50

static var archetypes: Dictionary = {}

func _init() -> void:
	archetypes = {
		"novice": {
			"id": "novice",
			"name": "नौसिखिया",
			"name_en": "Novice",
			"description": "अभी सीख रहा है। ढीली डोर, आसान कट।",
			"manja_id": "saddi",
			"personality": "novice",
			"aggression": 0.2,
			"skill": 0.15,
			"preferred_altitude": 60.0,
			"attack_frequency": 0.3,
			"evade_threshold": 0.5,
			"thermal_usage": 0.1,
			"taunt_chance": 0.0,
			"unlock_rank": 0,
			"reward_xp": 50,
			"reward_manja_xp": 20
		},
		"patangbaaz": {
			"id": "patangbaaz",
			"name": "पतंगबाज़",
			"name_en": "Kite Fighter",
			"description": "संतुलित खिलाड़ी। चढ़ता है, काटता है, बचाता है।",
			"manja_id": "manja_70",
			"personality": "patangbaaz",
			"aggression": 0.6,
			"skill": 0.5,
			"preferred_altitude": 120.0,
			"attack_frequency": 1.0,
			"evade_threshold": 0.3,
			"thermal_usage": 0.5,
			"taunt_chance": 0.1,
			"unlock_rank": 0,
			"reward_xp": 150,
			"reward_manja_xp": 75
		},
		"dheel_master": {
			"id": "dheel_master",
			"name": "ढील मास्टर",
			"name_en": "Dheel Master",
			"description": "ढील देता है, फिर झटके से खींचता है। धैर्यवान।",
			"manja_id": "manja_9",
			"personality": "dheel_master",
			"aggression": 0.4,
			"skill": 0.75,
			"preferred_altitude": 160.0,
			"attack_frequency": 0.6,
			"evade_threshold": 0.2,
			"thermal_usage": 0.8,
			"taunt_chance": 0.15,
			"unlock_rank": 1,  # Silver
			"reward_xp": 300,
			"reward_manja_xp": 150
		},
		"kheench_specialist": {
			"id": "kheench_specialist",
			"name": "खींच स्पेशलिस्ट",
			"name_en": "Kheench Specialist",
			"description": "आक्रामक। ऊपर रहता है, तेज़ काटता है। गलती नहीं करता।",
			"manja_id": "manja_12",
			"personality": "kheench_specialist",
			"aggression": 0.85,
			"skill": 0.7,
			"preferred_altitude": 200.0,
			"attack_frequency": 1.5,
			"evade_threshold": 0.15,
			"thermal_usage": 0.3,
			"taunt_chance": 0.25,
			"unlock_rank": 2,  # Gold
			"reward_xp": 500,
			"reward_manja_xp": 250
		},
		"cheater": {
			"id": "cheater",
			"name": "चीटर",
			"name_en": "Cheater",
			"description": "चाइनीज़ मांझा। अदृश्य, घातक, पर खुद कमज़ोर।",
			"manja_id": "china_30",
			"personality": "cheater",
			"aggression": 0.9,
			"skill": 0.4,
			"preferred_altitude": 100.0,
			"attack_frequency": 2.0,
			"evade_threshold": 0.4,
			"thermal_usage": 0.2,
			"taunt_chance": 0.4,
			"unlock_rank": 1,  # Silver (appears as "street" opponent)
			"reward_xp": 400,
			"reward_manja_xp": 100
		},
		"ustad": {
			"id": "ustad",
			"name": "उस्ताद",
			"name_en": "Ustad (Master)",
			"description": "सब जानता है। हर चाल पढ़ता है। केवल महान ही हरा सकते हैं।",
			"manja_id": "bareilly",
			"personality": "ustad",
			"aggression": 0.7,
			"skill": 0.95,
			"preferred_altitude": 220.0,
			"attack_frequency": 1.2,
			"evade_threshold": 0.1,
			"thermal_usage": 0.9,
			"taunt_chance": 0.05,
			"unlock_rank": 4,  # Diamond
			"reward_xp": 2000,
			"reward_manja_xp": 1000
		}
	}

func get(id: String) -> Dictionary:
	return archetypes.get(id, archetypes["novice"])

func get_for_rank(rank: int) -> Array[String]:
	var available = []
	for id, data in archetypes:
		if data.unlock_rank <= rank:
			available.append(id)
	return available

func get_boss_for_rank(rank: int) -> String:
	match rank:
		0: return "patangbaaz"
		1: return "dheel_master"
		2: return "kheench_specialist"
		3: return "ustad"
		4: return "ustad"
		_: return "ustad"