extends RefCounted
## Shadeborn Charm & Crest catalog — equippable at any Lantern Bench.

const MAX_NOTCHES := 5

const CHARMS: Array[Dictionary] = [
	{
		"id": "parry_crest",
		"name": "Parry Crest",
		"cost": 1,
		"color": Color("#86dcff"),
		"desc": "Widens Parry timing window by +40% and releases a pale counter-shockwave on every deflection.",
	},
	{
		"id": "quick_slash",
		"name": "Quick Slash",
		"cost": 2,
		"color": Color("#e4be73"),
		"desc": "Increases Nail Slash speed by +35% and reduces Charge Slash windup time.",
	},
	{
		"id": "longblade",
		"name": "Longblade",
		"cost": 2,
		"color": Color("#b7d2f0"),
		"desc": "Extends sword reach and slash arc width by +35% for safer spacing and easier pogos.",
	},
	{
		"id": "shadowstep",
		"name": "Shadowstep",
		"cost": 1,
		"color": Color("#7e8ce8"),
		"desc": "Cuts Shade Dash cooldown by 35% and extends invulnerability frames while dashing.",
	},
	{
		"id": "soul_siphon",
		"name": "Soul Siphon",
		"cost": 2,
		"color": Color("#59e8d2"),
		"desc": "Grants +50% more Soul from Nail slashes and Precision Parries.",
	},
	{
		"id": "thorns_of_ash",
		"name": "Thorns of Ash",
		"cost": 1,
		"color": Color("#e6677a"),
		"desc": "When struck, erupts a ring of dark ash thorns that damages and knocks back nearby foes.",
	},
]


static func by_id(charm_id: String) -> Dictionary:
	for entry in CHARMS:
		if entry.id == charm_id:
			return entry
	return {}


static func notch_cost(equipped: Array[String]) -> int:
	var total := 0
	for cid in equipped:
		var entry := by_id(cid)
		total += int(entry.get("cost", 0))
	return total


static func has_charm(equipped: Array[String], charm_id: String) -> bool:
	return charm_id in equipped
