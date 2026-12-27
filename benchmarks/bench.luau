--!strict
-- Microbenchmark suite for Movere:
--   1. Cubic-bezier evaluation (100k samples on Standard & EaseInOut)
--   2. 100 active number tweens stepped for 600 frames (60,000 track-steps)
--   3. 100 active UDim2 tweens stepped for 600 frames (60,000 track-steps)
--   4. 100 active Color3 tweens stepped for 600 frames (60,000 track-steps)
--   5. 100 active CFrame tweens (SLERP) stepped for 600 frames (60,000 track-steps)
--   6. 100 active critically-damped number springs stepped for 600 frames (60,000 track-steps)
--   7. 100 active critically-damped UDim2 springs stepped for 600 frames (60,000 track-steps)
--   8. 100 active underdamped number springs stepped for 600 frames (60,000 track-steps)
--
-- Usage:
--   lune run benchmarks/bench.luau
--   powershell -NoProfile -ExecutionPolicy Bypass -File benchmarks/pinned.ps1 lune run benchmarks/bench.luau --rounds 11

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local mode = "interpreted"
local rounds = 7
local warmup = 2

do
	local args = process.args
	local i = 1
	while i <= #args do
		local a = args[i]
		if a == "--mode" then
			i += 1
			mode = args[i]
		elseif a == "--rounds" then
			i += 1
			rounds = assert(tonumber(args[i]), "bad --rounds")
		elseif a == "--warmup" then
			i += 1
			warmup = assert(tonumber(args[i]), "bad --warmup")
		else
			error(`unknown arg: {a}`)
		end
		i += 1
	end
end

local isNative = mode == "native"
assert(mode == "interpreted" or mode == "native", `--mode must be interpreted or native, got {mode}`)

local function loadMovere(native: boolean): any
	local source = fs.readFile("src/init.luau")
	local body = string.gsub(source, "^%s*(%-%-![^\n]*\n)+", "")
	local header = if native then "--!native\n--!optimize 2\n" else "--!optimize 2\n"
	local env: { [string]: any } = {}
	for key, value in roblox :: any do
		env[key] = value
	end
	env.warn = function() end
	local chunk = luau.load(header .. body, { debugName = "src/init.luau", codegenEnabled = native, environment = env })
	return (chunk :: any)()
end

local Movere = loadMovere(isNative)
local UDim2 = roblox.UDim2
local Color3 = roblox.Color3
local CFrame = roblox.CFrame

local DT = 1 / 60
local FRAMES = 600
local COUNT = 100

local sink = 0
local function numSink(v: number)
	sink += v
end
local function udim2Sink(v: any)
	sink += v.X.Offset
end
local function color3Sink(v: any)
	sink += v.R
end
local function cframeSink(v: any)
	sink += v.Position.X
end

type Case = {
	name: string,
	ops: number,
	run: () -> (),
}

local standardCurve = Movere.Curves.Standard
local easeInOutCurve = Movere.Curves.EaseInOut

