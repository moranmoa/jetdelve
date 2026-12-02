# JETDELVE — Game Design

A 2D side-view pixel-art **survivor-like** set in a **destructible, Terraria-style tile world**.
You are a jetpack miner dropped into a hostile world. Your weapons fire on their own; you move,
fly, dig tunnels, build walls and grab XP to survive until the stage boss arrives — then kill it.

Engine: Godot 4.7 · Internal resolution 640×360 (integer-scaled) · 8×8 px tiles.

---

## 1. Core loop

```
 BASE (hub) ──► pick stage ──► pick 3 starting items ──► RUN (8 min + boss)
   ▲                                                         │
   └──── spend Gold in the Skill Tree ◄── bank Gold ◄────────┘  (win or die)
```

### In a run
* Weapons attack automatically. You control movement, jetpack, dash, digging and building.
* Enemies spawn off-screen in growing waves. Kills drop **XP shards** (and sometimes coins / hearts).
* Each level-up pauses the game and offers **3 choices** (4 with the *Extra Choice* skill):
  a new weapon, a new passive, or a level for something you already own.
  Up to **6 weapons** and **6 passives**.
* Once every item is maxed, level-ups offer **Vital Spark** (+15 max health for the run),
  **Field Rations** (restore 30 health) or **Gold Pouch** (+30 gold). Tick *Always take this pick this run*
  and later level-ups take it on their own without pausing, until the run ends. The pause menu shows the auto pick
  with a STOP button.
* **Elites** (gold-tinted, big) appear at 2:00, 4:00 and 6:00 and drop a **chest**
  that upgrades owned items.
* At **8:00** the stage boss arrives. Kill it to clear the stage. Dying ends the run.
* All **Gold** you collected (enemy coins + mined ore + time bonus) is kept either way.

### Terraria layer
* The world is generated per run: surface hills, dirt, stone, caves, ore veins, bedrock border.
* **Hold Left Mouse** to dig the tile under the cursor (within reach). Ore tiles drop gold.
* **Right Mouse** places a block (each dug tile gives +1 block). Walls stop walking enemies —
  but Miners dig through and flyers ignore terrain.
* Some weapons also carve the terrain (Boomer Pick, Orbit Drills, Tumble Bombs).
* Underground is dark: light comes from the sky, glowing ores, lava and your helmet lamp.

### Controls
| Action | Keys |
|---|---|
| Move | A / D (or ← →) |
| Jump / Jetpack (hold in air) | W / Space / ↑ |
| Drop faster | S / ↓ |
| Dash (unlockable) | Shift |
| Dig / chop trees | Left Mouse (hold) |
| Build (block or platform) | Right Mouse |
| Switch block / platform | Q or mouse wheel |
| Drop through a platform | S + Jump (or S) |
| Show / hide map | M or the MAP button |
| Swap in gear found this run | E |
| Pause | Esc / P |
| Level-up choice | 1–4 or click |

---

### Wood & platforms
* Chop trees for wood: lantern trees (stage 1), giant mushrooms (stage 2), burnt trees (stage 3).
  Each gives **200 wood**, and blowing one up gives the same.
* **Roots** run under every tree and as veins through the soft soil. Each root block dug gives
  12 wood. You can hold up to 9,999 wood.
* **Holding right mouse builds continuously:**
  * Every cell the cursor sweeps over is filled.
  * While walking or falling with the cursor aimed low and ahead, the floor in front of your feet
    is placed first, so you bridge over gaps instead of falling in.
  * The bridge helper ignores the build cooldown and looks further ahead the faster you move, so
    it keeps up with speed upgrades, dash and 2×/4× game speed.
* **Q** switches what you build:
  * **Blocks** come from digging. Each stage builds with its own soft block.
  * **Platforms** cost 1 wood each and work like Terraria platforms: you can stand on them, jump
    up through them, and drop down with S + jump. You can build blocks and platforms anywhere, even floating in mid-air.

### Flowing lava (stage 3)
Lava pours into holes and over ledges. It always takes from the top of the pool and drops
straight to the lowest open cell, so draining stays cheap.

### Onboarding (one time)
* The very first run on stage 1 is a **tutorial** with the run frozen: no timer, no swarm.
  It has 9 steps: run, jump, jetpack, dig (a marker points at a block), chop a tree (arrow),
  build 3 platforms, drop through one, place a block, and a practice fight.
  After that, "THE SWARM AWAKENS" and the normal run starts.
* It never repeats, unless you pick **TUTORIAL** in the main menu. ENTER skips it.
* The main menu has a **How to play** page.

### Identity
Jetdelve has its own look:
* a sunset sky with a ringed planet
* teal grass and lantern trees
* a crimson-scarfed jetpack hero
* original creatures: Mossbacks, Glider Rays, Lantern Jellies, Ember Wisps, Cinder Mites
* biome particles: fireflies, spores, embers
* cut-corner panels, and striped choice cards

## 2. Stages

| # | Stage | World | Boss |
|---|---|---|---|
| 1 | **Verdant Rim** | teal-grass hills, lantern trees, a ringed planet in a sunset sky, copper/silver/gold | **Hollow Moth** — dives and sheds dust rings |
| 2 | **Glowshroom Hollows** | huge fungal caverns, moss, mud, glowing mushroom blocks, crystals | **Mycelord** — spore rings, summons sporelings |
| 3 | **Cinder Depths** | ash, basalt, obsidian, ember ore, **flowing lava** that pours into holes and tunnels | **Magma Heart** — orbiting rocks, fire spirals |

Clearing a stage unlocks the next. Enemy health scales with time and stage.

## 3. Enemies

