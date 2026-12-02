# JETDELVE: Swarm Below

A pixel-art **survivor-like** played in a **destructible Terraria-style world** with a **jetpack**.
Godot 4.7, GDScript. Full design notes are in [GAME_DESIGN.md](GAME_DESIGN.md).

## Play it
**In the browser:** https://jetdelve.abecassis.vip/

Every push to `main` exports the Web preset and publishes it to GitHub Pages
(`.github/workflows/pages.yml`), so the link always has the latest version. The custom domain is a
Cloudflare `CNAME` record (DNS only) pointing `jetdelve` to `moranmoa.github.io`; the old
`moranmoa.github.io/jetdelve/` address redirects to it. Terms of Service and Privacy Policy pages
(`web/terms.html`, `web/privacy.html`) are published next to the game.

**In Discord:** the same build runs as a Discord Activity (app *Jetdelve*, ID `1577614661224759399`).
In the Developer Portal the root URL mapping points `/` to `jetdelve.abecassis.vip`. The Web
preset's `head_include` loads `web/discord-sdk.js` (Discord's Embedded App SDK 2.5.0, bundled into
one file) only when Discord opens the page, and tells Discord the game is ready. The app icon is
`discord/app_icon_1024.png`.

## Run it
Open the folder in Godot 4.7 and press **F5**. You can also run it from a terminal in the project
folder. The commands below use `godot` for the Godot executable; replace it with your own path
(the Steam version is `steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe` and includes
the export templates).

```bash
godot --path .
```

## How to play
The first run starts with a short tutorial, and the main menu has a **How to play** page.

1. **Base Camp → Armory**: pick your **3 starting items** (at least one weapon).
2. **Stages**: pick an unlocked stage, then press **START RUN**.
3. Survive **8:00** while your weapons fire on their own. Grab XP shards to level up and pick upgrades.
   Elites at 2:00, 4:00 and 6:00 drop treasure chests.
4. When the timer hits zero, the **boss** arrives. Kill it to clear the stage and unlock the next one.
5. Win or lose, you keep all the **gold** you collected (coins, mined ore, survival and clear bonuses).
   Spend it in the **Skill Tree** on permanent upgrades and blueprints that unlock new items.

| Action | Keys |
|---|---|
| Move | A / D or ← → |
| Jump, hold in air for jetpack | W / Space / ↑ |
| Fall faster | S / ↓ |
| Dash (unlock in the skill tree) | Shift |
| Dig tile / chop tree under cursor | Left mouse (hold) |
| Build (block or platform) | Right mouse |
| Switch block / platform | Q or mouse wheel |
| Drop through a platform | S + Jump (or S) |
| Show / hide map | M or the MAP button |
| Swap in gear found this run | E |
| Pause | Esc / P |
| Pick a level-up card | 1–4 |
| Fullscreen | F11 |

## Game guide
Inside the game, **How to play** on the main menu explains the basics, and the **Armory** in Base
Camp lists every item: hover one to see what it does. The same items are listed below.
Items marked 🔒 are unlocked as blueprints in the **Skill Tree**.

### Weapons
Weapons fire on their own and have 6 levels.

| Weapon | What it does |
|---|---|
| Rivet Blaster | Fires rivet bolts at the nearest enemy. |
| Boomer Pick | Throws a spinning pickaxe that returns. Digs through blocks. |
| Orbit Drills | Drills circle around you, grinding foes and rock. |
| Tumble Bombs 🔒 | Lobs bombs that blast enemies and terrain. |
| Storm Rod 🔒 | Calls lightning on random enemies. It chains. |
| Prism Laser 🔒 | Fires a piercing beam at the nearest enemy. |
| Ember Trail 🔒 | Your exhaust leaves burning flames as you move. |
| Pulse Core 🔒 | Emits a shockwave that damages and knocks back. |

### Passives
Passives have 5 levels (Duplicator has 2). The bonus is per level.

| Passive | Bonus per level |
|---|---|
| Iron Heart | +20 max health |
| Spring Boots | +8% move speed and jump |
| Fuel Cell | +25% jetpack fuel |
| Power Core | +10% damage |
| Magnet Coil | +30% pickup range |
| Overclock Chip 🔒 | -7% weapon cooldown |
| Wide Lens 🔒 | +10% area of effect |
| Plated Armor 🔒 | +1 armor (less damage taken) |
| Lucky Clover 🔒 | +5% critical hit chance |
| Scholar Lens 🔒 | +10% experience gained |
| Duplicator 🔒 | +1 projectile for all weapons |
| Regen Moss 🔒 | Regenerate +0.3 health per second |

