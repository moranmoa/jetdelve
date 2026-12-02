extends Node
## Static game data: tiles, items, enemies, bosses, stages and the skill tree.

const TILE_SIZE := 8

# Tile ids (atlas row = id - 1)
enum { T_AIR, T_DIRT, T_GRASS, T_STONE, T_COPPER, T_SILVER, T_GOLD, T_CRYSTAL, T_BEDROCK,
	T_PLANKS, T_MOSS, T_GLOWSHROOM, T_MUD, T_ASH, T_BASALT, T_OBSIDIAN, T_EMBER, T_LAVA, T_PLATFORM, T_ROOT }

# Wall ids (atlas row = id - 1)
enum { W_NONE, W_DIRT, W_STONE, W_MOSS, W_MUD, W_ASH, W_BASALT, W_PLANKS }

## hardness = seconds to dig at base speed; gold = coins dropped; light = emitted light color
const TILES := {
	T_DIRT: {"name": "Dirt", "hardness": 0.25, "gold": 0, "color": Color("8b5a3c")},
	T_GRASS: {"name": "Grass", "hardness": 0.25, "gold": 0, "color": Color("5cb85c")},
	T_STONE: {"name": "Stone", "hardness": 0.55, "gold": 0, "color": Color("77798c")},
	T_COPPER: {"name": "Copper Ore", "hardness": 0.7, "gold": 2, "color": Color("d27a3a"), "ore": Color("f5a868")},
	T_SILVER: {"name": "Silver Ore", "hardness": 0.85, "gold": 4, "color": Color("c8d8e8"), "ore": Color("ffffff")},
	T_GOLD: {"name": "Gold Ore", "hardness": 1.0, "gold": 7, "color": Color("f0c040"), "ore": Color("fff090")},
	T_CRYSTAL: {"name": "Crystal", "hardness": 1.1, "gold": 12, "color": Color("b060f0"), "ore": Color("f0c0ff"), "light": Color(0.55, 0.3, 0.8)},
	T_BEDROCK: {"name": "Bedrock", "hardness": -1.0, "gold": 0, "color": Color("2c2638")},
	T_PLANKS: {"name": "Planks", "hardness": 0.3, "gold": 0, "color": Color("a0703c")},
	T_MOSS: {"name": "Mossy Stone", "hardness": 0.55, "gold": 0, "color": Color("4e7a6a")},
	T_GLOWSHROOM: {"name": "Glowshroom", "hardness": 0.4, "gold": 3, "color": Color("50f0e0"), "ore": Color("d0fff8"), "light": Color(0.2, 0.75, 0.7)},
	T_MUD: {"name": "Mud", "hardness": 0.25, "gold": 0, "color": Color("5a4048")},
	T_ASH: {"name": "Ash", "hardness": 0.25, "gold": 0, "color": Color("6e625e")},
	T_BASALT: {"name": "Basalt", "hardness": 0.6, "gold": 0, "color": Color("3c3c4a")},
	T_OBSIDIAN: {"name": "Obsidian", "hardness": 1.6, "gold": 1, "color": Color("241a30")},
	T_EMBER: {"name": "Ember Ore", "hardness": 1.1, "gold": 14, "color": Color("ff7a20"), "ore": Color("ffe060"), "light": Color(0.85, 0.45, 0.15)},
	T_LAVA: {"name": "Lava", "hardness": -1.0, "gold": 0, "color": Color("e84a14"), "light": Color(1.0, 0.5, 0.2), "liquid": true},
	T_PLATFORM: {"name": "Platform", "hardness": 0.12, "gold": 0, "color": Color("b07a48")},
	T_ROOT: {"name": "Roots", "hardness": 0.4, "gold": 0, "wood": 12, "color": Color("7a4a26")},
}

const WALL_COLORS := {
	W_DIRT: Color("4a3022"), W_STONE: Color("3c3c4c"), W_MOSS: Color("24363a"), W_MUD: Color("38262e"),
	W_ASH: Color("3e3634"), W_BASALT: Color("222230"), W_PLANKS: Color("5a3e22"),
}

