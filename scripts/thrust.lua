local Sync = require("lib.GNSync")

local keyThrust = keybinds:newKeybind("dash", "key.mouse.4")
local keyDash = keybinds:newKeybind("dash","key.mouse.5")

local THRUST_STRENGTH = 0.1
local DASH_STRENGTH = 8

Sync.define("falling")

---@type Sound[]
local playingSounds = {}

local colors = {
	vectors.hexToRGB("#d3fc7e"),
	vectors.hexToRGB("#99e65f"),
	vectors.hexToRGB("#5ac54f"),
	vectors.hexToRGB("#33984b"),
	vectors.hexToRGB("#1e6f50"),
	vectors.hexToRGB("#134c4c"),
	vectors.hexToRGB("#0c2e44"),
}

local isThrust = false
function pings.THRUST(is)
	if isThrust ~= is then
		isThrust = is
		if is then
			events.TICK:register(function()
				Sync.falling = true
				if player:isLoaded() then
					local pos = player:getPos():add(0, 1, 0)
					local dir = player:getLookDir()
					if player:isOnGround() then
						dir.y = math.max(dir.y,0)
					end
					dir:normalize()
					for i = 1, 2, 1 do
						local v = vectors
							.vec3(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
							:normalize() * math.random() * 0.2 - dir * math.random() * 0.5
						particles
							:newParticle("minecraft:end_rod", pos)
							:setVelocity(v)
							:scale(1)
							:color(colors[math.random(1, #colors)])
					end
					if host:isHost() then
						silly:setVel(player:getVelocity() * 0.95 + dir * THRUST_STRENGTH)
						--silly:addVel(dir * STRENGTH)
					end
				end
			end, "thrust")
		else
			events.TICK:remove("thrust")
		end
	end
end

keyThrust:onPress(function(modifiers, self)
	pings.THRUST(true)
end):onRelease(function(modifiers, self)
	pings.THRUST(false)
end)



function pings.DASH(x,y,z)
   if player:isLoaded() then
		Sync.falling = true
      local pos = player:getPos():add(0,1,0)
      sounds["minecraft:entity.illusioner.mirror_move"]:setSubtitle("Player Dashes"):pitch(0.9):pos(pos):play()
      particles:newParticle("minecraft:flash",pos):setColor(0.5,1,0.4)
      local dir = vec(x,y,z)
      for i = 1, 200, 1 do
         local v = vectors.vec3(math.random()-0.5,math.random()-0.5,math.random()-0.5):normalize()*math.random()*0.2 + (dir) * math.random()
         particles:newParticle("minecraft:end_rod",pos):setVelocity(v):color(colors[math.random(1,#colors)])
      end
      if host:isHost() then
         silly:setVelocity(dir)
      end
   end
end

events.TICK:register(function ()
	local pos = player:getPos()
	for index, sound in ipairs(playingSounds) do
		if not sound:isPlaying() then
			table.remove(playingSounds,index)
		else
			sound:setPos(pos)
		end
	end
end)

keyDash:onPress(function (modifiers, self)
	timer = 0
	events.TICK:register(function ()
		timer = timer + 0.1
		renderer:setFOV(1/(1+timer))
	end,"dashCharge")
end):onRelease(function (modifiers, self)
	events.TICK:remove("dashCharge")
	if player:isLoaded() then
		renderer:setFOV()
		pings.DASH((player:getLookDir() * DASH_STRENGTH * timer):unpack())
	end
end)


events.TICK:register(function ()
	if player:isOnGround() then
		Sync.falling = false
	end
end)