--!strict
-- Groups, motion policies (Full / Reduced / Off), automatic RunService
-- PreRender & Heartbeat scheduling + idle disconnect, mid-step cancellation &
-- spawning, error isolation via xpcall + warn, and GC retention after Destroy.

local Loader = require("../Harness/Loader")
local Gate = require("../Harness/Gate")
local finished = Gate.watchdog()
local roblox = require("@lune/roblox")

local CFrame = roblox.CFrame

local function makeMockSignal()
	local listeners: { { fn: (number) -> (), connected: boolean } } = {}
	local connectCount = 0
	local disconnectCount = 0
	local activeConns = 0

	local signal = {}
	function signal:Connect(fn: (number) -> ())
		connectCount += 1
		activeConns += 1
		local entry = { fn = fn, connected = true }
		table.insert(listeners, entry)
		return {
			Connected = true,
			Disconnect = function(self)
				if entry.connected then
					entry.connected = false
					self.Connected = false
					disconnectCount += 1
					activeConns -= 1
				end
			end,
		}
	end

	function signal:Fire(dt: number)
		local snap = table.clone(listeners)
		for _, entry in snap do
			if entry.connected then
				entry.fn(dt)
			end
		end
	end

	return signal,
		function()
			return connectCount, disconnectCount, activeConns
		end
end

local function loadWith(opts: { warnings: { string }?, game: any? }?): any
	local warnings = if opts then opts.warnings else nil
	local globals: { [string]: any } = {
		warn = function(...: any)
			if warnings == nil then
				return
			end
			local parts = {}
			for i = 1, select("#", ...) do
				parts[i] = tostring(select(i, ...))
			end
			table.insert(warnings, table.concat(parts, " "))
		end,
	}
	if opts and opts.game ~= nil then
		globals.game = opts.game
	end
	return Loader.new(globals):require("src/init.luau")
end

-- 1. Motion policies: Full, Reduced (configurable scale + zero bounce), Off.
do
	local Movere = loadWith()
	assert(Movere.getPolicy() == "Full", "default global policy is Full")
	assert(Movere.getReducedScale() == 0.5, "default reducedScale is 0.5")

	-- Reduced halves tween duration by default.
	Movere.setPolicy("Reduced")
	local val = 0
	local done = 0
	local tw = Movere.tween({
		from = 0,
		to = 100,
		duration = 1,
		onUpdate = function(v)
			val = v
		end,
		onComplete = function()
			done += 1
		end,
	})
	Movere.step(0.25)
	assert(math.abs(val - 50) < 1e-4, `Reduced 0.5x should reach 50 at t=0.25, got {val}`)
	Movere.step(0.25)
	assert(val == 100 and done == 1 and not tw:IsActive(), "Reduced tween finished in half duration")

	-- Reduced springs clamp dampingRatio >= 1 (no overshoot even if dampingRatio = 0.2).
	local maxSpring = 0
	local sp = Movere.spring({
		from = 0,
		to = 100,
		frequency = 3,
		dampingRatio = 0.2,
		onUpdate = function(v)
			if v > maxSpring then
				maxSpring = v
			end
		end,
	})
	for _ = 1, 200 do
		Movere.step(1 / 60)
		if not sp:IsActive() then
			break
		end
	end
	assert(not sp:IsActive() and maxSpring <= 100 + 1e-6, `Reduced spring must not overshoot: max={maxSpring}`)

	-- Reduced with reducedScale = 0 snaps immediately.
	Movere.setReducedScale(0)
	local snapVal = 0
	local snapDone = 0
	local instant = Movere.tween({
		from = 0,
		to = 99,
		duration = 2,
		onUpdate = function(v)
			snapVal = v
		end,
		onComplete = function()
			snapDone += 1
		end,
	})
	assert(not instant:IsActive() and snapVal == 99 and snapDone == 1, "reducedScale=0 snaps immediately")
	Movere.setReducedScale(0.5)

	-- Global Off snaps new tracks AND active inheriting tracks immediately.
	Movere.setPolicy("Full")
	local liveVal = 0
	local liveDone = 0
	local liveTrack = Movere.tween({
		from = 0,
		to = 50,
		duration = 1,
		onUpdate = function(v)
			liveVal = v
		end,
		onComplete = function()
			liveDone += 1
		end,
	})
	-- Per-track policy override stays active when global flips to Off.
	local overrideVal = 0
	local overrideTrack = Movere.tween({
		from = 0,
		to = 50,
		duration = 1,
		policy = "Full",
		onUpdate = function(v)
			overrideVal = v
		end,
	})
	Movere.setPolicy("Off")
	assert(not liveTrack:IsActive() and liveVal == 50 and liveDone == 1, "global Off snaps active inheriting track")
	assert(overrideTrack:IsActive() and overrideVal == 0, "explicit per-track Full policy ignores global Off")

	local offSpringVal = 0
	local offSpringDone = 0
	local offSp = Movere.spring({
		from = 0,
		to = 123,
		onUpdate = function(v)
			offSpringVal = v
		end,
		onComplete = function()
			offSpringDone += 1
		end,
	})
	assert(not offSp:IsActive() and offSpringVal == 123 and offSpringDone == 1, "global Off snaps new spring")
	overrideTrack:Destroy()
	Movere.setPolicy("Full")
