# Cubing Pig Player Guide

## Goal

`Cubing Pig` is a tile-based puzzle game. Every round has the same core objective:

- move the pig to the glowing target tile
- avoid lasers, bombs, and bad chain reactions
- use the tools in your panel efficiently

After clearing a round, a result popup appears. Press `OK` to load the next round automatically.

## Main Interface

The game screen is built around a few key areas:

- the board: fixed at `16 x 10`
- the pig: your controllable character
- the target tile: reach it to clear the round
- the tool panel: always `10` slots
- the menu button: language, mute, round select
- the replay button: instantly restart the current round

Tool panel rules:

- slot `0` is always `Move`
- the remaining slots may contain tools or be empty
- consumable tools disappear after use
- tools behind them shift forward automatically

## Round Flow

At the start of each round, an intro popup appears:

- round number and title
- hint text
- an `OK` button

The game supports:

- Chinese
- English

Open `Menu` to:

- switch language
- jump to another round with `Select Round`
- toggle sound with `Mute / Unmute`

## Movement Rules

In `Move` mode, click a reachable tile and the pig will pathfind there automatically.

Movement rules:

- the pig cannot move onto walls
- the pig cannot move onto fixed board devices
- the pig cannot move onto tools you have placed
- the pig can move onto pickup-tool tiles
- the pathfinder prefers short routes
- when total cost is equal, straighter movement is preferred
- diagonal movement is used when it is better

The pig cannot move manually while in:

- `Frozen`
- `Floating`

## Win and Loss

### Round Clear

- reach the target tile

### Failure

The round ends immediately if:

- the pig is hit by a laser
- the pig is on a bomb tile when it explodes
- the pig is inside the 8 neighboring blast tiles

After failure, the `Game Over` overlay appears. You can then:

- press `Replay` to reset the round
- press `Menu` to open the menu

## Floor Tiles and Status

Besides normal floor, the game currently has two special floor types.

### Normal Floor

- applies no special state by itself

### Freeze Plate

Stepping onto a freeze plate puts the pig into `Frozen`:

- manual movement is disabled
- the pig stays in place
- the state can be removed by `Torch` or `Hammer`

When the frozen state is removed, the pig becomes `Wet`, not `Normal`.

### Heat Plate

Stepping onto a heat plate usually puts the pig into `Floating`:

- manual movement is disabled
- the pig becomes immune to lasers
- the pig becomes immune to bomb explosions
- adjacent fans may continue pushing the pig

There is one special case: if the pig is currently `Wet`, entering a heat plate dries it back to `Normal` instead of making it float.

## Pig States

### `Normal`

- default state
- dies to lasers
- dies to bombs
- can move normally

### `Wet`

- usually gained from a bucket or from thawing
- survives one laser hit
- after that laser hit, the state is recalculated from the current tile
- entering a heat plate while wet dries the pig back to normal instead of floating

### `Frozen`

- caused by freeze plates
- disables manual movement
- does not grant laser immunity
- can be removed by torch or hammer, which changes it to `Wet`

### `Floating`

- usually caused by heat plates
- disables manual movement
- immune to lasers
- immune to bomb explosions
- can be turned into `Wet` by a bucket
- can be turned into `Normal` by a hammer

If floating is removed by a bucket or hammer, and the pig is standing on a pickup tool, that tool is collected immediately as long as the newly used tool created an empty slot in the panel.

## Pickup Tools

Some tools start on the board instead of in your panel.

Pickup rules:

- the pig can move onto the tile
- the tool is collected automatically
- it goes into the first empty panel slot after slot `0`
- if the panel is full, the pickup stays on the board

Pickup-tool tiles use a more visible blue background so they are easy to distinguish from fixed devices.

## Tool List

The current game includes:

