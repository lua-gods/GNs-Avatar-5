local COAT_GLOW = false

if COAT_GLOW then
	local glowParts = {
		models.player.Base.Torso.Waist.Chest.Coat.innerCube,
		models.player.Base.Torso.Waist.Chest.Coat.CoatBottom.innerCube,
		models.player.Base.Torso.Waist.Chest.Coat.innerCube2,
	}
	
	for index, value in ipairs(glowParts) do
		value:setPrimaryRenderType("CUTOUT")
		value:setSecondaryTexture("PRIMARY")
		value:setSecondaryRenderType("EYES")
	end
end