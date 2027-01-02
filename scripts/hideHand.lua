local placeholder = models:newPart("placeholder_item")

placeholder
:setParentType("ITEM")
:newBlock(""):block("minecraft:dirt"):scale(0,0,0)


events.ITEM_RENDER:register(function (item, mode, pos, rot, scale, lefthanded)
	if item.id:find("sword") or item.id:find("shield") then
		return placeholder
	end
end)