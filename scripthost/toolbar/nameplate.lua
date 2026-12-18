local TextFormatter = require("lib.textFormatter")
local Macro = require("lib.GNMacros")
local ColorPicker = require("scripthost.ui.utils.colorPicker")
local Nameplate = require("scripts.nameplate")
local Sync = require("lib.GNSync")
local HideUI = require("scripthost.hideUI")

local myApp

---@param events GN.Macros.EventsAPI
---@param screen GNUI.Canvas
---@param GNUI GNUIAPI
---@param btn GNUI.Box
myApp = Macro.new(function(self, events, screen, GNUI, btn)
	HideUI.CHAT.nameplateEditor = true
	local window = btn:parse({
		style = "opaque",
		size = vec(100, 100),
		growDirection = vec(1, -1),
		pos = vec(-14, -2),
		sizing = { "FIXED", "FIT" },
		layout = "VERTICAL",
		{
			{
				type = "button",
				style = "secondary",
				text = TextFormatter.toSmallCaps("nameplate editor"),
				sizing = { "FILL", "FIT" },
			},
			{
				name="preview",
				text = "...",
				wrapText=false,
				textAlign = vec(0, 0),
				textScale = 1,
				sizing = { "FILL", "FIT" },
			},
			{
				layout = "HORIZONTAL",
				sizing = { "FILL", "FIXED" },
				size = vec(0, 13),
				{
					{
						type = "button",
						size = vec(5, 0),
						name="btnColor1",
						sizing={"FIXED","FILL"}
					},
					{
						name="namePrefix",
						type = "textField",
						sizing = { "FIXED", "FIT" },
						size = vec(20,0),
						wrapText=false,
					},
					{
						name="nameField",
						type = "textField",
						sizing = { "FILL", "FIT" },
					},
					{
						name="btnColor2",
						type = "button",
						size = vec(5, 0),
						sizing={"FIXED","FILL"}
					},
				},
			},
		},
	})
	
	local btnColor1 = window:getChild("btnColor1") ---@cast btnColor1 GNUI.Widget.Button
	local btnColor2 = window:getChild("btnColor2") ---@cast btnColor2 GNUI.Widget.Button
	local nameField = window:getChild("nameField") ---@cast nameField GNUI.Widget.TextField
	local namePrefix = window:getChild("namePrefix") ---@cast namePrefix GNUI.Widget.TextField
	local preview = window:getChild("preview")
	
	local function updatePreview()
		preview:setText(parseJson(Nameplate.getNameComponent()))
	end
	
	do
		local picker
		btnColor1:setColor(Sync.clr_from)
		btnColor1.PRESSED:register(function ()
			if picker then picker:close() end
			picker = ColorPicker(screen,GNUI)
			picker:setColor(Sync.clr_from)
			picker.COLOR_CHANGED:register(function (clr)
				btnColor1:setColor(clr.xyz)
				Sync.clr_from = clr.xyz
				updatePreview()
			end)
		end)
	end
	
	do
		local picker 
		btnColor2:setColor(Sync.clr_to)
		btnColor2.PRESSED:register(function ()
			if picker then picker:close() end
			picker = ColorPicker(screen,GNUI)
			picker:setColor(Sync.clr_to)
			picker.COLOR_CHANGED:register(function (clr)
				btnColor2:setColor(clr.xyz)
				Sync.clr_to = clr.xyz
				updatePreview()
			end)
		end)
	end
	
	
	local function updateName(name)
		Sync.name = name
		updatePreview()
	end
	
	
	preview:setText(parseJson(Nameplate.getNameComponent()))
	nameField:setField(Nameplate.getName())
	nameField.FIELD_CONFIRMED:register(updateName)
	nameField.FIELD_CHANGED:register(updateName)
	
	
	local function updatePrefix(name)
		Sync.name_prefix = name
		updatePreview()
	end
	
	namePrefix:setField(Sync.name_prefix)
	namePrefix.FIELD_CONFIRMED:register(updatePrefix)
	namePrefix.FIELD_CHANGED:register(updatePrefix)
	
	events.ON_EXIT:register(function ()
		window:free()
		HideUI.CHAT.nameplateEditor = nil
	end)
end)

return myApp
