# Changelog

All notable changes to Movere are documented here.

## 0.1.0 - 26 December 2026

Initial release of Movere, part of [Struere](https://github.com/struere).

### Highlights
- **Tweens:** `Movere.tween` with delay, custom curves and interruption through `SetTarget`, plus `Pause`, `Resume`, `Snap` and `Cancel`.
- **Curves:** `Movere.bezier` (Newton-Raphson with a bisection fallback) and seven presets in `Movere.Curves`.
- **Springs:** `Movere.spring` solves the damped oscillator exactly for under-, critically and overdamped springs, and keeps velocity across `SetTarget` and `Impulse`.
- **Types:** `number`, `Vector2`, `Vector3`, `UDim`, `UDim2`, `Color3` and `CFrame`, inferred from `from`.
- **Groups and motion policy:** `Movere.group` for shared lifetime and manual stepping; `Full`, `Reduced` and `Off` policies globally, per group or per track.
- **Scheduler:** one shared `PreRender`/`Heartbeat` connection that disconnects when idle, safe against changes made from callbacks, with errors in callbacks and custom curves isolated.
