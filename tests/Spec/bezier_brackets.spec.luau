--!strict
-- Every sample bracket of the solver. The first part checks accuracy on curves flat
-- enough that Newton-Raphson cannot always recover from the wrong bracket. The second
-- compares exact results with a plain linear search, so any wrong bracket shows.
local Loader = require("../Harness/Loader")
local Movere = Loader.new():require("src/init.luau")

local function cubicAt(p1: number, p2: number, u: number): number
	local inv = 1 - u
	return 3 * inv * inv * u * p1 + 3 * inv * u * u * p2 + u * u * u
end

for _, x1 in { 0, 1 } do
	for _, x2 in { 0, 1 } do
		local curve = Movere.bezier(x1, 0, x2, 1)
		for i = 1, 999 do
			local u = i / 1000
			-- With x1 = 1 and x2 = 0, x(u) is level at u = 0.5 and y is ill-conditioned there.
			if not (x1 == 1 and x2 == 0 and math.abs(u - 0.5) < 0.05) then
				local x = cubicAt(x1, x2, u)
				local got, expected = curve(x), cubicAt(0, 1, u)
				-- Where x(u) is level at an end, x stops at the solver's 1e-7 before u does.
				assert(
					math.abs(got - expected) <= 2e-4 or x < 1e-4 or x > 1 - 1e-4,
					`bezier({x1}, 0, {x2}, 1) at u={u}: expected {expected}, got {got}`
				)
			end
		end
	end
end

-- The same solver with a linear search for the bracket. Returns the curve and its samples.
local function reference(x1: number, y1: number, x2: number, y2: number): ((number) -> number, { number })
	local cx = 3 * x1
	local bx = 3 * (x2 - x1) - cx
	local ax = 1 - cx - bx
	local cy = 3 * y1
	local by = 3 * (y2 - y1) - cy
	local ay = 1 - cy - by
	local function xAt(u: number): number
		return ((ax * u + bx) * u + cx) * u
	end

	local step = 1 / 10
	local samples = { 0 }
	for i = 2, 10 do
		samples[i] = xAt((i - 1) * step)
	end
	samples[11] = 1

	return function(x: number): number
		local index = 1
		while index < 10 and samples[index + 1] <= x do
			index += 1
		end
		local lo, hi = (index - 1) * step, index * step
		local span = samples[index + 1] - samples[index]
		local u = if span > 1e-12 then lo + ((x - samples[index]) / span) * step else lo

		local solved = false
		for _ = 1, 8 do
			local err = xAt(u) - x
			if math.abs(err) <= 1e-7 then
				solved = true
				break
			end
			local slope = (3 * ax * u + 2 * bx) * u + cx
			local nextU = u - err / slope
			if slope < 1e-6 or nextU < 0 or nextU > 1 then
				break
			end
			u = nextU
		end
		if not solved then
			for _ = 1, 24 do
				local mid = 0.5 * (lo + hi)
				local err = xAt(mid) - x
				if math.abs(err) <= 1e-7 or hi - lo <= 1e-7 then
					u = mid
					break
				end
				if err < 0 then
					lo = mid
				else
					hi = mid
				end
				u = 0.5 * (lo + hi)
			end
		end
		return ((ay * u + by) * u + cy) * u
	end, samples
end

for _, points in {
	{ 0.42, 0, 1, 1 },
	{ 0, 0, 0.58, 1 },
	{ 0.42, 0, 0.58, 1 },
	{ 0.2, 0, 0, 1 },
	{ 0.9, 0.1, 0.1, 0.9 },
	{ 0.1, 0.9, 0.9, 0.1 },
	{ 1, 0, 0, 1 },
	{ 0.3, -0.5, 0.7, 1.5 },
} do
	local x1, y1, x2, y2 = table.unpack(points)
	local curve = Movere.bezier(x1, y1, x2, y2)
	local expected, samples = reference(x1, y1, x2, y2)
	for index = 1, 10 do
		local low, high = samples[index], samples[index + 1]
		for part = 0, 20 do
			local x = low + (high - low) * part / 20
			if x > 0 and x < 1 then
				local got, want = curve(x), expected(x)
				assert(got == want, `bezier({table.concat(points, ", ")}) in bracket {index} at x={x}: expected {want}, got {got}`)
			end
		end
	end
end

print("bezier brackets spec passed")
