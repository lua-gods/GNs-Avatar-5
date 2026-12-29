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
		{ minX = -75, maxX = 0, minZ = -65, maxZ = 0 },
		{ minX = -65, maxX = 10, minZ = -45, maxZ = 20 },
	},
})

GNRope.new(COAT.CoatBottom, {
	tipLength = 8,
	drag = 0.34,
	gravity = 14.0,
	stiffness = { 0.24, 0.14 },
	limits = {
		{ minX = -25, maxX = -10, minZ = -25, maxZ = 25 },
	},
})

GNRope.new(COAT.CoatRight, {
	tipLength = 8,
	drag = 0.34,
	gravity = 14.0,
	stiffness = { 0.24, 0.14 },
	limits = {
		{ minX = -75, maxX = 0, minZ = 0, maxZ = 65 },
		{ minX = -65, maxX = 10, minZ = -20, maxZ = 45 },
	},
})

local tie = models.player.Base.Torso.Waist.Chest.BodyTop.Tie

GNRope.new(GNRope.getModelChain(tie), {
	tipLength = 8,
	drag = 0.34,
	gravity = 14.0,
	stiffness = { 0.24, 0.14 },
	limits = {
		{ minX = 0, maxX = 65 },
		{ minX = 0, maxX = 10 },
	},
})

local SWORD = models.player.Base.Torso.Waist.Chest.SwordBack

GNRope.new(GNRope.getModelChain(SWORD), {
	tipLength = 8,
	drag = 0.34,
	gravity = 14.0,
	stiffness = { 0.24, 0.14 },
})

local awiBendLib = require("lib.awiBendLib")

local part = models.player.Base.Torso.Waist.Chest.RightArm.RightElbow.RightHand.Donert2


local chain = GNRope.new(part, {
	tipLength = 8,
	drag = 0.34,
	gravity = 14.0,
	stiffness = { 0.24, 0.14 },
})

for index, value in ipairs(chain.parts) do
	awiBendLib.new(value)
end

