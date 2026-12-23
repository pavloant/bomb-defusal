# Bomb Defusal - design and contracts

A small puzzle game for itch.io (web + desktop). Godot 4.7, GL Compatibility,
256x240 viewport, integer scaling, pixel art. In-game text is English.

## Game

Walk over a grid of plates. Each plate must be stepped on exactly as many times as
its number says, then it breaks. Clear them all and finish on **D** before the fuse
reaches the bomb. The starting plate **S** can only be left, once.

- **Inspection**: plates drop in, then the player has 4 s to study the board. The
  fuse lights on the first move or when those 4 s end.
- **Stuck**: no legal move left -> the fuse races to zero in 2.5 s. A **rewind**
  cancels it: the last step is undone and the fuse returns to its value from the
  moment the player got stuck.
- **Rewind** (Z / Backspace): undoes one step, 3 per bomb. Outside of "stuck" it
  does not give time back (time from a coolant plate is taken back).
- **Restart** (R): same board again. Campaign only.
- **Input**: arrows/WASD, gamepad D-pad, and mouse/touch: pressing or dragging onto
  a neighbouring plate moves there.
- **Portal plates** (a pair): permanent, unnumbered; entering one puts you on the other.
- **Coolant plates**: value 1; breaking one adds seconds to the fuse.
- **Campaign**: 15 hand-named bombs, fixed seeds, rising difficulty. 1-3 stars by
  fuse left (>= 50 % = 3, >= 20 % = 2).
- **Endless** ("night shift"): one life, boards grow, rewinds carry over (+1 per
  bomb, max 5), score = steps x 10 + seconds left x 5. Best score is saved.

## Look

The prototype is almost monochrome warm grey (`#918b8c` background, `#6b615e` board,
`#0e0d0a` outline, `#acacac` plates). Keep it: **colour comes only from heat and
danger** (fuse, sparks, embers, explosion, plate numbers getting hotter with value),
plus the small accents on the S / D / portal / coolant plates. Everything is drawn
at 1x viewport resolution, nearest filter; no smooth gradients or soft blobs - use
banded lights and square particles.

Screen layout (256x240): title strip y 0-36, board at (16, 40) 164x164, bomb at
(186, 48) (centre of the ball about (218, 172)), time readout under the bomb,
status strip y 206-240.

## Contracts

Stubs exist for all of these, so every part runs on its own. Signatures are fixed;
adding things is fine, changing them needs the integrator's OK.

- `Progress` (autoload): save data, settings, `mode`, `level_index`.
- `Sfx` (autoload): `play(name, pitch, volume_db)`, `play_step(streak)`,
  `start_fuse()`, `stop_fuse()`, `set_tension(0..1)`, `play_music(track)`,
  `set_muffled(bool)`.
- `Transition` (autoload): `change_scene(path)`.
- `Effects` (`scenes/effects/effects.gd`): purely visual, never plays sound.
- `Bomb` (`scenes/bomb/bomb.gd`, `class_name Bomb`):
  - `signal bomb_exploded`; `duration`, `time_left`, `running`
  - `arm(seconds)` full fuse, not lit; `light_fuse()`; `set_bomb_timer(seconds)` = both
  - `stop_bomb()`; `add_time(seconds)` (clamped to `duration`; negative allowed)
  - `burn_out(seconds)` fuse races from where it is to zero in `seconds` (never slower
    than normal); `restore_time(time_left)` cancels that and burns normally again
  - `get_ratio()` 1 = full fuse, 0 = boom
  - `look_at_point(global_pos)` where its eyes look
  - `play_defused()`, `play_exploded()` visual end states; `arm()` resets them
- `Levels` (`scripts/levels.gd`, `class_name Levels`): `COUNT`, `get_level(i)`,
  `get_endless(n)` -> Dictionary with at least `name`.

`Game` is the only place that connects them: it calls `Bomb`, `Effects` and `Sfx`.
UI scenes call `Sfx` for their own clicks. Scenes:
`res://scenes/main_menu/main_menu.tscn`, `res://scenes/game/game.tscn`,
`res://scenes/pause_menu/pause_menu.tscn` (instanced by Game).

Added while building: `Levels.get_fuse_time(level, steps)` and an optional `run_seed` for
`get_endless`; `Bomb.get_ball_position()`, `get_flame_position()`, `set_light()`,
`chill()`; `Selector.teleport_to_grid_pos()`, `set_light()`; `Sfx.is_muffled`,
`stop_all()`; `Progress.fullscreen`, `set_fullscreen()`; `PauseMenu.can_restart`,
`is_open`, `close()`. Plate positions passed to `Effects` are tile centres. `Effects`
draws its own grey background, so `Game` must not add an opaque one.

Sound names: `step`, `wipe`, `ui_move`, `ui_accept`, `ui_back`, `plate_land`, `plate_break`,
`blocked`, `portal`, `coolant`, `ignite`, `tick`, `stuck`, `rewind`, `explosion`,
`defused`, `star`, `new_best`.

## Ownership

| Part | Files |
| --- | --- |
| Gameplay | `scenes/game`, `scenes/game_overlay`, `scenes/hud`, `scenes/play_plate`, `scenes/*_plate`, `scenes/selector_controller`, `scripts/base_plate.gd`, `scripts/levels.gd`, `tests/` |
| Effects | `scenes/effects`, `scenes/bomb`, `scenes/selector`, `shaders/` |
| Audio and menus | `scripts/autoload`, `scenes/main_menu`, `scenes/pause_menu`, `resources/ui_theme.tres`, `assets/audio`, `assets/fonts`, `CREDITS.md` |
| Integrator | `project.godot`, `docs/` |
