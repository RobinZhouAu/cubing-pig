# Cubing Pig Design Specification

## 1. Purpose

This document is the authoritative functional specification for **Cubing Pig**.
It is intentionally detailed enough that a future engineer or coding agent can
rebuild the current game from this document alone, without needing to infer core
rules from the implementation.

This specification describes the behavior that is currently implemented in the
project, not an aspirational future design.

## 2. Product Summary

Cubing Pig is a single-player, tile-based puzzle game played on a fixed board.
The player controls a pig sprite, uses tools, manipulates lasers and other
devices, and attempts to reach a target tile.

The project also includes a built-in round editor that can create, load, edit,
and save round JSON files.

## 3. Technology and Runtime Scope

- Framework: Flutter
- Language: Dart
- Main gameplay entry point: `lib/main.dart`
- Round editor entry point: `lib/round_editor.dart`
- Audio controller: `lib/game_audio.dart`
- Pass message loader: `lib/pass_messages.dart`
- Round assets: `assets/rounds/round_<N>.json`
- Pass messages asset: `assets/config/pass_messages.json`

Primary active target is desktop/web-style play. Android is not the active
development target, although the project contains platform folders.

## 4. Core Board Model

### 4.1 Board Size

- Columns: `16`
- Rows: `10`
- Valid x range: `0..15`
- Valid y range: `0..9`

### 4.2 Coordinate System

- Coordinates are integer tile coordinates `(x, y)`
- Origin `(0, 0)` is the top-left tile
- `x` increases to the right
- `y` increases downward

### 4.3 Tile Occupancy Layers

A board cell may simultaneously participate in multiple conceptual layers:

- Base floor tile type
- Static board object from round config
- Pickup tool from round config
- Target marker
- Pig sprite
- Laser overlay
- Temporary explosion overlay
- Temporary hammer smash overlay

Important distinction:

- A **board object** occupies the gameplay cell as an obstacle or device
- A **pickup tool** does not block movement
- The **target** does not block movement
- Overlays are visual only

## 5. Enumerated Gameplay Concepts

### 5.1 Board Components

The implemented board component set is:

- `wall`
- `laser`
- `fan`
- `mirrorSlash`
- `mirrorBackslash`
- `bomb`
- `torch`
- `bucket`
- `hammer`
- `wrenchClockwise`
- `wrenchCounterClockwise`

Note that not every component is placeable as a persistent board object during
play. Some are direct-use tools only.

### 5.2 Beam Directions

Directional devices use one of four directions:

- `up`
- `right`
- `down`
- `left`

In JSON these are encoded as:

- `north`
- `east`
- `south`
- `west`

### 5.3 Floor Tile Types

Implemented floor types:

- `normal`
- `heatPlate`
- `freezePlate`

### 5.4 Pig States

Implemented pig states:

- `normal`
- `wet`
- `frozen`
- `floating`

## 6. Round Objective and Progression

### 6.1 Objective

Each round has exactly one target tile.

The round is cleared when:

- the pig reaches the target tile

### 6.2 Round Start

At the beginning of a round, the game shows a non-dismissible intro dialog with:

- round number
- localized round title
- localized hint text
- `OK` button

### 6.3 Round Clear Flow

When the pig reaches the target:

- round state is marked passed immediately
- a pass dialog is shown
- the dialog contains:
  - localized `Passed` title
  - one randomized pass message
  - `OK` button
- pressing `OK` attempts to load the next numeric round

If the next round JSON does not exist:

- the game shows a final completion dialog:
  - localized "all rounds cleared" title
  - localized completion body
  - `OK` button

### 6.4 Replay

Replay resets the entire round to its initial loaded state:

- selected tool returns to `Move`
- board devices are restored from round JSON
- pickup tools are restored
- tool panel is restored
- placed tools are cleared
- all timers are cancelled
- pig position resets to `spriteStart`
- pig state is recalculated from the starting tile
- round pass/fail UI state is cleared

## 7. Input and Controls

### 7.1 Primary Controls

- Mouse/touch click on board tile
- Mouse/touch click on tool panel slot

### 7.2 Tool Selection

