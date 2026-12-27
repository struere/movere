--!strict
-- Must type-check with no errors.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Movere = require(ReplicatedStorage.Movere)

local mod: Movere.Movere = Movere
local version: string = mod.VERSION
local policy: Movere.MotionPolicy = Movere.getPolicy()
local scale: number = Movere.getReducedScale()
local active: number = Movere.activeCount()
print(version, policy, scale, active)

Movere.setPolicy("Reduced")
Movere.setPolicy("Off")
Movere.setPolicy("Full")
Movere.setReducedScale(0.5)
Movere.step(1 / 60)

-- Curves & custom bezier
local curves: Movere.Curves = Movere.Curves
local c1: Movere.Curve = curves.Linear
local c2: Movere.Curve = curves.EaseIn
local c3: Movere.Curve = curves.EaseOut
local c4: Movere.Curve = curves.EaseInOut
local c5: Movere.Curve = curves.Decelerate
local c6: Movere.Curve = curves.Accelerate
local c7: Movere.Curve = curves.Standard
local custom: Movere.Curve = Movere.bezier(0.25, 0.1, 0.25, 1)
local eased: number = custom(0.5)
print(c1, c2, c3, c4, c5, c6, c7, eased)

-- All 7 Animatable types in Tweens
local numOpts: Movere.TweenOptions<number> = {
	from = 0,
	to = 100,
	duration = 0.5,
	curve = curves.Standard,
	delay = 0.1,
	policy = "Full",
	onUpdate = function(v: number)
		print(v + 1)
	end,
	onComplete = function() end,
}
local tNum: Movere.Track<number> = Movere.tween(numOpts)
local vNum: number = tNum:Get()
tNum:SetTarget(50)
tNum:SetTarget(75, 0.25, custom)
tNum:Pause()
tNum:Resume()
tNum:Snap(10)
local isAct: boolean = tNum:IsActive()
tNum:Cancel()
tNum:Destroy()
print(vNum, isAct)

local tV2: Movere.Track<Vector2> = Movere.tween({
	from = Vector2.new(0, 0),
	to = Vector2.new(10, 20),
	duration = 0.4,
	onUpdate = function(v: Vector2)
		print(v.X, v.Y)
	end,
})
local vV2: Vector2 = tV2:Get()

local tV3: Movere.Track<Vector3> = Movere.tween({
	from = Vector3.new(0, 0, 0),
	to = Vector3.new(1, 2, 3),
	duration = 0.4,
	onUpdate = function(v: Vector3)
		print(v.Magnitude)
	end,
})
local vV3: Vector3 = tV3:Get()

local tUD: Movere.Track<UDim> = Movere.tween({
	from = UDim.new(0, 0),
	to = UDim.new(1, 16),
	duration = 0.3,
	onUpdate = function(v: UDim)
		print(v.Scale, v.Offset)
	end,
})
local vUD: UDim = tUD:Get()

local tUD2: Movere.Track<UDim2> = Movere.tween({
	from = UDim2.fromScale(0, 0),
	to = UDim2.fromScale(1, 1),
	duration = 0.3,
	onUpdate = function(v: UDim2)
		print(v.X.Scale, v.Y.Offset)
	end,
})
local vUD2: UDim2 = tUD2:Get()

local tCol: Movere.Track<Color3> = Movere.tween({
	from = Color3.new(0, 0, 0),
	to = Color3.new(1, 1, 1),
	duration = 0.3,
	onUpdate = function(v: Color3)
		print(v.R, v.G, v.B)
	end,
})
local vCol: Color3 = tCol:Get()

local tCF: Movere.Track<CFrame> = Movere.tween({
	from = CFrame.new(),
	to = CFrame.new(0, 5, 0) * CFrame.Angles(0, math.pi / 2, 0),
	duration = 0.5,
	onUpdate = function(v: CFrame)
		print(v.Position)
	end,
})
local vCF: CFrame = tCF:Get()
print(vV2, vV3, vUD, vUD2, vCol, vCF)

-- Springs
local spOpts: Movere.SpringOptions<Vector3> = {
	from = Vector3.zero,
	to = Vector3.one,
	frequency = 4,
	dampingRatio = 1,
	precision = 1e-4,
	policy = "Full",
	onUpdate = function(v: Vector3)
		print(v.X)
	end,
	onComplete = function() end,
}
local sV3: Movere.SpringTrack<Vector3> = Movere.spring(spOpts)
local curV3: Vector3 = sV3:Get()
sV3:SetTarget(Vector3.new(2, 3, 4))
sV3:Impulse(Vector3.new(0, 10, 0))
sV3:Snap(Vector3.zero)
local sActive: boolean = sV3:IsActive()
sV3:Cancel()
sV3:Destroy()
print(curV3, sActive)

local sStiff: Movere.SpringTrack<number> = Movere.spring({
	from = 0,
	to = 1,
	stiffness = 200,
	dampingRatio = 0.8,
	onUpdate = function(v: number)
		print(v)
	end,
})
sStiff:Impulse(5)

local sCF: Movere.SpringTrack<CFrame> = Movere.spring({
	from = CFrame.new(),
	to = CFrame.new(1, 2, 3),
	onUpdate = function(cf: CFrame)
		print(cf.LookVector)
	end,
})
sCF:Impulse(CFrame.new(1, 0, 0))

-- Groups
local groupOpts: Movere.GroupOptions = {
	policy = "Reduced",
	reducedScale = 0.25,
	autoStep = false,
}
local group: Movere.Group = Movere.group(groupOpts)
local defaultGroup: Movere.Group = Movere.group()
local gt: Movere.Track<UDim2> = group:Tween({
	from = UDim2.fromOffset(0, 0),
	to = UDim2.fromOffset(100, 100),
	duration = 0.4,
	onUpdate = function(v: UDim2)
		print(v)
	end,
})
local gs: Movere.SpringTrack<number> = group:Spring({
	from = 0,
	to = 10,
	onUpdate = function(v: number)
		print(v)
	end,
})
group:SetPolicy("Full")
local gp: Movere.MotionPolicy = group:GetPolicy()
group:Step(1 / 60)
group:CancelAll()
group:Destroy()
defaultGroup:Destroy()
print(gt, gs, gp)

-- Animatable union export check
local anyAnim: Movere.Animatable = 1
anyAnim = Vector2.zero
anyAnim = Vector3.zero
anyAnim = UDim.new(0, 0)
anyAnim = UDim2.new()
anyAnim = Color3.new()
anyAnim = CFrame.new()
print(anyAnim)

return group
