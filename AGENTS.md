# P-47CH Visualizer Development Guidelines & Rules

## Project Identity
- **Character**: P-47CH ("Patch"), an Anitron Gridrunner (D&D 5e / Neon Odyssey setting).
- **Core Aesthetic**: 1980s Retro-Futurism / Outrun / Blade Runner. Aged, stained beige CRT monitor chassis with dark recessed displays, glowing phosphor LEDs (amber/cyan/magenta), scanlines, and mechanical drive arrays.
- **Engine**: Godot 4.x (Forward+ / D3D12).

---

## Architecture Principles
1. **Dual Window Design**:
   - **Stream Window (Main)**: Clean, high-aesthetic retro CRT faceplate with no editing controls. Designed for OBS capture (or window capture).
   - **Control Panel Window**: Functional utility window for the player/DM on a secondary monitor (buttons, spinboxes, toggles) to operate HP, spell slots, expression overrides, and logs.
2. **Decoupled State & Event Bus (`res://scripts/state_manager.gd`)**:
   - Single source of truth for character state (HP, max HP, temp HP, stats, spell slots, active expression, condition badges).
   - Components subscribe to state signals (`hp_changed`, `spell_slot_used`, `expression_changed`, etc.).
   - Control panel emits change requests to `StateManager`, which validates and broadcasts state updates to the Stream Window.
3. **Data Integrity & CharacterFiles Rule**:
   - The files under `res://CharacterFiles/` (`neon_odyssey_P-47CH.md`, `P-47CH_Hyperpad-Datastore.md`) are the player's external reference sheets.
   - **NEVER modify or overwrite files in `CharacterFiles/`**. Always read them as the source of truth for planning and defaults.
   - The application must load and save runtime state through JSON (`res://data/default_character_state.json` as the initial template, saving to `user://p47ch_character_state.json`).
3. **Reactive Cause-and-Effect**:
   - Changes in the Control Panel automatically trigger facial and visual side effects:
     - Taking damage -> Glitch / pain flicker on CRT screen.
     - 0 HP / Critical -> Low power / reboot / offline glitch face.
     - Healing -> System stabilization pulse.
     - Casting spells -> LED hard drive bay activity + matrix eye pulse.
4. **State Persistence**:
   - Save/load character state to a local JSON file (`user://p47ch_character_state.json`) so HP, spell slots, and custom notes persist between game sessions.

---

## GDScript & Coding Conventions
- **Static Typing**: Always use static type annotations (`var current_hp: int = 15`, `func set_expression(expr: StringName) -> void:`).
- **Naming Conventions**:
  - Scenes and scripts: `snake_case.tscn`, `snake_case.gd`.
  - Node names: `PascalCase`.
  - Classes: `class_name PascalCase`.
  - Signals: `signal hp_updated(current: int, max_hp: int)`.
  - Constants: `ALL_CAPS`.
- **Modular Scenes**:
  - Every display sub-panel (`CrtFace`, `StatsPanel`, `VitalsPanel`, `HardDriveArray`) must be an isolated, reusable scene testable on its own.
- **Visuals & Shaders**:
  - Keep CRT and scanline shaders parameterized (toggleable blur, curvature, scanline strength) for optimal streaming performance.

---

## Workflow & Process
1. **Incremental Milestones**: Work phase by phase. Never build everything at once. Complete and test one component before moving to the next.
2. **Verification First**: After building scenes and scripts, test their execution or run Godot checks to ensure no syntax errors or broken references.
3. **User Alignment**: Document progress in the project plan, check off milestones, and prompt for visual/functional review before locking in major aesthetic steps.
