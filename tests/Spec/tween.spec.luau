--!strict
-- Tween functionality: all 7 Roblox Animatable types (including CFrame SLERP),
-- curves, delay, zero-duration, SetTarget interruption/retargeting, Pause/Resume,
-- Snap, Cancel, NaN/spike guards, and validation.

local Loader = require("../Harness/Loader")
local Gate = require("../Harness/Gate")
local finished = Gate.watchdog()
local roblox = require("@lune/roblox")

local Vector2 = roblox.Vector2
local Vector3 = roblox.Vector3
local UDim = roblox.UDim
local UDim2 = roblox.UDim2
local Color3 = roblox.Color3
local CFrame = roblox.CFrame

local function load(): any
	return Loader.new():require("src/init.luau")
end

local function approx(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-4)
end

-- 1. All 7 Animatable types interpolate cleanly and land on exact `to`.
do
	local Movere = load()

	-- number
	local lastNum = -1
	local numDone = 0
	local tNum = Movere.tween({
		from = 10,
		to = 30,
		duration = 1,
		onUpdate = function(v: number)
			lastNum = v
		end,
		onComplete = function()
			numDone += 1
		end,
	})
	assert(tNum:IsActive() and tNum:Get() == 10, "number initial state")
	Movere.step(0.5)
	assert(approx(lastNum, 20) and approx(tNum:Get(), 20), "number midpoint")
	assert(tNum:IsActive() and numDone == 0, "still active at midpoint")
	Movere.step(0.5)
	assert(lastNum == 30 and tNum:Get() == 30, "number exact end")
	assert(not tNum:IsActive() and numDone == 1, "number completed once")

	-- Vector2
	local lastV2 = Vector2.new(0, 0)
	local tV2 = Movere.tween({
		from = Vector2.new(0, 10),
		to = Vector2.new(20, -10),
		duration = 1,
		onUpdate = function(v)
			lastV2 = v
		end,
	})
	Movere.step(0.25)
	assert(approx(lastV2.X, 5) and approx(lastV2.Y, 5), "Vector2 quarter")
	Movere.step(1)
	assert(lastV2 == Vector2.new(20, -10) and not tV2:IsActive(), "Vector2 end")

	-- Vector3
	local lastV3 = Vector3.new(0, 0, 0)
	local tV3 = Movere.tween({
		from = Vector3.new(1, 2, 3),
		to = Vector3.new(5, 6, 7),
		duration = 1,
		onUpdate = function(v)
			lastV3 = v
		end,
	})
	Movere.step(0.5)
	assert(approx(lastV3.X, 3) and approx(lastV3.Y, 4) and approx(lastV3.Z, 5), "Vector3 mid")
	Movere.step(0.5)
	assert(lastV3 == Vector3.new(5, 6, 7) and not tV3:IsActive(), "Vector3 end")

	-- UDim
	local lastUD = UDim.new(0, 0)
	local tUD = Movere.tween({
		from = UDim.new(0, 10),
		to = UDim.new(1, 50),
		duration = 1,
		onUpdate = function(v)
			lastUD = v
		end,
	})
	Movere.step(0.5)
	assert(approx(lastUD.Scale, 0.5) and approx(lastUD.Offset, 30), "UDim mid")
	Movere.step(0.5)
	assert(lastUD == UDim.new(1, 50) and not tUD:IsActive(), "UDim end")

	-- UDim2
	local lastUD2 = UDim2.new(0, 0, 0, 0)
	local tUD2 = Movere.tween({
		from = UDim2.new(0, 0, 0.5, 10),
		to = UDim2.new(1, 100, 0.5, -10),
		duration = 1,
		onUpdate = function(v)
			lastUD2 = v
		end,
	})
	Movere.step(0.5)
	assert(
		approx(lastUD2.X.Scale, 0.5)
			and approx(lastUD2.X.Offset, 50)
			and approx(lastUD2.Y.Scale, 0.5)
			and approx(lastUD2.Y.Offset, 0),
		"UDim2 mid"
	)
	Movere.step(0.5)
	assert(lastUD2 == UDim2.new(1, 100, 0.5, -10) and not tUD2:IsActive(), "UDim2 end")

	-- Color3 (including overshoot clamping to [0, 1])
	local lastCol = Color3.new(0, 0, 0)
	local tCol = Movere.tween({
		from = Color3.new(0, 0.2, 1),
		to = Color3.new(1, 0.8, 0),
		duration = 1,
		curve = Movere.bezier(0.34, 1.56, 0.64, 1),
		onUpdate = function(v)
			lastCol = v
		end,
	})
	Movere.step(0.5)
	assert(lastCol.R >= 0 and lastCol.R <= 1 and lastCol.G >= 0 and lastCol.G <= 1 and lastCol.B >= 0 and lastCol.B <= 1, "Color3 clamped on overshoot")
	Movere.step(0.5)
	assert(lastCol == Color3.new(1, 0.8, 0) and not tCol:IsActive(), "Color3 end")

	-- CFrame (SLERP rotation via CFrame:Lerp)
	local fromCF = CFrame.new(0, 0, 0)
	local toCF = CFrame.new(10, 20, 30) * CFrame.Angles(0, math.pi / 2, 0)
	local lastCF = fromCF
	local tCF = Movere.tween({
		from = fromCF,
		to = toCF,
		duration = 1,
		onUpdate = function(v)
			lastCF = v
		end,
	})
	Movere.step(0.5)
	local expectedMid = fromCF:Lerp(toCF, 0.5)
	local lp = lastCF.Position
	local ep = expectedMid.Position
	assert(approx(lp.X, ep.X) and approx(lp.Y, ep.Y) and approx(lp.Z, ep.Z), "CFrame mid position")
	local lv = lastCF.LookVector
	local ev = expectedMid.LookVector
	assert(approx(lv.X, ev.X, 1e-3) and approx(lv.Y, ev.Y, 1e-3) and approx(lv.Z, ev.Z, 1e-3), "CFrame mid SLERP LookVector")
	-- Orthogonal unit basis check
	assert(approx(lv.Magnitude, 1, 1e-4), "CFrame SLERP preserves unit basis")
	Movere.step(0.5)
	assert(lastCF == toCF and not tCF:IsActive(), "CFrame exact end")
	assert(Movere.activeCount() == 0, "all tweens finished")