# ------------------------------------------------------------------ ITEMS
## Weapons: "stats" is one dictionary per level (cumulative values).
## Passives: "per_level" is added once per level to the named stat.
const ITEMS := {
	"blaster": {
		"name": "Rivet Blaster", "type": "weapon", "icon": "blaster", "max": 6, "default": true,
		"desc": "Fires rivet bolts at the nearest enemy.",
		"levels": ["Fires rivet bolts at the nearest enemy.", "+1 bolt.", "+45% damage.", "+1 bolt, faster firing.", "Bolts pierce 1 enemy. +20% damage.", "+1 bolt. +25% damage."],
		"stats": [
			{"dmg": 12.0, "cd": 0.72, "count": 1, "pierce": 0},
			{"dmg": 12.0, "cd": 0.72, "count": 2, "pierce": 0},
			{"dmg": 17.0, "cd": 0.72, "count": 2, "pierce": 0},
			{"dmg": 17.0, "cd": 0.62, "count": 3, "pierce": 0},
			{"dmg": 21.0, "cd": 0.62, "count": 3, "pierce": 1},
			{"dmg": 26.0, "cd": 0.62, "count": 4, "pierce": 1},
		],
	},
	"boomer_pick": {
		"name": "Boomer Pick", "type": "weapon", "icon": "boomer_pick", "max": 6, "default": true,
		"desc": "Throws a spinning pickaxe that returns. Digs through blocks.",
		"levels": ["Throws a spinning pickaxe that returns. Digs through blocks.", "+30% damage.", "+1 pickaxe.", "Throws farther and faster.", "+45% damage.", "+1 pickaxe."],
		"stats": [
			{"dmg": 17.0, "cd": 2.1, "count": 1, "dist": 120.0},
			{"dmg": 22.0, "cd": 2.1, "count": 1, "dist": 120.0},
			{"dmg": 22.0, "cd": 2.1, "count": 2, "dist": 120.0},
			{"dmg": 22.0, "cd": 1.7, "count": 2, "dist": 150.0},
			{"dmg": 31.0, "cd": 1.7, "count": 2, "dist": 150.0},
			{"dmg": 31.0, "cd": 1.7, "count": 3, "dist": 160.0},
		],
	},
	"orbit_drills": {
		"name": "Orbit Drills", "type": "weapon", "icon": "orbit_drills", "max": 6, "default": true,
		"desc": "Drills circle around you, grinding foes and rock.",
		"levels": ["Drills circle around you, grinding foes and rock.", "+1 drill.", "+40% damage, wider orbit.", "Active longer, rests shorter.", "+1 drill.", "Never stops. +40% damage."],
		"stats": [
			{"dmg": 10.0, "count": 2, "radius": 64.0, "duration": 3.5, "cd": 2.5},
			{"dmg": 10.0, "count": 3, "radius": 64.0, "duration": 3.5, "cd": 2.5},
			{"dmg": 14.0, "count": 3, "radius": 76.0, "duration": 3.5, "cd": 2.5},
			{"dmg": 14.0, "count": 3, "radius": 76.0, "duration": 4.5, "cd": 2.0},
			{"dmg": 14.0, "count": 4, "radius": 80.0, "duration": 4.5, "cd": 2.0},
			{"dmg": 20.0, "count": 4, "radius": 84.0, "duration": 999.0, "cd": 0.0},
		],
	},
	"tumble_bombs": {
		"name": "Tumble Bombs", "type": "weapon", "icon": "tumble_bombs", "max": 6, "default": false,
		"desc": "Lobs bombs that blast enemies and terrain.",
		"levels": ["Lobs bombs that blast enemies and terrain.", "+1 bomb.", "+35% damage, bigger blast.", "Faster throwing.", "+1 bomb.", "+40% damage, bigger blast."],
		"stats": [
			{"dmg": 28.0, "cd": 2.4, "count": 1, "radius": 28.0},
			{"dmg": 28.0, "cd": 2.4, "count": 2, "radius": 28.0},
			{"dmg": 38.0, "cd": 2.4, "count": 2, "radius": 32.0},
			{"dmg": 38.0, "cd": 1.9, "count": 2, "radius": 32.0},
			{"dmg": 38.0, "cd": 1.9, "count": 3, "radius": 32.0},
			{"dmg": 52.0, "cd": 1.9, "count": 3, "radius": 38.0},
		],
	},
	"storm_rod": {
		"name": "Storm Rod", "type": "weapon", "icon": "storm_rod", "max": 6, "default": false,
		"desc": "Calls lightning on random enemies. It chains.",
		"levels": ["Calls lightning on random enemies. It chains.", "+1 strike.", "+1 chain. +25% damage.", "+1 strike, faster.", "+1 chain. +30% damage.", "+2 strikes."],
		"stats": [
			{"dmg": 16.0, "cd": 2.4, "count": 1, "chain": 1},
			{"dmg": 16.0, "cd": 2.4, "count": 2, "chain": 1},
			{"dmg": 20.0, "cd": 2.4, "count": 2, "chain": 2},
			{"dmg": 20.0, "cd": 2.0, "count": 3, "chain": 2},
			{"dmg": 26.0, "cd": 2.0, "count": 3, "chain": 3},
			{"dmg": 26.0, "cd": 2.0, "count": 5, "chain": 3},
		],
	},
	"prism_laser": {
		"name": "Prism Laser", "type": "weapon", "icon": "prism_laser", "max": 6, "default": false,
		"desc": "Fires a piercing beam at the nearest enemy.",
		"levels": ["Fires a piercing beam at the nearest enemy.", "Beam lasts longer.", "+50% damage.", "+1 beam.", "Wider beam, faster.", "+1 beam. +50% damage."],
		"stats": [
			{"dmg": 4.0, "cd": 3.2, "duration": 0.6, "width": 3.0, "count": 1},
			{"dmg": 4.0, "cd": 3.2, "duration": 0.9, "width": 3.0, "count": 1},
			{"dmg": 6.0, "cd": 3.2, "duration": 0.9, "width": 3.0, "count": 1},
			{"dmg": 6.0, "cd": 3.2, "duration": 0.9, "width": 3.0, "count": 2},
			{"dmg": 6.0, "cd": 2.6, "duration": 0.9, "width": 5.0, "count": 2},
			{"dmg": 9.0, "cd": 2.6, "duration": 0.9, "width": 5.0, "count": 3},
		],
	},
	"ember_trail": {
		"name": "Ember Trail", "type": "weapon", "icon": "ember_trail", "max": 6, "default": false,
		"desc": "Your exhaust leaves burning flames as you move.",
		"levels": ["Your exhaust leaves burning flames as you move.", "Flames last longer.", "+40% damage.", "Bigger flames.", "More flames. +30% damage.", "Flames last longer. +35% damage."],
		"stats": [
			{"dmg": 5.0, "interval": 0.22, "life": 1.6, "size": 1.0},
			{"dmg": 5.0, "interval": 0.22, "life": 2.2, "size": 1.0},
			{"dmg": 7.0, "interval": 0.22, "life": 2.2, "size": 1.0},
			{"dmg": 7.0, "interval": 0.22, "life": 2.2, "size": 1.35},
			{"dmg": 9.0, "interval": 0.15, "life": 2.2, "size": 1.35},
			{"dmg": 12.0, "interval": 0.15, "life": 3.2, "size": 1.35},
		],
	},
	"pulse_core": {
		"name": "Pulse Core", "type": "weapon", "icon": "pulse_core", "max": 6, "default": false,
		"desc": "Emits a shockwave that damages and knocks back.",
		"levels": ["Emits a shockwave that damages and knocks back.", "Bigger wave.", "+50% damage.", "Pulses more often.", "Bigger wave. +30% damage.", "+35% damage, pulses more often."],
		"stats": [
			{"dmg": 12.0, "cd": 3.2, "radius": 54.0, "knock": 150.0},
			{"dmg": 12.0, "cd": 3.2, "radius": 64.0, "knock": 150.0},
			{"dmg": 18.0, "cd": 3.2, "radius": 64.0, "knock": 160.0},
			{"dmg": 18.0, "cd": 2.6, "radius": 64.0, "knock": 160.0},
			{"dmg": 24.0, "cd": 2.6, "radius": 78.0, "knock": 180.0},
			{"dmg": 32.0, "cd": 2.0, "radius": 78.0, "knock": 190.0},
		],
	},
	# ---- passives
	"iron_heart": {"name": "Iron Heart", "type": "passive", "icon": "iron_heart", "max": 5, "default": true,
		"desc": "+20 max health.", "stat": "max_hp", "per_level": 20.0},
	"spring_boots": {"name": "Spring Boots", "type": "passive", "icon": "spring_boots", "max": 5, "default": true,
		"desc": "+8% move speed and jump.", "stat": "speed", "per_level": 0.08},
	"fuel_cell": {"name": "Fuel Cell", "type": "passive", "icon": "fuel_cell", "max": 5, "default": true,
		"desc": "+25% jetpack fuel.", "stat": "fuel", "per_level": 0.25},
	"power_core": {"name": "Power Core", "type": "passive", "icon": "power_core", "max": 5, "default": true,
		"desc": "+10% damage.", "stat": "might", "per_level": 0.10},
	"magnet_coil": {"name": "Magnet Coil", "type": "passive", "icon": "magnet_coil", "max": 5, "default": true,
		"desc": "+30% pickup range.", "stat": "magnet", "per_level": 0.30},
	"overclock_chip": {"name": "Overclock Chip", "type": "passive", "icon": "overclock_chip", "max": 5, "default": false,
		"desc": "-7% weapon cooldown.", "stat": "cooldown", "per_level": 0.07},
	"wide_lens": {"name": "Wide Lens", "type": "passive", "icon": "wide_lens", "max": 5, "default": false,
		"desc": "+10% area of effect.", "stat": "area", "per_level": 0.10},
	"plated_armor": {"name": "Plated Armor", "type": "passive", "icon": "plated_armor", "max": 5, "default": false,
		"desc": "+1 armor (less damage taken).", "stat": "armor", "per_level": 1.0},
	"lucky_clover": {"name": "Lucky Clover", "type": "passive", "icon": "lucky_clover", "max": 5, "default": false,
		"desc": "+5% critical hit chance.", "stat": "crit", "per_level": 0.05},
	"scholar_lens": {"name": "Scholar Lens", "type": "passive", "icon": "scholar_lens", "max": 5, "default": false,
		"desc": "+10% experience gained.", "stat": "xp", "per_level": 0.10},
	"duplicator": {"name": "Duplicator", "type": "passive", "icon": "duplicator", "max": 2, "default": false,
		"desc": "+1 projectile for all weapons.", "stat": "amount", "per_level": 1.0},
	"regen_moss": {"name": "Regen Moss", "type": "passive", "icon": "regen_moss", "max": 5, "default": false,
		"desc": "Regenerate +0.3 health per second.", "stat": "regen", "per_level": 0.3},
}

