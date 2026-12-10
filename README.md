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

## Adding Spells & Magic Items

You can add new spells and magic items either as **Godot `.tres` resources** (recommended for Inspector editing and automatic merging) or directly in **JSON**.

### 1. Adding a Spell

- **Resource path (auto-discovered):** `data/spells/<spell_id>.tres` (script: `scripts/resources/spell_data.gd`)
- **JSON path:** `data/spells_database.json` (root JSON array)
- **Merge behavior:** `StateManager` loads `data/spells_database.json` first, then loads all `.tres` / `.res` `SpellData` files in `res://data/spells/`. If a `.tres` shares an `id` with a JSON entry, the `.tres` overrides it.

#### JSON Template (`data/spells_database.json`)

```json
{
  "id": "neon_arc",
  "name": "Neon Arc",
  "level": 1,
  "archetype": "single_target_attack",
  "school": "Evocation",
  "action_type": "Action",
  "range": "60ft",
  "duration": "Instant",
  "components": "V, S",
  "target": "1 Creature",
  "is_prepared": true,
  "is_concentration": false,
  "is_ritual": false,
  "damage": {
    "dice": "3d6",
    "type": "Lightning",
    "attack_type": "ranged_spell"
  },
  "area": null,
  "hotfix_compatible": {
    "allow_decrypt": true,
    "allow_refactor": false,
    "decrypt_types": ["Lightning", "Radiant", "Force"],
    "allowed_refactor_shapes": [],
    "allowed_refactor_range": "60ft"
  },
  "side_effects": {
    "toggle_condition": "",
    "ac_calculation": "",
    "temp_hp_granted": 0,
    "expression_trigger": "combat",
    "expression_duration": 1.5,
    "terminal_notice": ">> ARC DISCHARGE // TARGET LOCKED"
  },
  "fx_profile": {
    "mode": "plasma_ribbons",
    "secondary_mode": "",
    "scale": 0.9,
    "palette": ["#00f0ff", "#ff007f"]
  },
  "effect": "Fires a high-voltage arc at a target within range.",
  "upcast": "+1d6 damage per slot level above 1st."
}
```

#### Godot `.tres` Template (`data/spells/neon_arc.tres`)

Create a new `SpellData` resource in the Godot Inspector (`res://data/spells/neon_arc.tres`) or save a `.tres` file directly:

```ini
[gd_resource type="Resource" script_class="SpellData" load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/resources/spell_data.gd" id="1_spell"]

[resource]
script = ExtResource("1_spell")
id = "neon_arc"
name = "Neon Arc"
level = 1
archetype = "single_target_attack"
school = "Evocation"
action_type = "Action"
range = "60ft"
duration = "Instant"
components = "V, S"
target = "1 Creature"
is_prepared = true
is_concentration = false
is_ritual = false
damage = {
"attack_type": "ranged_spell",
"dice": "3d6",
"type": "Lightning"
}
area = {}
hotfix_compatible = {
"allow_decrypt": true,
"allow_refactor": false,
"allowed_refactor_range": "60ft",
"allowed_refactor_shapes": [],
"decrypt_types": ["Lightning", "Radiant", "Force"]
}
side_effects = {
"ac_calculation": "",
"expression_duration": 1.5,
"expression_trigger": "combat",
"temp_hp_granted": 0,
"terminal_notice": ">> ARC DISCHARGE // TARGET LOCKED",
"toggle_condition": ""
}
fx_profile = {
"mode": "plasma_ribbons",
"palette": ["#00f0ff", "#ff007f"],
"scale": 0.9,
"secondary_mode": ""
}
effect = "Fires a high-voltage arc at a target within range."
upcast = "+1d6 damage per slot level above 1st."
```

> **Quick Reference:**
> - `archetype`: `"area_damage"`, `"single_target_attack"`, `"control_debuff"`, `"passive_buff"`, or `"utility_diagnostic"`
> - `area.shape`: `"cube"`, `"sphere"`, `"cone"`, `"cylinder"`, or `"line"` (`area.origin`: `"point"` or `"caster"`)
> - `fx_profile.mode`: `"starstorm"`, `"diamond_burst"`, `"eye_ripple"`, `"plasma_ribbons"`, `"kaleidoscope"`, or `"scan_cascade"`
> - `side_effects.expression_trigger`: `"neutral"`, `"happy"`, `"skeptical"`, `"combat"`, `"focused"`, `"glitch"`, `"offline"`, or `"dead"`

---

### 2. Adding a Magic Item

- **Resource path (auto-discovered):** `data/items/<item_id>.tres` (script: `scripts/resources/magic_item_data.gd`)
- **JSON path:** `data/default_character_state.json` under the `"attuned_items"` array
- **Merge behavior:** `StateManager` loads `"attuned_items"` from your runtime save (or `default_character_state.json` on first run), then automatically discovers and appends any `.tres` / `.res` `MagicItemData` files in `res://data/items/` whose `id` is not already present. *(If you add an item only to `default_character_state.json` after a save already exists, use **Reset to Defaults** in the Control Deck or add it as a `.tres` in `data/items/`.)*

#### JSON Template (`data/default_character_state.json` → `"attuned_items"`)

```json
{
  "id": "ram_co_processor",
  "name": "RAM Co-Processor",
  "attuned": false,
  "short_label": "[CO-PROC +1]",
  "summary": "+1 AC & Saving Throws",
  "modifiers": {
    "ac": 1,
    "saving_throws": 1
  }
}
```

#### Godot `.tres` Template (`data/items/ram_co_processor.tres`)

```ini
[gd_resource type="Resource" script_class="MagicItemData" load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/resources/magic_item_data.gd" id="1_item"]

[resource]
script = ExtResource("1_item")
id = "ram_co_processor"
name = "RAM Co-Processor"
attuned = false
short_label = "[CO-PROC +1]"
summary = "+1 AC & Saving Throws"
modifiers = {
"ac": 1,
"saving_throws": 1
}
```

> **Supported `modifiers` keys:** `"ac"`, `"saving_throws"`, `"spell_save_dc"`, and `"spell_attack"`. Only items with `attuned = true` contribute to derived stats.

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
