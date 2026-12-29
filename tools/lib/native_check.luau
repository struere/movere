
--!strict
-- A kernel can outgrow the compiler's limits and silently run in the VM.
local loadModule = require("./benchmark_module")
local NAME = "cubic bezier"
local MINIMUM_SPEEDUP = 3

local function workload(library: any): () -> number
	local curves: { (number) -> number } = {
		library.Curves.Standard,
		library.Curves.EaseInOut,
		library.Curves.Accelerate,
		library.bezier(1, -0.3, 0, 1.4),
		library.bezier(0, 0.4, 0, 0.7),
		library.bezier(0.95, 0.3, 0.96, 0.5),
	}
	return function()
		local total = 0
		for i = 1, 16384 do
			total += curves[(i - 1) % #curves + 1]((i * 59 % 16381) / 16381)
		end
		return total
	end
end

local Native = {}

function Native.check(path: string): string
	local interpreted = workload(loadModule(path, false))
	local native = workload(loadModule(path, true))
	local expected = string.pack("<d", interpreted())
	assert(string.pack("<d", native()) == expected, `{NAME}: native and interpreted results differ in {path}`)

	local interpretedTimes, nativeTimes = {}, {}
	for round = 1, 7 do
		local start = os.clock()
		if round % 2 == 1 then
			interpreted()
			interpretedTimes[round] = os.clock() - start
			start = os.clock()
			native()
			nativeTimes[round] = os.clock() - start
		else
			native()
			nativeTimes[round] = os.clock() - start
			start = os.clock()
			interpreted()
			interpretedTimes[round] = os.clock() - start
		end
	end
	table.sort(interpretedTimes)
	table.sort(nativeTimes)
	local speedup = interpretedTimes[4] / nativeTimes[4]
	assert(speedup >= MINIMUM_SPEEDUP, string.format("%s is only %.2fx faster as native code in %s", NAME, speedup, path))
	return string.format("%s is %.2fx faster as native code in %s", NAME, speedup, path)
end

return Native