- `Laser`
- `Fan`
- mirror `/`
- mirror `\`
- `Bomb`
- `Torch`
- `Bucket`
- `Hammer`
- `Wrench Clockwise`
- `Wrench Counterclockwise`

Tools that can be placed directly onto the board:

- `Laser`
- `Fan`
- mirror `/`
- mirror `\`
- `Bomb`

Direct-use tools that must be clicked on a target:

- `Torch`
- `Bucket`
- `Hammer`
- both `Wrench` variants

## Placement Rules

When a placeable tool is selected, click a tile to place it.

Placement is blocked on:

- walls
- fixed board devices
- already placed devices
- pickup-tool tiles
- the pig's current tile

After a successful placement:

- the tool is consumed immediately
- selection returns to `Move`

## Laser

### Basic Behavior

A laser emitter continuously fires in one direction.

Supported directions:

- up
- down
- left
- right

### Laser Properties

- lasers cannot pass through walls
- the beam is rendered as a green path
- mirrors can redirect the beam

### Lasers vs. the Pig

- `Normal` dies instantly
- `Wet` blocks one hit, then state is recalculated
- `Floating` is fully immune

### Lasers vs. Bombs

- hitting a bomb ignites it
- the bomb then enters its fuse timer instead of exploding immediately

### Lasers vs. Other Lasers

- a laser emitter hit by another laser enters overheating
- about `1.5` seconds later it breaks and disappears
- continuous contact is not required once overheating has started

## Fan

### Basic Behavior

Fans also have one of four facing directions:

- up
- down
- left
- right

### Push Rules

Fans only affect a pig in the `Floating` state.

When the pig is floating:

- an adjacent fan that points toward the pig can push it
- one push moves the pig up to `2` tiles
- multiple adjacent fans can combine into a diagonal push

Fan movement happens automatically.

### Fans Hit by Lasers

- a fan struck by a laser starts overheating
- about `1.5` seconds later it breaks and disappears

## Mirrors `/` and `\`

Mirrors reflect lasers by `90` degrees.

### Slash Mirror `/`

- from up to left
- from left to up
- from down to right
- from right to down

### Backslash Mirror `\`

- from up to right
- from right to up
- from down to left
- from left to down

## Bomb

### Ignition

A bomb can be ignited by:

- a laser
- a torch

### Fuse

- the normal fuse lasts about `3` seconds

### Blast Area

An explosion affects:

- the bomb's own tile
- the `8` neighboring tiles

### Explosion Effects

When a bomb explodes:

- walls survive
- mirrors are destroyed
- laser emitters are marked and then destroyed shortly after
- fans are destroyed
- the bomb itself disappears
- pickup tools inside the blast are destroyed
- nearby bombs are not exploded instantly; they are lit with a short chain fuse

### Chain Reactions

Adjacent bombs are triggered with a shorter delay, so chain explosions feel staggered rather than perfectly simultaneous.

### Bombs vs. the Pig

- `Normal` dies
- `Wet` dies
- `Frozen` dies
- `Floating` is immune

## Torch

Torch has two uses.

### 1. Ignite a Bomb

How to use it:

- select `Torch`
- click a bomb

Result:

- the bomb starts its normal fuse immediately
- the torch is consumed

### 2. Thaw the Pig

If the pig is `Frozen`:

- use the torch on the pig itself
- frozen is removed
- the pig becomes `Wet`
- the torch is consumed

## Bucket

Bucket also has two uses.

### 1. Make the Pig Wet

If you use bucket on the pig while the pig is:

- `Normal`
- `Floating`

Result:

- the pig becomes `Wet`
- the bucket is consumed

This is especially useful when:

- you want one laser-safe hit
- you want to drop out of floating

### 2. Extinguish a Lit Bomb

If you use bucket on a bomb that is already ignited:

- the fuse is canceled
- the bomb stops being armed
- the bucket is consumed

Bucket does not affect an unlit bomb.

## Hammer

Hammer can change the pig's state and also destroy certain devices.

### 1. Remove Frozen

If the pig is `Frozen`:

- use hammer on the pig
- the pig becomes `Wet`
- the hammer is consumed

### 2. Remove Floating

If the pig is `Floating`:

- use hammer on the pig
- the pig becomes `Normal`
- the hammer is consumed

### 3. Break Devices

Hammer can destroy:

- `Laser`
- `Fan`
- mirror `/`
- mirror `\`

If the target is a bomb:

- hammer does not disarm it
- it detonates the bomb immediately

### 4. Smashing the Device Under a Floating Pig

If the pig is floating and is standing directly above a hammer-valid object:

- using hammer on the pig can affect that object
- a bomb under the pig explodes immediately
- a breakable device under the pig is destroyed

## Wrench

Wrenches rotate rotatable devices.

Two wrench types are implemented:

- clockwise
- counterclockwise

### Rotatable Targets

- `Laser`
- `Fan`
- mirrors `/` and `\`

### Rotation Results

- lasers cycle through four directions
- fans cycle through four directions
- mirrors switch between `/` and `\`

Each wrench is consumed after one use.

## Important Interaction Patterns

These rules matter a lot in puzzle solving:

- `Wet` is a one-hit laser buffer, not permanent protection
- heat plates usually create `Floating`, but wet pigs entering heat plates return to `Normal`
- `Floating` ignores both lasers and bomb explosions, but manual movement is disabled
- fans can continue moving a floating pig automatically
- lasers and fans both break after overheating from laser contact
- bombs are great for clearing space, but they also destroy pickup tools
- bucket can both save an armed bomb and change the pig's state
- hammer can either destroy devices or forcibly end frozen/floating

## A Good Way to Read a Puzzle

If a round looks complicated, this order usually helps:

1. identify a possible route to the target
2. figure out which laser paths must be redirected or removed
3. decide whether bombs are needed to open space
4. check whether heat plates, freeze plates, and fans are part of the solution
5. plan pickup timing so a full tool panel does not block an important tool

## Version Note

This guide describes the player-facing behavior currently implemented in the project. If new tools, states, or board rules are added later, this file should be updated as well.
