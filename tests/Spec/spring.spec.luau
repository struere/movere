--!strict
-- Spring functionality: all 7 Animatable types (including CFrame shortest-arc
-- rotation), critically damped / underdamped / overdamped regimes, frequency vs
-- stiffness equivalence, velocity-preserving retargeting, Impulse, Snap, Cancel,
-- dt-spike stability (no explosion or NaN), and validation.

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

-- 1. Critically damped spring (default dampingRatio = 1): monotonic, no overshoot, exact settle.
do
	local Movere = load()
	local maxVal = 0
	local prev = 0
	local completed = 0
	local sp = Movere.spring({
		from = 0,
		to = 100,
		frequency = 4,
		dampingRatio = 1,
		precision = 1e-4,
		onUpdate = function(v: number)
			assert(v >= prev - 1e-9, `critically damped spring moved backwards: {v} < {prev}`)
			prev = v
			if v > maxVal then
				maxVal = v
			end
		end,
		onComplete = function()
			completed += 1
		end,
	})
	assert(sp:IsActive(), "spring starts active")
	local steps = 0
	while sp:IsActive() and steps < 500 do
		Movere.step(1 / 60)
		steps += 1
	end
	assert(not sp:IsActive(), "critically damped spring settled")
	assert(steps < 200, `expected quick settle, took {steps} steps`)
	assert(sp:Get() == 100, "exact target on settle")
	assert(maxVal <= 100 + 1e-9, `critically damped must not overshoot: max={maxVal}`)
	assert(completed == 1, "onComplete fired once")
end

-- 2. Underdamped spring overshoots target then settles cleanly.
do
	local Movere = load()
	local maxVal = 0
	local completed = 0
	local sp = Movere.spring({
		from = 0,
		to = 100,
		frequency = 3,
		dampingRatio = 0.35,
		onUpdate = function(v: number)
			if v > maxVal then
				maxVal = v
			end
		end,
		onComplete = function()
			completed += 1
		end,
	})
	local steps = 0
	while sp:IsActive() and steps < 600 do
		Movere.step(1 / 60)
		steps += 1
	end
	assert(not sp:IsActive(), "underdamped spring settled")
	assert(maxVal > 115, `expected clear overshoot for zeta=0.35, got max={maxVal}`)
	assert(sp:Get() == 100 and completed == 1, "underdamped settled at exact target")
end

-- 3. Overdamped spring decays monotonically slower than critical without overshoot.
do
	local Movere = load()
	local prev = 0
	local completed = 0
	local sp = Movere.spring({
		from = 0,
		to = 100,
		frequency = 3,
		dampingRatio = 2.0,
		onUpdate = function(v: number)
			assert(v >= prev - 1e-9 and v <= 100 + 1e-9, `overdamped monotonic bound violated: {v}`)
			prev = v
		end,
		onComplete = function()
			completed += 1
		end,
	})
	local steps = 0
	while sp:IsActive() and steps < 1000 do
		Movere.step(1 / 60)
		steps += 1
	end
	assert(not sp:IsActive() and sp:Get() == 100 and completed == 1, "overdamped spring settled cleanly")
end

-- 4. Frequency vs Stiffness equivalence: stiffness = (2*pi*frequency)^2.
do
	local Movere = load()
	local freq = 3.5
	local stiff = (2 * math.pi * freq) ^ 2
	local a = Movere.spring({ from = 0, to = 50, frequency = freq, dampingRatio = 0.8, onUpdate = function() end })
	local b = Movere.spring({ from = 0, to = 50, stiffness = stiff, dampingRatio = 0.8, onUpdate = function() end })
	for _ = 1, 20 do
		Movere.step(1 / 60)
		assert(approx(a:Get(), b:Get(), 1e-6), `frequency vs stiffness diverged: {a:Get()} vs {b:Get()}`)
	end
	a:Destroy()
	b:Destroy()
end

-- 5. Velocity-preserving retargeting (SetTarget) and Impulse.
do
	local Movere = load()
	local sp = Movere.spring({
		from = 0,
		to = 100,
		frequency = 2,
		dampingRatio = 1,
		onUpdate = function() end,
	})
	-- Build strong positive velocity moving toward 100.
	Movere.step(0.05)
	local posAtSwitch = sp:Get()
	assert(posAtSwitch > 0 and posAtSwitch < 60, "mid-flight before retarget")

	-- Immediately retarget back to 0: momentum must carry it briefly ABOVE posAtSwitch!
	sp:SetTarget(0)
	Movere.step(0.01)
	local posAfterSwitch = sp:Get()
	assert(posAfterSwitch > posAtSwitch, `velocity was not preserved on SetTarget: {posAfterSwitch} <= {posAtSwitch}`)

	-- Let it settle back to 0.
	local steps = 0
	while sp:IsActive() and steps < 600 do
		Movere.step(1 / 60)
		steps += 1
	end
	assert(not sp:IsActive() and sp:Get() == 0, "settled back to 0")

	-- Impulse wakes an idle spring at rest and returns smoothly to target.
	sp:Impulse(500)
	assert(sp:IsActive(), "Impulse activates idle spring")
	Movere.step(0.02)
	assert(sp:Get() > 3, `Impulse must displace spring, got {sp:Get()}`)
	steps = 0
	while sp:IsActive() and steps < 600 do
		Movere.step(1 / 60)
		steps += 1
	end
	assert(not sp:IsActive() and sp:Get() == 0, "post-impulse settled cleanly back to 0")
