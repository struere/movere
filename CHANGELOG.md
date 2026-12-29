# Changelog

All notable changes to Movere are documented here.

## 0.1.2 - 29 December 2026

- Curve evaluation is about 20% faster, interpreted and native, with bit-identical results (Lune timings).
- Fixed `SetTarget` keeping the new duration when it rejected the new curve.
- Fixed springs producing NaN when `dampingRatio` was above about `1e154`.
- Report validation errors at the calling code's line in optimized interpreted and native builds.
- Exercise yielded steps, nested step snapshots, callback retargeting, and snapshot cleanup in release specs.
- Use actual native execution in benchmarks and check the native bezier solver in both release builds.

## 0.1.1 - 26 December 2026

- Fixed animations stopping everywhere, for good, when the script that started the first one was destroyed. The shared frame connection now belongs to the module.

## 0.1.0 - 26 December 2026

Initial release of Movere, part of [Struere](https://github.com/struere).

### Highlights
- **Tweens:** `Movere.tween` with delay, custom curves and interruption through `SetTarget`, plus `Pause`, `Resume`, `Snap` and `Cancel`.
- **Curves:** `Movere.bezier` (Newton-Raphson with a bisection fallback) and seven presets in `Movere.Curves`.
- **Springs:** `Movere.spring` solves the damped oscillator exactly for under-, critically and overdamped springs, and keeps velocity across `SetTarget` and `Impulse`.
- **Types:** `number`, `Vector2`, `Vector3`, `UDim`, `UDim2`, `Color3` and `CFrame`, inferred from `from`.
- **Groups and motion policy:** `Movere.group` for shared lifetime and manual stepping; `Full`, `Reduced` and `Off` policies globally, per group or per track.
- **Scheduler:** one shared `PreRender`/`Heartbeat` connection that disconnects when idle, safe against changes made from callbacks, with errors in callbacks and custom curves isolated.