end

-- 2. Delay and zero-duration semantics.
do
	local Movere = load()
	local updates = 0
	local completed = 0
	local lastVal = 0

	-- Zero duration completes immediately on creation.
	local instant = Movere.tween({
		from = 0,
		to = 42,
		duration = 0,
		onUpdate = function(v)
			updates += 1
			lastVal = v
		end,
		onComplete = function()
			completed += 1
		end,
	})
	assert(not instant:IsActive() and instant:Get() == 42, "zero duration snaps immediately")
	assert(updates == 1 and lastVal == 42 and completed == 1, "zero duration callbacks ran once")

	-- Delayed tween does not update until delay elapses; leftover dt advances progress.
	updates = 0
	completed = 0
	lastVal = 0
	local delayed = Movere.tween({
		from = 0,
		to = 100,
		duration = 1,
		delay = 0.5,
		onUpdate = function(v)
			updates += 1
			lastVal = v
		end,
		onComplete = function()
			completed += 1
		end,
	})
	Movere.step(0.3)
	assert(updates == 0 and delayed:Get() == 0 and delayed:IsActive(), "still waiting in delay")
	Movere.step(0.4) -- 0.2 finishes delay, 0.2 enters tween
	assert(updates == 1 and approx(lastVal, 20), `expected 20 after delay remainder, got {lastVal}`)
	Movere.step(0.8)
	assert(lastVal == 100 and completed == 1 and not delayed:IsActive(), "delayed tween completed")

	-- Zero-duration with positive delay waits for delay then snaps & completes.
	updates = 0
	completed = 0
	local delayedInstant = Movere.tween({
		from = 0,
		to = 7,
		duration = 0,
		delay = 0.25,
		onUpdate = function(v)
			updates += 1
			lastVal = v
		end,
		onComplete = function()
			completed += 1
		end,
	})
	Movere.step(0.1)
	assert(updates == 0 and delayedInstant:IsActive(), "delayed zero-duration waits")
	Movere.step(0.2)
	assert(updates == 1 and lastVal == 7 and completed == 1 and not delayedInstant:IsActive(), "delayed zero-duration completes")
end