- Tool slot `0` is always `Move`
- Clicking a tool slot selects it
- After many consumable actions, selection returns to `Move`

### 7.3 Keyboard Shortcuts

Number keys select tool slots:

- `1` selects slot `0`
- `2` selects slot `1`
- ...
- `9` selects slot `8`
- `0` selects slot `9`

Numpad digits map the same way.

## 8. Tool Panel Model

### 8.1 Layout

- The tool panel always contains exactly `10` slots
- Slot `0` is reserved for `Move`
- Slots `1..9` may contain tools or be empty

### 8.2 Consumption and Compaction

When a consumable tool is used successfully:

- the selected slot is removed
- all later slots shift left by one
- the last slot becomes empty
- directional metadata for directional tools shifts with the item

### 8.3 Pickup Insertion Rule

When a pickup tool is collected:

- it is inserted into the first empty slot with index `>= 1`
- if no such slot exists, the pickup remains on the board

## 9. Pig Movement

### 9.1 Movement Mode

In `Move` mode, clicking a reachable destination causes the pig to pathfind and
move step-by-step.

### 9.2 Movement Restrictions

The pig may not move onto:

- walls
- fixed board tools
- player-placed tools

The pig may move onto:

- empty floor
- pickup tool tiles
- target tile
- special floor tiles

### 9.3 States That Disable Manual Movement

The pig cannot manually initiate path movement while:

- `frozen`
- `floating`

### 9.4 Pathfinding

The game uses shortest-path search over the 8 neighboring tiles.

Implementation-level behavior:

- orthogonal step cost: `10`
- diagonal step cost: `14`
- heuristic: octile-style distance
- when equal-score choices exist, straighter/aligned movement is preferred

This means:

- shortest valid routes are preferred
- diagonal movement is allowed
- straight-looking routes are preferred when total path cost is tied

### 9.5 Movement Timing

- Each manual movement step is delayed by `560ms`
- Movement is animated tile by tile
- Pig idle motion uses a repeating hop animation

### 9.6 Movement Sequence Per Step

For each movement step:

1. Pig coordinate updates
2. Pickup on that tile is collected if possible
3. Pig state is synchronized with the current floor tile
4. Post-move consequences are checked:
   - floating fan push
   - laser hit
   - target reached
5. If the pig ends the step in `frozen` or `floating`, movement stops immediately

## 10. Pig State System

### 10.1 State Derivation from Floor

State synchronization from the current tile follows this rule set:

- `freezePlate` always becomes `frozen`
- `heatPlate` becomes:
  - `normal` if fallback state is `wet`
  - otherwise `floating`
- `normal` floor preserves the fallback state, or defaults to `normal`

This fallback-dependent heat rule is important and intentional.

### 10.2 State Definitions

#### `normal`

- default state
- vulnerable to lasers
- vulnerable to bombs
- manual movement allowed

#### `wet`

- gained by bucket or by thawing from `frozen`
- blocks one laser hit
- after blocking a laser, state is recalculated using fallback `normal`
- entering a heat plate while wet dries the pig back to `normal`

#### `frozen`

- gained from freeze plate
- disables manual movement
- not immune to bombs
- not immune to lasers
- can be converted to `wet` by torch or hammer

#### `floating`

- usually gained from heat plate
- disables manual movement
- immune to laser damage
- immune to bomb explosion damage
- can be pushed by fans
- can be converted to `wet` by bucket
- can be converted to `normal` by hammer

### 10.3 Wet vs. Laser

If the pig is hit by a laser while `wet`:

- the pig does not die
- the wet protection is consumed
- the pig state is recalculated from the current tile using fallback `normal`

Examples:

- wet pig on normal floor hit by laser -> `normal`
- wet pig on heat plate hit by laser -> `normal`
- wet pig on freeze plate hit by laser -> `frozen`

## 11. Failure Rules

The round fails when:

- the pig is hit by a laser and is not protected
- the pig is inside a bomb explosion area and is not `floating`

On failure:

- `_isGameOver` becomes true
- `_isPlayerDead` becomes true
- death animation starts
- `Game Over` overlay appears after the death animation duration

Timing:

- death animation duration: `900ms`
- `Game Over` overlay appears after `900ms`

## 12. Floor Tiles

### 12.1 Normal Tile

- no direct effect

### 12.2 Freeze Plate

- immediately sets pig to `frozen` when synchronized

### 12.3 Heat Plate

- usually sets pig to `floating`
- if pig is `wet`, it instead becomes `normal`

## 13. Pickup Tools

### 13.1 Pickup Behavior

Pickup tools:

- are defined separately from fixed board tools
- do not block movement
- are visually distinct with a blue pickup background
- are collected automatically on entry if the tool panel has space

### 13.2 Destruction

Pickup tools are destroyed by bomb explosions in the affected neighboring area.

### 13.3 Special Floating Removal Rule

If the pig is standing on a pickup tool while `floating`, the pickup is normally
not collected because the panel may still be full and floating may prevent the
intended sequencing.

When `floating` is removed by:

- `bucket` changing the pig to `wet`
- `hammer` changing the pig to `normal`

the game immediately rechecks the current tile for pickup collection. This is
important because the used direct-use tool has just been consumed, which may
have created an empty slot.

## 14. Tool Categories

### 14.1 Placeable Tools

These can be placed onto the board during play:

- `laser`
- `fan`
- `mirror /`
- `mirror \`
- `bomb`

### 14.2 Direct-Use Tools

These are selected from the panel and then applied by clicking a valid target:

- `torch`
- `bucket`
- `hammer`
- `wrench clockwise`
- `wrench counterclockwise`

### 14.3 Placement Rules

A placeable tool cannot be placed on:

- walls
- fixed board devices
- placed devices
- pickup tool tiles
- the pig's current tile
- non-normal floor tiles

That last rule is significant: placement is restricted to tiles whose floor type
is `normal`.

### 14.4 Placement Result

On successful placement:

- the tool is added to `_placedComponents`
- directional metadata is added if applicable
- the selected tool is consumed
- selection returns to `Move`
- board state recomputation runs

## 15. Laser System

### 15.1 Emitters

Laser emitters are directional devices. They emit a continuous beam in one of
four directions.

### 15.2 Beam Tracing

Beam tracing is recomputed from the full current component map.

For every laser:

1. Add an outgoing side on the laser tile itself
2. Step tile by tile in its current direction
3. Stop if leaving board bounds
4. Stop if a wall is hit
5. Stop if another laser is hit
6. Stop if a fan is hit
7. Reflect on mirrors
8. Record beam connectivity for rendering

Loop prevention:

- beam tracing records visited `(coordinate, direction)` pairs
- if a state repeats, tracing stops to avoid infinite loops

### 15.3 Beam Rendering Model

Each tile with beam presence stores a `BeamTrace`:

- a set of connected sides
- side count determines visual shape

Visual categories:

- straight vertical
- straight horizontal
- simple turn
- more complex junction-like overlap when multiple beams meet

### 15.4 Beam Blocking

Lasers do not pass through:

- walls
- fans
- other lasers

Mirrors do not block beams; they redirect them.

Bombs do not block beam continuation logic explicitly, but the beam can still
reach them and trigger ignition.

### 15.5 Mirror Reflection Rules

Slash mirror `/`:

- `up -> right`
- `right -> up`
- `down -> left`
- `left -> down`

Backslash mirror `\`:

- `up -> left`
- `left -> up`
- `down -> right`
- `right -> down`

### 15.6 Laser vs. Pig

If the pig is on a beam tile:

- `floating`: no damage
- `wet`: consume wet protection, then recalculate state
- otherwise: game over

### 15.7 Laser vs. Bomb

If a beam reaches a bomb tile:

- the bomb is armed if not already armed
- standard fuse duration is used

### 15.8 Laser vs. Laser Overheating

If a laser emitter is hit by another laser:

- it enters heated state
- a destruction timer starts
- it visually remains heated until the timer expires
- after the timer expires, the laser is removed
- board state is recomputed afterward

Timing:

- laser break delay: `1500ms`

Once the timer starts, continuous beam contact is not required.

### 15.9 Laser vs. Fan Overheating

If a fan is hit by a laser:

- it enters heated state
- a destruction timer starts
- after the timer expires, the fan is removed
- board state is recomputed afterward

Timing:

- fan break delay: `1500ms`

## 16. Fan System

### 16.1 Fan Orientation

Fans are directional devices using the same 4-direction model as lasers.

### 16.2 Push Eligibility

Fans only affect the pig when the pig is `floating`.

### 16.3 Push Detection

The pig checks four adjacent cells:

- below for an upward fan
- left for a rightward fan
- above for a downward fan
- right for a leftward fan

Each matching adjacent fan contributes directional push.

### 16.4 Combined Push

Push directions are combined as a delta:

- right fan present contributes `+1 x`
- left fan present contributes `-1 x`
- down fan present contributes `+1 y`
- up fan present contributes `-1 y`

This allows:

- pure orthogonal push
- diagonal push if two orthogonal pushes combine
- no push if opposite pushes cancel exactly

### 16.5 Push Distance

- Maximum push path length: `2` steps
- The push path only stops early if it would leave the board
- The push path does **not** stop for obstacles during path generation

This is an important current behavior: the fan push is boundary-limited, not
collision-limited. The implementation moves the pig to the computed end tile and
then resolves consequences.

### 16.6 Push Timing

When a fan push starts:

- a short wait occurs before motion: `500ms`
- the push animation duration is `2000ms`
- at the end of animation:
  - pig coordinate becomes the final pushed tile
  - pickup on the new tile is collected if possible
  - pig state is synchronized with the new tile
  - post-board-state checks run again

### 16.7 Interaction with Manual Movement

While a fan push animation is active:

- the player cannot issue manual board actions
- tool usage and movement taps are ignored

## 17. Bomb System

### 17.1 Bomb Arming

A bomb can be armed by:

- laser contact
- torch use

It cannot be armed twice simultaneously.

### 17.2 Fuse Durations

- normal fuse: `3000ms`
- chain reaction fuse: `420ms`

### 17.3 Armed Bomb Tracking

Armed bombs are tracked separately so they can:

- render as armed
- be cancelled by bucket
- avoid duplicate timers

### 17.4 Explosion Area

When a bomb explodes:

- the center tile is included
- all 8 adjacent neighbors are included

This is a Moore-neighborhood radius 1 explosion.

### 17.5 Explosion Effects

At explosion:

- explosion overlay is shown on center + neighbors
- the bomb itself is removed
- adjacent walls survive
- adjacent bombs are not removed instantly; they are armed with chain delay
- pickup tools in adjacent tiles are destroyed
- mirrors in adjacent tiles are removed
- fans in adjacent tiles are removed
- lasers in adjacent tiles are not removed instantly; they are primed

### 17.6 Primed Laser Destruction from Bombs

If a bomb blast reaches a laser:

- the laser is marked as primed
- a separate destruction timer begins
- after the timer expires, the laser is removed

Timing:

- laser bomb prime duration: `1000ms`

### 17.7 Explosion vs. Pig

If the pig is:

- on the exploding bomb tile, or
- inside the adjacent affected set

then:

- `floating` pig survives
- any other state dies immediately

### 17.8 Explosion Overlay Timing

- explosion overlay duration: `520ms`

## 18. Torch

### 18.1 Valid Targets

Torch can be used on:

- a bomb
- the pig itself if the pig is `frozen`

### 18.2 Effects

If used on a bomb:

- the bomb is armed with normal fuse duration
- torch is consumed

If used on a frozen pig:

- pig becomes `wet`
- torch is consumed

Torch has no effect on other targets.

## 19. Bucket

### 19.1 Valid Targets

Bucket can be used on:

- the pig itself if the pig is `normal` or `floating`
- an armed bomb

### 19.2 Effects on Pig

If bucket is used on the pig in `normal` or `floating`:

- pig becomes `wet`
- bucket is consumed

### 19.3 Effects on Bomb

If bucket is used on an armed bomb:

- the bomb timer is cancelled
- bomb is removed from armed set
- bucket is consumed

Bucket has no effect on:

- unarmed bombs
- frozen pig
- arbitrary board devices

### 19.4 Pickup Recheck on Floating Removal

If bucket changes the pig from `floating` to `wet`, the game immediately tries
to collect a pickup under the pig, because the bucket itself has just freed a
slot.

## 20. Hammer

### 20.1 Smashable Board Objects

Hammer can directly destroy:

- `laser`
- `fan`
- `mirrorSlash`
- `mirrorBackslash`

Bomb is special-cased and detonated rather than simply removed.

### 20.2 Valid Targets

Hammer is considered usable when clicking:

- the pig itself while pig is `frozen` or `floating`
- any bomb
- any smashable board object

### 20.3 Effect on Frozen Pig

If used on the pig while `frozen`:

- pig becomes `wet`
- hammer is consumed

### 20.4 Effect on Floating Pig

If used on the pig while `floating` and there is no smashable object/bomb under
the pig taking precedence:

- pig becomes `normal`
- hammer is consumed
- current-tile pickup is rechecked immediately

### 20.5 Effect on Bomb

If hammer is used on a bomb:

- hammer is consumed
- the bomb explodes immediately

### 20.6 Effect on Smashable Objects

If hammer is used on a smashable object:

- a short smash overlay appears
- the target object is removed
- hammer is consumed
- board state is recomputed

### 20.7 Floating Pig Standing on Object

There is a special precedence case:

If the player clicks the pig while the pig is `floating` and the pig is standing
on:

- a bomb, or
- a hammer-smashable device

then hammer acts on the underlying object first.

Results:

- underlying bomb -> immediate explosion
- underlying smashable device -> remove that device

Only if no such object is handled does hammer simply remove floating.

### 20.8 Hammer Overlay Timing

- hammer smash overlay duration: `420ms`

## 21. Wrench

### 21.1 Wrench Variants

- clockwise
- counterclockwise

### 21.2 Rotatable Targets

Wrench can be used on:

- lasers
- fans
- slash mirror
- backslash mirror

### 21.3 Rotation Results

Laser and fan directions cycle through:

- north -> east -> south -> west -> north

For lasers and fans:

- clockwise rotates the direction clockwise
- counterclockwise rotates the direction counterclockwise

For mirrors in the current implementation:

- `/ <-> \`

The selected wrench direction does not change the mirror result.

Wrench is consumed after a successful use.

## 22. Board State Recompute Pipeline

Whenever a meaningful board change occurs, the game calls a recompute pass.

The recompute pass performs, in order:

1. Recompute current beam tiles
2. Synchronize bomb triggers from beams
3. Synchronize laser overheat timers
4. Synchronize fan overheat timers
5. Synchronize pig state from current tile
6. Start fan push if eligible
7. If no fan push started, resolve beam damage against pig
8. If pig survives, check target reach

This ordering is important and should be preserved in any reimplementation.

## 23. Current Round JSON Format

Each round file is JSON.

Canonical asset path:

- `assets/rounds/round_<number>.json`

### 23.1 Top-Level Fields

- `walls`
- `tiles`
- `boardTools`
- `pickupTools`
- `toolPanel`
- `spriteStart`
- `target`
- `title`
- `hint`

### 23.2 `walls`

Array of coordinates:

```json
[
  { "x": 0, "y": 0 },
  { "x": 1, "y": 0 }
]
```

### 23.3 `tiles`

Array of floor tile entries:

```json
[
  {
    "position": { "x": 4, "y": 3 },
    "type": "heat_plate"
  }
]
```

Supported tile strings:

- `heat_plate`
- `freeze_plate`

### 23.4 `boardTools`

Array of fixed board devices:

```json
[
  {
    "position": { "x": 2, "y": 0 },
    "type": "laser",
    "direction": "south"
  }
]
```

### 23.5 `pickupTools`

Same structure as board tools, but collected on contact instead of blocking.

### 23.6 `toolPanel`

Array of slot-based tool definitions:

```json
[
  {
    "slot": 1,
    "type": "mirror",
    "direction": "/"
  }
]
```

### 23.7 `spriteStart`

Single coordinate object:

```json
{ "x": 0, "y": 2 }
```

### 23.8 `target`

Single coordinate object:

```json
{ "x": 12, "y": 9 }
```

### 23.9 `title`

Localized object:

```json
{
  "zh": "偏转",
  "en": "Deflection"
}
```

### 23.10 `hint`

Localized object:

```json
{
  "zh": "...",
  "en": "..."
}
```

### 23.11 Supported Tool Types in JSON

- `laser`
- `fan`
- `mirror`
- `bomb`
- `torch`
- `bucket`
- `hammer`
- `wrench`

### 23.12 Direction Encodings

Laser / fan direction strings:

- `north`
- `east`
- `south`
- `west`

Mirror direction strings:

- `/`
- `\`

Wrench direction strings:

- `clockwise`
- `counterclockwise`

## 24. Round Loading Rules

### 24.1 Startup Round

The game accepts:

- `--dart-define=INITIAL_ROUND=<number>`

Values below `1` are sanitized up to `1`.

### 24.2 Fallback

If a requested round file is missing during standard startup:

- the game falls back to `round_1.json`

When explicit round selection is used from the round-select dialog:

- fallback is disabled
- missing round simply fails to load

### 24.3 Existing Round Discovery

The round select dialog scans the Flutter asset manifest and extracts all files
matching:

- `assets/rounds/round_(\d+).json`

Round numbers are then sorted ascending.

## 25. Localization

### 25.1 Supported Languages

- Chinese
- English

### 25.2 Default Language

- English

### 25.3 Localized Fields

Localized content exists for:

- round title
- round hint
- pass messages
- major UI strings

## 26. Pass Message Catalog

Pass messages are loaded from:

- `assets/config/pass_messages.json`

Format:

```json
{
  "messages": [
    { "zh": "...", "en": "..." }
  ]
}
```

At round clear:

- one random entry is chosen
- if the catalog is empty, a fallback message is used

## 27. Audio

### 27.1 Assets

Implemented audio assets:

- looping BGM: `audio/bgm_loop.wav`
- pickup SFX: `audio/pickup_tool.wav`
- bomb explosion SFX: `audio/bomb_explode.wav`
- laser break SFX: `audio/laser_break.wav`

### 27.2 Mute Behavior

- Game starts muted by default
- `startMusic()` is called on startup, but because muted is true, playback does not start
- unmuting from the menu starts or resumes music
- SFX also obey mute state

## 28. Visual and UI Behavior

### 28.1 Main Theme

The app uses a light Material 3 theme with earthy tones.

### 28.2 Board Visual Content

Cells may visually show:

- base floor appearance
- board object or placed object
- pickup object
- beam overlay
- target animation
- explosion overlay
- hammer smash overlay
- pig sprite

### 28.3 Pig Visuals

Pig visual features:

- idle hopping animation while alive
- death animation when killed
- special frozen overlay when frozen
- special floating overlay when floating

### 28.4 Device Visuals

Visual distinctions include:

- heated lasers
- heated fans
- armed bombs
- pickup background tint
- target animation
- directional fan animation

### 28.5 Hover and Tooltips

Desktop-style hover is used for:

- hovered board coordinate highlighting
- tooltips on tool slots

Hover is suppressed while game-over or passed states are active.

## 29. Menu and Dialogs

### 29.1 Main Menu Dialog

Menu actions:

- open editor
- open round select dialog
- mute / unmute
- switch to Chinese
- switch to English

### 29.2 Round Select Dialog

Round select:

- lists all asset rounds found in the manifest
- supports selecting and opening a round directly
- uses a different layout density on Android vs non-Android

### 29.3 Dialog Types

Implemented gameplay dialogs:

- round intro dialog
- passed dialog
- all rounds complete dialog
- language/menu dialog
- round select dialog

## 30. Round Editor

The project contains an in-app round editor accessible from the menu.

### 30.1 Editor Grid

- Same board dimensions as gameplay: `16 x 10`
- Same tool panel length: `10`

### 30.2 Editor Palette

Palette items:

- erase
- wall
- heat plate tile
- freeze plate tile
- laser
- fan
- mirror
- bomb
- torch
- bucket
- hammer
- wrench
- sprite start
- target

### 30.3 New Round Defaults

When creating a new round:

- all content is cleared
- round number becomes `0`
- sprite start becomes `(0, 0)`
- target becomes `(15, 9)`
- all tool panel slots become empty
- title and hint fields are cleared
- selected palette becomes `wall`

### 30.4 Add Boundary Walls Helper

Editor provides a helper that:

- fills the entire outer border with walls
- removes tools on those cells
- moves sprite start to `(1, 1)`
- moves target to `(14, 8)`

### 30.5 Editing Rules

Board edit operations behave as follows:

- placing wall removes any board tool or pickup on that tile
- placing a tool removes wall on that tile
- placing as pickup is controlled by a toggle
- some tools are pickup-only regardless of the toggle

Pickup-only palette items:

- torch
- bucket
- hammer
- wrench

This means these tools cannot be placed as fixed board devices in the editor.

### 30.6 Special Marker Relocation

If the user places content onto the current:

- sprite start tile, or
- target tile

the editor tries to relocate that marker to a nearby empty tile instead of
deleting it.

If no nearby empty tile exists:

- the operation is rejected
- a status message explains the failure

### 30.7 Rotation in Editor

Rotatable editor items:

- laser
- fan
- mirror
- wrench

Rotation behavior:

- laser: north -> east -> south -> west
- fan: north -> east -> south -> west
- mirror: `/ <-> \`
- wrench: clockwise <-> counterclockwise

### 30.8 Tool Panel Editing in Editor

- slot `0` is reserved and not used for stored tools
- only slots `1..9` may contain tools in saved JSON
- panel tools can be added, removed, and rotated

### 30.9 Save Output

Saving produces a formatted JSON file with:

- two-space indentation
- trailing newline

Desktop IO save target:

- writes to `assets/rounds/round_<number>.json` when possible

Web save target:

- downloads `round_<number>.json`

### 30.10 Load Sources

Editor can load from:

- existing round asset by round number
- selected local JSON file on web

On IO platforms, ad-hoc file picker loading is not currently supported.

## 31. Asset Requirements

A rebuild should preserve these asset groups:

- `assets/rounds/`
- `assets/config/`
- `assets/audio/`
- `assets/images/`
- `assets/images/target_anim/`
- `assets/images/fan_anim/north/`
- `assets/images/fan_anim/east/`
- `assets/images/fan_anim/south/`
- `assets/images/fan_anim/west/`

Exact visual art may vary, but the following gameplay-facing distinctions must
remain obvious:

- target tile
- pickup tile
- armed bomb
- heated laser
- heated fan
- frozen pig
- floating pig

## 32. Reimplementation Requirements

If rebuilding from scratch, the following must be preserved exactly because they
affect puzzle correctness:

- board size `16 x 10`
- 8-direction pathfinding with cost `10/14`
- slot `0` permanently reserved for `Move`
- placement blocked on non-normal floor
- wet-to-heat-plate resolves to `normal`
- floating pig is immune to lasers and bomb explosions
- floating pig cannot manually move
- fans only affect floating pig
- fan push uses adjacent-direction matching and maximum 2-step push
- lasers and fans overheat after `1500ms`
- normal bomb fuse is `3000ms`
- chain bomb fuse is `420ms`
- laser hit from bomb destroys lasers after `1000ms`
- explosion overlay lasts `520ms`
- hammer smash overlay lasts `420ms`
- death animation lasts `900ms`
- bucket/hammer removal of floating immediately rechecks pickup on current tile
- board recompute order described in Section 22

## 33. Known Current Behaviors That Should Be Treated as Spec

These are implementation details that currently affect gameplay and therefore
should be preserved unless intentionally redesigned:

- Fan push path is only bounded by board edges, not by obstacles
- Direct-use tools are only consumed on valid successful use
- Missing startup round falls back to round 1
- Missing next round after clear triggers final completion dialog
- The game starts muted
- English is the default language

## 34. Out of Scope for This Spec

This document does not prescribe:

- exact art style values for every widget
- exact pixel spacing in every layout
- exact hover color and border values
- future progression systems beyond sequential round loading

It does prescribe all currently implemented mechanics, state transitions,
serialization formats, timers, and player-facing control rules.
