# MANTLE

A short 2D action platformer about a farmer who changes form after form to chase revenge, only to find that none of them bring back what he lost. Built for **Game Off 2026** (theme: SHIFT). All in-game text is in English.

---

## Quick start

- **Engine:** Godot 4.x (the project is configured for 4.7 with the Compatibility renderer).
- **Language:** GDScript.
- **No build step or external dependencies.**

```bash
git clone https://github.com/CarlesRa/mantle.git
cd mantle
```

Open `project.godot` in Godot and press **F5**. The main scene is the main menu; **Play** starts the opening cutscene.

---

## Controls

| Action | Keys |
|--------|------|
| Move | `A` / `D` or `←` / `→` |
| Jump | `W` or `Space` |
| Attack | `J` (unlocked after picking up the sword) |
| Secondary attack | `K` (Male Wizard only) |
| Interact | `E` (NPCs, boss portals, cutscene text) |

Keys are bound by physical position, so they work on any keyboard layout. Pressing `E` while text is typing reveals the whole line immediately.

### Form abilities

| Form | Ability | Attack |
|------|---------|--------|
| Base | Ground movement and jump | Sword melee (`J`) |
| Male Wizard | Hold `W` / `Space` to glide | Melee (`J`), second melee (`K`) |
| Female Wizard | Jump again in mid-air to double jump | Projectile (`J`) |

---

## Game flow

1. **Main menu** — Play or view the credits.
2. **Opening scene** — six narrated lines, an attack on the family, and the farmer left with nothing.
3. **`level_one`** — forest and cave, a falling-rock trap, the sword pickup, and three NPCs. Picking up the sword unlocks attacks and shows `Press J to attack`.
4. **Boss arena** — a shared arena configured by a `BossEncounter` resource. Each NPC in `level_one` opens one encounter. Defeating a boss opens a portal with the next form as its reward; press `E` to return to `level_one`.
5. **Ending** — the final boss portal opens the closing scene instead, followed by the credits and then the main menu.

| Encounter | Boss | Player form | Reward |
|-----------|------|-------------|--------|
| 01 | Male Wizard | Base | Male Wizard |
| 02 | Female Wizard | Male Wizard | Female Wizard |
| 03 (final) | Base | Female Wizard | Base + ending |

Dying opens the game-over screen with **Try Again** and **Main Menu**. `GameManager`, `SaveManager` and `StoreManager` keep the level checkpoint in `user://mantle_store.cfg`.

---

## Project structure

```text
res://
├── _autoload/          Global singletons (event bus, scenes, audio, saves, run state)
├── _common/            Reusable state machine, combat, audio and UI helpers
├── entities/
│   ├── boss/           Boss scenes and states
│   ├── enemies/        EnemyOne and its states
│   ├── forms/          PlayerForm and AttackData resources, sprites and audio
│   ├── player/         Player scene, controller and states
│   ├── portal/         Form reward portal
│   └── spikes/         Hazard
├── levels/
│   ├── opening_scene/  Narrated introduction
│   ├── level_one/      Forest/cave level, sword, trap, NPCs
│   └── boss_arena/     Shared arena and the three encounter resources
└── ui/                 Main menu, HUD, game over, ending and credits
```

**Conventions**

- Code used by a single entity lives with that entity; shared code goes in `_common/`.
- Scripts live next to their scene.
- A leading `_` means infrastructure (folders) or private/unused code.
- Autoloads are added only when needed.
- `.uid` files are committed.

---

## Architecture

- **State machine:** `State` is the base contract and `StateMachine` is instanced once per entity. States are discovered as children, receive `setup(actor)`, and request transitions by node name. States set `velocity`; the actor calls `move_and_slide()` once per frame.
- **Player:** idle, move, jump, fall and attack states. Jump buffering, coyote time, air jumps, gliding and attack unlocking are handled in `Player` / `PlayerState`.
- **Autoloads:** `EventBus` (signals only), `SceneManager` (faded scene transitions), `GameManager` (run state and checkpoints), `AudioManager`, `SaveManager` and `StoreManager`.
- **Resources:** `PlayerForm` (sprites, movement, attacks, music), `AttackData` (melee or projectile), `BossEncounter` (boss, form, background, music, final-boss flag), `ArenaReturnConfig` (return to `level_one`).
- **Collision layers:** `world`, `player`, `enemy`, `hurtbox`, `hitbox`.

Enable `debug` on a `StateMachine` node to log every transition in the console; leave it disabled when committing.

---

## Credits

- Oscar Alvarez Gonzalez - Game Developer & World Creation
- Diana Alvarez Gonzalez - UI Designer
- Laia Ramos Guardiola - Narration
- Juan Carlos Ramos Moll - Game Developer & Audio Post-Production
- Music: alkakrab - Free 25 Fantasy RPG Game Tracks Vol. 1 ([author page](https://alkakrab.itch.io))
- Sprites: Shikashi's Fantasy Icons Pack
- Font: Gothic Pixel Font (0S) by Osadam
- Special Thanks: GitHub & Lee Reilly, hosts of Game Off 2026

---

## Development workflow

- Conventional Commits (`feat:`, `fix:`, `polish:`, ...).
- Merge into `main` through pull requests, keeping a linear history.
- No automated test suite is configured: test manually in Godot after changing gameplay or flow.
- Enable *Trim Trailing Whitespace on Save* and *Ensure Newline at End of File* in the editor settings (not stored in the repo).
