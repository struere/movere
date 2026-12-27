# Movere design

One dependency-free module, `src/init.luau`.

## Curves

A cubic-bezier curve gives x and y as polynomials of a parameter `u`, so easing
means solving `x(u) = t` first. `Movere.bezier` stores 11 samples of `x(u)`. Each
call picks the bracketing pair, starts from linear interpolation and refines with
Newton-Raphson. Where the slope is almost flat, or a step leaves the curve, it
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
| `bezier_standard` | 764 ns |
| `bezier_easeInOut` | 635 ns |
| `tween_number` | 1,236 ns |
| `tween_UDim2` | 2,992 ns |
| `tween_Color3` | 2,009 ns |
| `tween_CFrame_slerp` | 2,536 ns |
| `spring_number_critical` | 396 ns |
| `spring_UDim2_critical` | 1,539 ns |
| `spring_number_underdamped` | 846 ns |
