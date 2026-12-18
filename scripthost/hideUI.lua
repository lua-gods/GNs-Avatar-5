--[[______   __
  / ____/ | / /  by: GNanimates / https://gnon.top / Discord: @gn68s
 / / __/  |/ / name: Vanilla UI Visibility Manager
/ /_/ / /|  /  desc: Manages silly:setHudElementDisabled using per-element flag tables
\____/_/ |_/ source: ]]

local ELEMENTS = {
	"HOTBAR",
	"EXPERIENCE_BAR",
	"JUMP_METER",
	"SELECTED_ITEM_NAME",
	"PLAYER_HEALTH",
	"PLAYER_HUNGER",
	"VEHICLE_HEALTH",
	"VIGNETTE",
	"SPYGLASS_OVERLAY",
	"TEXTURE_OVERLAY",
	"PORTAL_OVERLAY",
	"EFFECTS",
	"CHAT",
	"BOSS_HEALTH_OVERLAY",
	"PLAYER_TAB_OVERLAY",
	"SUBTITLE_OVERLAY",
	"ARMOR_BAR",
}

---@class VanillaUI
---@field HOTBAR table<any, boolean?>
---@field EXPERIENCE_BAR table<any, boolean?>
---@field JUMP_METER table<any, boolean?>
---@field SELECTED_ITEM_NAME table<any, boolean?>
---@field PLAYER_HEALTH table<any, boolean?>
---@field PLAYER_HUNGER table<any, boolean?>
---@field VEHICLE_HEALTH table<any, boolean?>
---@field VIGNETTE table<any, boolean?>
---@field SPYGLASS_OVERLAY table<any, boolean?>
---@field TEXTURE_OVERLAY table<any, boolean?>
---@field PORTAL_OVERLAY table<any, boolean?>
---@field EFFECTS table<any, boolean?>
---@field CHAT table<any, boolean?>
---@field BOSS_HEALTH_OVERLAY table<any, boolean?>
---@field PLAYER_TAB_OVERLAY table<any, boolean?>
---@field SUBTITLE_OVERLAY table<any, boolean?>
---@field ARMOR_BAR table<any, boolean?>
local vanillaUI = {}

local function createElementTable(element)
	local backing = {}
	local disabled = false

	return setmetatable({}, {
		__index = backing,
		__newindex = function(_, key, value)
			backing[key] = value and true or nil
			local shouldDisable = next(backing) ~= nil
			if shouldDisable ~= disabled then
				disabled = shouldDisable
				if silly then
					silly:setHudElementDisabled(element, disabled)
				end
			end
		end,
		__pairs = function()
			return pairs(backing)
		end,
	})
end

for _, element in ipairs(ELEMENTS) do
	vanillaUI[element] = createElementTable(element)
end

---@return string[]
function vanillaUI.getList()
	return ELEMENTS
end

return vanillaUI
