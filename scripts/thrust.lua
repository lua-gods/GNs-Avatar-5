local Sequencer = require("lib.sequencer")

local STRENGTH = 0.1

local dash = keybinds:newKeybind("dash", "key.mouse.4")

local timer = 0

---@type Sound[]
local playingSounds = {}

---@param id Minecraft.soundID
---@param pitch number?
---@param volume number?
local function sound(id, pitch, volume)
	if player:isLoaded() then
		playingSounds[#playingSounds + 1] = sounds:playSound(id, player:getPos(), volume or 1, pitch or 1)
	end
end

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
				if player:isLoaded() then
					local pos = player:getPos():add(0, 1, 0)
					local dir = player:getLookDir()
					for i = 1, 2, 1 do
						local v = vectors
							.vec3(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
							:normalize() * math.random() * 0.2 + dir * math.random()
						particles
							:newParticle("minecraft:end_rod", pos)
							:setVelocity(v)
							:color(colors[math.random(1, #colors)])
					end
					if host:isHost() then
						silly:addVel(dir * STRENGTH)
					end
				end
			end, "thrust")
		else
			events.TICK:remove("thrust")
		end
	end
end

dash:onPress(function(modifiers, self)
	pings.THRUST(true)
end):onRelease(function(modifiers, self)
	pings.THRUST(false)
end)
