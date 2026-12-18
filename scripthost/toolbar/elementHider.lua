local Macro = require("lib.GNMacros")
local TextFormatter = require("lib.textFormatter")
local HideUI = require("scripthost.hideUI")

local myApp

---@param events GN.Macros.EventsAPI
---@param screen GNUI.Canvas
---@param GNUI GNUIAPI
---@param btn GNUI.Box
myApp = Macro.new(function(self, events, screen, GNUI, btn)
	HideUI.CHAT.emotes = true
	local window = btn:parse({
		style = "opaque",
		size = vec(110, 100),
		growDirection = vec(1, -1),
		pos = vec(-27, -2),
		sizing = { "FIXED", "FIT" },
		layout = "VERTICAL",
		{
			{
				type = "button",
				style = "secondary",
				text = TextFormatter.toSmallCaps("Emotes"),
				sizing = { "FILL", "FIT" },
			},
			{
				type = "container",
				layout = "VERTICAL",
				size = vec(0, 11 * 6),
				sizing = { "FILL", "FIXED" },
				name = "emotes",
			},
		},
	})

	local emotes = window:getChild("emotes")

	for id, name in ipairs(HideUI.getList()) do
		local btn = emotes:parse({
			type = "button",
			sizing = { "FILL", "FIXED" },
			text = "  " .. name,
			wrapText = false,
			textAlign = vec(-1, 0),
			size = vec(0,11),
			style="secondary",
			toggle = true
		})
		local o = name
		---@cast btn GNUI.Widget.Button
		btn.BUTTON_DOWN:register(function ()
			HideUI[o].elementHider = true
		end)
		
		btn.BUTTON_UP:register(function ()
			HideUI[o].elementHider = nil
		end)
	end

	events.ON_EXIT:register(function()
		window:free()
		HideUI.CHAT.emotes = nil
	end)
end)

return myApp
