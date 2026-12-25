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
GNRope.new(COAT.CoatLeft, {
	tipLength = 8,
	drag = 0.34,
	gravity = 14.0,
	stiffness = { 0.24, 0.14 },
	limits = {
		{ minX = -75, maxX = 0, minZ = -65, maxZ = 0 }, -- CoatLeft: never rotates past +0° X or inward past 0° Z
		{ minX = -65, maxX = 10, minZ = -45, maxZ = 20 }, -- CoatLeft2
	},
})

GNRope.new(COAT.CoatRight, {
	tipLength = 8,
	drag = 0.34,
	gravity = 14.0,
	stiffness = { 0.24, 0.14 },
	limits = {
		{ minX = -75, maxX = 0, minZ = 0, maxZ = 65 }, -- CoatRight: never rotates past +0° X or inward past 0° Z
		{ minX = -65, maxX = 10, minZ = -20, maxZ = 45 }, -- CoatRight2
	},
})

local tie = models.player.Base.Torso.Waist.Chest.BodyTop.Tie

GNRope.new(GNRope.getModelChain(tie), {
	tipLength = 8,
	drag = 0.34,
	gravity = 14.0,
	stiffness = { 0.24, 0.14 },
	limits = {
		{ minX = 0, maxX = 65 }, -- CoatLeft: never rotates past +0° X or inward past 0° Z
		{ minX = 0, maxX = 10 }, -- CoatLeft2
	},
})

local SWORD = models.player.Base.Torso.Waist.Chest.SwordBack

GNRope.new(GNRope.getModelChain(SWORD), {
	tipLength = 8,
	drag = 0.34,
	gravity = 14.0,
	stiffness = { 0.24, 0.14 },

})