const WEAPON_ORDER := ["blaster", "boomer_pick", "orbit_drills", "tumble_bombs", "storm_rod", "prism_laser", "ember_trail", "pulse_core"]
const PASSIVE_ORDER := ["iron_heart", "spring_boots", "fuel_cell", "power_core", "magnet_coil", "overclock_chip",
	"wide_lens", "plated_armor", "lucky_clover", "scholar_lens", "duplicator", "regen_moss"]

const MAX_WEAPONS := 6
const MAX_PASSIVES := 6
const LOADOUT_SIZE := 3

# ------------------------------------------------------------------ ENEMIES
## move: hopper | walker | flyer | wave | shooter | burrow | kamikaze
const ENEMIES := {
	"slime": {"name": "Mossback", "sprite": "slime", "frames": 3, "fps": 0, "hp": 10.0, "speed": 40.0, "dmg": 6.0, "xp": 1,
		"move": "hopper", "radius": 6.0, "body": Vector2(12, 8)},
	"bat": {"name": "Glider Ray", "sprite": "bat", "frames": 2, "fps": 10, "hp": 6.0, "speed": 64.0, "dmg": 5.0, "xp": 1,
		"move": "wave", "radius": 5.0},
	"ghoul": {"name": "Miner Ghoul", "sprite": "ghoul", "frames": 4, "fps": 6, "hp": 30.0, "speed": 30.0, "dmg": 7.0, "xp": 2,
		"move": "walker", "radius": 7.0, "body": Vector2(9, 19), "digs": true},
	"eye": {"name": "Lantern Jelly", "sprite": "eye", "frames": 2, "fps": 4, "hp": 48.0, "speed": 32.0, "dmg": 11.0, "xp": 3,
		"move": "flyer", "radius": 7.0, "knock_resist": 0.6},
	"spitter": {"name": "Spitter", "sprite": "spitter", "frames": 2, "fps": 6, "hp": 22.0, "speed": 44.0, "dmg": 6.0, "xp": 3,
		"move": "shooter", "radius": 6.0, "shot": "ebullet", "shot_cd": 2.8, "shot_speed": 85.0, "range": 110.0},
	"burrower": {"name": "Burrower", "sprite": "burrower", "frames": 2, "fps": 8, "hp": 75.0, "speed": 34.0, "dmg": 13.0, "xp": 5,
		"move": "burrow", "radius": 7.0, "knock_resist": 0.8},
	"sporeling": {"name": "Sporeling", "sprite": "sporeling", "frames": 2, "fps": 6, "hp": 9.0, "speed": 54.0, "dmg": 10.0, "xp": 1,
		"move": "kamikaze", "radius": 5.0},
	"shroom": {"name": "Shroom Walker", "sprite": "shroom", "frames": 4, "fps": 6, "hp": 40.0, "speed": 34.0, "dmg": 8.0, "xp": 3,
		"move": "walker", "radius": 7.0, "body": Vector2(10, 17)},
	"imp": {"name": "Ember Wisp", "sprite": "imp", "frames": 2, "fps": 10, "hp": 28.0, "speed": 56.0, "dmg": 8.0, "xp": 3,
		"move": "shooter", "radius": 6.0, "shot": "fireball", "shot_cd": 2.4, "shot_speed": 100.0, "range": 130.0},
	"magma_slime": {"name": "Cinder Mite", "sprite": "magma_slime", "frames": 3, "fps": 0, "hp": 36.0, "speed": 42.0, "dmg": 10.0, "xp": 3,
		"move": "hopper", "radius": 6.0, "body": Vector2(12, 8), "split": "magma_spawn"},
	"magma_spawn": {"name": "Cinder Mite", "sprite": "magma_slime", "frames": 3, "fps": 0, "hp": 12.0, "speed": 50.0, "dmg": 6.0, "xp": 1,
		"move": "hopper", "radius": 4.0, "body": Vector2(8, 6), "scale": 0.65},
}

