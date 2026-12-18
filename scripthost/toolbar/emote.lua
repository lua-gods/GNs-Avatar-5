---@diagnostic disable: param-type-mismatch
local Macro = require("lib.GNMacros")
local TextFormatter = require("lib.textFormatter")
local EmotesServer = require("scripts.emotes")
local HideUI = require("scripthost.hideUI")
local Tween = require("lib.GNtween")

local myApp
local offset = 0

---@param events GN.Macros.EventsAPI
---@param screen GNUI.Canvas
---@param GNUI GNUIAPI
---@param btn GNUI.Box
myApp = Macro.new(function(self, events, screen, GNUI, btn)
	Tween.new{
		duration=0.2,
		easing="inOutQuad",
		tick=function (v, t)
			offset = v
		end
	}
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

	for id, animation in ipairs(EmotesServer.getEmotesList()) do
		local btn = emotes:parse({
			type = "button",
			sizing = { "FILL", "FIXED" },
			text = "  " .. animation:getName(),
			wrapText = false,
			textAlign = vec(-1, 0),
			size = vec(0,11),
			style="flat",
			color = vec(1,1,1) * (id % 2 == 1 and 0.1 or 0.15)
		})
		local o = id
		---@cast btn GNUI.Widget.Button
		btn.PRESSED:register(function ()
			if EmotesServer.getCurrentEmote() == id then
				EmotesServer.playEmote(nil)
			else
				EmotesServer.playEmote(o)
			end
		end)
	end
	
	events.RENDER:register(function (delta, ctx, matrix)
		if ctx == "FIRST_PERSON" then
			renderer:cameraPos()
		else
			renderer:cameraPos(offset,0,0)
		end
	end)

	events.ON_EXIT:register(function()
		window:free()
		HideUI.CHAT.emotes = nil
		if not renderer:isFirstPerson() then
			Tween.new{
			duration=0.2,
			easing="inOutQuad",
			tick=function (v, t)
				renderer:cameraPos(1-v,0,0)
			end,
			onFinish=function ()
				renderer:cameraPos()
			end
		}
		end
	end)
end)

return myApp
