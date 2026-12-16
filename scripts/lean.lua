local Spring = require("lib.GNSpring")
local Parts = require("scripts.parts")

local BLINK_RANGE = vec(1, 5) * 20
local ANIM_BLINK = animations.player.eyeBlink
ANIM_BLINK:setBlendDuration(0)

local MODEL_HEAD = models.player.Base.Torso.Waist.Chest.Head
MODEL_HEAD:setParentType("None")


local EYES_ANIM_X = animations.player.eyeHorizontal
local EYES_ANIM_Y = animations.player.eyeVertical
EYES_ANIM_X:pause()
EYES_ANIM_Y:pause()


local springHead = Spring.newVec2(1.5,vec(0.4,0.2),1.2)
local springBody = Spring.newVec2(0.8,vec(0.25,0.3),0)




local blinkTime = 0
local targetRot = vec(0, 0)

events.TICK:register(function()
	blinkTime = blinkTime - 1
	if blinkTime <= 0 then
		blinkTime = math.random(BLINK_RANGE.x, BLINK_RANGE.y)
		ANIM_BLINK:stop():play()
	end
	
	EYES_ANIM_X:setTime(((targetRot.y-springHead.pos.y) / 45) * 1 + 1)
	EYES_ANIM_Y:setTime((targetRot.x / 90) * 0.5 + 1)
	
	local vehicle = player:getVehicle()
	local pose = player:getPose()
	if pose == "FALL_FLYING" or pose == "SWIMMING" then
		targetRot = vec(0,0)
	else
		targetRot = player:getRot() - vec(0, ((vehicle and vehicle:isLiving()) and vehicle:getRot().y) or player:getBodyYaw())
		targetRot.y = ((-targetRot.y + 180) % 360 - 180)
		targetRot.y = math.clamp(targetRot.y,-60,60)
		targetRot.x = -targetRot.x
	end
	
	springHead:setTarget(targetRot * vec(0.8, 0.5))
	springBody:setTarget(targetRot * vec(0.2, 0.5))
end)

animations.player.breathing:speed(0.3):play()

events.RENDER:register(function(delta, ctx)
	if ctx ~= "PAPERDOLL" then
		
		local headRot = springHead.pos
		Parts.HEAD:setRot(springHead:samplePos(delta):unpack())
		Parts.TORSO:setRot(springBody:samplePos(delta):unpack())
	end
end)
