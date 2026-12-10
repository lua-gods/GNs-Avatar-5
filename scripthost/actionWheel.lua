-- fuck the action wheel WOOOO!!
local key = keybinds:newKeybind("Free Cursor","key.keyboard.left.alt")

key.press = function (modifiers, self)
	host.unlockCursor = true
	return true
end

key.release = function (modifiers, self)
	host.unlockCursor = false
	return true
end