end

-- 2. Group: shared policy, isolated manual Step (autoStep = false), CancelAll, Destroy.
do
	local Movere = loadWith()
	local g = Movere.group({ policy = "Full", autoStep = false })
	assert(g:GetPolicy() == "Full", "group explicit policy")

	local twVal = 0
	local spVal = 0
	local tw = g:Tween({
		from = 0,
		to = 10,
		duration = 1,
		onUpdate = function(v)
			twVal = v
		end,
	})
	local sp = g:Spring({
		from = 0,
		to = 10,
		frequency = 4,
		onUpdate = function(v)
			spVal = v
		end,
	})

	-- Global step does NOT advance autoStep=false group.
	assert(Movere.activeCount() == 0, "autoStep=false group tracks not in global scheduler")
	Movere.step(0.5)
	assert(twVal == 0 and spVal == 0, "global step did not advance isolated group")

	-- Group:Step advances its own tracks.
	g:Step(0.5)
	assert(math.abs(twVal - 5) < 1e-4 and spVal > 0, "group:Step advances group tracks")

	-- Group:SetPolicy("Off") snaps active tracks in group immediately.
	g:SetPolicy("Off")
	assert(g:GetPolicy() == "Off", "group policy updated")
	assert(not tw:IsActive() and tw:Get() == 10 and not sp:IsActive() and sp:Get() == 10, "Group Off snapped tracks")

	-- CancelAll cancels active and paused tracks cleanly.
	g:SetPolicy("Full")
	local t1 = g:Tween({ from = 0, to = 10, duration = 1, onUpdate = function() end })
	local t2 = g:Tween({ from = 0, to = 10, duration = 1, onUpdate = function() end })
	t2:Pause()
	g:CancelAll()
	assert(not t1:IsActive() and not t2:IsActive(), "CancelAll cancelled both")
	t2:Resume()
	assert(not t2:IsActive(), "paused track was cancelled by CancelAll")

	-- Group:Destroy is Purgare-compatible, idempotent, and seals against late tracks.
	local g2 = Movere.group()
	local alive = g2:Tween({ from = 0, to = 100, duration = 1, onUpdate = function() end })
	assert(Movere.activeCount() == 1, "default group registers with global scheduler")
	g2:Destroy()
	g2:Destroy() -- idempotent
	assert(not alive:IsActive() and Movere.activeCount() == 0, "Destroy cancelled track and unscheduled")
	local lateUpdates = 0
	local late = g2:Tween({
		from = 0,
		to = 10,
		duration = 1,
		onUpdate = function()
			lateUpdates += 1
		end,
	})
	assert(not late:IsActive() and lateUpdates == 0 and Movere.activeCount() == 0, "destroyed group rejects late tracks cleanly")
end