| Enemy | Movement | Notes |
|---|---|---|
| Mossback | hops on ground | stone critter with a moss cap; weak, common |
| Glider Ray | flies, wavy | small manta ray; fast, fragile |
| Miner Ghoul | walks, steps up, **digs through blocks** | sturdy |
| Lantern Jelly | flies straight | glowing jellyfish; tanky |
| Spitter | flies, keeps distance, shoots | ranged |
| Burrower | moves through rock | very tanky |
| Sporeling | flies, explodes on contact | stage 2 |
| Shroom Walker | walks | stage 2 |
| Ember Wisp | flies, shoots fireballs | living flame with a mask; stage 3 |
| Cinder Mite | hops, splits in two | basalt-shelled Mossback cousin; stage 3 |

## 4. Items (20)

### Weapons (max level 6)
| Item | Behaviour | Unlock |
|---|---|---|
| Rivet Blaster | bolts at nearest enemy | start |
| Boomer Pick | spinning pickaxe that returns, digs tiles | start |
| Orbit Drills | drills circle you on a wide orbit (64 px, 84 px at max level), dig tiles | start |
| Tumble Bombs | lobbed bombs, blast terrain | skill tree |
| Storm Rod | chain lightning on random enemies | skill tree |
| Prism Laser | piercing beam at nearest enemy | skill tree |
| Ember Trail | your exhaust leaves burning flames | skill tree |
| Pulse Core | shockwave ring with knockback | skill tree |

### Passives (max level 5)
Iron Heart (+HP), Spring Boots (+speed), Fuel Cell (+fuel), Power Core (+damage),
Magnet Coil (+pickup range) — start · Overclock Chip (−cooldown), Wide Lens (+area),
Plated Armor (+armor), Lucky Clover (+crit), Scholar Lens (+XP), Duplicator (+projectile),
Regen Moss (+regen) — skill tree.

Only unlocked items appear in level-up choices **and** in the 3-item starting loadout (Armory).

## 5. Skill tree (meta progression)

Bought with Gold, five branches radiating from the **Pilot License** core:
* **Combat** (right): Might, Haste, Area, Crit, Multishot + weapon blueprints.
* **Survival** (left): Vitality, Armor, Regeneration, Second Wind (revive), and last **Lava Ward**
  (−20% lava damage per level; level 5 makes you immune) + blueprints.
* **Jetpack** (up): Fuel Tank, Thrusters, Recharge, Dash Module, Dash Cooldown, Afterburn.
* **Mining** (down): Dig Speed, Ore Yield, Reach, Gold Rush, Magnetism, **Drill Bits** and
  **Diamond Drill** (more dig speed), **Wide Bore** (digging clears the blocks above and below too,
  so you carve walk-through tunnels).
* **Fortune** (down-left/right): Scholar, Reroll, Extra Choice, Veteran Kit + blueprints.

## 6. Gear & Endless mode (end-game)

### Gear (boss loot)
* Each stage boss drops its own item types:
  * **Hollow Moth**: rings, amulets, belts
  * **Mycelord**: helmets, chestplates, boots
  * **Magma Heart**: gloves, pauldrons, offhands
* Killing a boss, or clearing an endless boss wave, lets you **choose 1 of 3 items**.
  Dying after the boss has appeared gives **1 random item**, with no choice.
* There are 10 slots (helmet, pauldrons, chest, gloves, belt, amulet, 2 rings, boots, offhand).
  Better drops equip automatically. Everything else goes to the stash (80 items).
* **Every type has 4 base items.** Each base has its own implicit stat and its own affix pool,
  for example Ruby Band (damage), Sapphire Loop (crit), Emerald Ring (healing per kill) and
  Onyx Signet (boss damage). That makes 36 bases to build around.
* **Rarity:**
  * Common: implicit + 1 affix
  * Rare: implicit + 2 affixes
  * Epic: implicit + 3 affixes
  * Legendary: implicit + 3 affixes + a **unique power** (+1 projectile, +1 revive, +1 level-up
    choice, −10% damage taken, and so on)
* Gear-only stats: **damage to bosses, crit damage, damage taken −%, health per kill**.
* **Item level = the boss wave it dropped from** (1 boss = lvl 1, 2 bosses = lvl 2, 4 bosses = lvl 3...).
  Affix values grow with item level but level off at about 3.5×. Gear keeps improving but converges.
* **Gold sinks** (Base Camp → GEAR):
  * **Reroll stats**: re-rolls every stat within the item's level. The cost grows ×1.8 per reroll.
  * **Upgrade**: +10% stats per step, up to +5. The cost doubles each step.
  * **Salvage**: turns an item into gold.

### Endless mode
* Unlocks after all 3 stages are cleared (switch on the Stages tab).
* Play 8:00 as usual, then boss waves: **1, 2, 4, 8, 16** bosses (16 is the cap; later waves keep 16).
* Boss health and damage rise quickly over the first waves (up to health ×10, damage ×2.5).
  On top of that, each wave adds a **growing percentage** of health and damage (compounding):
  +0.5% at wave 2, +0.5% more every wave up to +5% at wave 11, then +6% at 12 and +7% at 13,
  then +0.5% more per wave after that (+10% at wave 19, +15.5% at wave 30).
  Easier than a flat +5% until about wave 18; the curves meet at wave 19, and it climbs much
  faster after that.
* Every boss in a big wave has full health, because area damage would make the boss count alone too easy.
* With many bosses, each one attacks less often so bullets stay readable.
* Regular enemies stop scaling after 15 minutes.
* **Game speed:** x2 is always available (TAB or the HUD button). Clearing an **8-boss wave**
  unlocks **x4** for that stage, to fly through the easy early part.

## 7. Screens
Main menu → Base (tabs: **Skill Tree**, **Armory**, **Stages**, Settings) → Run
(HUD, level-up, chest, pause) → Results → Base.

Save file: `user://jetdelve_save.json`.
