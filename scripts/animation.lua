local GNanim = require("lib.GNanim")
local Sync = require("lib.GNSync")

local UP = vec(0, 1, 0)

local p = animations.player

local WALK = p.walk
local SPRINT = p.run
local DROP = p.drop
local IDLE = p.idle
local SNEAK = p.sneak
local SIT = p.sit
local GLIDE = p.glide

local CLIMBING = p.climbLadder
local CLIMBING_TOP = p.climbLadderTop
local ATTACK_RIGHT = p.attackRight
local SWIM_STAND = p.swimStand
local SWIM_MOVE = p.swimMove
local SWIMMING = p.swimming
local WIND = p.wind

local SLIDE = p.slide
local JUMP1 = p.jump1
local JUMP2 = p.jump2

CLIMBING:speed(0)
CLIMBING_TOP:speed(0)

IDLE:setSpeed(0.3)
WALK:setBlendDuration(0.1, 0.3)
JUMP1:speed(0):setBlendDuration(0.15)
JUMP2:speed(0):setBlendDuration(0.15)
SLIDE:setSpeed(0):setBlendDuration(0.5)

local JUMP = GNanim.newGroup("ROUND_ROBIN", JUMP1, JUMP2)

local animLayers = {}
local function set(anim, layer)
	layer = layer or 1
	local lanim = animLayers[layer]
	if lanim ~= anim then
		if lanim then
			lanim:stop()
		end
		animLayers[layer] = anim
		if anim then
			anim:play()
		end
	end
end

local parts = require("scripts.parts")

for key, part in pairs(parts) do
	part:setParentType("NONE")
end

local llvel = vec(0, 0, 0)
local lvel = vec(0, 0, 0)
local accel = 0
local onGround = false
local pose ---@type Entity.pose
local blockIn ---@type BlockState
local blockTop ---@type BlockState

events.TICK:register(function()
	local pos = player:getPos()
	local byaw = player:getBodyYaw()
	pose = player:getPose()
	llvel = lvel
	local newVel = vectors.rotateAroundAxis(byaw, player:getVelocity(), UP)
	
	-- patches velocity to move smoothly for non host, stupid
	if host:isHost() then lvel = newVel
	else lvel = math.lerp(lvel, newVel, 0.4)
	end
	local wind = (newVel:length() ^ 0.8) * 1
	
	blockIn = world.getBlockState(pos)
	blockTop = world.getBlockState(pos + UP)
	
	WIND
	:setBlend(wind)
	:setSpeed(wind)
	
	accel = lvel.xz:length() - llvel.xz:length()
	local nowOnGround = player:isOnGround()

	if onGround ~= nowOnGround then
		if nowOnGround then
			DROP:stop():play():blend(math.clamp(-lvel.y * 5, 0, 1))
		end
		onGround = nowOnGround
	end

	local arm = player:getSwingArm()
	if arm and player:getSwingTime() == 0 then
		local left = arm == "MAIN_HAND"
		if player:isLeftHanded() then
			left = not left
		end
		if left then
			ATTACK_RIGHT:stop():play()
		else
			ATTACK_RIGHT:stop():play()
		end
	end
end)

events.RENDER:register(function(delta, ctx, matrix)
	local sneak = player:isCrouching()
	local pos = player:getPos(delta)
	parts.BASE:setPos(0, (sneak and 2.14 or 0), 0)
	--parts.HEAD:setPos(0,(sneak and 4 or 0),0)

	delta = client:getFrameTime()
	if not (ctx == "RENDER" or ctx == "FIRST_PERSON") then
		return
	end
	local vel = math.lerp(llvel, lvel, delta)
	local walkSpeed = math.abs(vel.z)
	
	set(nil,3)
	if player:getVehicle() then
		set(SIT)
	else
		if pose == "FALL_FLYING" then
			set(GLIDE)
		else
			if player:isOnGround() and pose ~= "SWIMMING" then
				if accel > -0.015 then
					if walkSpeed > 0.02 then
						if player:isSprinting() or walkSpeed > 0.3 then
							set(SPRINT)
							SPRINT:blend(math.min(math.abs(vel.z * 7), 1))
							SPRINT:speed(vel.xz:length() * 6)
						else
							set(WALK)
							WALK:blend(math.min(math.abs(vel.z * 7), 1))
							WALK:speed(math.max(math.abs(vel.z) * 6, 1) * math.sign(vel.z))
						end
					else
						set(IDLE)
					end
				else
					set(SLIDE)
					SLIDE:blend(math.clamp(vel.xz:length() * 7, 0, 1))
					SLIDE:setTime(((math.deg(math.atan2(-vel.x, vel.z))) / 360) % 1)
				end
			else
				if blockIn.id == "minecraft:ladder" then
					if blockIn.id == blockTop.id then
						set(CLIMBING)
						CLIMBING:setTime((pos.y*0.5)%0.75)
					else
						set(CLIMBING_TOP)
						CLIMBING_TOP:setTime((pos.y%1)*0.75)
					end
				else
					if Sync.isFlying or Sync.falling then
						set()
					else
						if player:isInWater() then
							if pose == "SWIMMING" then
								set(SWIMMING)
							else
								set(SWIM_STAND)
								set(SWIM_MOVE,3)
							end
							SWIM_MOVE:setTime(vel.z * 5 + 0.5)
						else
							local v = math.clamp(0.5 + -vel.y * 0.5, -1, 1)
							JUMP:setTime(math.sin(v * math.pi / 2))
							set(JUMP)
						end
					end
				end
			end
		end
		if player:isCrouching() and (not player:isInWater() or player:isOnGround()) then
			set(SNEAK, 2)
		else
			set(nil, 2)
		end
	end
end)

local LEFT_HAND = parts.LEFT_ARM
local RIGHT_HAND = parts.RIGHT_ARM

animations.player.lockHands:setPriority(69 --[[ nice ]])

local wUI = false
events.RENDER:register(function(delta, ctx, matrix)
	if ctx == "RENDER" then
		local iUI = player:isUsingItem()
		if iUI then
			LEFT_HAND:setOffsetRot(vanilla_model.LEFT_ARM:getOriginRot():mul(1, 1, 1))
			RIGHT_HAND:setOffsetRot(vanilla_model.RIGHT_ARM:getOriginRot():mul(1, 1, 1))
		end
		if wUI ~= iUI then
			wUI = iUI
			animations.player.lockHands:setPlaying(iUI)
			if not iUI then
				LEFT_HAND:setOffsetRot()
				RIGHT_HAND:setOffsetRot()
			end
		end
	end
end)