-- 3. Automatic RunService.PreRender connection & idle disconnect + Heartbeat fallback.
do
	-- Client: PreRender preferred.
	local preRender, preStats = makeMockSignal()
	local heartbeat, hbStats = makeMockSignal()
	local mockGame = {
		GetService = function(_, name: string)
			if name == "RunService" then
				return {
					IsClient = function()
						return true
					end,
					PreRender = preRender,
					Heartbeat = heartbeat,
				}
			end
			error(`unexpected service {name}`)
		end,
	}
	local Movere = loadWith({ game = mockGame })
	local c, d, a = preStats()
	assert(c == 0 and a == 0, "no RunService connection before any active track")

	local val = 0
	local tr = Movere.tween({
		from = 0,
		to = 10,
		duration = 0.5,
		onUpdate = function(v)
			val = v
		end,
	})
	c, d, a = preStats()
	assert(c == 1 and a == 1, "connected PreRender on first active track")
	local hbc = hbStats()
	assert(hbc == 0, "Heartbeat not used on client")

	-- Second track shares the same single connection!
	local tr2 = Movere.tween({ from = 0, to = 20, duration = 1, onUpdate = function() end })
	c, d, a = preStats()
	assert(c == 1 and a == 1, "single shared PreRender connection")

	preRender:Fire(0.5)
	assert(val == 10 and not tr:IsActive() and tr2:IsActive(), "PreRender stepped both tracks")
	c, d, a = preStats()
	assert(a == 1, "still connected while tr2 is active")

	preRender:Fire(0.5)
	assert(not tr2:IsActive(), "tr2 completed")
	c, d, a = preStats()
	assert(c == 1 and d == 1 and a == 0, "auto-disconnected PreRender immediately when idle")

	-- Reconnects cleanly when a new track starts later.
	local tr3 = Movere.tween({ from = 0, to = 1, duration = 1, onUpdate = function() end })
	c, d, a = preStats()
	assert(c == 2 and a == 1, "reconnected PreRender on new track")
	tr3:Cancel()
	c, d, a = preStats()
	assert(d == 2 and a == 0, "disconnected PreRender on Cancel")

	-- Server: IsClient() == false falls back to Heartbeat.
	local sPre, sPreStats = makeMockSignal()
	local sHb, sHbStats = makeMockSignal()
	local serverGame = {
		GetService = function(_, name: string)
			if name == "RunService" then
				return {
					IsClient = function()
						return false
					end,
					PreRender = sPre,
					Heartbeat = sHb,
				}
			end
			error(`unexpected service {name}`)
		end,
	}
	local ServerMovere = loadWith({ game = serverGame })
	local sv = 0
	ServerMovere.tween({
		from = 0,
		to = 5,
		duration = 0.5,
		onUpdate = function(v)
			sv = v
		end,
	})
	local spc = sPreStats()
	local shc, _, sha = sHbStats()
	assert(spc == 0 and shc == 1 and sha == 1, "server falls back to Heartbeat")
	sHb:Fire(0.5)
	local _, shd, sha2 = sHbStats()
	assert(sv == 5 and shd == 1 and sha2 == 0, "Heartbeat stepped and disconnected at rest")
end

-- 3b. The frame connection outlives the script that started the first track.
do
	local signal, stats = makeMockSignal()
	local connect = signal.Connect
	local connectedOn: thread? = nil
	local connection: any = nil
	function signal:Connect(fn)
		connectedOn = coroutine.running()
		connection = connect(self, fn)
		return connection
	end
	local Movere = loadWith({
		game = {
			GetService = function()
				return { PreRender = signal }
			end,
		},
	})
	local function startFrom(caller: () -> ()): thread
		local thread = coroutine.create(caller)
		assert(coroutine.resume(thread))
		return thread
	end
	local seen = 0
	local function start()
		Movere.tween({
			from = 0,
			to = 1,
			duration = 1,
			onUpdate = function(v)
				seen = v
			end,
		})
	end
	local first = startFrom(start)
	local owner = connectedOn
	assert(owner ~= nil and owner ~= first and owner ~= coroutine.running(), "connected on the module's own thread")
	signal:Fire(1)
	local second = startFrom(start)
	assert(connectedOn == owner and connectedOn ~= second, "every script shares that thread")

	-- If the engine drops the connection anyway, the next track brings the rest back.
	connection:Disconnect()
	signal:Fire(0.5)
	assert(seen == 1, "nothing steps without a connection")
	Movere.tween({ from = 0, to = 1, duration = 1, onUpdate = function() end })
	local _, _, active = stats()
	assert(active == 1, "reconnected while an older track was still active")
	signal:Fire(0.5)
	assert(seen == 0.5 and Movere.activeCount() == 2, `older track moves again, got {seen}`)
end