const BOSSES := {
	"moth": {"name": "Hollow Moth", "sprite": "boss_moth", "frames": 2, "hp": 2400.0, "radius": 16.0, "dmg": 16.0,
		"speed": 55.0, "bullet": "dust", "minion": "bat", "patterns": ["dive", "ring", "summon", "ring"]},
	"mycelord": {"name": "Mycelord", "sprite": "boss_mycelord", "frames": 2, "hp": 4200.0, "radius": 18.0, "dmg": 20.0,
		"speed": 38.0, "bullet": "spore", "minion": "sporeling", "patterns": ["spiral", "summon", "ring", "dive"]},
	"magma": {"name": "Magma Heart", "sprite": "boss_magma", "frames": 2, "hp": 6200.0, "radius": 18.0, "dmg": 24.0,
		"speed": 48.0, "bullet": "fireball", "minion": "imp", "patterns": ["rocks", "spiral", "dive", "ring", "summon"]},
}

# ------------------------------------------------------------------ STAGES
const RUN_LENGTH := 480.0  # seconds until the boss arrives

const STAGES := [
	{
		"name": "Verdant Rim", "icon": "stage_1", "gen": "surface", "boss": "moth",
		"desc": "Teal hills under a ringed sky. Mossbacks, glider rays and restless miners.",
		"ambient": Color(0.16, 0.16, 0.22), "sky": "sky_1", "bg": 1, "music": "music_stage",
		"hp_mult": 1.0, "rate_mult": 1.0, "gold_mult": 1.0,
		"spawns": [
			{"from": 0, "to": 480, "enemy": "slime", "w": 5},
			{"from": 0, "to": 480, "enemy": "bat", "w": 4},
			{"from": 70, "to": 480, "enemy": "ghoul", "w": 3},
			{"from": 140, "to": 480, "enemy": "eye", "w": 2},
			{"from": 220, "to": 480, "enemy": "spitter", "w": 2},
			{"from": 300, "to": 480, "enemy": "burrower", "w": 1},
		],
	},
	{
		"name": "Glowshroom Hollows", "icon": "stage_2", "gen": "caverns", "boss": "mycelord",
		"desc": "Endless glowing caverns. Spores burst in the dark.",
		"ambient": Color(0.30, 0.32, 0.40), "sky": "sky_2", "bg": 2, "music": "music_stage",
		"hp_mult": 1.5, "rate_mult": 1.15, "gold_mult": 1.6,
		"spawns": [
			{"from": 0, "to": 480, "enemy": "bat", "w": 4},
			{"from": 0, "to": 480, "enemy": "sporeling", "w": 4},
			{"from": 30, "to": 480, "enemy": "shroom", "w": 4},
			{"from": 90, "to": 480, "enemy": "spitter", "w": 2},
			{"from": 160, "to": 480, "enemy": "eye", "w": 2},
			{"from": 240, "to": 480, "enemy": "burrower", "w": 2},
		],
	},
	{
		"name": "Cinder Depths", "icon": "stage_3", "gen": "molten", "boss": "magma",
		"desc": "Lava rivers under black rock. Mind your step.",
		"ambient": Color(0.38, 0.28, 0.26), "sky": "sky_3", "bg": 3, "music": "music_stage",
		"hp_mult": 2.2, "rate_mult": 1.3, "gold_mult": 2.4,
		"spawns": [
			{"from": 0, "to": 480, "enemy": "magma_slime", "w": 4},
			{"from": 0, "to": 480, "enemy": "bat", "w": 3},
			{"from": 20, "to": 480, "enemy": "imp", "w": 3},
			{"from": 60, "to": 480, "enemy": "ghoul", "w": 3},
			{"from": 150, "to": 480, "enemy": "eye", "w": 2},
			{"from": 200, "to": 480, "enemy": "burrower", "w": 2},
		],
	},
]