end

-- 6. All 7 Animatable types including CFrame shortest-arc rotation and Impulse.
do
	local Movere = load()
	local sV2 = Movere.spring({ from = Vector2.new(0, 0), to = Vector2.new(10, -20), frequency = 5, onUpdate = function() end })
	local sV3 = Movere.spring({ from = Vector3.new(0, 0, 0), to = Vector3.new(1, 2, 3), frequency = 5, onUpdate = function() end })
	local sUD = Movere.spring({ from = UDim.new(0, 0), to = UDim.new(0.5, 40), frequency = 5, onUpdate = function() end })
	local sUD2 = Movere.spring({ from = UDim2.new(0, 0, 0, 0), to = UDim2.new(1, -20, 0.5, 10), frequency = 5, onUpdate = function() end })
	local sCol = Movere.spring({
		from = Color3.new(0, 0, 0),
		to = Color3.new(1, 0.5, 0.25),
		frequency = 5,
		dampingRatio = 0.5,
		onUpdate = function(c)
			assert(c.R >= 0 and c.R <= 1 and c.G >= 0 and c.G <= 1 and c.B >= 0 and c.B <= 1, "Color3 spring output clamped")
		end,
	})

	local fromCF = CFrame.new(0, 0, 0)
	local toCF = CFrame.new(5, 10, -5) * CFrame.Angles(0, math.rad(150), 0)
	local cfSteps = 0
	local sCF = Movere.spring({
		from = fromCF,
		to = toCF,
		frequency = 4,
		dampingRatio = 1,
		onUpdate = function(cf)
			cfSteps += 1
			assert(approx(cf.LookVector.Magnitude, 1, 1e-4), "CFrame spring preserves unit rotation")
		end,
	})

	for _ = 1, 300 do
		Movere.step(1 / 60)
		if Movere.activeCount() == 0 then
			break
		end
	end
	assert(Movere.activeCount() == 0, "all 7-type springs settled")
	assert(sV2:Get() == Vector2.new(10, -20), "Vector2 spring settled")
	assert(sV3:Get() == Vector3.new(1, 2, 3), "Vector3 spring settled")
	assert(sUD:Get() == UDim.new(0.5, 40), "UDim spring settled")
	assert(sUD2:Get() == UDim2.new(1, -20, 0.5, 10), "UDim2 spring settled")
	assert(sCol:Get() == Color3.new(1, 0.5, 0.25), "Color3 spring settled")
	assert(sCF:Get() == toCF and cfSteps > 5, "CFrame spring settled smoothly")

	-- CFrame impulse wakes spring and settles back to toCF
	sCF:Impulse(CFrame.new(20, 0, 0) * CFrame.Angles(0, 1.5, 0))
	assert(sCF:IsActive(), "CFrame Impulse activates spring")
	Movere.step(0.02)
	assert((sCF:Get().Position - toCF.Position).Magnitude > 0.1, "CFrame Impulse displaces position")
	for _ = 1, 300 do
		Movere.step(1 / 60)
		if not sCF:IsActive() then
			break
		end
	end
	assert(not sCF:IsActive() and sCF:Get() == toCF, "CFrame post-impulse settled cleanly")
end