-- 4. Mid-step mutation safety: cancelling earlier/later/self tracks & spawning new tracks.
do
	local Movere = loadWith()
	local fired: { string } = {}
	local trackA: any, trackB: any, trackC: any, trackD: any, spawned: any

	trackA = Movere.tween({
		from = 0,
		to = 1,
		duration = 1,
		onUpdate = function()
			table.insert(fired, "A")
		end,
	})
	trackB = Movere.tween({
		from = 0,
		to = 1,
		duration = 1,
		onUpdate = function()
			table.insert(fired, "B")
			trackB:Cancel() -- self-cancel
			trackC:Cancel() -- cancel later track
			spawned = Movere.tween({
				from = 0,
				to = 10,
				duration = 1,
				onUpdate = function()
					table.insert(fired, "S")
				end,
			})
		end,
	})
	trackC = Movere.tween({
		from = 0,
		to = 1,
		duration = 1,
		onUpdate = function()
			table.insert(fired, "C")
		end,
	})
	trackD = Movere.tween({
		from = 0,
		to = 1,
		duration = 1,
		onUpdate = function()
			table.insert(fired, "D")
		end,
	})

	Movere.step(0.1)
	assert(table.concat(fired, ",") == "A,B,D", `unexpected mid-step fire order: {table.concat(fired, ",")}`)
	assert(spawned:Get() == 0 and spawned:IsActive(), "spawned track waits until next frame")

	table.clear(fired)
	Movere.step(0.1)
	assert(table.find(fired, "A") ~= nil and table.find(fired, "D") ~= nil and table.find(fired, "S") ~= nil, "spawned track runs on next frame")
	assert(table.find(fired, "B") == nil and table.find(fired, "C") == nil, "cancelled tracks never run again")

	trackA:Destroy()
	trackD:Destroy()
	spawned:Destroy()
	assert(Movere.activeCount() == 0, "cleaned up")

	-- If onUpdate at completion cancels/retargets the track, old onComplete must NOT fire.
	local completeCalled = 0
	local selfRetarget: any
	selfRetarget = Movere.tween({
		from = 0,
		to = 10,
		duration = 0.5,
		onUpdate = function(v)
			if v == 10 then
				selfRetarget:SetTarget(20, 0.5)
			end
		end,
		onComplete = function()
			completeCalled += 1
		end,
	})
	Movere.step(0.5)
	assert(completeCalled == 0 and selfRetarget:IsActive(), "retargeting inside final onUpdate suppresses old onComplete")
	Movere.step(0.5)
	assert(completeCalled == 1 and not selfRetarget:IsActive() and selfRetarget:Get() == 20, "second segment completes normally")
end

