local GNRope = require("lib.GNRope")
require("scripts.sword")
local COAT_GLOW = false
local COAT = models.player.Base.Torso.Waist.Chest.Coat

if COAT_GLOW then
	local glowParts = {
		COAT.innerCube,
		COAT.CoatBottom.innerCube,
		COAT.innerCube2,
	}

	for _, value in ipairs(glowParts) do
		value:setPrimaryRenderType("CUTOUT")
		value:setSecondaryTexture("PRIMARY")
		value:setSecondaryRenderType("EYES")
	end
end

--────────────────────────-< Coat Sleeve Rope Physics >-────────────────────────--
local awiBendLib = require("lib.awiBendLib")

---@param rope GNRope.Chain
local function apply(rope)
	for index, value in ipairs(rope.parts) do
		local pivot = value:getPivot()
		awiBendLib.new(value,nil,function (pos)
			return (pos.y-pivot.y) >= -2
		end)
	end
end

apply(GNRope.new(COAT.CoatLeft, {
	tipLength = 8,
	drag = 0.34,
	gravity = 14.0,
	stiffness = { 0.24, 0.14 },
	limits = {
		{ minX = -75, maxX = 0, minZ = -65, maxZ = 0 },
		{ minX = -65, maxX = 10, minZ = -45, maxZ = 20 },
	},
}))



apply(GNRope.new(COAT.CoatTail, {
	tipLength = 8,
	drag = 0.1,
	gravity = 14.0,
	stiffness = { 0.24, 0.14 },
	limits = {
		{minX = -25, maxX = 0, minZ = -25, maxZ = 25,},
		{minX = -25, maxX = 0, minZ = -25, maxZ = 25}
	},
}))

apply(GNRope.new(COAT.CoatRight, {
	tipLength = 8,
	drag = 0.34,
	gravity = 14.0,
	stiffness = { 0.24, 0.14 },
	limits = {
		{ minX = -75, maxX = 0, minZ = 0, maxZ = 65 },
		{ minX = -65, maxX = 10, minZ = -20, maxZ = 45 },
	},
}))

local tie = models.player.Base.Torso.Waist.Chest.BodyTop.Tie

apply(GNRope.new(GNRope.getModelChain(tie), {
	tipLength = 8,
	drag = 0.34,
	gravity = 14.0,
	stiffness = { 0.24, 0.14 },
	limits = {
		{ minX = 0, maxX = 65 },
		{ minX = 0, maxX = 10 },
	},
}))

GNRope.new(models.player.Base.Torso.Waist.Chest.SwordBack, {
	tipLength = 8,
	drag = 0.34,
	gravity = 14.0,
	stiffness = { 0.24, 0.14 },
	windScale = 0.1,
})


-- Terraria wind ost
local timer = 0
events.TICK:register(function ()
	timer = timer + 1
	if timer > 40 then
		timer = 0
		local light = world.getSkyLightLevel(player:getPos())
		GNRope.wind = vec(light / 15,0,0)
	end
end)