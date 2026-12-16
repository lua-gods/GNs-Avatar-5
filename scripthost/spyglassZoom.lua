local useKey = keybinds:fromVanilla("key.use")
local isActive = false
local zoom

local function scroll (dir)
	zoom = zoom * (1 + dir * 0.1)
	zoom = math.max(zoom,1)
	renderer:setFOV(1/zoom)
	return true
end

useKey:onPress(function ()
	if player:isLoaded() then
		if player:getHeldItem().id == "minecraft:spyglass" then
			zoom = 7
			isActive = true
			scroll(0)
			events.MOUSE_SCROLL:register(scroll)
		end
	end
end):onRelease(function (modifiers, self)
	if isActive then
		isActive = false
		renderer:setFOV()
		events.MOUSE_SCROLL:remove(scroll)
	end
end)