-- 5. Error isolation in onUpdate and onComplete via xpcall + warn with traceback.
do
	local warnings: { string } = {}
	local Movere = loadWith({ warnings = warnings })
	local siblingVal = 0
	local siblingDone = 0

	Movere.tween({
		from = 0,
		to = 10,
		duration = 0.5,
		onUpdate = function()
			error("boom update")
		end,
		onComplete = function()
			error("boom complete")
		end,
	})
	Movere.tween({
		from = 0,
		to = 10,
		duration = 0.5,
		onUpdate = function(v)
			siblingVal = v
		end,
		onComplete = function()
			siblingDone += 1
		end,
	})

	Movere.step(0.25)
	assert(math.abs(siblingVal - 5) < 1e-4, "sibling tween still stepped after onUpdate error")
	assert(#warnings == 1 and string.find(warnings[1], "boom update", 1, true) ~= nil, "onUpdate error warned with message")

	Movere.step(0.25)
	assert(siblingVal == 10 and siblingDone == 1, "sibling completed despite throwing neighbor")
	assert(#warnings == 3, `expected 3 warnings (2 update + 1 complete), got {#warnings}`)
	assert(string.find(warnings[3], "boom complete", 1, true) ~= nil, "onComplete error warned with message")
end

-- 5b. A custom curve that throws or returns junk cannot stall other tracks.
do
	local warnings = {}
	local Movere = loadWith({ warnings = warnings })
	local bad, junk, good = 0, 0, 0
	Movere.tween({
		from = 0,
		to = 1,
		duration = 1,
		curve = function()
			error("boom curve")
		end,
		onUpdate = function(v)
			bad = v
		end,
	})
	Movere.tween({
		from = 0,
		to = 1,
		duration = 1,
		curve = function()
			return "nope"
		end,
		onUpdate = function(v)
			junk = v
		end,
	})
	Movere.tween({
		from = 0,
		to = 1,
		duration = 1,
		onUpdate = function(v)
			good = v
		end,
	})
	Movere.step(0.25)
	assert(bad == 0.25 and junk == 0.25 and good == 0.25, `all advance linearly: {bad} {junk} {good}`)
	Movere.step(0.25)
	assert(#warnings == 2, `each bad curve warns once, got {#warnings}`)
	assert(string.find(warnings[1], "boom curve", 1, true) ~= nil, "warning carries the message")
	Movere.step(1)
	assert(Movere.activeCount() == 0 and bad == 1, "tracks finish normally")

	-- A curve may destroy its own track.
	local own: any
	local updates = 0
	own = Movere.tween({
		from = 0,
		to = 1,
		duration = 1,
		curve = function(t)
			own:Destroy()
			return t
		end,
		onUpdate = function()
			updates += 1
		end,
	})
	Movere.step(0.1)
	assert(updates == 0 and not own:IsActive(), "destroyed from inside its curve")
end

-- Runs `fn` on its own thread: a finished call can leave stale references in the
-- caller's stack frame, which would keep an unreachable payload alive.
local function isolated(fn: () -> ...any): ...any
	return coroutine.wrap(fn)()
end

-- 6. Zero retained references after Destroy() and completed tracks in live Group.
do
	local Movere = loadWith()
	local weak = setmetatable({}, { __mode = "v" })

	local function createAndDestroyTracks()
		local payload1 = { tag = "tween-payload" }
		local payload2 = { tag = "spring-payload" }
		local payload3 = { tag = "cf-spring-payload" }
		weak.p1 = payload1
		weak.p2 = payload2
		weak.p3 = payload3

		local t = Movere.tween({
			from = 0,
			to = 10,
			duration = 1,
			onUpdate = function()
				local _ = payload1.tag
			end,
			onComplete = function()
				local _ = payload1.tag
			end,
		})
		local s = Movere.spring({
			from = 0,
			to = 10,
			onUpdate = function()
				local _ = payload2.tag
			end,
		})
		local cfS = Movere.spring({
			from = CFrame.new(),
			to = CFrame.new(1, 2, 3),
			onUpdate = function()
				local _ = payload3.tag
			end,
		})
		t:Destroy()
		s:Destroy()
		cfS:Destroy()
		return t, s, cfS
	end
	-- Keep the destroyed track handles alive in the caller to prove the tracks
	-- themselves released all callback/payload references on Destroy().
	local keepT, keepS, keepCF = isolated(createAndDestroyTracks)
	assert(Gate.collected(weak), "destroyed tracks must not retain callback/payload references")
	assert(not keepT:IsActive() and not keepS:IsActive() and not keepCF:IsActive(), "all destroyed")

	-- Completed one-shot track inside a still-live Group is GC-collected.
	local liveGroup = Movere.group()
	local weakGroupTrack = setmetatable({}, { __mode = "v" })
	local function runOneShotInGroup()
		local payload = { tag = "oneshot" }
		weakGroupTrack.payload = payload
		local oneShot = liveGroup:Tween({
			from = 0,
			to = 1,
			duration = 0.2,
			onUpdate = function()
				local _ = payload.tag
			end,
		})
		weakGroupTrack.track = oneShot
		Movere.step(0.2)
	end
	isolated(runOneShotInGroup)
	assert(Gate.collected(weakGroupTrack), "live Group must not retain completed tracks")

	-- Destroying a Group with active tracks releases everything.
	local weakGroup = setmetatable({}, { __mode = "v" })
	local function createAndDestroyGroup()
		local g = Movere.group()
		local payload = { tag = "group-active" }
		weakGroup.payload = payload
		weakGroup.track = g:Tween({
			from = 0,
			to = 10,
			duration = 5,
			onUpdate = function()
				local _ = payload.tag
			end,
		})
		g:Destroy()
	end
	isolated(createAndDestroyGroup)
	assert(Gate.collected(weakGroup), "destroyed Group must release all active tracks and callbacks")
	liveGroup:Destroy()
end

-- Simulate several minutes of variable frame times with repeated teardown.
do
	local M = loadWith()
	local completed, updates = 0, 0
	for cycle = 1, 100 do
		local group = M.group({ autoStep = false })
		local tween = group:Tween({
			from = 0, to = 1, duration = 1,
			onUpdate = function(v)
				assert(v >= 0 and v <= 1)
				updates += 1
			end,
			onComplete = function() completed += 1 end,
		})
		local spring = group:Spring({
			from = 0, to = 1, frequency = 4,
			onUpdate = function(v) assert(math.abs(v) < 2) end,
		})
		for frame = 1, 180 do
			if frame == 10 then tween:Pause() end
			if frame == 20 then tween:Resume() end
			group:Step(if frame % 3 == 0 then 1 / 30 else 1 / 120)
		end
		assert(completed == cycle and tween:Get() == 1 and not tween:IsActive())
		assert(not spring:IsActive() and spring:Get() == 1)
		local pending = group:Tween({ from = 1, to = 2, duration = 5, onUpdate = function() updates += 1 end })
		local before = updates
		group:Destroy()
		M.step(10)
		assert(not pending:IsActive() and updates == before and M.activeCount() == 0)
	end
end

finished()
print("group and lifecycle spec passed")
