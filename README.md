# Movere

*Movere*, Latin "to move". Fast, strictly typed cubic-bezier tweens and
velocity-preserving springs for Roblox and Luau, with no `Tween` or
`NumberValue` instances.

Part of [Struere](https://github.com/struere), built to pair cleanly with
[Purgare](https://github.com/struere/purgare).

Release: [v0.1.2](https://github.com/struere/movere/releases/tag/v0.1.2) · [Documentation & live demo](https://struere.github.io/movere/)

## Quick start

### Tweens

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Movere = require(ReplicatedStorage.Movere)

local fade = Movere.tween({
	from = 1,
	to = 0,
	duration = 0.25,
	curve = Movere.Curves.Decelerate,
	onUpdate = function(value)
		panel.BackgroundTransparency = value
	end,
	onComplete = function()
		print("shown")
	end,
})

-- Interrupt at any time: continues from the current value, never jumps.
fade:SetTarget(1, 0.15, Movere.bezier(0.4, 0, 1, 1))
```

### Springs

```lua
local position = Movere.spring({
	from = panel.Position,
	to = panel.Position,
	frequency = 5, -- oscillations per second
	dampingRatio = 1, -- 1 settles without overshoot; below 1 bounces
	precision = 0.01,
	onUpdate = function(value)
		panel.Position = value
	end,
})

-- Retargeting keeps the current velocity.
position:SetTarget(UDim2.fromScale(0.5, 0.5))
```

### Groups & reduced motion

```lua
local Purgare = require(ReplicatedStorage.Purgare)
local cleaner = Purgare.new()

-- Destroying the group destroys every track in it.
local motion = cleaner:Add(Movere.group())
motion:Tween({
	from = Color3.new(),
	to = Color3.new(1, 1, 1),
	duration = 0.4,
	onUpdate = function(value)
		panel.BackgroundColor3 = value
	end,
})

local GuiService = game:GetService("GuiService")
-- "Full", "Reduced" (shorter, no bounce) or "Off" (jump straight to the target).
Movere.setPolicy(if GuiService.ReducedMotionEnabled then "Reduced" else "Full")
```

## Why Movere

- **No instances.** Tracks are plain tables stepped by one shared
  `RunService.PreRender` connection (`Heartbeat` on the server), which
  disconnects when nothing is moving.
- **Interruptible.** `SetTarget` continues from the current value, and springs
  keep their velocity too.
- **Stable on lag spikes.** Springs use the exact solution of the damped
  oscillator, so a long frame cannot make one explode.
- **Seven value types.** `number`, `Vector2`, `Vector3`, `UDim`, `UDim2`,
  `Color3` and `CFrame`. CFrame springs rotate along the shortest arc.
- **Motion policy built in.** Honor reduced motion globally, per group or per
  track.
- **Safe to change mid-step.** Callbacks may cancel, destroy, retarget or create
  tracks. An error in a callback or custom curve is warned with a traceback and
  never stalls other tracks.
- **Strictly typed.** `from` alone fixes the track's type, so `Get`,
  `SetTarget` and `onUpdate` are all checked.

## Install

Download `Movere.rbxm` from [the latest release](https://github.com/struere/movere/releases/latest),
or build it yourself with the tools pinned in `rokit.toml`:

```sh
rokit install
lune run tools/verify.luau   # checks everything, then writes both models to build/
```

This produces:
- `build/Movere.rbxm`: minified, with `--!native` and the Luau types kept.
- `build/Movere-source.rbxm`: readable source.

Put it in `ReplicatedStorage` (or anywhere both sides can require it) under the
name `Movere`.

## Documentation

- [docs/API.md](docs/API.md) — every function, method, guarantee and exported type.
- [docs/DESIGN.md](docs/DESIGN.md) — curve solver, spring maths, scheduler and benchmarks.
- [CHANGELOG.md](CHANGELOG.md) — release history.

## Development

The tools are pinned in `rokit.toml` (`rokit install`). Run the same release
gate CI runs:

```sh
lune run tools/verify.luau
```

### Benchmarks

Pinned to performance cores on Windows:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File benchmarks/pinned.ps1 lune run benchmarks/bench.luau --mode interpreted --rounds 11
```

### Documentation site

Built with Astro Starlight from the Markdown docs in this repository:

```sh
cd tools/site
npm ci
npm run dev      # live preview
npm run build    # sync docs, build, check links
```

## Licence

MIT. See [LICENSE](LICENSE).
