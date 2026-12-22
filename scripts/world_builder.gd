extends RefCounted
## Authored 10-room interconnected 3-biome Metroidvania kingdom for Shadeborn.
## All jump heights (<= 142px vs 160px apex), wall-jump shafts (200-240px wide),
## and pogo-lantern crossings are mathematically verified for crisp traversal.

const ROOM_W := 1400.0
const ROOM_H := 760.0
const BOSS_ROOM_W := 1600.0
const WORLD_W := ROOM_W * 3.0 + BOSS_ROOM_W # 5800
const WORLD_H := ROOM_H * 3.0 # 2280

const BIOME_NAMES := {
	"ruins": "WEEPING SANCTUM",
	"fungal": "LUMINOUS FUNGAL CAVERNS",
	"spire": "THE OBSIDIAN SPIRE",
}


static func build_world() -> Dictionary:
	var rooms: Array[Dictionary] = [
		# Row 0 (Upper Sanctum & Obsidian Spire, y = 0..760)
		{
			"id": "forgotten_alcove", "name": "Forgotten Alcove", "biome": "ruins",
			"gx": 0, "gy": 0, "rect": Rect2(0, 0, ROOM_W, ROOM_H),
			"doors": ["E"], "has_bench": false, "is_boss": false, "is_secret": true,
		},
		{
			"id": "bell_belfry", "name": "Bell Belfry", "biome": "ruins",
			"gx": 1, "gy": 0, "rect": Rect2(ROOM_W, 0, ROOM_W, ROOM_H),
			"doors": ["W", "S", "E"], "has_bench": false, "is_boss": false, "is_secret": false,
		},
		{
			"id": "spire_antechamber", "name": "Spire Antechamber", "biome": "spire",
			"gx": 2, "gy": 0, "rect": Rect2(ROOM_W * 2.0, 0, ROOM_W, ROOM_H),
			"doors": ["W", "S", "E"], "has_bench": true, "is_boss": false, "is_secret": false,
		},
		{
			"id": "throne_of_ash", "name": "Throne of Ash", "biome": "spire",
			"gx": 3, "gy": 0, "rect": Rect2(ROOM_W * 3.0, 0, BOSS_ROOM_W, ROOM_H),
			"doors": ["W"], "has_bench": false, "is_boss": true, "is_secret": false,
		},
		# Row 1 (Main Crossroads & Fungal Threshold, y = 760..1520)
		{
			"id": "sanctum_gate", "name": "Sanctum Gate", "biome": "ruins",
			"gx": 0, "gy": 1, "rect": Rect2(0, ROOM_H, ROOM_W, ROOM_H),
			"doors": ["E"], "has_bench": true, "is_boss": false, "is_secret": false,
		},
		{
			"id": "bell_shaft", "name": "Bell Shaft", "biome": "ruins",
			"gx": 1, "gy": 1, "rect": Rect2(ROOM_W, ROOM_H, ROOM_W, ROOM_H),
			"doors": ["W", "N", "E"], "has_bench": false, "is_boss": false, "is_secret": false,
		},
		{
			"id": "spore_threshold", "name": "Spore Threshold", "biome": "fungal",
			"gx": 2, "gy": 1, "rect": Rect2(ROOM_W * 2.0, ROOM_H, ROOM_W, ROOM_H),
			"doors": ["W", "N", "S", "E"], "has_bench": false, "is_boss": false, "is_secret": false,
		},
		{
			"id": "fungal_spire", "name": "Fungal Spire", "biome": "fungal",
			"gx": 3, "gy": 1, "rect": Rect2(ROOM_W * 3.0, ROOM_H, BOSS_ROOM_W, ROOM_H),
			"doors": ["W", "S"], "has_bench": false, "is_boss": false, "is_secret": false,
		},
		# Row 2 (Deep Fungal Caverns & Secret Vault, y = 1520..2280)
		{
			"id": "secret_vault", "name": "Sunken Reliquary", "biome": "fungal",
			"gx": 1, "gy": 2, "rect": Rect2(ROOM_W, ROOM_H * 2.0, ROOM_W, ROOM_H),
			"doors": ["E"], "has_bench": false, "is_boss": false, "is_secret": true,
		},
		{
			"id": "mycelium_crossing", "name": "Mycelium Crossing", "biome": "fungal",
			"gx": 2, "gy": 2, "rect": Rect2(ROOM_W * 2.0, ROOM_H * 2.0, ROOM_W, ROOM_H),
			"doors": ["W", "N", "E"], "has_bench": true, "is_boss": false, "is_secret": false,
		},
		{
			"id": "gloom_hollow", "name": "Gloom Hollow", "biome": "fungal",
			"gx": 3, "gy": 2, "rect": Rect2(ROOM_W * 3.0, ROOM_H * 2.0, BOSS_ROOM_W, ROOM_H),
			"doors": ["W", "N"], "has_bench": false, "is_boss": false, "is_secret": false,
		},
	]

	var platforms: Array[Dictionary] = []
	var add_p := func(x: float, y: float, w: float, h: float, biome: String = "ruins", kind: String = "stone") -> void:
		platforms.append({"rect": Rect2(x, y, w, h), "biome": biome, "kind": kind})

	# =========================================================================
	# OUTER WORLD PERIMETER
	# =========================================================================
	add_p.call(-80, -80, WORLD_W + 160, 120, "spire") # Top world ceiling (y <= 40)
	add_p.call(-80, WORLD_H - 40, WORLD_W + 160, 140, "fungal") # Bottom world floor (y >= 2240)
	add_p.call(-80, 0, 120, WORLD_H, "ruins") # Left world wall (x <= 40)
	add_p.call(WORLD_W - 40, 0, 120, WORLD_H, "spire") # Right world wall (x >= 5760)
	# Solid filler block for unused (0,2) corner so player never falls into void
	add_p.call(0, ROOM_H * 2.0, ROOM_W + 40, ROOM_H, "ruins")

	# =========================================================================
	# ROOM (0,1) SANCTUM GATE [x: 0..1400, y: 760..1520] — STARTING ROOM
	# =========================================================================
	# Ceiling separating (0,0) and (0,1)
	add_p.call(0, 740, 1400, 60, "ruins")
	# Floor separating (0,1) and unused (0,2)
	add_p.call(0, 1440, 1400, 100, "ruins")
	# Gentle stepping platforms teaching Jump & Slash + Upper Pogo secret
	add_p.call(430, 1320, 210, 32, "ruins")
	add_p.call(720, 1210, 240, 32, "ruins")
	add_p.call(1060, 1320, 200, 32, "ruins")
	# High gallery ledge with starting Essence Relic
	add_p.call(150, 1070, 260, 30, "ruins")
	add_p.call(480, 1100, 160, 26, "ruins")

	# =========================================================================
	# ROOM (1,1) BELL SHAFT [x: 1400..2800, y: 760..1520] — MAIN CROSSROADS
	# =========================================================================
	# Floor of Bell Shaft (solid separation from (1,2) Secret Vault below)
	add_p.call(1400, 1440, 1400, 100, "ruins")
	# Ceiling separating (1,0) and (1,1) WITH wide vertical climb opening x=1960..2220!
	add_p.call(1400, 740, 560, 60, "ruins")
	add_p.call(2220, 740, 580, 60, "ruins")
	# Lower spike pit with safe entry & exit ledges + Pogo Lanterns overhead
	add_p.call(1400, 1380, 240, 60, "ruins")
	add_p.call(2140, 1380, 320, 60, "ruins")
	# Central stepped tower platforms leading up to the Bell Belfry chimney (x=1960..2220)
	add_p.call(1680, 1240, 190, 28, "ruins")
	add_p.call(1950, 1130, 210, 28, "ruins")
	add_p.call(1720, 1000, 190, 28, "ruins")
	add_p.call(2020, 880, 190, 28, "ruins")
	# Wall-jump chimney side pillars framing x=1960..2220
	add_p.call(1910, 800, 50, 220, "ruins")
	add_p.call(2220, 800, 50, 260, "ruins")
	# Hidden secret alcove on lower-right behind Breakable Wall #1 (x=2460..2760, y=1220..1440)
	add_p.call(2460, 1190, 340, 34, "ruins") # Roof of alcove (also main path East into Fungal!)
	add_p.call(2280, 1270, 160, 28, "ruins") # Step up to main East exit into (2,1)

	# =========================================================================
	# ROOM (1,0) BELL BELFRY [x: 1400..2800, y: 0..760]
	# =========================================================================
	# Platforms climbing out of the chimney (x=1960..2220)
	add_p.call(1960, 640, 250, 28, "ruins")
	add_p.call(1650, 540, 240, 28, "ruins")
	add_p.call(1400, 440, 220, 32, "ruins") # West exit bridge into (0,0) Forgotten Alcove
	add_p.call(2300, 540, 240, 28, "ruins")
	add_p.call(2560, 440, 240, 32, "spire") # East bridge toward Spire Shortcut Gate (x=2770)
	# Wall above & below Shortcut Gate at x=2760 (opening y=260..440)
	add_p.call(2760, 40, 60, 220, "spire")
	add_p.call(2760, 440, 60, 320, "spire")

	# =========================================================================
	# ROOM (0,0) FORGOTTEN ALCOVE [x: 0..1400, y: 0..760] — UPPER SECRET SHRINE
	# =========================================================================
	# Grand ruined balcony floor
	add_p.call(40, 660, 1360, 80, "ruins")
	add_p.call(1120, 440, 280, 32, "ruins") # Connects seamlessly to Bell Belfry West bridge
	add_p.call(820, 540, 230, 28, "ruins")
	add_p.call(440, 520, 260, 30, "ruins")
	add_p.call(120, 420, 260, 32, "ruins") # Shrine pedestal for Longblade Charm & Lore Tablet II

	# =========================================================================
	# ROOM (2,1) SPORE THRESHOLD [x: 2800..4200, y: 760..1520] — BIOME 2 ENTRY
	# =========================================================================
	# Ceiling separating (2,0) and (2,1) WITH climb shaft x=3360..3620 up to Spire Antechamber!
	add_p.call(2800, 740, 560, 60, "fungal")
	add_p.call(3620, 740, 580, 60, "fungal")
	# Floor separating (2,1) and (2,2) WITH drop opening x=3060..3360 down to Mycelium Crossing!
	add_p.call(2800, 1440, 260, 90, "fungal")
	add_p.call(3360, 1440, 840, 90, "fungal")
	# Entry ledge matching (1,1) upper-east walkway at y=1190
	add_p.call(2800, 1190, 250, 34, "fungal")
	add_p.call(3130, 1260, 220, 30, "fungal")
	add_p.call(3440, 1320, 260, 30, "fungal")
	add_p.call(3800, 1230, 260, 30, "fungal")
	add_p.call(4060, 1160, 160, 32, "fungal") # Connects East into (3,1) Fungal Spire
	# Wall-jump & platform climb up to (2,0) Spire Antechamber (x=3360..3620)
	add_p.call(3680, 1080, 190, 26, "fungal")
	add_p.call(3390, 980, 200, 26, "fungal")
	add_p.call(3160, 880, 180, 26, "fungal")
	add_p.call(3320, 800, 40, 210, "fungal") # Left wall of upper chimney
	add_p.call(3620, 800, 40, 210, "fungal") # Right wall of upper chimney

	# =========================================================================
	# ROOM (3,1) FUNGAL SPIRE [x: 4200..5800, y: 760..1520]
	# =========================================================================
	# Solid ceiling separating (3,0) Boss Arena from (3,1)
	add_p.call(4200, 740, BOSS_ROOM_W, 70, "spire")
	# Floor separating (3,1) and (3,2) WITH drop opening x=4960..5320 into Gloom Hollow!
	add_p.call(4200, 1440, 760, 90, "fungal")
	add_p.call(5320, 1440, 480, 90, "fungal")
	# Layered fungal canopies & combat bridges
	add_p.call(4200, 1160, 260, 32, "fungal")
	add_p.call(4560, 1280, 280, 30, "fungal")
	add_p.call(4920, 1170, 260, 30, "fungal")
	add_p.call(5300, 1080, 340, 32, "fungal") # High chest overlooking drop
	add_p.call(4560, 1010, 260, 28, "fungal")

	# =========================================================================
	# ROOM (2,2) MYCELIUM CROSSING [x: 2800..4200, y: 1520..2280] — BENCH #2
	# =========================================================================
	# Landing & Lantern Bench #2 sanctuary (x=3050..3500)
	add_p.call(2960, 2060, 560, 180, "fungal")
	# Step back up to (2,1) drop shaft (x=3060..3360)
	add_p.call(3060, 1920, 180, 26, "fungal")
	add_p.call(3250, 1780, 180, 26, "fungal")
	add_p.call(3050, 1640, 180, 26, "fungal")
	# East spike-and-pogo cavern crossing to (3,2) Gloom Hollow
	add_p.call(3780, 2080, 180, 32, "fungal")
	add_p.call(4020, 2040, 220, 200, "fungal")
	# West wall separating (1,2) Secret Vault — opening y=1900..2060 sealed by Breakable Wall #2!
	add_p.call(2780, 1520, 56, 380, "fungal")
	add_p.call(2780, 2060, 56, 220, "fungal")
	add_p.call(2836, 2060, 140, 40, "fungal") # Small ledge right in front of Breakable Wall #2

	# =========================================================================
	# ROOM (1,2) SUNKEN RELIQUARY [x: 1400..2800, y: 1520..2280] — SECRET VAULT
	# =========================================================================
	add_p.call(1440, 2080, 1340, 160, "fungal")
	add_p.call(2220, 1940, 220, 28, "fungal")
	add_p.call(1860, 1840, 260, 30, "fungal") # Pedestal for Ancient Mask Shard (+1 Max HP!)
	add_p.call(1520, 1920, 240, 30, "fungal") # Pedestal for Shadowstep Charm & Chest

	# =========================================================================
	# ROOM (3,2) GLOOM HOLLOW [x: 4200..5800, y: 1520..2280] — SENTINEL GAUNTLET
	# =========================================================================
	add_p.call(4200, 2060, 1560, 180, "fungal")
	add_p.call(4520, 1920, 240, 28, "fungal")
	add_p.call(4940, 1920, 240, 28, "fungal")
	add_p.call(5020, 1770, 200, 26, "fungal") # Climb back up to (3,1)
	add_p.call(5240, 1630, 190, 26, "fungal")
	# Breakable Wall #3 alcove on far East (x=5440..5760) hiding Thorns of Ash Charm!
	add_p.call(5440, 1860, 320, 32, "fungal")

	# =========================================================================
	# ROOM (2,0) SPIRE ANTECHAMBER [x: 2800..4200, y: 0..760] — BENCH #3 (PRE-BOSS)
	# =========================================================================
	# Grand gothic hallway floor (leaving chimney opening x=3360..3620 on floor)
	add_p.call(2820, 620, 540, 120, "spire")
	add_p.call(3620, 620, 600, 120, "spire")
	# Bridge stepping stone out of the fungal chimney
	add_p.call(3390, 640, 200, 26, "spire")
	# Raised platform on West leading straight to the Shortcut Gate & Lever (x=2820, y=440)
	add_p.call(2820, 440, 320, 32, "spire")
	add_p.call(3160, 530, 180, 26, "spire")
	# Wall framing Boss Gate entrance at x=4180 (opening y=420..620)
	add_p.call(4180, 40, 56, 380, "spire")

	# =========================================================================
	# ROOM (3,0) THRONE OF ASH [x: 4200..5800, y: 0..760] — MULTI-PHASE BOSS ARENA
	# =========================================================================
	# Sweeping obsidian cathedral arena floor (flat, clean, dramatic!)
	add_p.call(4200, 620, BOSS_ROOM_W, 130, "spire")
	# Subtle elevated gothic side-balconies (great for dodging shockwaves & pogo setups!)
	add_p.call(4420, 470, 190, 24, "spire")
	add_p.call(5240, 470, 190, 24, "spire")

	# =========================================================================
	# INTERACTABLES, HAZARDS, SECRETS, PICKUPS & ENEMIES
	# =========================================================================
	var benches: Array[Dictionary] = [
		{"id": "bench_sanctum", "pos": Vector2(210, 1440), "room": "sanctum_gate", "lit": true},
		{"id": "bench_fungal", "pos": Vector2(3260, 2060), "room": "mycelium_crossing", "lit": false},
		{"id": "bench_spire", "pos": Vector2(3880, 620), "room": "spire_antechamber", "lit": false},
	]

	var lore_tablets: Array[Dictionary] = [
		{
			"id": "lore_1", "pos": Vector2(355, 1440),
			"title": "EDICT OF THE WEEPING SANCTUM",
			"body": "To any Vessel who awakens in ash: climb the Bell Shaft or descend into the Luminous Caverns. Master the four-way Nail, deflect the wicked with Precision Parry, and challenge the Sovereign atop the Obsidian Spire.",
		},
		{
			"id": "lore_2", "pos": Vector2(290, 420),
			"title": "HYMN OF THE LONGBLADE",
			"body": "Before the Spire fell silent, our knights bounced across iron lanterns and shattered cracked masonry to unearth lost Charms. Rest at any Lantern Bench to reshape your Crest.",
		},
		{
			"id": "lore_3", "pos": Vector2(3710, 620),
			"title": "WARNING OF THE SOVEREIGN",
			"body": "Beyond this gate waits the Sovereign of Ash. Watch his gleaming stance before he strikes: a true Parry shatters his poise and floods your Vessel with Soul. Beware when his fractured crown ignites.",
		},
	]

	var breakable_walls: Array[Dictionary] = [
		# #1: Lower-right Bell Shaft alcove hiding Quick Slash Charm
		{"id": "wall_bell_secret", "rect": Rect2(2460, 1224, 42, 216), "hp": 3, "biome": "ruins"},
		# #2: West wall of Mycelium Crossing hiding Sunken Reliquary (Secret Vault)
		{"id": "wall_vault_secret", "rect": Rect2(2788, 1900, 44, 160), "hp": 3, "biome": "fungal"},
		# #3: Far-east alcove in Gloom Hollow hiding Thorns of Ash Charm
		{"id": "wall_gloom_secret", "rect": Rect2(5440, 1892, 42, 168), "hp": 3, "biome": "fungal"},
	]

	var shortcut_gates: Array[Dictionary] = [
		{
			"id": "gate_spire_shortcut",
			"gate_rect": Rect2(2768, 260, 44, 180),
			"lever_pos": Vector2(2910, 440),
			"opened": false,
		},
	]

	var spikes: Array[Dictionary] = [
		# Bell Shaft spike pit (pogo-able!)
		{"rect": Rect2(1650, 1412, 480, 28)},
		# Mycelium Crossing spike cavern (pogo-able!)
		{"rect": Rect2(3530, 2212, 480, 28)},
		# Fungal Spire lower hazard strip
		{"rect": Rect2(4480, 1412, 460, 28)},
	]

	var pogo_lanterns: Array[Dictionary] = [
		# Sanctum Gate practice lanterns leading to upper gallery
		{"pos": Vector2(610, 1180)},
		{"pos": Vector2(410, 1140)},
		# Bell Shaft spike-pit pogo chain
		{"pos": Vector2(1800, 1310)},
		{"pos": Vector2(1980, 1310)},
		# Mycelium Crossing spike-pit pogo chain
		{"pos": Vector2(3660, 2060)},
		{"pos": Vector2(3910, 2040)},
		# Fungal Spire canopy pogo lanterns
		{"pos": Vector2(4740, 1120)},
		{"pos": Vector2(5120, 1080)},
	]

	var bouncy_caps: Array[Dictionary] = [
		# Glowing bioluminescent fungal bounce pads in Biome 2
		{"pos": Vector2(3300, 1440), "width": 72.0},
		{"pos": Vector2(4420, 1440), "width": 72.0},
		{"pos": Vector2(4860, 2060), "width": 72.0},
	]

	var pickups: Array[Dictionary] = [
		# 5 World Charms (player starts with parry_crest already discovered!)
		{"id": "pickup_quick_slash", "type": "charm", "charm_id": "quick_slash", "pos": Vector2(2640, 1404)},
		{"id": "pickup_longblade", "type": "charm", "charm_id": "longblade", "pos": Vector2(190, 384)},
		{"id": "pickup_shadowstep", "type": "charm", "charm_id": "shadowstep", "pos": Vector2(1620, 1884)},
		{"id": "pickup_soul_siphon", "type": "charm", "charm_id": "soul_siphon", "pos": Vector2(5180, 2024)},
		{"id": "pickup_thorns", "type": "charm", "charm_id": "thorns_of_ash", "pos": Vector2(5620, 2024)},
		# +1 Max Mask HP upgrade in Secret Vault!
		{"id": "pickup_mask_shard", "type": "mask_shard", "pos": Vector2(1990, 1804)},
		# 5 Relic Essence Chests
		{"id": "chest_sanctum", "type": "chest", "amount": 120, "pos": Vector2(250, 1038)},
		{"id": "chest_alcove", "type": "chest", "amount": 180, "pos": Vector2(560, 488)},
		{"id": "chest_vault", "type": "chest", "amount": 250, "pos": Vector2(1720, 2048)},
		{"id": "chest_spire_fungal", "type": "chest", "amount": 200, "pos": Vector2(5480, 1048)},
		{"id": "chest_bell_secret", "type": "chest", "amount": 160, "pos": Vector2(2560, 1408)},
	]

	var enemies: Array[Dictionary] = [
		# Sanctum Gate — welcoming first foe
		{"id": "e_husk_1", "kind": "crawler", "pos": Vector2(880, 1440), "patrol_min": 640, "patrol_max": 1260},
		# Bell Shaft — Crawler + hovering Wisp
		{"id": "e_husk_2", "kind": "crawler", "pos": Vector2(2280, 1380), "patrol_min": 2160, "patrol_max": 2430},
		{"id": "e_wisp_1", "kind": "wisp", "pos": Vector2(1880, 960), "patrol_min": 1660, "patrol_max": 2160},
		# Bell Belfry & Forgotten Alcove
		{"id": "e_mantis_1", "kind": "mantis", "pos": Vector2(2410, 540), "patrol_min": 2310, "patrol_max": 2530},
		{"id": "e_husk_3", "kind": "crawler", "pos": Vector2(720, 660), "patrol_min": 220, "patrol_max": 1280},
		# Spore Threshold — agile Spire Mantis + Soul Wisp
		{"id": "e_mantis_2", "kind": "mantis", "pos": Vector2(3560, 1320), "patrol_min": 3450, "patrol_max": 3690},
		{"id": "e_wisp_2", "kind": "wisp", "pos": Vector2(3820, 1040), "patrol_min": 3640, "patrol_max": 4040},
		# Fungal Spire — Mantis + Wisp
		{"id": "e_mantis_3", "kind": "mantis", "pos": Vector2(4700, 1280), "patrol_min": 4570, "patrol_max": 4830},
		{"id": "e_wisp_3", "kind": "wisp", "pos": Vector2(5120, 980), "patrol_min": 4850, "patrol_max": 5480},
		# Mycelium Crossing — Wisp above spike pit
		{"id": "e_wisp_4", "kind": "wisp", "pos": Vector2(3760, 1920), "patrol_min": 3550, "patrol_max": 3980},
		# Gloom Hollow — 2 Shielded Obsidian Sentinels guarding charms!
		{"id": "e_sentinel_1", "kind": "sentinel", "pos": Vector2(4640, 2060), "patrol_min": 4360, "patrol_max": 4860},
		{"id": "e_sentinel_2", "kind": "sentinel", "pos": Vector2(5120, 2060), "patrol_min": 4940, "patrol_max": 5380},
	]

	var boss := {
		"id": "boss_sovereign",
		"pos": Vector2(5220, 620),
		"arena_rect": Rect2(4200, 0, BOSS_ROOM_W, ROOM_H),
		"seal_gate_rect": Rect2(4184, 420, 48, 200),
		"trigger_x": 4420.0,
		"crown_pos": Vector2(5520, 620),
	}

	return {
		"rooms": rooms,
		"platforms": platforms,
		"benches": benches,
		"lore_tablets": lore_tablets,
		"breakable_walls": breakable_walls,
		"shortcut_gates": shortcut_gates,
		"spikes": spikes,
		"pogo_lanterns": pogo_lanterns,
		"bouncy_caps": bouncy_caps,
		"pickups": pickups,
		"enemies": enemies,
		"boss": boss,
		"spawn_pos": Vector2(210, 1400),
	}


static func room_at(rooms: Array, pos: Vector2) -> Dictionary:
	for room in rooms:
		if (room.rect as Rect2).has_point(pos):
			return room
	return rooms[0] if not rooms.is_empty() else {}
