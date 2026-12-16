
--────────────────────────-< DEPENDENCIES >-────────────────────────--
local Nameplate = require("scripts.nameplate")
local Sync = require("lib.GNSync")
local LocalChecker = require("lib.localChecker")

local onStatusChanged = Sync.define("status", 0)
local onTimeSinceChanged = Sync.define("timeSince")

if avatar:getMaxTickCount() <= 8192 then return end
--────────────────────────-< CONFIG >-────────────────────────--

local IDLE_EMOTE2 = animations["models.player"].sleepyFace
local IDLE_EMOTE = animations["models.player"].sleepy
local CHAT_EMOTE = animations["models.player"].phone
local TIME_OFFSET = 1780386870274


models.player.Base.Torso.Waist.Chest.RightArm.RightElbow.Phone:setVisible(true)
animations["models.player"].default:speed(0):play()

IDLE_EMOTE2:setSpeed(0.5):setPriority(1)
IDLE_EMOTE:speed(0.5)
IDLE_EMOTE2:setBlendDuration(0.5)
IDLE_EMOTE:setBlendDuration(0.5)


if host:isHost() then
	events.RENDER:register(function (ctx) -- this makes the phone not appear in first person
		CHAT_EMOTE:setPriority(renderer:isFirstPerson() and 0 or 10)
	end)
else
	CHAT_EMOTE:setPriority(10)
end

--──── ZZZ ────────────────────────────────────────────--

local GNParticles = require("lib.GNParticles")
local Easings = require("lib.GNEasings")

GNParticles.registerIdentity(
	"zzz",
	GNParticles.newBillboardTexture(textures.particles,9,1,7,7),
	3,
	function (p)
		
		p.pos = p.pos + p.vel
		local t = p.age * 5
		p.pos.x = p.pos.x + math.sin(t) * 0.02
		p.pos.z = p.pos.z + math.cos(t) * 0.02
		p.scl = math.clamp((0.5-math.abs(p.age-0.5))*3,0,1)
		p.scl = Easings.outSine(p.scl) * 0.5
	end,
	function (p)
		p.vel = vec(0,0.02,0)
	end
)

local sleepParticles = GNParticles.newSpawner("zzz")
:setInterval(0.75)


sleepParticles:moveTo(models.player.Base.Torso.Waist.Chest.Head)
:pos(0,32,0)
sleepParticles:setVisible(false) -- hide particle spawner by default
--────────────────────────-< END OF CONFIG >-────────────────────────--

local isLocal = false
local lastStatus
local function updateStatus()
	local status = Sync.status
	local time = Sync.timeSince and ((Sync.timeSince) * 1000) + TIME_OFFSET
	if isLocal then
		status = 3
	end
	if status == 1 then -- idle
		Nameplate.setStatus(":zzz:",time)
		if lastStatus ~= 1 then
			IDLE_EMOTE:play()
			IDLE_EMOTE2:play()
			sleepParticles:setVisible(true)
		end
	elseif status == 2 then -- typing
		--Nameplate.setStatus(":typing_animated:",time)
		CHAT_EMOTE:play()
	elseif status == 3 then -- local
		Nameplate.setStatus(":cloud::back::no_entry:",time)
	elseif status == 4 then -- inventory
		Nameplate.setStatus(":mcb_chest:",time)
	else
		Nameplate.setStatus()
	end
	if lastStatus ~= status then
		
		if lastStatus == 1 then
			if IDLE_EMOTE then
				IDLE_EMOTE:stop()
				IDLE_EMOTE2:stop()
				sleepParticles:setVisible(false)
			end
		elseif lastStatus == 2 then
			CHAT_EMOTE:stop()
		end
		lastStatus = status
	end
end

--────────────────────────-< Update Listeners >-────────────────────────--

LocalChecker.changed:register(function (value)
	isLocal = value
	Sync.timeSince = math.floor((client:getSystemTime() - TIME_OFFSET) / 1000)
	updateStatus()
end)

onStatusChanged:register(function (value)
	updateStatus()
	if host:isHost() then
		Sync.timeSince = math.floor((client:getSystemTime() - TIME_OFFSET) / 1000)
	end
end)

onTimeSinceChanged:register(function (value)
	updateStatus()
end)

--────────────────────────-< Host Stuff >-────────────────────────--
if not host:isHost() then return end

-- the part that tells what state the host is in.
events.TICK:register(function ()
	if not client:isWindowFocused() then
		Sync.status = 1 -- idle
	else
		-- only swap to typing if status is not idle
		if Sync.status ~= 1 then 
			local screen = host:getScreen()
			if host:isChatOpen() and (#host:getChatText() > 0) then
				--if host:getChatText():find("^/") then
				--	Sync.status = 4 -- typing command
				--else
				--end
				Sync.status = 2 -- typing
			elseif screen == "net.minecraft.class_490" then
				Sync.status = 5 -- inventory
			elseif screen == "net.minecraft.class_433" then
				Sync.status = 0 -- pause menu
			end
		end
		if not host:getScreen() then
			Sync.status = 0 -- focused
		end
	end
end)
