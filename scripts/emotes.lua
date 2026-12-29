local Sync = require("lib.GNSync")

Sync.define("emote",nil,false)

local api = {}

local anims = animations["models.player"]
local EMOTES = {
	anims.chill,
	anims.california,
	anims.billy,
	anims.DestroyMe,
	anims.orangeJustice,
	anims.skyrimShuffle,
	anims.FallOverSolid,
	anims.LethalCompany2,
	anims.HatGirlDance,
	anims.DanceCarramelDancen,
	anims.DanceSquish2,
	anims.DanceDuckDance,
	anims.DanceDuckDance2,
	anims.penguin,
	anims.tpose,
	anims.Clip,
	anims.DanceSpin,
	anims.roblox,
	anims.Danceclubpenguin,
	anims.DanceKazotskykick,
	anims.DanceKazotskykick2,
	anims.sitEmote,
	anims.sitShame,
	anims.sitCorner,
	anims.sitCorner2,
	anims.sitCorner3,
	anims.sitIndian,
	anims.sitChairRelazed,
	anims.sit,
}

local LOOKUP_EMOTES = {}

for index, value in ipairs(LOOKUP_EMOTES) do
	LOOKUP_EMOTES[value] = index
end

function api.getEmotesList()
	return EMOTES
end

function api.playEmote(id)
	Sync.emote = id
end

function api.getCurrentEmote()
	return Sync.emote
end

local lastEmote
Sync.changes.emote:register(function (id)
	if lastEmote then
		lastEmote:stop()
	end
	local newEmote = EMOTES[id]
	if newEmote then
		newEmote:play()
	end
	lastEmote = newEmote
end)

return api