local cases: { Case } = {
	{
		name = "bezier_standard (100k evals)",
		ops = 100000,
		run = function()
			local acc = 0
			for i = 1, 100000 do
				acc += standardCurve((i % 1000) * 0.001)
			end
			sink += acc
		end,
	},
	{
		name = "bezier_easeInOut (100k evals)",
		ops = 100000,
		run = function()
			local acc = 0
			for i = 1, 100000 do
				acc += easeInOutCurve((i % 1000) * 0.001)
			end
			sink += acc
		end,
	},
	{
		name = "tween_number (100 x 600 frames)",
		ops = COUNT * FRAMES,
		run = function()
			local grp = Movere.group({ autoStep = false })
			for i = 1, COUNT do
				grp:Tween({
					from = 0,
					to = 100 + i,
					duration = 20,
					curve = standardCurve,
					onUpdate = numSink,
				})
			end
			for _ = 1, FRAMES do
				grp:Step(DT)
			end
			grp:Destroy()
		end,
	},
	{
		name = "tween_UDim2 (100 x 600 frames)",
		ops = COUNT * FRAMES,
		run = function()
			local grp = Movere.group({ autoStep = false })
			local fromU = UDim2.new(0, 0, 0, 0)
			local toU = UDim2.new(1, 200, 0.5, -100)
			for _ = 1, COUNT do
				grp:Tween({
					from = fromU,
					to = toU,
					duration = 20,
					curve = standardCurve,
					onUpdate = udim2Sink,
				})
			end
			for _ = 1, FRAMES do
				grp:Step(DT)
			end
			grp:Destroy()
		end,
	},
	{
		name = "tween_Color3 (100 x 600 frames)",
		ops = COUNT * FRAMES,
		run = function()
			local grp = Movere.group({ autoStep = false })
			local fromC = Color3.new(0.1, 0.2, 0.3)
			local toC = Color3.new(0.9, 0.6, 0.2)
			for _ = 1, COUNT do
				grp:Tween({
					from = fromC,
					to = toC,
					duration = 20,
					curve = standardCurve,
					onUpdate = color3Sink,
				})
			end
			for _ = 1, FRAMES do
				grp:Step(DT)
			end
			grp:Destroy()
		end,
	},
	{
		name = "tween_CFrame_slerp (100 x 600 frames)",
		ops = COUNT * FRAMES,
		run = function()
			local grp = Movere.group({ autoStep = false })
			local fromCF = CFrame.new(0, 0, 0)
			local toCF = CFrame.new(10, 5, -8) * CFrame.Angles(0.3, 1.2, 0.1)
			for _ = 1, COUNT do
				grp:Tween({
					from = fromCF,
					to = toCF,
					duration = 20,
					curve = standardCurve,
					onUpdate = cframeSink,
				})
			end
			for _ = 1, FRAMES do
				grp:Step(DT)
			end
			grp:Destroy()
		end,
	},
	{
		name = "spring_number_critical (100 x 600 frames)",
		ops = COUNT * FRAMES,
		run = function()
			local grp = Movere.group({ autoStep = false })
			local tracks = table.create(COUNT)
			for i = 1, COUNT do
				tracks[i] = grp:Spring({
					from = 0,
					to = 100 + i,
					frequency = 3,
					dampingRatio = 1,
					precision = 1e-6,
					onUpdate = numSink,
				})
			end
			for f = 1, FRAMES do
				if f % 120 == 0 then
					local target = if (f // 120) % 2 == 0 then 100 else 0
					for i = 1, COUNT do
						tracks[i]:SetTarget(target + i)
					end
				end
				grp:Step(DT)
			end
			grp:Destroy()
		end,
	},
	{
		name = "spring_UDim2_critical (100 x 600 frames)",
		ops = COUNT * FRAMES,
		run = function()
			local grp = Movere.group({ autoStep = false })
			local fromU = UDim2.new(0, 0, 0, 0)
			local toU = UDim2.new(1, 200, 0.5, -100)
			local tracks = table.create(COUNT)
			for i = 1, COUNT do
				tracks[i] = grp:Spring({
					from = fromU,
					to = toU,
					frequency = 3,
					dampingRatio = 1,
					precision = 1e-6,
					onUpdate = udim2Sink,
				})
			end
			for f = 1, FRAMES do
				if f % 120 == 0 then
					local target = if (f // 120) % 2 == 0 then toU else fromU
					for i = 1, COUNT do
						tracks[i]:SetTarget(target)
					end
				end
				grp:Step(DT)
			end
			grp:Destroy()
		end,
	},
	{
		name = "spring_number_underdamped (100 x 600 frames)",
		ops = COUNT * FRAMES,
		run = function()
			local grp = Movere.group({ autoStep = false })
			local tracks = table.create(COUNT)
			for i = 1, COUNT do
				tracks[i] = grp:Spring({
					from = 0,
					to = 100 + i,
					frequency = 3,
					dampingRatio = 0.5,
					precision = 1e-6,
					onUpdate = numSink,
				})
			end
			for f = 1, FRAMES do
				if f % 120 == 0 then
					local target = if (f // 120) % 2 == 0 then 100 else 0
					for i = 1, COUNT do
						tracks[i]:SetTarget(target + i)
					end
				end
				grp:Step(DT)
			end
			grp:Destroy()
		end,
	},
}

local function median(values: { number }): number
	table.sort(values)
	local mid = #values // 2
	if #values % 2 == 1 then
		return values[mid + 1]
	end
	return 0.5 * (values[mid] + values[mid + 1])
end

print(`Movere benchmark (mode={mode}, rounds={rounds}, warmup={warmup})`)
print(string.format("%-44s %10s %12s", "Benchmark", "Median ms", "ns / op"))
print(string.rep("-", 68))

for _, c in cases do
	for _ = 1, warmup do
		c.run()
	end
	local times = table.create(rounds)
	for r = 1, rounds do
		local t0 = os.clock()
		c.run()
		times[r] = (os.clock() - t0) * 1000
	end
	local medMs = median(times)
	local nsPerOp = (medMs * 1e6) / c.ops
	print(string.format("%-44s %10.3f %12.1f", c.name, medMs, nsPerOp))
end

assert(sink == sink, "benchmark produced NaN")