## timed events (seconds)
const EVENTS := [
	{"t": 60, "type": "swarm", "count": 14},
	{"t": 120, "type": "elite"},
	{"t": 170, "type": "rush", "count": 18},
	{"t": 240, "type": "elite"},
	{"t": 290, "type": "swarm", "count": 22},
	{"t": 360, "type": "elite"},
	{"t": 400, "type": "rush", "count": 26},
	{"t": 440, "type": "swarm", "count": 30},
]

# ------------------------------------------------------------------ SKILL TREE
## stat: key summed into Meta bonuses (value * level). unlock: item id made available.
## pos: grid position (core at 0,0). req: parent nodes (any one owned unlocks it).
const SKILLS := {
	"core": {"name": "Pilot License", "icon": "core", "max": 1, "cost": 0, "pos": Vector2i(0, 0), "req": [],
		"desc": "Your jetpack license. Everything starts here."},
	# combat (right)
	"might": {"name": "Might", "icon": "might", "max": 5, "cost": 40, "pos": Vector2i(1, 0), "req": ["core"],
		"stat": "might", "value": 0.05, "desc": "+5% damage per level."},
	"haste": {"name": "Haste", "icon": "haste", "max": 5, "cost": 90, "pos": Vector2i(2, 0), "req": ["might"],
		"stat": "cooldown", "value": 0.03, "desc": "-3% weapon cooldown per level."},
	"bp_bombs": {"name": "Blueprint: Tumble Bombs", "icon": "tumble_bombs", "max": 1, "cost": 220, "pos": Vector2i(3, 0), "req": ["haste"],
		"unlock": "tumble_bombs", "desc": "Unlocks the Tumble Bombs weapon."},
	"area": {"name": "Area", "icon": "area", "max": 4, "cost": 110, "pos": Vector2i(2, -1), "req": ["might"],
		"stat": "area", "value": 0.05, "desc": "+5% area per level."},
	"bp_storm": {"name": "Blueprint: Storm Rod", "icon": "storm_rod", "max": 1, "cost": 350, "pos": Vector2i(3, -1), "req": ["area"],
		"unlock": "storm_rod", "desc": "Unlocks the Storm Rod weapon."},
	"crit": {"name": "Precision", "icon": "crit", "max": 5, "cost": 120, "pos": Vector2i(2, 1), "req": ["might"],
		"stat": "crit", "value": 0.02, "desc": "+2% critical chance per level."},
	"bp_laser": {"name": "Blueprint: Prism Laser", "icon": "prism_laser", "max": 1, "cost": 450, "pos": Vector2i(3, 1), "req": ["crit"],
		"unlock": "prism_laser", "desc": "Unlocks the Prism Laser weapon."},
	"bp_overclock": {"name": "Blueprint: Overclock Chip", "icon": "overclock_chip", "max": 1, "cost": 300, "pos": Vector2i(4, 0), "req": ["bp_bombs"],
		"unlock": "overclock_chip", "desc": "Unlocks the Overclock Chip passive."},
	"bp_lens": {"name": "Blueprint: Wide Lens", "icon": "wide_lens", "max": 1, "cost": 300, "pos": Vector2i(4, -1), "req": ["bp_storm"],
		"unlock": "wide_lens", "desc": "Unlocks the Wide Lens passive."},
	"bp_dup": {"name": "Blueprint: Duplicator", "icon": "duplicator", "max": 1, "cost": 900, "pos": Vector2i(5, 0), "req": ["bp_overclock"],
		"unlock": "duplicator", "desc": "Unlocks the Duplicator passive."},
	"multishot": {"name": "Multishot", "icon": "multishot", "max": 1, "cost": 2400, "pos": Vector2i(6, 0), "req": ["bp_dup"],
		"stat": "amount", "value": 1.0, "desc": "+1 projectile for all weapons."},
	# survival (left)
	"vitality": {"name": "Vitality", "icon": "vitality", "max": 5, "cost": 40, "pos": Vector2i(-1, 0), "req": ["core"],
		"stat": "max_hp", "value": 10.0, "desc": "+10 max health per level."},
	"armor": {"name": "Toughness", "icon": "armor", "max": 3, "cost": 150, "pos": Vector2i(-2, 0), "req": ["vitality"],
		"stat": "armor", "value": 1.0, "desc": "+1 armor per level."},
	"regen": {"name": "Recovery", "icon": "regen", "max": 5, "cost": 100, "pos": Vector2i(-2, 1), "req": ["vitality"],
		"stat": "regen", "value": 0.1, "desc": "+0.1 health regen per second per level."},
	"bp_armor": {"name": "Blueprint: Plated Armor", "icon": "plated_armor", "max": 1, "cost": 280, "pos": Vector2i(-3, 0), "req": ["armor"],
		"unlock": "plated_armor", "desc": "Unlocks the Plated Armor passive."},
	"bp_moss": {"name": "Blueprint: Regen Moss", "icon": "regen_moss", "max": 1, "cost": 280, "pos": Vector2i(-3, 1), "req": ["regen"],
		"unlock": "regen_moss", "desc": "Unlocks the Regen Moss passive."},
	"bp_pulse": {"name": "Blueprint: Pulse Core", "icon": "pulse_core", "max": 1, "cost": 320, "pos": Vector2i(-2, -1), "req": ["vitality"],
		"unlock": "pulse_core", "desc": "Unlocks the Pulse Core weapon."},
	"second_wind": {"name": "Second Wind", "icon": "second_wind", "max": 1, "cost": 1500, "pos": Vector2i(-4, 0), "req": ["bp_armor"],
		"stat": "revive", "value": 1.0, "desc": "Once per run, revive with half health."},
	"lava_ward": {"name": "Lava Ward", "icon": "afterburn", "max": 5, "cost": 160, "pos": Vector2i(-5, 0), "req": ["second_wind"],
		"stat": "lava_ward", "value": 0.2, "desc": "-20% lava damage per level. Level 5 = lava can't hurt you."},
	# jetpack (up)
	"fuel_tank": {"name": "Fuel Tank", "icon": "fuel_tank", "max": 5, "cost": 45, "pos": Vector2i(0, -1), "req": ["core"],
		"stat": "fuel", "value": 0.15, "desc": "+15% jetpack fuel per level."},
	"thrusters": {"name": "Thrusters", "icon": "thrusters", "max": 5, "cost": 90, "pos": Vector2i(0, -2), "req": ["fuel_tank"],
		"stat": "speed", "value": 0.04, "desc": "+4% move speed per level."},
	"recharge": {"name": "Recharge", "icon": "recharge", "max": 3, "cost": 120, "pos": Vector2i(1, -2), "req": ["fuel_tank"],
		"stat": "recharge", "value": 0.25, "desc": "+25% fuel recharge speed per level."},
	"bp_ember": {"name": "Blueprint: Ember Trail", "icon": "ember_trail", "max": 1, "cost": 300, "pos": Vector2i(0, -3), "req": ["thrusters"],
		"unlock": "ember_trail", "desc": "Unlocks the Ember Trail weapon."},
	"dash": {"name": "Dash Module", "icon": "dash", "max": 1, "cost": 400, "pos": Vector2i(-1, -2), "req": ["fuel_tank"],
		"stat": "dash", "value": 1.0, "desc": "Press SHIFT to dash. Brief invulnerability."},
	"dash_cd": {"name": "Quick Dash", "icon": "dash_cd", "max": 3, "cost": 200, "pos": Vector2i(-1, -3), "req": ["dash"],
		"stat": "dash_cd", "value": 0.15, "desc": "-15% dash cooldown per level."},
	"afterburn": {"name": "Afterburn", "icon": "afterburn", "max": 1, "cost": 800, "pos": Vector2i(-1, -4), "req": ["dash_cd"],
		"stat": "afterburn", "value": 1.0, "desc": "Dashing burns enemies you pass through."},
	# mining & fortune (down)
	"dig_speed": {"name": "Dig Speed", "icon": "dig_speed", "max": 5, "cost": 30, "pos": Vector2i(0, 1), "req": ["core"],
		"stat": "dig", "value": 0.2, "desc": "+20% digging speed per level."},
	"ore_yield": {"name": "Ore Yield", "icon": "ore_yield", "max": 5, "cost": 80, "pos": Vector2i(0, 2), "req": ["dig_speed"],
		"stat": "ore", "value": 0.2, "desc": "+20% gold from ore per level."},
	"reach": {"name": "Long Reach", "icon": "reach", "max": 2, "cost": 150, "pos": Vector2i(1, 2), "req": ["dig_speed"],
		"stat": "reach", "value": 1.0, "desc": "+1 tile digging reach per level."},
	"drill_bits": {"name": "Drill Bits", "icon": "dig_speed", "max": 5, "cost": 90, "pos": Vector2i(2, 2), "req": ["reach"],
		"stat": "dig", "value": 0.25, "desc": "+25% digging speed per level."},
	"diamond_drill": {"name": "Diamond Drill", "icon": "ore_yield", "max": 3, "cost": 400, "pos": Vector2i(3, 2), "req": ["drill_bits"],
		"stat": "dig", "value": 0.5, "desc": "+50% digging speed per level. Chews through obsidian."},
	"wide_bore": {"name": "Wide Bore", "icon": "reach", "max": 1, "cost": 600, "pos": Vector2i(2, 3), "req": ["drill_bits"],
		"stat": "wide_bore", "value": 1.0, "desc": "Digging also clears the blocks above and below: walk-through tunnels."},
	"bp_clover": {"name": "Blueprint: Lucky Clover", "icon": "lucky_clover", "max": 1, "cost": 260, "pos": Vector2i(-1, 2), "req": ["dig_speed"],
		"unlock": "lucky_clover", "desc": "Unlocks the Lucky Clover passive."},
	"gold_rush": {"name": "Gold Rush", "icon": "gold_rush", "max": 5, "cost": 120, "pos": Vector2i(0, 3), "req": ["ore_yield"],
		"stat": "gold", "value": 0.1, "desc": "+10% gold from every source per level."},
	"magnetism": {"name": "Magnetism", "icon": "magnet_coil", "max": 3, "cost": 100, "pos": Vector2i(1, 3), "req": ["ore_yield"],
		"stat": "magnet", "value": 0.15, "desc": "+15% pickup range per level."},
	"scholar": {"name": "Scholar", "icon": "scholar", "max": 5, "cost": 100, "pos": Vector2i(-1, 3), "req": ["ore_yield"],
		"stat": "xp", "value": 0.05, "desc": "+5% experience per level."},
	"bp_scholar": {"name": "Blueprint: Scholar Lens", "icon": "scholar_lens", "max": 1, "cost": 300, "pos": Vector2i(-2, 3), "req": ["scholar"],
		"unlock": "scholar_lens", "desc": "Unlocks the Scholar Lens passive."},
	"reroll": {"name": "Reroll", "icon": "reroll", "max": 3, "cost": 250, "pos": Vector2i(0, 4), "req": ["gold_rush"],
		"stat": "reroll", "value": 1.0, "desc": "+1 level-up reroll per run, per level."},
	"extra_choice": {"name": "Extra Choice", "icon": "extra_choice", "max": 1, "cost": 1200, "pos": Vector2i(1, 4), "req": ["reroll"],
		"stat": "choices", "value": 1.0, "desc": "Level-ups offer 4 choices instead of 3."},
	"veteran": {"name": "Veteran Kit", "icon": "veteran", "max": 1, "cost": 1600, "pos": Vector2i(0, 5), "req": ["reroll"],
		"stat": "veteran", "value": 1.0, "desc": "Your 3 starting items begin at level 2."},
}


