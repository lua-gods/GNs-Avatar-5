---@diagnostic disable: param-type-mismatch
local Macro = require("lib.GNMacros")
local Window = require("scripthost.ui.window")

local WIN_SIZE = vec(248, 290)
local UPDATE_RATE = 4
local HEADER_H = 15
local ROW_H = 13
local LABEL_W = 74
local GAP = 2
local MAX_DIST = 64
local GRAY = vec(1, 1, 1)

local CLR_BLOCK = vectors.hexToRGB("#ffc825")
local CLR_ENTITY = vectors.hexToRGB("#00cdf9")
local CLR_WORLD = vectors.hexToRGB("#99e65f")
local CLR_TAG = vectors.hexToRGB("#f389f5")
local CLR_PROP = vectors.hexToRGB("#db3ffd")
local CLR_WARN = vectors.hexToRGB("#ff5000")
local CLR_OK = vectors.hexToRGB("#5ac54f")

local HEAT = {}
for i, hex in ipairs({ "#1b1b1b", "#00396d", "#1e6f50", "#99e65f", "#ffc825", "#ff5000", "#ff0040" }) do
	HEAT[i] = vectors.hexToRGB(hex)
end

local function heatBg(baseBg, frac)
	if frac <= 0 then
		return baseBg, GRAY * 0.5
	end
	local t = math.clamp(frac, 0, 1) * (#HEAT - 1) + 1
	local idx = math.min(math.floor(t), #HEAT - 1)
	local c = math.lerp(baseBg, math.lerp(HEAT[idx], HEAT[idx + 1], t - idx), 0.72)
	local luma = c.x * 0.299 + c.y * 0.587 + c.z * 0.114
	return c, luma > 0.52 and (GRAY * 0.08) or GRAY
end

local function contrastText(c)
	local luma = c.x * 0.299 + c.y * 0.587 + c.z * 0.114
	return luma > 0.52 and (GRAY * 0.08) or GRAY
end

local function safe(obj, method, ...)
	if obj == nil then return nil end
	local fn = obj[method]
	if type(fn) ~= "function" then return nil end
	local ok, res = pcall(fn, obj, ...)
	if ok then return res end
	return nil
end

local function clipUtf8(s, maxChars)
	s = tostring(s or "")
	local count = 0
	local byteEnd = #s
	local truncated = false
	for pos in string.gmatch(s, "()[%z\1-\127\194-\244][\128-\191]*") do
		count = count + 1
		if count > maxChars then
			byteEnd = pos - 1
			truncated = true
			break
		end
	end
	return truncated and (s:sub(1, byteEnd) .. "~") or s
end

local function fmtNum(n, dec)
	if type(n) ~= "number" then return tostring(n or "-") end
	if n == math.huge then return "inf" end
	if n == -math.huge then return "-inf" end
	if dec == 0 or (n % 1 == 0 and not dec) then
		return string.format("%.0f", n)
	end
	return (string.format("%." .. (dec or 2) .. "f", n):gsub("0+$", ""):gsub("%.$", ""))
end

local function fmtVec(v, dec)
	if not v then return "-" end
	local d = dec or 2
	if type(v) == "Vector3" then
		return string.format("%s, %s, %s", fmtNum(v.x, d), fmtNum(v.y, d), fmtNum(v.z, d))
	elseif type(v) == "Vector2" then
		return string.format("%s, %s", fmtNum(v.x, d), fmtNum(v.y, d))
	elseif type(v) == "Vector4" then
		return string.format("%s, %s, %s, %s", fmtNum(v.x, d), fmtNum(v.y, d), fmtNum(v.z, d), fmtNum(v.w, d))
	end
	return tostring(v)
end

local function fmtBool(b)
	return b and "true" or "false"
end

local function fmtValue(v, maxChars, depth)
	local t = type(v)
	local out
	if t == "nil" then
		out = "nil"
	elseif t == "boolean" then
		out = v and "true" or "false"
	elseif t == "number" then
		out = fmtNum(v, 3)
	elseif t == "string" then
		out = (v:gsub("\r", "\\r"):gsub("\n", "\\n"):gsub("\t", "\\t"))
	elseif t == "Vector2" or t == "Vector3" or t == "Vector4" then
		out = "(" .. fmtVec(v, 2) .. ")"
	elseif t == "table" then
		depth = (depth or 0) + 1
		if depth > 2 then
			out = "{...}"
		else
			local parts = {}
			local n = 0
			for k, val in pairs(v) do
				n = n + 1
				if n <= 4 then
					parts[n] = tostring(k) .. "=" .. fmtValue(val, 14, depth)
				end
			end
			if n > 4 then
				parts[#parts + 1] = "+" .. (n - 4)
			end
			out = "{" .. table.concat(parts, ", ") .. "}"
		end
	else
		out = tostring(v)
	end
	if maxChars and maxChars > 0 then
		return clipUtf8(out, maxChars)
	end
	return out
end

local function fmtClock(dayTime)
	local t = ((dayTime or 0) + 6000) % 24000
	local hours = math.floor(t / 1000)
	local mins = math.floor((t % 1000) * 60 / 1000)
	return string.format("%02d:%02d", hours, mins)
end

local function cardinalFromYaw(yaw)
	local y = (yaw or 0) % 360
	if y >= 337.5 or y < 22.5 then return "S (+Z)"
	elseif y < 67.5 then return "SW (-X +Z)"
	elseif y < 112.5 then return "W (-X)"
	elseif y < 157.5 then return "NW (-X -Z)"
	elseif y < 202.5 then return "N (-Z)"
	elseif y < 247.5 then return "NE (+X -Z)"
	elseif y < 292.5 then return "E (+X)"
	else return "SE (+X +Z)"
	end
end

local function translatedBlockName(id)
	if not id or type(id) ~= "string" then return "-" end
	local ns, path = id:match("([^:]+):([^:]+)")
	if not ns or not path then return id end
	local key = string.format("block.%s.%s", ns, path)
	local ok, tr = pcall(client.getTranslatedString, key)
	if ok and tr and tr ~= key then return tr end
	return path
end

local function translatedBiomeName(id)
	if not id or type(id) ~= "string" then return "-" end
	local ns, path = id:match("([^:]+):([^:]+)")
	if not ns or not path then return id end
	local key = string.format("biome.%s.%s", ns, path)
	local ok, tr = pcall(client.getTranslatedString, key)
	if ok and tr and tr ~= key then return tr end
	return id
end

local function pushHeader(rows, title, color)
	rows[#rows + 1] = { header = true, label = title, color = color or GRAY }
end

local function pushRow(rows, label, value, opts)
	opts = opts or {}
	local vStr = opts.display or tostring(value == nil and "-" or value)
	rows[#rows + 1] = {
		label = label,
		value = vStr,
		copy = opts.copy ~= nil and tostring(opts.copy) or tostring(value == nil and "" or value),
		color = opts.color,
		heat = opts.heat,
		swatch = opts.swatch,
		tooltip = opts.tooltip,
	}
end

local function appendSortedMap(rows, title, color, tbl, maxItems, valueColor)
	if type(tbl) ~= "table" then return end
	local keys = {}
	for k in pairs(tbl) do
		keys[#keys + 1] = tostring(k)
	end
	if #keys == 0 then return end
	table.sort(keys)
	pushHeader(rows, string.format("%s (%d)", title, #keys), color)
	local limit = maxItems and math.min(#keys, maxItems) or #keys
	for i = 1, limit do
		local k = keys[i]
		local raw = tbl[k]
		if raw == nil then raw = tbl[tonumber(k)] end
		pushRow(rows, k, fmtValue(raw, 48), {
			copy = fmtValue(raw, 0),
			color = valueColor,
			tooltip = k .. " = " .. fmtValue(raw, 0) .. "\nClick to copy value",
		})
	end
	if #keys > limit then
		pushRow(rows, "...", string.format("+%d more (switch to full tab)", #keys - limit), { color = GRAY * 0.5 })
	end
end

local function appendTags(rows, title, color, tags, maxItems)
	if type(tags) ~= "table" or #tags == 0 then return end
	local sorted = {}
	for i = 1, #tags do
		sorted[i] = tostring(tags[i])
	end
	table.sort(sorted)
	pushHeader(rows, string.format("%s (%d)", title, #sorted), color)
	local limit = maxItems and math.min(#sorted, maxItems) or #sorted
	for i = 1, limit do
		local t = sorted[i]
		pushRow(rows, "#" .. i, t, {
			copy = t,
			color = color,
			tooltip = t .. "\nClick to copy tag",
		})
	end
	if #sorted > limit then
		pushRow(rows, "...", string.format("+%d more tags", #sorted - limit), { color = GRAY * 0.5 })
	end
end

local function sampleBlock(includeFluids)
	if not player:isLoaded() then return nil end
	local block, hitPos, face = safe(player, "getTargetedBlock", includeFluids, MAX_DIST)
	if not block then return nil end
	local id = safe(block, "getID") or "minecraft:air"
	local pos = safe(block, "getPos")
	local eyePos = safe(player, "getPos")
	local eyeH = safe(player, "getEyeHeight") or 1.62
	if eyePos then
		eyePos = eyePos + vec(0, eyeH, 0)
	end
	local dist = (pos and eyePos) and (pos + vec(0.5, 0.5, 0.5) - eyePos):length() or nil
	local isAir = (id == "minecraft:air" or id == "minecraft:void_air" or id == "minecraft:cave_air")

	local mapColor = safe(block, "getMapColor")
	local props = safe(block, "getProperties")
	local tags = safe(block, "getTags")
	local entityData = safe(block, "getEntityData")
	local blockLight = pos and safe(world, "getBlockLightLevel", pos) or nil
	local skyLight = pos and safe(world, "getSkyLightLevel", pos) or nil
	local redstone = pos and safe(world, "getRedstonePower", pos) or nil

	return {
		block = block,
		id = id,
		name = translatedBlockName(id),
		pos = pos,
		hitPos = hitPos,
		face = face,
		dist = dist,
		isAir = isAir,
		hardness = safe(block, "getHardness"),
		friction = safe(block, "getFriction"),
		resistance = safe(block, "getBlastResistance"),
		luminance = safe(block, "getLuminance"),
		mapColor = mapColor,
		isFullCube = safe(block, "isFullCube"),
		isOpaque = safe(block, "isOpaque"),
		isSolid = safe(block, "isSolidBlock"),
		isTranslucent = safe(block, "isTranslucent"),
		hasCollision = safe(block, "hasCollision"),
		hasInventory = safe(block, "hasInventory"),
		isFluid = safe(block, "isFluid"),
		props = props,
		tags = tags,
		entityData = entityData,
		blockLight = blockLight,
		skyLight = skyLight,
		redstone = redstone,
	}
end

local function sampleEntity()
	if not player:isLoaded() then return nil end
	local ent = safe(player, "getTargetedEntity", MAX_DIST)
	if not ent then return nil end
	local eyePos = safe(player, "getPos")
	local eyeH = safe(player, "getEyeHeight") or 1.62
	if eyePos then
		eyePos = eyePos + vec(0, eyeH, 0)
	end
	local pos = safe(ent, "getPos")
	local dist = (pos and eyePos) and (pos - eyePos):length() or nil
	local uuid = safe(ent, "getUUID")
	local isLiving = safe(ent, "isLiving")
	local isPlayer = safe(ent, "isPlayer")
	local vel = safe(ent, "getVelocity")

	local avatarInfo = nil
	if isPlayer and uuid then
		local vars = world.avatarVars and world.avatarVars()
		local pVars = vars and vars[uuid]
		if pVars then
			local count = 0
			for _ in pairs(pVars) do count = count + 1 end
			avatarInfo = { loaded = true, varCount = count }
		else
			avatarInfo = { loaded = false, varCount = 0 }
		end
		if silly and silly.getProfiler then
			local ok, prof = pcall(silly.getProfiler, silly, uuid)
			if ok and prof and avatarInfo then
				avatarInfo.mem = safe(prof, "getMemoryUsage")
			end
		end
	end

	return {
		ent = ent,
		name = safe(ent, "getName") or "Unknown",
		type = safe(ent, "getType") or "unknown",
		uuid = uuid,
		pos = pos,
		eyeHeight = safe(ent, "getEyeHeight"),
		vel = vel,
		speed = vel and (vel:length() * 20) or nil,
		rot = safe(ent, "getRot"),
		bbox = safe(ent, "getBoundingBox"),
		dist = dist,
		isLiving = isLiving,
		isPlayer = isPlayer,
		health = isLiving and safe(ent, "getHealth") or nil,
		maxHealth = isLiving and safe(ent, "getMaxHealth") or nil,
		absorption = isLiving and safe(ent, "getAbsorptionAmount") or nil,
		armor = isLiving and safe(ent, "getArmor") or nil,
		air = safe(ent, "getAir"),
		maxAir = safe(ent, "getMaxAir"),
		onGround = safe(ent, "isOnGround"),
		sneaking = safe(ent, "isCrouching"),
		sprinting = safe(ent, "isSprinting"),
		wet = safe(ent, "isWet"),
		onFire = safe(ent, "isOnFire"),
		invisible = safe(ent, "isInvisible"),
		silent = safe(ent, "isSilent"),
		mainHand = isLiving and safe(ent, "getHeldItem", false) or nil,
		offHand = isLiving and safe(ent, "getHeldItem", true) or nil,
		vehicle = safe(ent, "getVehicle"),
		passengers = safe(ent, "getPassengers"),
		nbt = safe(ent, "getNbt"),
		avatarInfo = avatarInfo,
	}
end

local function sampleWorld()
	local pos = player:isLoaded() and safe(player, "getPos") or nil
	local biome = pos and safe(world, "getBiome", pos) or nil
	local biomeId = biome and safe(biome, "getID") or nil
	local dayTime = safe(world, "getTimeOfDay") or 0
	local rain = safe(world, "getRainGradient") or 0
	local thundering = safe(world, "isThundering")
	local server = safe(client, "getServerData") or {}
	local players = safe(world, "getPlayers")
	local pCount = 0
	if type(players) == "table" then
		for _ in pairs(players) do pCount = pCount + 1 end
	end

	return {
		dimension = safe(world, "getDimension") or "-",
		biomeId = biomeId,
		biomeName = translatedBiomeName(biomeId),
		biomeTemp = biome and safe(biome, "getTemperature") or nil,
		biomeRain = biome and safe(biome, "getDownfall") or nil,
		day = safe(world, "getDay"),
		timeOfDay = dayTime % 24000,
		clock = fmtClock(dayTime),
		moonPhase = safe(world, "getMoonPhase"),
		weather = thundering and "Thunderstorm" or (rain > 0.5 and "Rain" or "Clear"),
		rain = rain,
		spawn = safe(world, "getSpawnPoint"),
		buildHeight = { safe(world, "getBuildHeight") },
		blockLight = pos and safe(world, "getBlockLightLevel", pos) or nil,
		skyLight = pos and safe(world, "getSkyLightLevel", pos) or nil,
		serverName = server.name,
		serverIp = server.ip,
		serverMotd = server.motd,
		serverBrand = safe(client, "getServerBrand"),
		playerCount = pCount,
		fps = safe(client, "getFPS"),
		pos = pos,
		rot = player:isLoaded() and safe(player, "getRot") or nil,
		vel = player:isLoaded() and safe(player, "getVelocity") or nil,
		hp = player:isLoaded() and safe(player, "getHealth") or nil,
		maxHp = player:isLoaded() and safe(player, "getMaxHealth") or nil,
		food = player:isLoaded() and safe(player, "getFood") or nil,
		sat = player:isLoaded() and safe(player, "getSaturationLevel") or nil,
		xpLevel = player:isLoaded() and safe(player, "getExperienceLevel") or nil,
	}
end

local myApp

---@param events GN.Macros.EventsAPI
---@param screen GNUI.Canvas
---@param GNUI GNUIAPI
---@param btn GNUI.Widget.Button?
myApp = Macro.new(function(self, events, screen, GNUI, btn)
	local win = Window.new(screen)
	local ss = screen:getFinalSize()
	local winW = math.min(WIN_SIZE.x, math.max(220, ss.x - 12))
	local winH = math.min(WIN_SIZE.y, math.max(180, ss.y - 24))
	win:setTitle("World / Entity Inspector")
		:setSizing("FIXED", "FIXED")
		:setSize(winW, winH)
		:setPos(6, math.max(4, math.floor((ss.y - winH) * 0.45)))

	local closed = false
	win.ON_CLOSE:register(function()
		closed = true
		if btn and btn.down then
			btn:release()
		end
		myApp:setActive(false)
	end)
	events.ON_EXIT:register(function()
		if not closed then
			closed = true
			win:close()
		end
	end)

	local content = win:getChild("content")
	content:setSizing("FILL", "FILL"):setLayout("VERTICAL"):setChildGap(3):setPadding(3, 3, 3, 3)

	local tab = "target" -- "target" | "block" | "entity" | "world"
	local paused = false
	local includeFluids = true
	local snap = { block = nil, entity = nil, world = nil }

	local TAB_KEYS = { "target", "block", "entity", "world" }

	--────────────────────────-< Top Bar >-────────────────────────--
	local topBar = content:parse({
		layout = "HORIZONTAL",
		sizing = { "FILL", "FIXED" },
		size = vec(0, HEADER_H),
		padding = vec(1, 0, 1, 0),
		gap = GAP,
		{
			{
				type = "dropdown",
				name = "tabSelect",
				entries = { "Target", "Block", "Entity", "World" },
				value = 1,
				sizing = { "FIXED", "FILL" },
				size = vec(74, 0),
			},
			{ sizing = { "FILL", "FILL" }, captureInput = false },
			{
				type = "button",
				style = "secondary",
				name = "pauseBtn",
				text = "Live",
				textAlign = { 0, 0 },
				sizing = { "FIXED", "FILL" },
				size = vec(44, 0),
				wrapText = false,
			},
			{
				type = "button",
				style = "secondary",
				name = "fluidBtn",
				text = "Fluids",
				textAlign = { 0, 0 },
				sizing = { "FIXED", "FILL" },
				size = vec(42, 0),
				wrapText = false,
			},
			{
				type = "button",
				style = "secondary",
				name = "copyBtn",
				text = "Copy",
				textAlign = { 0, 0 },
				sizing = { "FIXED", "FILL" },
				size = vec(36, 0),
				wrapText = false,
			},
		},
	})

	local tabSelect = topBar:getChild("tabSelect") ---@cast tabSelect GNUI.Widget.Dropdown
	local pauseBtn = topBar:getChild("pauseBtn") ---@cast pauseBtn GNUI.Widget.Button
	local fluidBtn = topBar:getChild("fluidBtn") ---@cast fluidBtn GNUI.Widget.Button
	local copyBtn = topBar:getChild("copyBtn") ---@cast copyBtn GNUI.Widget.Button

	tabSelect.tooltipText = "Select inspector view (Target / Block / Entity / World)"
	pauseBtn.tooltipText = "Freeze current snapshot so you can\ninspect and copy after looking away"
	fluidBtn.tooltipText = "Include fluids (water/lava) in block raycast"
	copyBtn.tooltipText = "Copy current view's primary ID & coords to clipboard"

	--────────────────────────-< Hero Banner >-────────────────────────--
	local banner = content:parse({
		style = "opaque",
		layout = "HORIZONTAL",
		sizing = { "FILL", "FIXED" },
		size = vec(0, 20),
		padding = vec(2, 2, 2, 2),
		gap = 3,
		{
			{
				type = "button",
				style = "flat",
				name = "kindBadge",
				text = "AIR",
				textAlign = { 0, 0 },
				sizing = { "FIXED", "FILL" },
				size = vec(40, 0),
				wrapText = false,
			},
			{
				name = "bannerTitle",
				text = "No target",
				textAlign = { -1, 0 },
				textColor = GRAY,
				sizing = { "FILL", "FILL" },
				wrapText = false,
				captureInput = false,
			},
			{
				name = "bannerMeta",
				text = "",
				textAlign = { 1, 0 },
				textColor = GRAY * 0.65,
				sizing = { "FIXED", "FILL" },
				size = vec(66, 0),
				wrapText = false,
				captureInput = false,
			},
		},
	})
	local kindBadge = banner:getChild("kindBadge") ---@cast kindBadge GNUI.Widget.Button
	local bannerTitle = banner:getChild("bannerTitle")
	local bannerMeta = banner:getChild("bannerMeta")

	--────────────────────────-< Scrollable Sheet >-────────────────────────--
	local listContainer = content:parse({
		type = "container",
		name = "listContainer",
		style = "opaque",
		layout = "VERTICAL",
		sizing = { "FILL", "FILL" },
		padding = vec(2, 2, 2, 2),
		{
			{
				name = "sheet",
				layout = "VERTICAL",
				sizing = { "FILL", "FIT" },
				padding = vec(2, 2, 10, 4),
				gap = GAP,
			},
		},
	}) ---@cast listContainer GNUI.Widget.Container
	listContainer:setScrollSpeed(14)
	local sheet = listContainer:getChild("sheet")

	--────────────────────────-< Row Pools >-────────────────────────--
	local hdrPool, rowPool = {}, {}

	local function getHeader(i)
		if hdrPool[i] then return hdrPool[i] end
		local btnEl = sheet:parse({
			type = "button",
			style = "secondary",
			text = "",
			textAlign = { -1, 0 },
			padding = vec(4, 0, 4, 0),
			sizing = { "FILL", "FIXED" },
			size = vec(0, ROW_H),
			wrapText = false,
			captureInput = false,
		}) ---@cast btnEl GNUI.Widget.Button
		hdrPool[i] = btnEl
		return btnEl
	end

	local function getRow(i)
		if rowPool[i] then return rowPool[i] end
		local box = sheet:parse({
			layout = "HORIZONTAL",
			sizing = { "FILL", "FIXED" },
			size = vec(0, ROW_H),
			gap = GAP,
		})
		local lblBtn = box:parse({
			type = "button",
			style = "flat",
			text = "",
			textAlign = { 1, 0 },
			padding = vec(3, 0, 4, 0),
			sizing = { "FIXED", "FILL" },
			size = vec(LABEL_W, 0),
			wrapText = false,
		}) ---@cast lblBtn GNUI.Widget.Button
		local swatch = box:parse({
			type = "button",
			style = "flat",
			sizing = { "FIXED", "FILL" },
			size = vec(8, 0),
			captureInput = false,
		}) ---@cast swatch GNUI.Widget.Button
		local valBtn = box:parse({
			type = "button",
			style = "flat",
			text = "",
			textAlign = { -1, 0 },
			padding = vec(4, 0, 4, 0),
			sizing = { "FILL", "FILL" },
			wrapText = false,
		}) ---@cast valBtn GNUI.Widget.Button

		local r = { box = box, lblBtn = lblBtn, swatch = swatch, valBtn = valBtn }
		local function doCopy()
			if r.copy and r.copy ~= "" then
				host:setClipboard(r.copy)
			end
		end
		lblBtn.PRESSED:register(doCopy)
		valBtn.PRESSED:register(doCopy)
		rowPool[i] = r
		return r
	end

	--────────────────────────-< Section Builders >-────────────────────────--
	local function addEntityRows(rows, e, compact)
		if not e then
			pushHeader(rows, "ENTITY", CLR_ENTITY)
			pushRow(rows, "Status", "No entity targeted", { color = GRAY * 0.45 })
			return
		end
		local cat = e.isPlayer and "PLAYER" or (e.isLiving and "LIVING" or "MISC")
		pushHeader(rows, string.format("ENTITY  [%s]", cat), CLR_ENTITY)
		pushRow(rows, "Name", e.name, { color = CLR_ENTITY })
		pushRow(rows, "Type", e.type)
		if e.uuid then
			pushRow(rows, "UUID", clipUtf8(e.uuid, 26), { copy = e.uuid, color = GRAY * 0.72, tooltip = e.uuid .. "\nClick to copy UUID" })
		end
		if e.dist then
			pushRow(rows, "Distance", string.format("%.2f m", e.dist), { heat = math.clamp(e.dist / MAX_DIST, 0, 1) })
		end
		if e.pos then
			pushRow(rows, "Position", fmtVec(e.pos, 2), { copy = string.format("%.2f %.2f %.2f", e.pos.x, e.pos.y, e.pos.z) })
		end
		if e.isLiving and e.health and e.maxHealth then
			local frac = e.maxHealth > 0 and math.clamp(e.health / e.maxHealth, 0, 1) or 0
			local hpTxt = string.format("%.1f / %.1f", e.health, e.maxHealth)
			if e.absorption and e.absorption > 0 then
				hpTxt = hpTxt .. string.format(" (+%.1f)", e.absorption)
			end
			pushRow(rows, "Health", hpTxt, {
				color = frac > 0.6 and CLR_OK or (frac > 0.25 and CLR_BLOCK or CLR_WARN),
			})
		end
		if e.avatarInfo then
			local txt = e.avatarInfo.loaded and string.format("Loaded (%d vars)", e.avatarInfo.varCount) or "Vanilla / no avatar"
			if e.avatarInfo.mem and e.avatarInfo.mem >= 0 then
				txt = txt .. string.format(" | %.1fK mem", e.avatarInfo.mem / 1024)
			end
			pushRow(rows, "Figura", txt, { color = e.avatarInfo.loaded and CLR_OK or GRAY * 0.5 })
		end

		if compact then return end

		pushHeader(rows, "TRANSFORM & STATE", CLR_ENTITY)
		if e.rot then pushRow(rows, "Rotation", string.format("pitch %.1f, yaw %.1f", e.rot.x, e.rot.y)) end
		if e.vel then pushRow(rows, "Velocity", string.format("%s (%.2f m/s)", fmtVec(e.vel, 3), e.speed or 0)) end
		if e.bbox then pushRow(rows, "Hitbox", fmtVec(e.bbox, 2)) end
		if e.eyeHeight then pushRow(rows, "Eye Height", fmtNum(e.eyeHeight, 2)) end
		if e.isLiving and e.armor then pushRow(rows, "Armor", fmtNum(e.armor, 0)) end
		if e.air and e.maxAir and e.air < e.maxAir then
			pushRow(rows, "Air", string.format("%d / %d", e.air, e.maxAir), { heat = 1 - math.clamp(e.air / math.max(1, e.maxAir), 0, 1) })
		end

		local flags = {}
		if e.onGround then flags[#flags + 1] = "ground" end
		if e.sneaking then flags[#flags + 1] = "sneak" end
		if e.sprinting then flags[#flags + 1] = "sprint" end
		if e.wet then flags[#flags + 1] = "wet" end
		if e.onFire then flags[#flags + 1] = "fire" end
		if e.invisible then flags[#flags + 1] = "invis" end
		if e.silent then flags[#flags + 1] = "silent" end
		pushRow(rows, "Flags", #flags > 0 and table.concat(flags, ", ") or "none", { color = #flags > 0 and GRAY or GRAY * 0.45 })

		if e.mainHand then
			local id = safe(e.mainHand, "getID") or "minecraft:air"
			local cnt = safe(e.mainHand, "getCount") or 0
			pushRow(rows, "Main Hand", cnt > 0 and (id .. " x" .. cnt) or "empty", { copy = id })
		end
		if e.offHand then
			local id = safe(e.offHand, "getID") or "minecraft:air"
			local cnt = safe(e.offHand, "getCount") or 0
			pushRow(rows, "Off Hand", cnt > 0 and (id .. " x" .. cnt) or "empty", { copy = id })
		end
		if e.vehicle then
			pushRow(rows, "Vehicle", safe(e.vehicle, "getName") or safe(e.vehicle, "getType"))
		end
		if type(e.passengers) == "table" and #e.passengers > 0 then
			pushRow(rows, "Passengers", tostring(#e.passengers))
		end

		appendSortedMap(rows, "ENTITY NBT", CLR_PROP, e.nbt)
	end

	local function addBlockRows(rows, b, compact)
		if not b then
			pushHeader(rows, "BLOCK", CLR_BLOCK)
			pushRow(rows, "Status", "No block targeted", { color = GRAY * 0.45 })
			return
		end
		pushHeader(rows, "BLOCK", CLR_BLOCK)
		pushRow(rows, "ID", b.id, { color = CLR_BLOCK })
		pushRow(rows, "Name", b.name)
		if b.pos then
			pushRow(rows, "Position", fmtVec(b.pos, 0), { copy = string.format("%d %d %d", b.pos.x, b.pos.y, b.pos.z) })
		end
		if b.dist then
			pushRow(rows, "Distance", string.format("%.2f m", b.dist), { heat = math.clamp(b.dist / MAX_DIST, 0, 1) })
		end
		if b.face then
			pushRow(rows, "Hit Face", tostring(b.face))
		end
		if b.blockLight ~= nil or b.skyLight ~= nil then
			local bl, sl = b.blockLight or 0, b.skyLight or 0
			pushRow(rows, "Light", string.format("block %d  |  sky %d", bl, sl), { heat = math.max(bl, sl) / 15 })
		end
		if b.mapColor then
			pushRow(rows, "Map Color", "#" .. vectors.rgbToHex(b.mapColor), { swatch = b.mapColor })
		end

		if compact then
			appendSortedMap(rows, "BLOCK PROPERTIES", CLR_PROP, b.props, 10, CLR_PROP)
			return
		end

		pushHeader(rows, "PHYSICS & FLAGS", CLR_BLOCK)
		if b.hardness ~= nil then pushRow(rows, "Hardness", fmtNum(b.hardness, 2), { heat = b.hardness < 0 and 1 or math.clamp(b.hardness / 50, 0, 1) }) end
		if b.resistance ~= nil then pushRow(rows, "Blast Res.", fmtNum(b.resistance, 2)) end
		if b.friction ~= nil then pushRow(rows, "Friction", fmtNum(b.friction, 2)) end
		if b.luminance ~= nil then pushRow(rows, "Luminance", fmtNum(b.luminance, 0), { heat = math.clamp(b.luminance / 15, 0, 1) }) end
		if b.redstone ~= nil then pushRow(rows, "Redstone", fmtNum(b.redstone, 0), { heat = math.clamp(b.redstone / 15, 0, 1) }) end

		local flags = {}
		if b.isFullCube then flags[#flags + 1] = "full" end
		if b.isOpaque then flags[#flags + 1] = "opaque" end
		if b.isSolid then flags[#flags + 1] = "solid" end
		if b.isTranslucent then flags[#flags + 1] = "translucent" end
		if b.hasCollision then flags[#flags + 1] = "collidable" end
		if b.hasInventory then flags[#flags + 1] = "inventory" end
		if b.isFluid then flags[#flags + 1] = "fluid" end
		pushRow(rows, "Flags", #flags > 0 and table.concat(flags, ", ") or "none", { color = #flags > 0 and GRAY or GRAY * 0.45 })

		appendSortedMap(rows, "BLOCK PROPERTIES", CLR_PROP, b.props, nil, CLR_PROP)
		appendTags(rows, "BLOCK TAGS", CLR_TAG, b.tags)
		appendSortedMap(rows, "BLOCK ENTITY DATA", CLR_WARN, b.entityData)
	end

	local function addWorldRows(rows, w)
		if not w then return end
		pushHeader(rows, "WORLD & ENVIRONMENT", CLR_WORLD)
		pushRow(rows, "Dimension", w.dimension, { color = CLR_WORLD })
		pushRow(rows, "Biome", w.biomeName, { copy = w.biomeId or w.biomeName, tooltip = tostring(w.biomeId or "-") })
		if w.biomeTemp ~= nil or w.biomeRain ~= nil then
			pushRow(rows, "Climate", string.format("temp %s  |  downfall %s", fmtNum(w.biomeTemp, 2), fmtNum(w.biomeRain, 2)))
		end
		if w.day ~= nil then
			pushRow(rows, "Time", string.format("Day %s  |  %s (%d)", fmtNum(w.day, 0), w.clock, w.timeOfDay))
		end
		if w.moonPhase ~= nil then pushRow(rows, "Moon Phase", fmtNum(w.moonPhase, 0)) end
		pushRow(rows, "Weather", w.weather .. (w.rain > 0 and string.format(" (%.0f%%)", w.rain * 100) or ""))
		if w.blockLight ~= nil or w.skyLight ~= nil then
			local bl, sl = w.blockLight or 0, w.skyLight or 0
			pushRow(rows, "Player Light", string.format("block %d  |  sky %d", bl, sl), { heat = math.max(bl, sl) / 15 })
		end
		if w.spawn then
			pushRow(rows, "Spawn", fmtVec(w.spawn, 0), { copy = string.format("%d %d %d", w.spawn.x, w.spawn.y, w.spawn.z) })
		end
		if w.buildHeight and w.buildHeight[1] and w.buildHeight[2] then
			pushRow(rows, "Build Height", string.format("%d to %d", w.buildHeight[1], w.buildHeight[2]))
		end

		pushHeader(rows, "SERVER & SESSION", CLR_ENTITY)
		if w.serverName then pushRow(rows, "Server", w.serverName) end
		if w.serverIp then pushRow(rows, "IP", w.serverIp) end
		if w.serverBrand then pushRow(rows, "Brand", w.serverBrand) end
		if w.serverMotd then pushRow(rows, "MOTD", clipUtf8(w.serverMotd, 48), { copy = w.serverMotd }) end
		pushRow(rows, "Players", tostring(w.playerCount))
		if w.fps then pushRow(rows, "FPS", fmtNum(w.fps, 0), { heat = 1 - math.clamp(w.fps / 144, 0, 1) }) end

		pushHeader(rows, "PLAYER", CLR_BLOCK)
		if w.pos then
			pushRow(rows, "Position", fmtVec(w.pos, 2), { copy = string.format("%.2f %.2f %.2f", w.pos.x, w.pos.y, w.pos.z) })
			pushRow(rows, "Chunk", string.format("%d, %d, %d", math.floor(w.pos.x / 16), math.floor(w.pos.y / 16), math.floor(w.pos.z / 16)))
		end
		if w.rot then
			pushRow(rows, "Facing", string.format("%s  (%.1f, %.1f)", cardinalFromYaw(w.rot.y), w.rot.x, w.rot.y))
		end
		if w.vel then
			pushRow(rows, "Speed", string.format("%.2f m/s", w.vel:length() * 20))
		end
		if w.hp and w.maxHp then
			pushRow(rows, "Vitals", string.format("HP %.1f/%.1f  |  Food %s  |  Lv %s", w.hp, w.maxHp, fmtNum(w.food, 0), fmtNum(w.xpLevel, 0)))
		end
	end

	--────────────────────────-< Render >-────────────────────────--
	local function getPrimaryCopy()
		if tab == "entity" and snap.entity then
			local e = snap.entity
			return e.uuid or e.type or e.name
		elseif tab == "world" and snap.world then
			local w = snap.world
			return w.pos and string.format("%s @ %.1f %.1f %.1f", w.dimension, w.pos.x, w.pos.y, w.pos.z) or w.dimension
		elseif tab == "block" and snap.block then
			local b = snap.block
			return b.pos and string.format("%s @ %d %d %d", b.id, b.pos.x, b.pos.y, b.pos.z) or b.id
		else
			if snap.entity then
				return snap.entity.uuid or snap.entity.type
			elseif snap.block then
				local b = snap.block
				return b.pos and string.format("%s @ %d %d %d", b.id, b.pos.x, b.pos.y, b.pos.z) or b.id
			end
		end
		return nil
	end

	local function render()
		fluidBtn
			:setColor(includeFluids and CLR_ENTITY or GRAY * 0.7)
			:setTextColor(includeFluids and CLR_ENTITY or GRAY * 0.7)

		local e, b, w = snap.entity, snap.block, snap.world

		-- Banner
		local badgeText, badgeClr, titleText, metaText
		if tab == "world" and w then
			badgeText, badgeClr = "WORLD", CLR_WORLD
			titleText = w.dimension
			metaText = string.format("Day %s  %s", fmtNum(w.day, 0), w.clock)
		elseif (tab == "entity" or (tab == "target" and e)) and e then
			badgeText, badgeClr = e.isPlayer and "PLAYER" or "ENTITY", CLR_ENTITY
			titleText = e.name .. "  (" .. e.type .. ")"
			metaText = e.dist and string.format("%.2f m", e.dist) or ""
		elseif b and not b.isAir then
			badgeText, badgeClr = "BLOCK", CLR_BLOCK
			titleText = b.name .. "  (" .. b.id .. ")"
			metaText = b.pos and string.format("%d, %d, %d  (%.1fm)", b.pos.x, b.pos.y, b.pos.z, b.dist or 0) or ""
		else
			badgeText, badgeClr = "AIR", GRAY * 0.35
			titleText = "No target in range"
			metaText = ""
		end

		kindBadge:setText(badgeText):setColor(badgeClr):setTextColor(contrastText(badgeClr))
		bannerTitle:setText(clipUtf8(titleText, 21))
		bannerMeta:setText(paused and "FROZEN" or metaText)
		banner.tooltipText = titleText .. (metaText ~= "" and ("\n" .. metaText) or "")

		local rows = {}
		if tab == "target" then
			if e then
				addEntityRows(rows, e, true)
			end
			if b and not b.isAir then
				addBlockRows(rows, b, true)
			elseif not e then
				pushHeader(rows, "TARGET", GRAY * 0.6)
				pushRow(rows, "Hint", "Aim at any block or entity (up to " .. MAX_DIST .. "m)", { color = GRAY * 0.5 })
			end
		elseif tab == "block" then
			addBlockRows(rows, b, false)
		elseif tab == "entity" then
			addEntityRows(rows, e, false)
		elseif tab == "world" then
			addWorldRows(rows, w)
		end

		local hIdx, rIdx, orderIdx = 0, 0, 0
		for _, item in ipairs(rows) do
			orderIdx = orderIdx + 1
			if item.header then
				hIdx = hIdx + 1
				local h = getHeader(hIdx)
				h:setVisible(true)
					:setText(item.label)
					:setColor(math.lerp(GRAY * 0.16, item.color, 0.45))
					:setTextColor(item.color)
				h:setChildIndex(orderIdx)
			else
				rIdx = rIdx + 1
				local r = getRow(rIdx)
				local bg = GRAY * (rIdx % 2 == 0 and 0.11 or 0.15)
				r.copy = item.copy
				r.box:setVisible(true)
				r.box:setChildIndex(orderIdx)

				r.lblBtn
					:setText(clipUtf8(item.label, 12))
					:setColor(GRAY * 0.1)
					:setTextColor(GRAY * 0.68)
				r.lblBtn.tooltipText = item.label .. (item.copy ~= "" and "\nClick to copy value" or "")

				if item.swatch then
					r.swatch:setVisible(true):setColor(item.swatch)
				else
					r.swatch:setVisible(false)
				end

				local vbg, vtc = bg, item.color or GRAY
				if item.heat then
					vbg, vtc = heatBg(bg, item.heat)
				end
				r.valBtn
					:setText(clipUtf8(item.value, 24))
					:setColor(vbg)
					:setTextColor(vtc)
				r.valBtn.tooltipText = item.tooltip or ((item.copy and item.copy ~= "") and (item.copy .. "\nClick to copy") or nil)
			end
		end

		for i = hIdx + 1, #hdrPool do
			hdrPool[i]:setVisible(false)
		end
		for i = rIdx + 1, #rowPool do
			rowPool[i].box:setVisible(false)
			rowPool[i].copy = nil
		end
	end

	local function sample()
		snap.block = sampleBlock(includeFluids)
		snap.entity = sampleEntity()
		snap.world = sampleWorld()
	end

	tabSelect.VALUE_CHANGED:register(function(index)
		tab = TAB_KEYS[index] or "target"
		render()
	end)

	pauseBtn.PRESSED:register(function()
		paused = not paused
		pauseBtn:setText(paused and "Paused" or "Live"):setColor(paused and CLR_BLOCK or GRAY)
		render()
	end)

	fluidBtn.PRESSED:register(function()
		includeFluids = not includeFluids
		sample()
		render()
	end)

	copyBtn.PRESSED:register(function()
		local txt = getPrimaryCopy()
		if txt then
			host:setClipboard(txt)
		end
	end)

	kindBadge.PRESSED:register(function()
		local txt = getPrimaryCopy()
		if txt then
			host:setClipboard(txt)
		end
	end)

	local ticks = 0
	sample()
	render()

	events.TICK:register(function()
		if paused then return end
		ticks = ticks + 1
		if ticks >= UPDATE_RATE then
			ticks = 0
			sample()
			render()
		end
	end)
end)

return myApp
