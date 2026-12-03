# P-47CH ("Patch") Visualizer

A dual-window 1980s retro-futuristic character visualizer built in **Godot 4.7** (Forward+ / D3D12) for **P-47CH ("Patch")**, an Anitron Gridrunner (Hypercoder). Designed for live tabletop / streaming setups: a clean CRT faceplate window for **OBS capture** paired with a dedicated **Control Deck** window on a secondary monitor.

---

## Key Features

### 1. Dual-Window Architecture
- **Stream Display Window** (`scenes/stream_view.tscn`): Recessed CRT monitor chassis with scanline/curvature shader, dot-matrix face, stat readouts, vitals, and an LED hard-drive spell-slot array. No editing clutter.
- **Control Deck Window** (`scenes/control_panel.tscn`): Secondary OS window for managing HP, temp HP, spell slots, Hyperpad casting, Hotfix overrides, expressions, Grid Spiking, conditions, attuned gear, microphone calibration, and terminal logs.

### 2. 4-Layer Dot-Matrix CRT Engine
- **Expressions & Idles**: `Neutral`, `Happy` (with bounce & wink), `Skeptical`, `Combat` (targeting chevrons), `Glitch`, `Offline / Sleep` (drifting `Z` particles), `Dead (0 HP)`, and a full **Boot Sequence** (`ANITRON DYNAMICS` BIOS).
- **Passive Ambient Layer**: Peripheral binary `1`/`0` rain, twinkling stars, and concentration corner heartbeat LEDs.
- **Reactive Spell & Combat FX**: 6 Outrun/PSI dot-matrix spell animations (`starstorm`, `diamond_burst`, `eye_ripple`, `plasma_ribbons`, `kaleidoscope`, `scan_cascade`), damage/heal pulses, and parameterized CRT shader effects (`shaders/crt_screen.gdshader`).

### 3. Live Microphone Voice-Reactive Mouth
- Captures real-time microphone input on a silent `-80 dB` `MicInput` audio bus (`scripts/mic_input_monitor.gd`) so there is zero speaker echo.
- Drives the 20×5 dot-matrix equalizer mouth when voice amplitude exceeds the noise gate.
- Includes live level meter, gain slider, noise gate slider, and a **Test Voice Pulse** button in the Control Deck.

### 4. Grid Spiking (Hacking) Mode
- **Start Spike**: Switches the CRT matrix to a continuous full-screen `SPIKE // DEFRAG` sector-cluster & progress-bar animation while you roll.
- **Success**: Triggers an expanding green/cyan `ACCESS OK` confirmation sequence before returning to baseline.
- **Fail (`T_T`)**: Triggers a `T_T` crying face with animated falling tear droplets and an error glitch before returning to baseline.
- **Abort**: Cleanly cancels back to the normal CRT face.

### 5. Hyperpad Spell Datastore, Hotfix & 3D Tactical Popups
- **Hyperpad Datastore** (`scripts/spell_datastore.gd`): Browse prepared spells, inspect stats/effects, upcast, and apply Hypercoder **Hotfix** modifiers (**Decrypt** damage type or **Refactor** AoE shape/range).
- **Tactical Windows**: AoE spells pop up an interactive 3D wireframe geometry preview (`WireframeAreaDisplay`) and/or a target acquisition radar (`TargetAcquisitionDisplay`) inside the CRT screen.
- **Hard Drive Array** (`scenes/hard_drive_array.tscn`): Physical drive caddies with cyan/amber/magenta R/W LEDs that reflect spell slot usage and activity.

---

## Requirements & Running

- **Godot Engine**: `4.7` (Forward+ renderer; Windows D3D12 configured in `project.godot`).
- Open `project.godot` in Godot 4.7 and press **F5** (or run `scenes/main_app.tscn`).
- Both the **P-47CH Visualizer (Stream Display)** window and the **P-47CH Control Deck** window will launch automatically.

### Keyboard Shortcuts
| Key | Action |
| --- | --- |
| `F1` | Show / Hide Control Deck window |
| `F2` | Cycle CRT screen mode (`Face` → `Terminal` → `Hyperpad` → `Tactical`) |
| `F3` | Jump to Hyperpad Datastore |
| `F4` | Break Concentration |
| `1` – `6` | Quick-switch expressions (`Neutral`, `Happy`, `Skeptical`, `Combat`, `Glitch`, `Offline`) |

---

## Data Layer & Customization

Runtime state is managed by the `StateManager` autoload (`scripts/state_manager.gd`):
- **Default Template**: `data/default_character_state.json`
- **Runtime Save**: `user://p47ch_character_state.json` in the editor, or `save_data/p47ch_character_state.json` next to the executable in exported builds.
- **Typed Resources (`scripts/resources/`)**:
  - `SpellData` (`scripts/resources/spell_data.gd`): Typed `Resource` for spells with `from_dict()` / `to_dict()` JSON helpers.
  - `MagicItemData` (`scripts/resources/magic_item_data.gd`): Typed `Resource` for attuned gear and derived stat modifiers (`ac`, `saving_throws`, `spell_save_dc`, `spell_attack`).
  - Place `.tres` / `.res` `SpellData` files in `res://data/spells/` or `MagicItemData` files in `res://data/items/` to automatically load and merge them alongside `data/spells_database.json` and `data/default_character_state.json`.

---

## Project Structure

```text
├── data/                    # Default JSON state & spells database (+ optional spells/ and items/ .tres)
├── fonts/                   # Retro IBM VGA / Conv bitmap fonts
├── scenes/                  # Modular UI scenes (stream_view, control_panel, crt_face, etc.)
├── scripts/
│   ├── resources/           # Typed Resource definitions (SpellData, MagicItemData)
│   ├── state_manager.gd     # Central state & signal event bus (autoload)
│   ├── dot_matrix_animator.gd
│   ├── dot_matrix_buffer.gd
│   ├── mic_input_monitor.gd
│   └── ...
├── shaders/                 # CRT scanline/curvature & glitter shaders
└── themes/                  # Retro UI themes & styles
```
