
--!strict
-- Exercise snapshot ownership across a yielded callback and reference cleanup.
local Loader = require("../Harness/Loader")
local Gate = require("../Harness/Gate")
local finished = Gate.watchdog()

local warnings = 0
local Movere = Loader.new({
	warn = function()
		warnings += 1
	end,
}):require("src/init.luau")

local function tween(create: any, onUpdate: (number) -> ())
	return create({ from = 0, to = 1, duration = 1, onUpdate = onUpdate })
end

local function noop() end

do
	local log = {}
	local gate = Gate.new()
	local group = Movere.group({ autoStep = false })
	local function manual(options: any)
		return group:Tween(options)
	end

	local first = tween(Movere.tween, function()
		table.insert(log, "outer first")
		gate.hold()
	end)
	local second = tween(Movere.tween, function()
		table.insert(log, "outer second")
	end)
	tween(manual, function()
		table.insert(log, "inner first")
	end)
	tween(manual, function()
		table.insert(log, "inner second")
	end)

	local thread = coroutine.create(Movere.step)
	assert(coroutine.resume(thread, 0.25))
	assert(coroutine.status(thread) == "suspended", "update should hold the outer step")
	assert(#gate.held == 1)
	group:Step(0.25)
	gate.release(1)

	assert(coroutine.status(thread) == "dead")
	assert(table.concat(log, ", ") == "outer first, inner first, inner second, outer second")
	assert(first:Get() == 0.25 and second:Get() == 0.25, "both global tracks stepped once")
	first:Destroy()
	second:Destroy()
	group:Destroy()
end

do
	local group = Movere.group({ autoStep = false })
	local function steppedThenDestroyed(create: any, step: (number) -> ())
		local track = tween(create, noop)
		step(0.25)
		track:Destroy()
		return setmetatable({ track }, { __mode = "v" })
	end
	assert(Gate.collected(steppedThenDestroyed(Movere.tween, Movere.step)), "global snapshot retained a track")
	assert(Gate.collected(steppedThenDestroyed(function(options)
		return group:Tween(options)
	end, function(dt)
		group:Step(dt)
	end)), "manual snapshot retained a track")
	group:Destroy()
end

do
	local track: any
	track = Movere.tween({
		from = 0,
		to = 1,
		duration = 1,
		curve = function()
			track:SetTarget(8, 1, function(u: number)
				return u * u
			end)
			error("old curve")
		end,
		onUpdate = noop,
	})
	Movere.step(0.25)
	assert(track:Get() == 0 and warnings == 1, "a failed old curve cannot publish after retargeting")
	Movere.step(0.5)
	assert(track:Get() == 2 and warnings == 1, "a failed old curve cannot replace the new curve")
	track:Destroy()
end

-- A track restarted during a step waits for the next one, also after a nested step.
do
	local group, other = Movere.group({ autoStep = false }), Movere.group({ autoStep = false })
	other:Tween({ from = 0, to = 1, duration = 1, onUpdate = noop })
	local sibling: any
	group:Tween({
		from = 0,
		to = 1,
		duration = 1,
		onUpdate = function()
			other:Step(0.25)
			sibling:Cancel()
			sibling:SetTarget(8)
		end,
	})
	sibling = group:Tween({ from = 0, to = 4, duration = 1, onUpdate = noop })
	group:Step(0.25)
	assert(sibling:Get() == 0, "a restarted track moved in the same step")
	group:Destroy()
	other:Destroy()
end

assert(Movere.activeCount() == 0)
finished()
print("reentrancy spec passed")