-- 3. Smooth interruption / retargeting with SetTarget, Pause/Resume, Snap, Cancel.
do
	local Movere = load()
	local values: { number } = {}
	local completions = 0
	local track = Movere.tween({
		from = 0,
		to = 100,
		duration = 1,
		curve = Movere.Curves.Linear,
		onUpdate = function(v)
			table.insert(values, v)
		end,
		onComplete = function()
			completions += 1
		end,
	})

	Movere.step(0.4)
	assert(approx(track:Get(), 40), "at 40 before retarget")

	-- Retarget mid-flight: starts from 40 toward 0 over 0.5s with EaseOut.
	track:SetTarget(0, 0.5, Movere.Curves.EaseOut)
	assert(track:IsActive(), "active after SetTarget")
	Movere.step(0.25)
	local expectedAlpha = Movere.Curves.EaseOut(0.5)
	assert(approx(track:Get(), 40 * (1 - expectedAlpha)), "retargeted interpolation starts seamlessly from 40")

	-- Pause and Resume
	local pausedVal = track:Get()
	track:Pause()
	assert(not track:IsActive(), "IsActive is false while paused")
	assert(Movere.activeCount() == 0, "paused track removed from scheduler")
	Movere.step(10)
	assert(track:Get() == pausedVal, "paused track does not advance")
	track:Resume()
	assert(track:IsActive(), "IsActive is true after Resume")
	Movere.step(0.25)
	assert(track:Get() == 0 and completions == 1 and not track:IsActive(), "resumed track finishes cleanly")

	-- Resume on completed track is a no-op
	track:Resume()
	assert(not track:IsActive(), "Resume on completed track is no-op")

	-- SetTarget restarts a completed track using preserved duration (0.5)
	track:SetTarget(50)
	assert(track:IsActive(), "SetTarget reactivates completed track")
	Movere.step(0.5)
	assert(track:Get() == 50 and completions == 2 and not track:IsActive(), "restarted track completes")

	-- Snap sets value immediately, calls onUpdate, does NOT call onComplete
	track:SetTarget(200, 1)
	local prevLen = #values
	track:Snap(77)
	assert(not track:IsActive() and track:Get() == 77, "Snap updates value and deactivates")
	assert(#values == prevLen + 1 and values[#values] == 77, "Snap calls onUpdate")
	assert(completions == 2, "Snap does not fire onComplete")

	-- Cancel stops without calling onUpdate or onComplete
	track:SetTarget(300, 1)
	Movere.step(0.1)
	local beforeCancel = track:Get()
	local lenBeforeCancel = #values
	track:Cancel()
	assert(not track:IsActive() and track:Get() == beforeCancel, "Cancel stops at current value")
	Movere.step(5)
	assert(#values == lenBeforeCancel and completions == 2, "Cancel emits no further callbacks")
end

-- 4. dt <= 0, NaN dt, huge dt spikes, and NaN-returning custom curve guard.
do
	local Movere = load()
	local lastVal = 0
	local track = Movere.tween({
		from = 0,
		to = 10,
		duration = 1,
		curve = function(_u)
			return 0 / 0
		end,
		onUpdate = function(v)
			lastVal = v
		end,
	})
	Movere.step(0)
	Movere.step(-1)
	Movere.step(0 / 0)
	assert(track:Get() == 0 and track:IsActive(), "non-positive/NaN dt ignored")
	Movere.step(0.5)
	assert(approx(lastVal, 5) and lastVal == lastVal, "NaN curve output safely falls back to linear u")
	Movere.step(math.huge)
	assert(lastVal == 10 and not track:IsActive(), "huge dt finishes cleanly at exact target")
end

-- 5. Argument validation errors.
do
	local Movere = load()
	local noop = function() end
	assert(not pcall(Movere.tween, "bad"), "options must be table")
	assert(not pcall(Movere.tween, { from = "a", to = "b", duration = 1, onUpdate = noop }), "unsupported type")
	assert(not pcall(Movere.tween, { from = 0, to = Vector2.new(1, 1), duration = 1, onUpdate = noop }), "mismatched types")
	assert(not pcall(Movere.tween, { from = 0 / 0, to = 1, duration = 1, onUpdate = noop }), "NaN from")
	assert(not pcall(Movere.tween, { from = 0, to = math.huge, duration = 1, onUpdate = noop }), "inf to")
	assert(not pcall(Movere.tween, { from = 0, to = 1, duration = -1, onUpdate = noop }), "negative duration")
	assert(not pcall(Movere.tween, { from = 0, to = 1, duration = 1, delay = -0.1, onUpdate = noop }), "negative delay")
	assert(not pcall(Movere.tween, { from = 0, to = 1, duration = 1, onUpdate = 123 }), "non-function onUpdate")

	local tr = Movere.tween({ from = 0, to = 1, duration = 1, onUpdate = noop })
	assert(not pcall(tr.SetTarget, tr, Vector2.new(1, 2)), "SetTarget type mismatch")
	assert(not pcall(tr.SetTarget, tr, 0 / 0), "SetTarget NaN")
	assert(not pcall(tr.Snap, tr, Vector3.new(0, 0, 0)), "Snap type mismatch")
	tr:Destroy()
end

-- Resuming under another policy rescales what is left and keeps the progress.
do
	local Movere = load()
	local group = Movere.group({ autoStep = false, reducedScale = 0.5 })
	local function noop() end
	local played = group:Tween({ from = 0, to = 10, duration = 2, onUpdate = noop })
	local waiting = group:Tween({ from = 0, to = 10, duration = 2, delay = 1.5, onUpdate = noop })
	group:Step(0.5)
	played:Pause()
	waiting:Pause()
	group:SetPolicy("Reduced")
	played:Resume()
	waiting:Resume()
	assert(played:Get() == 2.5, "resuming moves nothing")
	group:Step(0.5)
	assert(approx(played:Get(), 7.5) and waiting:Get() == 0, "the rest plays at the reduced duration")
	group:Step(0.5)
	assert(played:Get() == 10 and not played:IsActive() and approx(waiting:Get(), 5))
	group:Destroy()
end

finished()
print("tween spec passed")