# ------------------------------------------------------------------ FEEDBACK
const VERSION := "1.0"
const FEEDBACK_URL := "https://jetdelve.abecassis.vip/feedback/"
## Hides GIVE FEEDBACK and RATE THIS RUN while the survey is offline (the game is on GitHub Pages,
## which can't run the feedback API).
const FEEDBACK_ENABLED := false


## Survey link. On the web build it stays on whatever site is hosting the game.
## Passing the last run pre-fills the stage, result and weapons in the form.
func feedback_url(run: Dictionary = {}) -> String:
	var base := FEEDBACK_URL
	if OS.has_feature("web"):
		var origin = JavaScriptBridge.eval("window.location.origin")
		if typeof(origin) == TYPE_STRING and origin != "":
			base = String(origin) + "/feedback/"
	var q := "?src=game&v=" + VERSION
	if not run.is_empty():
		var result := "victory" if run.victory else ("abandoned" if run.abandoned else "died")
		q += "&stage=%d&result=%s&time=%d&level=%d&kills=%d&gold=%d" % [run.stage, result, int(run.time), run.level, run.kills, run.total]
		q += "&weapons=" + ",".join(PackedStringArray(run.weapons))
		q += "&passives=" + ",".join(PackedStringArray(run.passives.keys()))
	return base + q


func skill_cost(id: String, level: int) -> int:
	var s: Dictionary = SKILLS[id]
	return int(round(float(s.cost) * pow(1.65, level)))


func xp_to_next(level: int) -> int:
	return 3 + level * 4 + int(level * level * 0.25)


func default_items() -> Array:
	var out := []
	for id in ITEMS:
		if ITEMS[id].default:
			out.append(id)
	return out


## Textures are cached here so references outlive _draw() calls (a texture freed
## right after drawing renders blank).
var _tex_cache := {}


func icon(name: String) -> Texture2D:
	return _cached("res://assets/icons/%s.png" % name)


func sprite(name: String) -> Texture2D:
	return _cached("res://assets/sprites/%s.png" % name)


func _cached(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path)
	return _tex_cache[path]
