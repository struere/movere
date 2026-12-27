--!strict
-- Each marked line must be reported by the type checker.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Movere = require(ReplicatedStorage.Movere)

local function wrong()
	Movere.setPolicy("Invalid") -- error: not a valid MotionPolicy
	Movere.bezier("0", 0, 1, 1) -- error: bezier requires numbers
	Movere.step("dt") -- error: step requires number

	local badStringTrack = Movere.tween({ from = "a", to = "b", duration = 1, onUpdate = function(_v: string) end }) -- error: string is not Animatable
	local badMismatch = Movere.tween({ from = 0, to = Vector2.zero, duration = 1, onUpdate = function(_v: number) end }) -- error: to type mismatch
	local numTrack = Movere.tween({ from = 0, to = 10, duration = 1, onUpdate = function(_v: number) end })
	local badGet: string = numTrack:Get() -- error: Track<number>:Get() returns number
	numTrack:SetTarget(Vector3.zero) -- error: SetTarget expects number
	numTrack:Snap("wrong") -- error: Snap expects number
	local badActive: number = numTrack:IsActive() -- error: IsActive returns boolean

	local sp = Movere.spring({ from = Vector2.zero, to = Vector2.one, onUpdate = function(_v: Vector2) end })
	local badSpGet: Vector3 = sp:Get() -- error: SpringTrack<Vector2>:Get() returns Vector2
	sp:SetTarget(123) -- error: SetTarget expects Vector2
	sp:Impulse(Vector3.zero) -- error: Impulse expects Vector2
	sp:Snap(0) -- error: Snap expects Vector2

	local udimTrack = Movere.tween({ from = UDim2.new(), to = UDim2.new(), duration = 1, onUpdate = function(_v) end })
	local badUDim: Vector3 = udimTrack:Get() -- error: Track<UDim2>:Get() returns UDim2
	udimTrack:SetTarget(5) -- error: SetTarget expects UDim2

	local grp = Movere.group({ policy = "Nope" }) -- error: invalid GroupOptions policy
	grp:SetPolicy("Fast") -- error: invalid MotionPolicy
	grp:Step("1") -- error: Step expects number
	local grpSpring = grp:Spring({ from = CFrame.new(), to = CFrame.new(), onUpdate = function(_v) end })
	local badGrpGet: number = grpSpring:Get() -- error: SpringTrack<CFrame>:Get() returns CFrame
	grp:NonExistent() -- error: unknown method on Group

	print(badStringTrack, badMismatch, badGet, badActive, badSpGet, badUDim, badGrpGet)
end

return wrong
