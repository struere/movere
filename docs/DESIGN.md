# Movere design

One dependency-free module, `src/init.luau`.

## Curves

A cubic-bezier curve gives x and y as polynomials of a parameter `u`, so easing
means solving `x(u) = t` first. `Movere.bezier` stores 11 samples of `x(u)`. Each
call picks the bracketing pair, starts from linear interpolation and refines with
Newton-Raphson. The pair is found with a fixed decision tree. Where the slope is almost flat, or a step leaves the curve, it
bisects within the bracket instead. That always converges, because `x(u)` never
decreases while `x1` and `x2` are within 0 to 1.

## Springs

Springs are solved, not simulated. For a damped oscillator with offset `d` from
the target and velocity `v`, the state after `dt` is a 2×2 linear map:

```
d' = c11·d + c12·v
v' = c21·d + c22·v
```

The coefficients come from the under-, critically or overdamped solution. They
depend only on the spring and `dt`, so one set serves every component of a `UDim2`
or `CFrame`, and no frame time can make a spring gain energy. An undamped spring
(`dampingRatio = 0`) never decays, so its step is capped at 0.1 seconds.

A CFrame spring moves position as above, and rotation as a rotation vector along
the shortest arc from the target to the current orientation, held as a quaternion.

A spring settles when every component is within `precision` of the target and
slower than `precision · ω`. It is then set to the target exactly.

## Scheduler

- Moving tracks sit in one packed array. Each stores its own index, so removal is
  a constant-time swap with the last entry.
- A step works from a snapshot, so callbacks can add and remove tracks freely.
  Tracks removed during the step are skipped, and each track records the step it
  started in so it does not move twice.
- `_version` changes on every public mutation. `onComplete` runs only if the final
  `onUpdate` left the track alone.
- The RunService connection exists only while a track is moving. It is made on a
  thread created when the module loads. Roblox drops a script's connections when
  the script is destroyed, and this one serves every script.

## Errors

`onUpdate` and `onComplete` run under `xpcall`. Curves built by Movere cannot
throw and are called directly. Any other curve is protected too, since an error
there would otherwise abort the shared step and stop every later track.

`Destroy` drops callbacks, curve, values and group. The specs check with weak
tables that nothing they captured stays alive.

### Release verification

Public entry points raise their validation errors directly so optimized Luau
reports the caller's line. The specs check the line and message through module,
group, and track entry points on raw and minified source, in both execution modes.

The step snapshot is reused only by the outermost step. Tests exercise a nested
group step while a global update is suspended, then verify that the remaining
updates run in order and that completed snapshots release track references.

Benchmarks inject Roblox constructors as locals. Lune disables code generation
when the loader sets a custom environment. The release gate compares the
interpreted and native bezier solver on both the raw and minified module.

### Rejected experiments

Measured against the previous solver and stepper under Lune `0.10.4`:

- Reading the bracket samples into locals before searching: within 3%.
- Binary-searching the samples in a loop: 16% to 26% slower as native code.
- Holding spring track fields in locals while stepping: within 3% of the current
  code natively, and no consistent difference interpreted.

## Types

`Movere.tween` is typed as one overload per animatable type. With a single generic
signature, `Get` on an inferred `Vector2` spring returned a type that could be
assigned to anything, so mistakes went unreported.

## Benchmarks

Measured with [benchmarks/bench.luau](../benchmarks/bench.luau) under Lune
`0.10.4` (interpreted, pinned to performance cores, median of 11 rounds). Curve rows are one
evaluation. The rest advance 100 tracks for 600 frames and divide by all 60,000
track-frames; springs that settle earlier stop costing anything, which lowers
their average:

| Benchmark | Per operation |
| --- | ---: |
| `bezier_standard` | 452 ns |
| `bezier_easeInOut` | 397 ns |
| `tween_number` | 827 ns |
| `tween_UDim2` | 2,252 ns |
| `tween_Color3` | 1,455 ns |
| `tween_CFrame_slerp` | 1,886 ns |
| `spring_number_critical` | 266 ns |
| `spring_UDim2_critical` | 1,143 ns |
| `spring_number_underdamped` | 509 ns |