Stages, enemies, bosses and the skill tree are described in [GAME_DESIGN.md](GAME_DESIGN.md).
All numbers come from `scripts/autoload/db.gd`.

## Project layout
```
assets/          generated art (sprites, tiles, icons, bg, font) and audio
scenes/          main_menu.tscn (main scene), hub.tscn, game.tscn
scripts/autoload db.gd (all game data), meta.gd (save/progression), sfx.gd, ui_kit.gd (theme/input)
scripts/game     game.gd (run controller), world.gd (generation/tiles/light), player, enemy, boss,
                 weapon, projectile, pickups, fx ...
scripts/ui       hud, level-up / chest / pause / results / settings panels, menus, skill tree, armory
tools/           gen_art.py, gen_audio.py (asset generators), check + autotest dev scenes
```

Most tuning is in `scripts/autoload/db.gd`: items and their per-level stats, enemies, bosses,
stage spawn tables, timed events and the skill tree.

## Build & share
Builds go to `build/` and use the presets in `export_presets.cfg`. In the editor use
**Project → Export…**, or run these from a terminal in the project folder:
```bash
godot --headless --path . --export-release "Windows Desktop" build/windows/Jetdelve.exe
```
```bash
godot --headless --path . --export-release "Web" build/web/index.html
```
- **Web (best for feedback):** zip the *contents* of `build/web` and upload the zip to
  [itch.io](https://itch.io) as an HTML game. Tick "This file will be played in the browser",
  set the viewport to 1280×720 and enable the fullscreen button. You don't need SharedArrayBuffer;
  the web build is single-threaded.
- **Windows:** zip `build/windows/Jetdelve.exe` and share the zip (itch.io download, Discord,
  Google Drive). The game isn't code-signed, so Windows SmartScreen will warn on first launch
  ("More info → Run anyway").

### Self-host with Docker
`docker-compose.yml` serves `build/web` with nginx at **http://localhost:8193**.
```bash
docker compose up -d
```
`build/web` is mounted live, so after re-exporting the Web preset you only need to refresh the
browser. Stop it with `docker compose down`. The containers restart on their own whenever Docker Desktop runs.

### Tester feedback
**Turned off for now.** The game is on GitHub Pages, which can't run the feedback API, so the
GIVE FEEDBACK and RATE THIS RUN buttons are hidden. To bring them back, set
`FEEDBACK_ENABLED := true` in `scripts/autoload/db.gd` and run the Docker setup above.

- **Survey:** http://localhost:8193/feedback/ while Docker runs (English / Hebrew). The page is
  `docker/feedback/index.html`. `jetdelve.abecassis.vip` now points to GitHub Pages, so a public
  survey needs its own subdomain, and `DB.FEEDBACK_URL` must be changed to match.
- **In the game:** the main menu has **GIVE FEEDBACK**. The results screen has **RATE THIS RUN**,
  which pre-fills the stage, result, time, level and weapons from that run.
- **Where answers go:** each submission is saved as one JSON file in `reviews/`, written by the
  `jetdelve-feedback` container (`docker/feedback_api/server.py`). The API rejects bad JSON, drops
  bot submissions caught by a hidden honeypot field, and allows 6 submissions per 10 minutes per
  visitor. It stores a salted hash instead of the IP address.
- **Report:** run this to rebuild `reviews/SUMMARY.md` with averages per stage, weapon and
  mechanic, NPS, and every comment:
  ```bash
  python tools/review_summary.py
  ```
- **Not in this repository:** answers can include a tester's email and nickname, so everything in
  `reviews/` (the answer files and `SUMMARY.md`) is kept out of git and stays only on the host.

## Regenerating assets
Both generators always produce the same files.
```bash
python tools/gen_art.py
```
```bash
python tools/gen_audio.py
```

## Dev tools
- `tools/check.tscn` loads every script and reports compile errors (run it headless).
- `tools/autotest.tscn` launches a scene, can auto-play and save screenshots. It uses its own save
  file (`autotest_save.json`), so your real progress is never touched. Example:
  `godot --path . res://tools/autotest.tscn -- --scene=game --stage=0 --play --god --shots=10 --out=C:/tmp`

Your save file is `%APPDATA%/Godot/app_userdata/Jetdelve/jetdelve_save.json`.
To reset progress, use **Settings → Reset all progress** in the main menu.
