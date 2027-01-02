local patpat = require("scripts.compatpat")
local GNanim = require("lib.GNanim")

local PARRY_ANIM = GNanim.newGroup("ROUND_ROBIN",animations["models.player"].parry,animations["models.player"].parry2)
:setBlendDuration(0,0)
:speed(0.8)
:setPriority(5)
local PARRY_MODEL = models.player.Base.Torso.Waist.Parry
PARRY_MODEL:setPrimaryRenderType("EYES")
PARRY_MODEL:setVisible(false)



local function parry()
	PARRY_MODEL:setVisible(true)
	PARRY_ANIM:stop():play()
	if player:isLoaded() then
		sounds:playSound("sounds.zzz_perry",player:getPos(),1,math.lerp(0.9,1.1,math.random()))
	end
	return true
end

events.ON_PLAY_SOUND:register(function (id, pos, volume, pitch, loop, category, path)
	if id == "minecraft:item.shield.block" and (pos-player:getPos()):lengthSquared() < 1 then
		parry()
		return true
	end
end)

patpat.events.ON_PLAYER_PAT:register(parry)

