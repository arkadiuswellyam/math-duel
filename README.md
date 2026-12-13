# Math Duel

A 1v1 math duel game for kids. Answer questions fast to shoot bubbles at
your opponent, and climb a ladder of 3 CPU boss levels to become champion.

Built with **Godot Engine 4.7** (GDScript).

## How to Play

- A question appears with 4 answer choices. Click or tap an answer, or press
  keys **1 to 4**.
- Correct answer: your character shoots the opponent. Fast answers deal
  bonus damage, and every third combo hit lands a critical attack.
- Wrong answer or time runs out: the CPU shoots you and you lose 1 HP.
- Win all CPU levels to become champion. Lose, and you retry the same level.
- Press the **pause button** (or `Esc` / `P`) to pause at any time.

## Features

- **4 playable characters**, each with a 5-pose bubble battle sprite sheet
  (standby, attack, hurt inside a bubble, win, KO) and consistent facing.
- **3 CPU boss levels** in a ladder. Winning opens the next level.
- **5 difficulty levels**: Beginner, Easy, Medium, Hard, and Custom
  (choose your own operators and digit count).
- **Bubble combat**: attacks are fired bubbles that fly, hit, crack, and
  splash. A hit opponent is trapped inside a bubble.
- Procedural synth sound effects and background music, generated in code.
- Settings saved automatically: difficulty, character, music, SFX, volume.
- Fullscreen presentation on any screen (landscape, 1280 x 720 design size).

## Tech Stack

- Godot Engine 4.7, GDScript
- Design resolution 1280 x 720 landscape, stretch mode `canvas_items`,
  aspect `keep_height`
- Android (arm64) and iOS (Xcode project from export)

## Architecture

The project uses a modular structure instead of one large script:

- `main_game.gd` is the composition root. It creates the screens, connects
  their signals, and routes navigation between them.
- `autoloads/` holds global services: `GameSettings` (persistent settings)
  and `AudioManager` (synthesized SFX and music).
- `data/` holds data-driven definitions as Godot Resources
  (`CharacterDef`, `CpuLevelDef`) with `.tres` instances plus catalogs.
- `systems/` holds reusable game systems: `Fighter` (pose handling and idle
  motion), `Spectator`, `BattleEffects`, `SpriteSlicer` (sheet cutting),
  and `QuestionGenerator` (pure question logic).
- `scenes/` holds one script per screen: splash, main menu, character
  select, settings, help, duel, pause, and game over. Screens communicate
  with signals only.
- `ui/` holds `UiTheme`, the shared widget factory (buttons, labels, panels).

A hidden autotest drives the full game flow for smoke testing. Run the game
with `--autotest`, and add `--screenshot` to also capture `shot_*.png`
frames for visual checks.

## Running in the Editor

1. Install [Godot 4.7](https://godotengine.org/download/).
2. Clone this repo and open `project.godot` in the Godot editor.
3. Press **Run** (F5).

> After adding new image assets, import them in the editor first (or run
> `Godot --headless --editor --path . --quit`) so their `.import` files are
> generated.

## Build

Export presets live in `export_presets.cfg` (Android and iOS).

**Android**, requires the Android SDK and a debug keystore:

```bash
Godot --headless --path . --export-debug "Android" MathDuel.apk
```

**iOS**, the export produces an Xcode project (`.xcodeproj` plus `.pck`):

```bash
Godot --headless --path . --export-debug "iOS" MathDuel-iOS
```

An `.ipa` file requires signing in Xcode: open the **Signing & Capabilities**
tab, pick your team (Personal Team for a free Apple ID, or the paid Apple
Developer Program for distribution), and build from Xcode.

## Project Structure

| Path | Contents |
| --- | --- |
| `main_game.tscn` | Minimal root scene |
| `main_game.gd` | Composition root: screen wiring and navigation |
| `autoloads/` | `GameSettings`, `AudioManager` |
| `data/` | Character and CPU level definitions (`.tres`) and catalogs |
| `systems/` | Fighter, Spectator, BattleEffects, SpriteSlicer, QuestionGenerator |
| `scenes/` | One script per screen, UI built from code |
| `ui/` | Shared widget factory |
| `*_bubble.png` | Fighter sprite sheets (5 poses each) |
| `bubble_projectile.png` | Bubble projectile frames (fly to splash) |
| `background_tk.jpg`, `splash_tk.png`, `icon_tk.png` | Background, splash, icon |
| `spectator.png` | Teacher spectator sprite (3 poses) |
| `export_presets.cfg` | Android and iOS export presets |

> Older sprite sheets are kept in the repo as an archive and are no longer
> used by the game.

## License

Not decided yet. Copyright remains with the repository owner.