-- 7. dt-spike stability across all 3 damping regimes and CFrame (no explosion, no NaN).
do
	local Movere = load()
	local spikes = { 10, 1000, math.huge }
	local zetas = { 0.3, 1.0, 2.5 }
	for _, spike in spikes do
		for _, zeta in zetas do
			local done = 0
			local sp = Movere.spring({
				from = 0,
				to = 100,
				frequency = 4,
				dampingRatio = zeta,
				onUpdate = function(v: number)
					assert(v == v and math.abs(v) < 1e6, `spring exploded on dt={spike}, zeta={zeta}: {v}`)
				end,
				onComplete = function()
					done += 1
				end,
			})
			Movere.step(spike)
			assert(not sp:IsActive() and sp:Get() == 100 and done == 1, `spring failed to settle on dt={spike}, zeta={zeta}`)
		end

		-- Also verify CFrame spring survives huge dt spike cleanly.
		local targetCF = CFrame.new(1, 2, 3) * CFrame.Angles(0.5, 1.0, 0.25)
		local cfSp = Movere.spring({
			from = CFrame.new(),
			to = targetCF,
			frequency = 3,
			dampingRatio = 0.5,
			onUpdate = function(cf)
				local p = cf.Position
				assert(p.X == p.X and p.Y == p.Y and p.Z == p.Z, "CFrame NaN on spike")
			end,
		})
		Movere.step(spike)
		assert(not cfSp:IsActive() and cfSp:Get() == targetCF, `CFrame spring settled on dt={spike}`)
	end
end

-- 8. Snap, Cancel, and validation.
do
	local Movere = load()
	local updates = 0
	local completes = 0
	local sp = Movere.spring({
		from = 0,
		to = 100,
		onUpdate = function()
			updates += 1
		end,
		onComplete = function()
			completes += 1
		end,
	})
	Movere.step(0.05)
	local prevUpdates = updates
	sp:Snap(25)
	assert(not sp:IsActive() and sp:Get() == 25 and updates == prevUpdates + 1 and completes == 0, "Snap works without onComplete")

	sp:SetTarget(80)
	Movere.step(0.05)
	local frozen = sp:Get()
	local uBefore = updates
	sp:Cancel()
	assert(not sp:IsActive(), "Cancel deactivates")
	Movere.step(1)
	assert(sp:Get() == frozen and updates == uBefore and completes == 0, "Cancel stops updates")

	local noop = function() end
	assert(not pcall(Movere.spring, { from = 0, to = 1, frequency = 0, onUpdate = noop }), "frequency <= 0")
	assert(not pcall(Movere.spring, { from = 0, to = 1, stiffness = -10, onUpdate = noop }), "stiffness <= 0")
	assert(not pcall(Movere.spring, { from = 0, to = 1, dampingRatio = -0.1, onUpdate = noop }), "dampingRatio < 0")
	assert(not pcall(Movere.spring, { from = 0, to = 1, precision = 0, onUpdate = noop }), "precision <= 0")
	assert(not pcall(sp.Impulse, sp, Vector2.new(1, 1)), "Impulse type mismatch")
	assert(not pcall(sp.Impulse, sp, 0 / 0), "Impulse NaN")
	sp:Destroy()
end

-- A finite damping ratio whose square overflows still gives finite values.
for _, dampingRatio in { 1e8, 1e100, 1e154, 1e200, 1.7e308 } do
	for _, frequency in { 0.01, 4, 1e6 } do
		local Movere = load()
		local spring = Movere.spring({ from = 0, to = 1, dampingRatio = dampingRatio, frequency = frequency, onUpdate = function() end })
		for _, dt in { 1 / 60, 1, 1e6 } do
			Movere.step(dt)
			local value = spring:Get()
			assert(value >= 0 and value <= 1, `dampingRatio {dampingRatio}, frequency {frequency}: got {value}`)
		end
		spring:Snap(5)
		assert(spring:Get() == 5)
		spring:Destroy()
	end
end

-- An undamped spring never settles, even with a precision as large as its swing.
do
	local Movere = load()
	local completes = 0
	local spring = Movere.spring({
		from = 0,
		to = 1,
		frequency = 1,
		dampingRatio = 0,
		precision = 0.9,
		onUpdate = function() end,
		onComplete = function()
			completes += 1
		end,
	})
	for _ = 1, 100 do
		Movere.step(0.05)
	end
	assert(spring:IsActive() and completes == 0, "undamped spring settled")
	spring:Destroy()
end

-- Heavy damping still decays at the exact rate, omega / (2 * dampingRatio).
do
	local Movere = load()
	local spring = Movere.spring({ from = 1, to = 0, frequency = 1, dampingRatio = 1e9, onUpdate = function() end })
	Movere.step(1e9)
	assert(approx(spring:Get(), math.exp(-math.pi)), `heavily damped spring at {spring:Get()}`)
	spring:Destroy()
end

-- A finite frequency whose square overflows still gives finite values.
do
	local Movere = load()
	local spring = Movere.spring({ from = 0, to = 1, frequency = 1e155, onUpdate = function() end })
	for _ = 1, 3 do
		Movere.step(1e-155)
		assert(spring:Get() >= 0 and spring:Get() <= 1, `fast spring at {spring:Get()}`)
	end
	Movere.step(1 / 60)
	assert(spring:Get() == 1 and not spring:IsActive())
	spring:Destroy()
end

finished()
print("spring spec passed")
