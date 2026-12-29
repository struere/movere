--!strict
-- Validation must report the user's call site even when helpers are inlined.

local Loader = require("../Harness/Loader")
local roblox = require("@lune/roblox")
local Movere = Loader.new():require("src/init.luau")

local function raises(message: string, fn: (...any) -> any, ...: any)
	local args = table.pack(...)
	local caller: number? = nil
	local ok, err = pcall(function()
		caller = debug.info(1, "l") + 1
		fn(table.unpack(args, 1, args.n))
	end)
	local line, detail = string.match(tostring(err), "validation%.spec:(%d+): (.*)$")
	assert(not ok and tonumber(line) == caller and detail == message, `expected caller line {caller} with {message}, got {err}`)
end

local function policyError(context: string): string
	return `Movere: {context} policy must be "Full", "Reduced", or "Off", got invalid`
end

local group = Movere.group({ autoStep = false })
local target = 0 / 0
local optionErrors = {
	{ key = "duration", value = -1, message = "duration must be a finite number >= 0", tween = true },
	{ key = "delay", value = math.huge, message = "delay must be a finite number >= 0", tween = true },
	{ key = "curve", value = false, message = "curve must be a function", tween = true },
	{ key = "frequency", value = 0, message = "frequency must be a finite number > 0", spring = true },
	{ key = "stiffness", value = math.huge, message = "stiffness must be a finite number > 0", spring = true },
	{ key = "dampingRatio", value = target, message = "dampingRatio must be a finite number >= 0", spring = true },
	{ key = "precision", value = -1, message = "precision must be a finite number > 0", spring = true },
	{ key = "onUpdate", value = true, message = "onUpdate must be a function", tween = true, spring = true },
	{ key = "onComplete", value = false, message = "onComplete must be a function or nil", tween = true, spring = true },
}

local function constructors(kind: string, moduleFn: any, groupFn: any)
	local function both(message: string, options: any)
		raises(message, moduleFn, options)
		raises(message, groupFn, group, options)
	end

	local prefix = "Movere." .. kind .. ": "
	both(prefix .. "options must be a table", false)
	both(prefix .. "unsupported Animatable type (string)", { from = "0", to = "1" })
	both(prefix .. "from (number) and to (string) must have the same type", { from = 0, to = "1" })
	both(policyError(kind), { from = 0, to = 1, duration = 1, onUpdate = function() end, policy = "invalid" })
	for _, entry in optionErrors do
		if (kind == "tween" and entry.tween) or (kind == "spring" and entry.spring) then
			local options: { [string]: any } = { from = 0, to = 1, duration = 1, onUpdate = function() end }
			options[entry.key] = entry.value
			both(prefix .. entry.message, options)
		end
	end

	local values = {
		{ 0, target, "must be a finite number" },
		{ roblox.Vector2.zero, roblox.Vector2.new(0, math.huge), "Vector2 components must be finite" },
		{ roblox.Vector3.zero, roblox.Vector3.new(0, 0, target), "Vector3 components must be finite" },
		{ roblox.UDim.new(), roblox.UDim.new(math.huge, 0), "UDim components must be finite" },
		{ roblox.UDim2.new(), roblox.UDim2.new(0, 0, math.huge, 0), "UDim2 components must be finite" },
		{ roblox.Color3.new(), roblox.Color3.new(0, 0, target), "Color3 components must be finite" },
		{ roblox.CFrame.new(), roblox.CFrame.new(0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, math.huge), "CFrame components must be finite" },
	}
	for _, entry in values do
		local valid, invalid, detail = entry[1], entry[2], entry[3]
		local options = { from = valid, to = invalid, duration = 1, onUpdate = function() end }
		both("Movere: to " .. detail, options)
		options.from = invalid
		both("Movere: from " .. detail, options)
		options.from, options.to = valid, valid
		local track = groupFn(group, options)
		raises("Movere: SetTarget " .. detail, track.SetTarget, track, invalid)
		raises("Movere: Snap " .. detail, track.Snap, track, invalid)
		if kind == "spring" then
			raises("Movere: Impulse " .. detail, track.Impulse, track, invalid)
		end
		track:Destroy()
	end
end

constructors("tween", Movere.tween, group.Tween)
constructors("spring", Movere.spring, group.Spring)

local options = { from = 0, to = 1, duration = 1, onUpdate = function() end }
local tween = group:Tween(options)
local spring = group:Spring(options)
raises("Movere: SetTarget value type does not match track type", tween.SetTarget, tween, "1")
raises("Movere: Snap value type does not match track type", tween.Snap, tween, "1")
raises("Movere: duration must be a finite number >= 0", tween.SetTarget, tween, 1, math.huge)
raises("Movere: curve must be a function", tween.SetTarget, tween, 1, 1, false)
raises("Movere: SetTarget value type does not match spring type", spring.SetTarget, spring, "1")
raises("Movere: Snap value type does not match spring type", spring.Snap, spring, "1")
raises("Movere: Impulse velocity type does not match spring type", spring.Impulse, spring, "1")

raises("Movere.bezier: control points must be finite numbers", Movere.bezier, 0, 0, 1, target)
raises("Movere.bezier: x1 and x2 must lie in [0, 1]", Movere.bezier, 0, 0, 1.1, 1)
raises("Movere.group: options must be a table or nil", Movere.group, false)
raises("Movere.group: reducedScale must be a finite number in [0, 1]", Movere.group, { reducedScale = 2 })
raises("Movere.group: autoStep must be a boolean", Movere.group, { autoStep = 0 })
raises(policyError("group"), Movere.group, { policy = "invalid" })
raises(policyError("Group:SetPolicy"), group.SetPolicy, group, "invalid")
raises(policyError("setPolicy"), Movere.setPolicy, "invalid")
raises("Movere.setReducedScale: scale must be a finite number in [0, 1]", Movere.setReducedScale, target)

-- A rejected SetTarget leaves the tween as it was, duration included.
do
	local kept = group:Tween(options)
	raises("Movere: curve must be a function", kept.SetTarget, kept, 100, 10, false)
	kept:SetTarget(2)
	group:Step(1)
	assert(kept:Get() == 2 and not kept:IsActive(), `a rejected SetTarget changed the tween: at {kept:Get()} after its duration`)
end

group:Destroy()
assert(Movere.activeCount() == 0, "validation failures must never schedule animation")
print("validation spec passed")
