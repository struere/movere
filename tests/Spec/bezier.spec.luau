--!strict
-- Cubic-bezier curve solver and built-in presets: exact endpoints, clamping,
-- monotonicity, parametric inversion accuracy, flat-slope bisection fallback,
-- overshoot/anticipation curves, and argument validation.

local Loader = require("../Harness/Loader")
local Gate = require("../Harness/Gate")
local finished = Gate.watchdog()

local Movere = Loader.new():require("src/init.luau")

local function approx(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-5)
end

-- Exact parametric cubic bezier B(u) with P0 = 0, P3 = 1.
local function cubicAt(p1: number, p2: number, u: number): number
	local inv = 1 - u
	return 3 * inv * inv * u * p1 + 3 * inv * u * u * p2 + u * u * u
end

-- 1. Built-in Curves table exists, is frozen, and has all 7 required presets.
do
	local names = { "Linear", "EaseIn", "EaseOut", "EaseInOut", "Decelerate", "Accelerate", "Standard" }
	assert(table.isfrozen(Movere.Curves), "Movere.Curves must be frozen")
	for _, name in names do
		local curve = Movere.Curves[name]
		assert(type(curve) == "function", `Movere.Curves.{name} must be a function`)
		assert(curve(0) == 0, `{name}(0) must be exact 0`)
		assert(curve(1) == 1, `{name}(1) must be exact 1`)
		assert(curve(-0.5) == 0, `{name}(-0.5) must clamp to 0`)
		assert(curve(1.5) == 1, `{name}(1.5) must clamp to 1`)
		assert(curve(0 / 0) == 0, `{name}(NaN) must guard to 0`)

		-- All built-in presets have y1, y2 in [0, 1], so they must be monotonically non-decreasing.
		local prev = 0
		for i = 1, 200 do
			local x = i / 200
			local y = curve(x)
			assert(y >= prev - 1e-7, `{name} non-monotonic at x={x}: {y} < {prev}`)
			assert(y >= 0 and y <= 1, `{name} out of [0, 1] at x={x}: {y}`)
			prev = y
		end
	end
end

-- 2. Linear fast path.
do
	local lin = Movere.Curves.Linear
	local customLin = Movere.bezier(0.25, 0.25, 0.75, 0.75)
	assert(customLin == lin, "diagonal bezier returns Linear fast path")
	for i = 0, 20 do
		local x = i / 20
		assert(lin(x) == x, `Linear({x}) must be exact identity`)
	end
end

-- 3. Parametric accuracy check against exact (Bx(u), By(u)) across diverse curves.
do
	local cases = {
		{ 0.42, 0, 1, 1 },
		{ 0, 0, 0.58, 1 },
		{ 0.42, 0, 0.58, 1 },
		{ 0.2, 0, 0, 1 },
		{ 0.1, 0.9, 0.9, 0.1 },
		-- Extreme zero-slope curves that exercise the bisection fallback:
		{ 0, 0, 0, 1 },
		{ 1, 0, 1, 1 },
		{ 0, 1, 1, 0 },
		-- Overshoot & anticipation curves:
		{ 0.34, 1.56, 0.64, 1 },
		{ 0.36, -0.5, 0.66, 1.5 },
	}
	for idx, cp in cases do
		local x1, y1, x2, y2 = cp[1], cp[2], cp[3], cp[4]
		local curve = Movere.bezier(x1, y1, x2, y2)
		assert(curve(0) == 0, `case {idx}: curve(0) == 0`)
		assert(curve(1) == 1, `case {idx}: curve(1) == 1`)
		for i = 1, 99 do
			local u = i / 100
			local x = cubicAt(x1, x2, u)
			local expectedY = cubicAt(y1, y2, u)
			local gotY = curve(x)
			assert(
				approx(gotY, expectedY, 1e-4),
				`case {idx} at u={u} (x={x}): expected y={expectedY}, got {gotY}`
			)
		end
	end
end

-- 4. Overshoot and anticipation actually leave [0, 1] in the interior.
do
	local backOut = Movere.bezier(0.34, 1.56, 0.64, 1)
	assert(backOut(0.5) > 1, "overshoot curve exceeds 1 in interior")
	local backIn = Movere.bezier(0.36, -0.5, 0.66, 0)
	assert(backIn(0.3) < 0, "anticipation curve dips below 0 in interior")
end

-- 5. Argument validation.
do
	assert(not pcall(Movere.bezier, -0.01, 0, 1, 1), "x1 < 0 must error")
	assert(not pcall(Movere.bezier, 1.01, 0, 1, 1), "x1 > 1 must error")
	assert(not pcall(Movere.bezier, 0, 0, -0.01, 1), "x2 < 0 must error")
	assert(not pcall(Movere.bezier, 0, 0, 1.01, 1), "x2 > 1 must error")
	assert(not pcall(Movere.bezier, 0 / 0, 0, 1, 1), "NaN x1 must error")
	assert(not pcall(Movere.bezier, 0, 0 / 0, 1, 1), "NaN y1 must error")
	assert(not pcall(Movere.bezier, 0, 0, 1, math.huge), "inf y2 must error")
	assert(not pcall(Movere.bezier, "0" :: any, 0, 1, 1), "non-number must error")
end

finished()
print("bezier spec passed")
