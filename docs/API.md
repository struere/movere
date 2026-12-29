# Movere API

- [Module](#module)
- [Tweens](#tweens)
- [Springs](#springs)
- [Groups](#groups)
- [Curves](#curves)
- [Motion policy](#motion-policy)
- [Stepping & callbacks](#stepping--callbacks)
- [Exported types](#exported-types)

## Module

| Member | Meaning |
| --- | --- |
| `Movere.VERSION` | Version string (e.g. `"0.1.2"`). |
| `Movere.tween(options)` | Starts a tween and returns its `Track`. |
| `Movere.spring(options)` | Starts a spring and returns its `SpringTrack`. |
| `Movere.group(options?)` | Creates a `Group` of tracks. |
| `Movere.bezier(x1, y1, x2, y2)` | Builds a cubic-bezier `Curve`. |
| `Movere.Curves` | Frozen table of preset curves. |
| `Movere.setPolicy(policy)` / `getPolicy()` | Global [motion policy](#motion-policy). |
| `Movere.setReducedScale(scale)` / `getReducedScale()` | Time scale of `"Reduced"`, 0 to 1. Default `0.5`. |
| `Movere.step(dt)` | Advances every automatically stepped track by `dt` seconds. |
| `Movere.activeCount()` | Number of automatically stepped tracks now moving. |

Animatable types: `number`, `Vector2`, `Vector3`, `UDim`, `UDim2`, `Color3` and
`CFrame`. Values must be finite. `from`, `to` and later targets must share one
type. Invalid options raise an error at the call.

## Tweens

### `Movere.tween(options): Track`

| Option | Meaning |
| --- | --- |
| `from`, `to` | Start and end values. |
| `duration` | Seconds, `>= 0`. Zero finishes at once, or as soon as `delay` ends. |
| `onUpdate` | Called with each new value. Not called with `from`. |
| `curve` | Easing function. Default `Movere.Curves.Linear`. |
| `delay` | Seconds to wait first. Default `0`. |
| `onComplete` | Called after the final `onUpdate`. Not called by `Cancel`, `Snap` or `Destroy`. |
| `policy` | Overrides the group and global [motion policy](#motion-policy). |

The last `onUpdate` receives `to` exactly. A tween with nothing to wait for
finishes inside `Movere.tween`, before the track is returned.

| Method | Meaning |
| --- | --- |
| `track:Get()` | Current value. `nil` after `Destroy`. |
| `track:SetTarget(to, duration?, curve?)` | Restarts from the current value towards `to`, with no delay. Omitted arguments keep their earlier setting. Restarts a finished track. |
| `track:Pause()` / `track:Resume()` | Stops and continues in place. |
| `track:Snap(value)` | Stops at `value` and calls `onUpdate` with it. |
| `track:Cancel()` | Stops at the current value. |
| `track:IsActive()` | Whether it is moving. |
| `track:Destroy()` | Stops for good and releases callbacks and values. Idempotent; later calls do nothing. |

## Springs

### `Movere.spring(options): SpringTrack`

| Option | Meaning |
| --- | --- |
| `from`, `to` | Start and target values. |
| `onUpdate` | Called with each new value. |
| `frequency` | Undamped oscillations per second. Default `4`. |
| `stiffness` | Alternative to `frequency` for a unit mass: `(2π · frequency)²`. Ignored if `frequency` is given. |
| `dampingRatio` | `1` (default) settles fastest without overshoot, below `1` bounces, above `1` is slower. `0` never settles. |
| `precision` | Distance from the target that counts as settled. Default `0.0001`. |
| `onComplete` | Called each time the spring settles. |
| `policy` | Overrides the group and global motion policy. |

`precision` is in the value's own units and applies to every component. A UDim2
offset or Vector2 in pixels rarely needs better than `0.01`, which settles
sooner. The spring lands on `to` exactly.

| Method | Meaning |
| --- | --- |
| `spring:Get()` | Current value. `nil` after `Destroy`. |
| `spring:SetTarget(to)` | Moves the target, keeping position and velocity. |
| `spring:Impulse(velocity)` | Adds velocity in units per second. For a CFrame spring, the position is linear velocity and the rotation is the turn added per second (up to half a turn). |
| `spring:Snap(value)` | Moves value and target to `value`, clears velocity and calls `onUpdate`. |
| `spring:Cancel()` | Stops at the current value and clears velocity. |
| `spring:IsActive()` | Whether it is moving. |
| `spring:Destroy()` | Stops for good and releases callbacks and values. Idempotent. |

## Groups

### `Movere.group(options?): Group`

| Option | Meaning |
| --- | --- |
| `policy` | Motion policy for its tracks. Default: the global policy. |
| `reducedScale` | Its own `"Reduced"` time scale. |
| `autoStep` | `false` leaves stepping to `group:Step(dt)`, for deterministic or paused time. Default `true`. |

| Method | Meaning |
| --- | --- |
| `group:Tween(options)` / `group:Spring(options)` | Same as the module functions, owned by the group. |
| `group:Step(dt)` | Advances the group's tracks. Meant for `autoStep = false`; otherwise it adds to the automatic step. |
| `group:SetPolicy(policy)` / `group:GetPolicy()` | Changes or reads its policy. |
| `group:CancelAll()` | Cancels every moving or paused track. |
| `group:Destroy()` | Destroys every moving or paused track. Tracks made afterwards come back already destroyed. |

A group lets go of a track once it finishes, so a long-lived group does not
accumulate them.

## Curves

`Movere.bezier(x1, y1, x2, y2)` matches CSS `cubic-bezier()`. `x1` and `x2` must
be within 0 to 1; `y1` and `y2` may leave that range to anticipate or overshoot.

| Preset | Control points |
| --- | --- |
| `Linear` | none |
| `EaseIn` | `0.42, 0, 1, 1` |
| `EaseOut` | `0, 0, 0.58, 1` |
| `EaseInOut` | `0.42, 0, 0.58, 1` |
| `Decelerate` | `0, 0, 0.2, 1` |
| `Accelerate` | `0.4, 0, 1, 1` |
| `Standard` | `0.2, 0, 0, 1` |

Any `(t: number) -> number` works as a curve. One that throws or returns a
non-number warns once, and the tween carries on linearly.

## Motion policy

| Policy | Tweens | Springs |
| --- | --- | --- |
| `"Full"` | As written. | As written. |
| `"Reduced"` | Duration and delay times the reduced scale. | Frequency divided by the reduced scale, and no overshoot. |
| `"Off"` | Finish at once. | Finish at once. |

A track's own `policy` wins, then its group's, then the global one. A track reads
its policy when created, on `SetTarget` and `Impulse`, and when resumed.

Switching a policy to `"Off"` also finishes the moving tracks that inherit it.
Changing the global policy does not reach into `autoStep = false` groups; call
`SetPolicy` on those.

## Stepping & callbacks

- Movere connects to `RunService.PreRender` on the client and
  `RunService.Heartbeat` on the server when the first track starts, and
  disconnects when the last one stops. Outside Roblox, call `Movere.step(dt)`.
- That connection belongs to the module. It keeps running when the script that
  started the first track is destroyed.
- A step of zero, a negative number or NaN is ignored.
- Callbacks may cancel, destroy, retarget or create tracks. A new track first
  moves on the next step.
- **Callbacks and curves must not yield.** Use `task.spawn` inside a callback
  that needs to wait.
- Errors in callbacks are warned with a traceback; the track and its siblings
  carry on.

## Exported types

`MotionPolicy`, `Curve`, `Animatable`, `TweenOptions<T>`, `SpringOptions<T>`,
`Track<T>`, `SpringTrack<T>`, `GroupOptions`, `Group`, `Curves`, `Movere`, and
the overloaded function types `TweenFn`, `SpringFn`, `GroupTweenFn` and
`GroupSpringFn`.
