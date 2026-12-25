---@diagnostic disable: param-type-mismatch
local Macro = require("lib.GNMacros")
local Window = require("scripthost.ui.window")
local Sync = require("lib.GNSync")

local WIN_SIZE = vec(504, 336)
local UPDATE_RATE = 2
local HEADER_H = 15
local ROW_H = 13
local KEY_W = 104
local GAP = 2
local MAX_LOG = 40
local GRAY = vec(1, 1, 1)

local CLR_DIRTY = vectors.hexToRGB("#ff5000")
local CLR_FLIGHT = vectors.hexToRGB("#ffc825")
local CLR_ACTIVE = vectors.hexToRGB("#5ac54f")
local CLR_PASSIVE = vectors.hexToRGB("#5ac54f")

local TYPE_COLORS = {
	str = vectors.hexToRGB("#99e65f"),
	num = vectors.hexToRGB("#00cdf9"),
	bool = vectors.hexToRGB("#f389f5"),
	vec2 = vectors.hexToRGB("#ffc825"),
	vec3 = vectors.hexToRGB("#ffc825"),
	vec4 = vectors.hexToRGB("#ffc825"),
	tbl = vectors.hexToRGB("#db3ffd"),
	["nil"] = GRAY * 0.42,
}

local PALETTE = {}
for i, hex in ipairs({
	"#00cdf9",
	"#ff5000",
	"#99e65f",
	"#ffc825",
	"#db3ffd",
	"#ff0040",
	"#0cf1ff",
	"#f389f5",
	"#5ac54f",
	"#ffa214",
	"#0098dc",
	"#f68187",
	"#d3fc7e",
	"#7a09fa",
	"#ed7614",
	"#c85086",
	"#ffeb57",
	"#0069aa",
	"#33984b",
	"#ca52c9",
	"#e69c69",
	"#94fdff",
	"#c64524",
	"#fdd2ed",
}) do
	PALETTE[i] = vectors.hexToRGB(hex)
end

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

local COLS = {
	{ key = "id", label = "ID", w = 38, align = 1 },
	{ key = "vtype", label = "Type", w = 36, align = 0 },
	{ key = "localStr", label = "Local", w = 98, align = -1 },
	{ key = "remoteStr", label = "Remote", w = 98, align = -1 },
	{ key = "stateRank", label = "State", w = 48, align = 0 },
	{ key = "bytes", label = "Size", w = 44, align = 1 },
}

local SHEET_W = KEY_W
for _, c in ipairs(COLS) do
	SHEET_W = SHEET_W + GAP + c.w
end

local function fmtBytes(b)
	if not b or b < 0 then
		return "0B"
	end
	if b < 1024 then
		return string.format("%.0fB", b)
	end
	local k = b / 1024
	return k < 10 and string.format("%.2fK", k) or string.format("%.1fK", k)
end

local function shortType(v)
	local t = type(v)
	if t == "nil" then return "nil"
	elseif t == "string" then return "str"
	elseif t == "number" then return "num"
	elseif t == "boolean" then return "bool"
	elseif t == "Vector2" then return "vec2"
	elseif t == "Vector3" then return "vec3"
	elseif t == "Vector4" then return "vec4"
	elseif t == "table" then return "tbl"
	end
	return t:sub(1, 4)
end

local function deepEq(a, b, depth)
	if a == b then return true end
	local ta, tb = type(a), type(b)
	if ta ~= tb or ta ~= "table" then return false end
	depth = (depth or 0) + 1
	if depth > 6 then return false end
	for k, v in pairs(a) do
		if not deepEq(v, b[k], depth) then return false end
	end
	for k in pairs(b) do
		if a[k] == nil then return false end
	end
	return true
end

local function clipUtf8(s, maxChars)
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

local function sanitizeLine(s)
	return (s:gsub("\r", "\\r"):gsub("\n", "\\n"):gsub("\t", "\\t"))
end

local function fmtValue(v, maxChars, depth)
	local t = type(v)
	local out
	if t == "nil" then
		out = "nil"
	elseif t == "boolean" then
		out = v and "true" or "false"
	elseif t == "number" then
		out = (v % 1 == 0) and tostring(v) or string.format("%.3f", v):gsub("0+$", ""):gsub("%.$", "")
	elseif t == "string" then
		out = '"' .. sanitizeLine(v) .. '"'
	elseif t == "Vector2" then
		out = string.format("(%.2f, %.2f)", v.x, v.y)
	elseif t == "Vector3" then
		if v.x >= 0 and v.x <= 1 and v.y >= 0 and v.y <= 1 and v.z >= 0 and v.z <= 1 then
			out = "#" .. vectors.rgbToHex(v) .. string.format(" (%.2f,%.2f,%.2f)", v.x, v.y, v.z)
		else
			out = string.format("(%.2f, %.2f, %.2f)", v.x, v.y, v.z)
		end
	elseif t == "Vector4" then
		out = string.format("(%.2f,%.2f,%.2f,%.2f)", v.x, v.y, v.z, v.w)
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

local myApp

---@param events GN.Macros.EventsAPI
---@param screen GNUI.Canvas
---@param GNUI GNUIAPI
---@param btn GNUI.Widget.Button?
myApp = Macro.new(function(self, events, screen, GNUI, btn)
	local dbg = getmetatable(Sync) and getmetatable(Sync)._debug
	local win = Window.new(screen)
	local ss = screen:getFinalSize()
	local winW = math.min(WIN_SIZE.x, math.max(320, ss.x - 12))
	local winH = math.min(WIN_SIZE.y, math.max(200, ss.y - 24))
	win:setTitle("GNSync Inspector")
		:setSizing("FIXED", "FIXED")
		:setSize(winW, winH)
		:setPos(math.max(4, math.floor((ss.x - winW) * 0.5)), math.max(4, math.floor((ss.y - winH) * 0.45)))

	local content = win:getChild("content")
	content:setSizing("FILL", "FILL"):setLayout("VERTICAL"):setChildGap(3):setPadding(3, 3, 3, 3)

	if not dbg then
		content:parse({
			sizing = { "FILL", "FILL" },
			text = "GNSync debug hook unavailable (host only).",
			textAlign = { 0, 0 },
			textColor = GRAY * 0.7,
		})
		win.ON_CLOSE:register(function()
			if btn and btn.down then btn:release() end
			myApp:setActive(false)
		end)
		return
	end

	local tab = "table"
	local budgetMetric = "bytes" -- "bytes" | "sends"
	local budgetSub = "legend" -- "legend" | "log"
	local paused = false
	local sortKey = "bytes"
	local sortDesc = true
	local focusedKey = nil
	local included = {}
	local colors = {}
	local colorIdx = 1
	local records = {}
	local keySends = {}
	local pingLog = {}

	local rateBytes = 0
	local prevSentBytes = dbg.getStats().sentBytes
	local prevSampleTime = client:getSystemTime()

	local function colorOf(key)
		local c = colors[key]
		if not c then
			c = PALETTE[((colorIdx - 1) % #PALETTE) + 1]
			colorIdx = colorIdx + 1
			colors[key] = c
		end
		return c
	end

	local closed = false
	local function cleanup()
		if dbg.onPing then
			dbg.onPing = nil
		end
	end
	win.ON_CLOSE:register(function()
		closed = true
		cleanup()
		if btn and btn.down then
			btn:release()
		end
		myApp:setActive(false)
	end)
	events.ON_EXIT:register(function()
		cleanup()
		if not closed then
			closed = true
			win:close()
		end
	end)

	dbg.onPing = function(sets, clears, usedSize, kind)
		local keysList = {}
		if sets then
			for wk in pairs(sets) do
				local k = dbg.fromWireKey(wk)
				keySends[k] = (keySends[k] or 0) + 1
				keysList[#keysList + 1] = k
			end
		end
		if clears then
			for i = 1, #clears do
				local k = dbg.fromWireKey(clears[i])
				keySends[k] = (keySends[k] or 0) + 1
				keysList[#keysList + 1] = "~" .. k
			end
		end
		table.sort(keysList)
		table.insert(pingLog, 1, {
			time = client:getSystemTime(),
			bytes = usedSize,
			kind = kind or "dirty",
			keys = table.concat(keysList, ", "),
			count = #keysList,
		})
		if #pingLog > MAX_LOG then
			pingLog[#pingLog] = nil
		end
	end

	--────────────────────────-< Top Control Bar >-────────────────────────--
	local topBar = content:parse({
		layout = "HORIZONTAL",
		sizing = { "FILL", "FIXED" },
		size = vec(0, HEADER_H),
		padding = vec(1, 0, 1, 0),
		gap = GAP,
		{
			{
				type = "button",
				style = "secondary",
				name = "tabTable",
				text = "Keys",
				textAlign = { 0, 0 },
				sizing = { "FIXED", "FILL" },
				size = vec(42, 0),
				wrapText = false,
			},
			{
				type = "button",
				style = "secondary",
				name = "tabBudget",
				text = "Budget",
				textAlign = { 0, 0 },
				sizing = { "FIXED", "FILL" },
				size = vec(48, 0),
				wrapText = false,
			},
			{ sizing = { "FIXED", "FILL" }, size = vec(4, 0), captureInput = false },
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
				name = "modeBtn",
				text = "View: Host",
				textAlign = { 0, 0 },
				sizing = { "FIXED", "FILL" },
				size = vec(64, 0),
				wrapText = false,
			},
			{
				type = "button",
				style = "secondary",
				name = "flushBtn",
				text = "Resync",
				textAlign = { 0, 0 },
				sizing = { "FIXED", "FILL" },
				size = vec(46, 0),
				wrapText = false,
			},
			{
				name = "summary",
				text = "...",
				textAlign = { 1, 0 },
				textColor = GRAY * 0.55,
				sizing = { "FILL", "FILL" },
				padding = vec(4, 0, 2, 0),
				wrapText = false,
				captureInput = false,
			},
		},
	})

	local tabTable = topBar:getChild("tabTable") ---@cast tabTable GNUI.Widget.Button
	local tabBudget = topBar:getChild("tabBudget") ---@cast tabBudget GNUI.Widget.Button
	local pauseBtn = topBar:getChild("pauseBtn") ---@cast pauseBtn GNUI.Widget.Button
	local modeBtn = topBar:getChild("modeBtn") ---@cast modeBtn GNUI.Widget.Button
	local flushBtn = topBar:getChild("flushBtn") ---@cast flushBtn GNUI.Widget.Button
	local summary = topBar:getChild("summary")

	modeBtn.tooltipText = "Toggle host read source between\nlocal realData and synced wire syncData"
	flushBtn.tooltipText = "Queue all non-default keys dirty\nto broadcast an immediate sync ping"

	--────────────────────────-< Tab 1: Keys Table + Inspector >-────────────────────────--
	local keysTab = content:parse({
		name = "keysTab",
		layout = "VERTICAL",
		sizing = { "FILL", "FILL" },
		gap = 3,
		{
			{
				type = "container",
				name = "sheetContainer",
				style = "opaque",
				layout = "VERTICAL",
				sizing = { "FILL", "FILL" },
				padding = vec(2, 2, 2, 2),
				{
					{
						name = "sheet",
						layout = "VERTICAL",
						sizing = { "FIT", "FIT" },
						padding = vec(2, 2, 10, 4),
						gap = GAP,
						{
							{
								name = "headerRow",
								layout = "HORIZONTAL",
								sizing = { "FIXED", "FIXED" },
								size = vec(SHEET_W, HEADER_H),
								gap = GAP,
							},
						},
					},
				},
			},
			{
				name = "detailPanel",
				style = "opaque",
				layout = "VERTICAL",
				sizing = { "FILL", "FIXED" },
				size = vec(0, 34),
				padding = vec(4, 2, 4, 2),
				gap = 2,
				{
					{
						name = "detailTop",
						layout = "HORIZONTAL",
						sizing = { "FILL", "FIXED" },
						size = vec(0, 13),
						gap = GAP,
						{
							{
								name = "detailTitle",
								text = "Click any row to inspect full values & actions",
								textAlign = { -1, 0 },
								textColor = GRAY * 0.75,
								sizing = { "FILL", "FILL" },
								wrapText = false,
							},
							{
								type = "button",
								style = "secondary",
								name = "actCopy",
								text = "Copy",
								textAlign = { 0, 0 },
								sizing = { "FIXED", "FILL" },
								size = vec(38, 0),
								wrapText = false,
							},
							{
								type = "button",
								style = "secondary",
								name = "actSync",
								text = "Sync",
								textAlign = { 0, 0 },
								sizing = { "FIXED", "FILL" },
								size = vec(38, 0),
								wrapText = false,
							},
							{
								type = "button",
								style = "secondary",
								name = "actReset",
								text = "Reset",
								textAlign = { 0, 0 },
								sizing = { "FIXED", "FILL" },
								size = vec(40, 0),
								wrapText = false,
							},
						},
					},
					{
						name = "detailValues",
						text = "-",
						textAlign = { -1, 0 },
						textColor = GRAY * 0.55,
						sizing = { "FILL", "FILL" },
						wrapText = false,
					},
				},
			},
		},
	})

	local sheetContainer = keysTab:getChild("sheetContainer") ---@cast sheetContainer GNUI.Widget.Container
	sheetContainer:setScrollSpeed(14)
	local sheet = sheetContainer:getChild("sheet")
	local headerRow = sheet:getChild("headerRow")

	local detailPanel = keysTab:getChild("detailPanel")
	local detailTop = detailPanel:getChild("detailTop")
	local detailTitle = detailTop:getChild("detailTitle")
	local actCopy = detailTop:getChild("actCopy") ---@cast actCopy GNUI.Widget.Button
	local actSync = detailTop:getChild("actSync") ---@cast actSync GNUI.Widget.Button
	local actReset = detailTop:getChild("actReset") ---@cast actReset GNUI.Widget.Button
	local detailValues = detailPanel:getChild("detailValues")

	actCopy.tooltipText = "Copy selected key's value to clipboard"
	actSync.tooltipText = "Mark selected key dirty to force-send"
	actReset.tooltipText = "Reset selected key back to its default value"

	--────────────────────────-< Tab 2: Budget & Ping Log >-────────────────────────--
	local budgetTab = content:parse({
		name = "budgetTab",
		layout = "VERTICAL",
		sizing = { "FILL", "FILL" },
		gap = 3,
		{
			{
				name = "gaugesRow",
				layout = "HORIZONTAL",
				sizing = { "FILL", "FIXED" },
				size = vec(0, 20),
				gap = 3,
			},
			{
				name = "metricBar",
				layout = "HORIZONTAL",
				sizing = { "FILL", "FIXED" },
				size = vec(0, HEADER_H),
				padding = vec(1, 0, 1, 0),
				gap = GAP,
				{
					{
						type = "button",
						style = "secondary",
						name = "mBytes",
						text = "Payload",
						textAlign = { 0, 0 },
						sizing = { "FIXED", "FILL" },
						size = vec(52, 0),
						wrapText = false,
					},
					{
						type = "button",
						style = "secondary",
						name = "mSends",
						text = "Pings",
						textAlign = { 0, 0 },
						sizing = { "FIXED", "FILL" },
						size = vec(44, 0),
						wrapText = false,
					},
					{ sizing = { "FIXED", "FILL" }, size = vec(6, 0), captureInput = false },
					{
						type = "button",
						style = "secondary",
						name = "subLegend",
						text = "Breakdown",
						textAlign = { 0, 0 },
						sizing = { "FIXED", "FILL" },
						size = vec(62, 0),
						wrapText = false,
					},
					{
						type = "button",
						style = "secondary",
						name = "subLog",
						text = "Ping Log",
						textAlign = { 0, 0 },
						sizing = { "FIXED", "FILL" },
						size = vec(54, 0),
						wrapText = false,
					},
					{
						name = "barTotal",
						text = "0B",
						textAlign = { 1, 0 },
						textColor = GRAY,
						sizing = { "FILL", "FILL" },
						padding = vec(4, 0, 2, 0),
						wrapText = false,
						captureInput = false,
					},
				},
			},
			{
				name = "barFrame",
				style = "opaque",
				layout = "VERTICAL",
				sizing = { "FILL", "FIXED" },
				size = vec(0, 26),
				padding = vec(2, 2, 2, 2),
				{
					{
						name = "barTrack",
						style = "white",
						color = GRAY * 0.08,
						layout = "FIXED",
						sizing = { "FILL", "FILL" },
						clipChildren = true,
					},
				},
			},
			{
				type = "container",
				name = "listContainer",
				style = "opaque",
				layout = "VERTICAL",
				sizing = { "FILL", "FILL" },
				padding = vec(2, 2, 2, 2),
				{
					{
						name = "listSheet",
						layout = "VERTICAL",
						sizing = { "FILL", "FIT" },
						padding = vec(2, 2, 10, 4),
						gap = GAP,
					},
				},
			},
		},
	})
	budgetTab:setVisible(false)

	local gaugesRow = budgetTab:getChild("gaugesRow")
	local metricBar = budgetTab:getChild("metricBar")
	local mBytes = metricBar:getChild("mBytes") ---@cast mBytes GNUI.Widget.Button
	local mSends = metricBar:getChild("mSends") ---@cast mSends GNUI.Widget.Button
	local subLegend = metricBar:getChild("subLegend") ---@cast subLegend GNUI.Widget.Button
	local subLog = metricBar:getChild("subLog") ---@cast subLog GNUI.Widget.Button
	local barTotal = metricBar:getChild("barTotal")
	local barTrack = budgetTab:getChild("barFrame"):getChild("barTrack")
	local listContainer = budgetTab:getChild("listContainer") ---@cast listContainer GNUI.Widget.Container
	listContainer:setScrollSpeed(14)
	local listSheet = listContainer:getChild("listSheet")

	local gauges = {}
	for _, gDef in ipairs({
		{ key = "bytes", title = "Byte Budget" },
		{ key = "calls", title = "Call Budget" },
		{ key = "passive", title = "Heartbeat" },
	}) do
		local frame = gaugesRow:parse({
			style = "opaque",
			layout = "VERTICAL",
			sizing = { "FILL", "FILL" },
			padding = vec(2, 2, 2, 2),
			{
				{
					name = "track",
					style = "white",
					color = GRAY * 0.08,
					layout = "FIXED",
					sizing = { "FILL", "FILL" },
					clipChildren = true,
				},
			},
		})
		local track = frame:getChild("track")
		local fill = track:parse({
			type = "button",
			style = "flat",
			sizing = { "FIXED", "FIXED" },
			pos = vec(0, 0),
			size = vec(0, 16),
			captureInput = false,
		})
		local lbl = track:parse({
			text = gDef.title,
			textAlign = { 0, 0 },
			textColor = GRAY,
			sizing = { "FILL", "FILL" },
			wrapText = false,
			captureInput = false,
		})
		gauges[gDef.key] = { frame = frame, track = track, fill = fill, lbl = lbl }
	end

	local render

	--────────────────────────-< Table Headers >-────────────────────────--
	local headers = {}
	local keyHdr = headerRow:parse({
		type = "button",
		style = "secondary",
		text = " Key",
		textAlign = { -1, 0 },
		sizing = { "FIXED", "FILL" },
		size = vec(KEY_W, 0),
		wrapText = false,
	}) ---@cast keyHdr GNUI.Widget.Button
	keyHdr.PRESSED:register(function()
		if sortKey == "name" then
			sortDesc = not sortDesc
		else
			sortKey, sortDesc = "name", false
		end
		render()
	end)

	for _, col in ipairs(COLS) do
		local c = col
		local h = headerRow:parse({
			type = "button",
			style = "secondary",
			text = c.label,
			textAlign = { 0, 0 },
			sizing = { "FIXED", "FILL" },
			size = vec(c.w, 0),
			wrapText = false,
		}) ---@cast h GNUI.Widget.Button
		h.PRESSED:register(function()
			if sortKey == c.key then
				sortDesc = not sortDesc
			else
				sortKey = c.key
				sortDesc = (c.key == "bytes" or c.key == "stateRank" or c.key == "id")
			end
			render()
		end)
		headers[c.key] = h
	end

	--────────────────────────-< Row & Segment Pools >-────────────────────────--
	local rowPool, segPool, legPool, logPool = {}, {}, {}, {}

	local function focusKey(k)
		if not k then return end
		focusedKey = k
		render()
	end

	local function toggleIncluded(k)
		if not k then return end
		included[k] = not (included[k] ~= false)
		render()
	end

	local function getRow(i)
		if rowPool[i] then return rowPool[i] end
		local box = sheet:parse({
			layout = "HORIZONTAL",
			sizing = { "FIXED", "FIXED" },
			size = vec(SHEET_W, ROW_H),
			gap = GAP,
		})
		local kCell = box:parse({
			layout = "HORIZONTAL",
			sizing = { "FIXED", "FILL" },
			size = vec(KEY_W, 0),
			gap = GAP,
			clipChildren = true,
		})
		local swatch = kCell:parse({
			type = "button",
			style = "flat",
			sizing = { "FIXED", "FILL" },
			size = vec(4, 0),
		}) ---@cast swatch GNUI.Widget.Button
		local nameBtn = kCell:parse({
			type = "button",
			style = "flat",
			text = "",
			textAlign = { -1, 0 },
			padding = vec(3, 0, 3, 0),
			sizing = { "FILL", "FILL" },
			wrapText = false,
		}) ---@cast nameBtn GNUI.Widget.Button

		local r = { box = box, swatch = swatch, nameBtn = nameBtn, cells = {} }
		for _, col in ipairs(COLS) do
			local c = col
			local cell = box:parse({
				type = "button",
				style = "flat",
				text = "-",
				textAlign = { c.align, 0 },
				padding = vec(3, 0, 3, 0),
				sizing = { "FIXED", "FILL" },
				size = vec(c.w, 0),
				wrapText = false,
			}) ---@cast cell GNUI.Widget.Button
			cell.PRESSED:register(function()
				focusKey(r.key)
			end)
			r.cells[c.key] = cell
		end

		swatch.PRESSED:register(function()
			if r.key then
				host:setClipboard(r.key)
			end
		end)
		nameBtn.PRESSED:register(function()
			focusKey(r.key)
		end)
		rowPool[i] = r
		return r
	end

	local function getSeg(i)
		if segPool[i] then return segPool[i] end
		local box = barTrack:parse({
			type = "button",
			style = "flat",
			textAlign = { 0, 0 },
			wrapText = false,
			sizing = { "FIXED", "FIXED" },
			size = vec(0, 22),
			pos = vec(0, 0),
		}) ---@cast box GNUI.Widget.Button
		local s = { box = box }
		box.PRESSED:register(function()
			toggleIncluded(s.key)
		end)
		segPool[i] = s
		return s
	end

	local function getLeg(i)
		if legPool[i] then return legPool[i] end
		local row = listSheet:parse({
			layout = "HORIZONTAL",
			sizing = { "FILL", "FIXED" },
			size = vec(0, ROW_H),
			gap = GAP,
		})
		local dot = row:parse({ type = "button", style = "flat", sizing = { "FIXED", "FILL" }, size = vec(6, 0) }) ---@cast dot GNUI.Widget.Button
		local nameBtn = row:parse({
			type = "button",
			style = "flat",
			text = "",
			textAlign = { -1, 0 },
			padding = vec(3, 0, 3, 0),
			sizing = { "FILL", "FILL" },
			wrapText = false,
		}) ---@cast nameBtn GNUI.Widget.Button
		local stateBtn = row:parse({
			type = "button",
			style = "flat",
			text = "",
			textAlign = { 0, 0 },
			padding = vec(3, 0, 3, 0),
			sizing = { "FIXED", "FILL" },
			size = vec(54, 0),
			wrapText = false,
		}) ---@cast stateBtn GNUI.Widget.Button
		local pctBtn = row:parse({
			type = "button",
			style = "flat",
			text = "",
			textAlign = { 1, 0 },
			padding = vec(3, 0, 3, 0),
			sizing = { "FIXED", "FILL" },
			size = vec(48, 0),
			wrapText = false,
		}) ---@cast pctBtn GNUI.Widget.Button
		local valBtn = row:parse({
			type = "button",
			style = "flat",
			text = "",
			textAlign = { 1, 0 },
			padding = vec(3, 0, 3, 0),
			sizing = { "FIXED", "FILL" },
			size = vec(56, 0),
			wrapText = false,
		}) ---@cast valBtn GNUI.Widget.Button

		local l = { row = row, dot = dot, nameBtn = nameBtn, stateBtn = stateBtn, pctBtn = pctBtn, valBtn = valBtn }
		dot.PRESSED:register(function()
			if l.key then host:setClipboard(l.key) end
		end)
		local function click()
			toggleIncluded(l.key)
		end
		nameBtn.PRESSED:register(click)
		stateBtn.PRESSED:register(click)
		pctBtn.PRESSED:register(click)
		valBtn.PRESSED:register(click)
		legPool[i] = l
		return l
	end

	local function getLogRow(i)
		if logPool[i] then return logPool[i] end
		local row = listSheet:parse({
			layout = "HORIZONTAL",
			sizing = { "FILL", "FIXED" },
			size = vec(0, ROW_H),
			gap = GAP,
		})
		local ageBtn = row:parse({
			type = "button",
			style = "flat",
			text = "",
			textAlign = { 1, 0 },
			padding = vec(3, 0, 3, 0),
			sizing = { "FIXED", "FILL" },
			size = vec(46, 0),
			wrapText = false,
		})
		local kindBtn = row:parse({
			type = "button",
			style = "flat",
			text = "",
			textAlign = { 0, 0 },
			padding = vec(3, 0, 3, 0),
			sizing = { "FIXED", "FILL" },
			size = vec(52, 0),
			wrapText = false,
		})
		local keysBtn = row:parse({
			type = "button",
			style = "flat",
			text = "",
			textAlign = { -1, 0 },
			padding = vec(4, 0, 4, 0),
			sizing = { "FILL", "FILL" },
			wrapText = false,
		})
		local sizeBtn = row:parse({
			type = "button",
			style = "flat",
			text = "",
			textAlign = { 1, 0 },
			padding = vec(3, 0, 3, 0),
			sizing = { "FIXED", "FILL" },
			size = vec(48, 0),
			wrapText = false,
		})
		local lr = { row = row, ageBtn = ageBtn, kindBtn = kindBtn, keysBtn = keysBtn, sizeBtn = sizeBtn }
		logPool[i] = lr
		return lr
	end

	--────────────────────────-< Sampling >-────────────────────────--
	local function sample()
		local now = client:getSystemTime()
		local stats = dbg.getStats()
		local dt = (now - prevSampleTime) / 1000
		if dt >= 0.25 then
			local instRate = (stats.sentBytes - prevSentBytes) / dt
			rateBytes = rateBytes * 0.45 + instRate * 0.55
			if rateBytes < 0.5 then rateBytes = 0 end
			prevSentBytes = stats.sentBytes
			prevSampleTime = now
		end

		local seen = {}
		local keys = {}
		for _, k in ipairs(dbg.definedNames) do
			seen[k] = true
			keys[#keys + 1] = k
		end
		for k in pairs(dbg.realData) do
			if not seen[k] then
				seen[k] = true
				keys[#keys + 1] = k
			end
		end
		for k in pairs(dbg.syncData) do
			if not seen[k] then
				seen[k] = true
				keys[#keys + 1] = k
			end
		end

		local out = {}
		for _, k in ipairs(keys) do
			if included[k] == nil then
				included[k] = true
			end
			local def = dbg.definitions[k]
			local localVal = dbg.realData[k]
			local remoteVal = dbg.syncData[k]
			local defVal = def and def.default or nil
			local isDirty = not not (dbg.dirtySets[k] or dbg.dirtyClears[k])
			local isSynced = deepEq(localVal, remoteVal)
			local isDefault = def ~= nil and deepEq(localVal, defVal)
			local wireKey = dbg.toWireKey(k)
			local entryBytes = dbg.estimateSize(wireKey) + (localVal == nil and 0 or dbg.estimateSize(localVal))

			local stateLabel, stateRank, stateColor
			if isDirty then
				stateLabel, stateRank, stateColor = "DIRTY", 4, CLR_DIRTY
			elseif not isSynced then
				stateLabel, stateRank, stateColor = "FLIGHT", 3, CLR_FLIGHT
			elseif not isDefault then
				stateLabel, stateRank, stateColor = "ACTIVE", 2, CLR_ACTIVE
			else
				stateLabel, stateRank, stateColor = "IDLE", 1, nil
			end

			local primaryVal = localVal ~= nil and localVal or remoteVal
			local vt = shortType(primaryVal)

			out[#out + 1] = {
				name = k,
				id = def and def.id or -1,
				idLabel = def and ("#" .. tostring(def.id)) or "dyn",
				defined = def ~= nil,
				persistent = def and def.persistent or false,
				defaultVal = defVal,
				localVal = localVal,
				remoteVal = remoteVal,
				localStr = fmtValue(localVal, 15),
				remoteStr = fmtValue(remoteVal, 15),
				localFull = fmtValue(localVal, 0),
				remoteFull = fmtValue(remoteVal, 0),
				defaultFull = fmtValue(defVal, 0),
				vtype = vt,
				isDirty = isDirty,
				isSynced = isSynced,
				isDefault = isDefault,
				stateLabel = stateLabel,
				stateRank = stateRank,
				stateColor = stateColor,
				bytes = entryBytes,
				activeBytes = isDefault and 0 or entryBytes,
				sends = keySends[k] or 0,
				color = colorOf(k),
			}
		end

		records = out
		if not focusedKey and #records > 0 then
			focusedKey = records[1].name
		end
	end

	--────────────────────────-< Rendering >-────────────────────────--
	local function updateGauge(g, frac, text, accent)
		local ts = g.track:getFinalSize()
		local tw, th = math.floor(ts.x + 0.5), math.max(1, math.floor(ts.y + 0.5))
		local fw = tw > 0 and math.clamp(math.floor(math.clamp(frac, 0, 1) * tw + 0.5), 0, tw) or 0
		local c = accent
		if not c then
			c = select(1, heatBg(GRAY * 0.2, math.clamp(frac, 0.05, 1)))
		end
		g.fill:setVisible(fw > 0):setSize(fw, th):setColor(c)
		g.lbl:setText(text)
	end

	render = function()
		local stats = dbg.getStats()
		tabTable:setColor(tab == "table" and GRAY or GRAY * 0.7):setTextColor(tab == "table" and GRAY or GRAY * 0.7)
		tabBudget:setColor(tab == "budget" and GRAY or GRAY * 0.7):setTextColor(tab == "budget" and GRAY or GRAY * 0.7)
		modeBtn
			:setText(stats.useSyncOnHost and "View: Sync" or "View: Host")
			:setColor(stats.useSyncOnHost and CLR_FLIGHT or GRAY)
			:setTextColor(stats.useSyncOnHost and CLR_FLIGHT or GRAY)

		local totalBytes = 0
		local activeBytes = 0
		local dirtyCount = 0
		local focusedRec = nil
		for _, rec in ipairs(records) do
			totalBytes = totalBytes + rec.bytes
			activeBytes = activeBytes + rec.activeBytes
			if rec.isDirty or not rec.isSynced then
				dirtyCount = dirtyCount + 1
			end
			if rec.name == focusedKey then
				focusedRec = rec
			end
		end

		if tab == "table" then
			keyHdr
				:setText(" Key" .. (sortKey == "name" and (sortDesc and " ↓" or " ↑") or ""))
				:setColor(sortKey == "name" and GRAY or GRAY * 0.7)
				:setTextColor(sortKey == "name" and GRAY or GRAY * 0.7)

			for _, c in ipairs(COLS) do
				local act = (c.key == sortKey)
				headers[c.key]
					:setText(c.label .. (act and (sortDesc and " ↓" or " ↑") or ""))
					:setColor(act and GRAY or GRAY * 0.7)
					:setTextColor(act and GRAY or GRAY * 0.7)
			end

			local sorted = {}
			for i = 1, #records do
				sorted[i] = records[i]
			end
			table.sort(sorted, function(a, b)
				if sortKey == "name" or sortKey == "vtype" or sortKey == "localStr" or sortKey == "remoteStr" then
					local av = tostring(a[sortKey] or ""):lower()
					local bv = tostring(b[sortKey] or ""):lower()
					if av ~= bv then
						if sortDesc then return av > bv end
						return av < bv
					end
				else
					local av = a[sortKey] or 0
					local bv = b[sortKey] or 0
					if av ~= bv then
						if sortDesc then return av > bv end
						return av < bv
					end
				end
				return a.name:lower() < b.name:lower()
			end)

			for i, rec in ipairs(sorted) do
				local r = getRow(i)
				local isFocus = (rec.name == focusedKey)
				local bg = isFocus and (GRAY * 0.24) or (GRAY * (i % 2 == 0 and 0.11 or 0.15))

				r.key = rec.name
				r.box:setVisible(true)
				r.swatch:setColor(rec.color)
				r.swatch.tooltipText = string.format(
					"%s (%s)\n%s%s\nClick swatch to copy key name",
					rec.name,
					rec.idLabel,
					rec.defined and "Defined schema key" or "Dynamic runtime key",
					rec.persistent and " | Persistent (ConfigAPI)" or ""
				)

				local keyDisplay = (rec.persistent and "* " or "") .. rec.name
				r.nameBtn
					:setText(clipUtf8(keyDisplay, 15))
					:setColor(bg)
					:setTextColor(isFocus and CLR_PASSIVE or GRAY)
				r.nameBtn.tooltipText = string.format(
					"%s%s\nWire ID: %s | Sends: %d",
					rec.name,
					rec.persistent and " (Persistent)" or "",
					rec.idLabel,
					rec.sends
				)

				local idCell = r.cells.id
				idCell:setText(rec.idLabel):setColor(bg):setTextColor(rec.defined and (GRAY * 0.65) or CLR_FLIGHT)
				idCell.tooltipText = rec.defined and ("Deterministic 15-bit hash ID: " .. rec.id) or "Dynamic key (sent by string name)"

				local typeCell = r.cells.vtype
				typeCell:setText(rec.vtype):setColor(bg):setTextColor(TYPE_COLORS[rec.vtype] or GRAY)
				typeCell.tooltipText = "Value type: " .. type(rec.localVal ~= nil and rec.localVal or rec.remoteVal)

				local locCell = r.cells.localStr
				locCell:setText(rec.localStr):setColor(bg):setTextColor(rec.localVal == nil and (GRAY * 0.42) or GRAY)
				locCell.tooltipText = "Local (realData):\n" .. rec.localFull

				local remCell = r.cells.remoteStr
				local remBg = rec.isSynced and bg or math.lerp(bg, CLR_FLIGHT, 0.25)
				local remTc = not rec.isSynced and CLR_FLIGHT or (rec.remoteVal == nil and (GRAY * 0.42) or (GRAY * 0.85))
				remCell:setText(rec.remoteStr):setColor(remBg):setTextColor(remTc)
				remCell.tooltipText = "Remote (syncData):\n" .. rec.remoteFull
					.. (rec.isSynced and "\n(Matches local)" or "\n(Differs from local - waiting for ping)")

				local stCell = r.cells.stateRank
				if rec.stateColor then
					local sbg = math.lerp(bg, rec.stateColor, 0.55)
					stCell:setText(rec.stateLabel):setColor(sbg):setTextColor(contrastText(sbg))
				else
					stCell:setText(rec.stateLabel):setColor(bg):setTextColor(GRAY * 0.45)
				end
				stCell.tooltipText = rec.isDirty and "Queued in dirty buffer for next ping"
					or (not rec.isSynced and "In-flight / local differs from remote syncData")
					or (not rec.isDefault and "Synced & active (included in passive late-joiner sweeps)")
					or "At default value (0 bytes sent in passive sweeps)"

				local szCell = r.cells.bytes
				local frac = totalBytes > 0 and (rec.bytes / totalBytes) or 0
				local cbg, ctc = heatBg(bg, frac)
				szCell:setText(fmtBytes(rec.bytes)):setColor(cbg):setTextColor(ctc)
				szCell.tooltipText = string.format(
					"%s wire entry: %s (%.1f%%)\nPassive sweep cost: %s",
					rec.name,
					fmtBytes(rec.bytes),
					frac * 100,
					fmtBytes(rec.activeBytes)
				)
			end
			for i = #sorted + 1, #rowPool do
				rowPool[i].box:setVisible(false)
				rowPool[i].key = nil
			end

			if focusedRec then
				local flags = {}
				flags[#flags + 1] = focusedRec.idLabel
				if focusedRec.persistent then flags[#flags + 1] = "persistent" end
				if not focusedRec.defined then flags[#flags + 1] = "dynamic" end
				flags[#flags + 1] = fmtBytes(focusedRec.bytes)
				flags[#flags + 1] = focusedRec.sends .. " sends"
				detailTitle
					:setText(string.format("%s  (%s)", focusedRec.name, table.concat(flags, " | ")))
					:setTextColor(GRAY)
				local line = string.format(
					"Local: %s   |   Remote: %s   |   Default: %s",
					clipUtf8(focusedRec.localFull, 28),
					clipUtf8(focusedRec.remoteFull, 28),
					clipUtf8(focusedRec.defaultFull, 20)
				)
				detailValues:setText(line):setTextColor(focusedRec.isSynced and (GRAY * 0.72) or CLR_FLIGHT)
				detailPanel.tooltipText = string.format(
					"Key: %s (%s)\nLocal: %s\nRemote: %s\nDefault: %s",
					focusedRec.name,
					focusedRec.idLabel,
					focusedRec.localFull,
					focusedRec.remoteFull,
					focusedRec.defaultFull
				)
				actReset:setColor(focusedRec.defined and GRAY or GRAY * 0.5)
			else
				detailTitle:setText("Click any row to inspect full values & actions"):setTextColor(GRAY * 0.6)
				detailValues:setText("-"):setTextColor(GRAY * 0.45)
				detailPanel.tooltipText = nil
			end
		else
			-- Budget & Ping Log Tab
			local usedByteFrac = 1 - (stats.availSize / math.max(1, stats.maxSize))
			local usedCallFrac = 1 - (stats.availCalls / math.max(1, stats.maxCalls))
			local passiveFrac = 1 - math.clamp(stats.passive / math.max(0.01, stats.maxPassive), 0, 1)

			updateGauge(
				gauges.bytes,
				usedByteFrac,
				string.format("Budget: %.0f / %d B", stats.availSize, stats.maxSize)
			)
			updateGauge(
				gauges.calls,
				usedCallFrac,
				string.format("Calls: %.1f / %d /s", stats.availCalls, stats.maxCalls)
			)
			updateGauge(
				gauges.passive,
				passiveFrac,
				string.format("Sweep: %.2fs", math.max(0, stats.passive)),
				CLR_PASSIVE * 0.55
			)

			mBytes
				:setColor(budgetMetric == "bytes" and GRAY or GRAY * 0.7)
				:setTextColor(budgetMetric == "bytes" and GRAY or GRAY * 0.7)
			mSends
				:setColor(budgetMetric == "sends" and GRAY or GRAY * 0.7)
				:setTextColor(budgetMetric == "sends" and GRAY or GRAY * 0.7)
			subLegend
				:setColor(budgetSub == "legend" and GRAY or GRAY * 0.7)
				:setTextColor(budgetSub == "legend" and GRAY or GRAY * 0.7)
			subLog
				:setColor(budgetSub == "log" and GRAY or GRAY * 0.7)
				:setTextColor(budgetSub == "log" and GRAY or GRAY * 0.7)

			local selItems, exItems = {}, {}
			local selTotal = 0
			for _, rec in ipairs(records) do
				local v = (budgetMetric == "bytes") and rec.bytes or rec.sends
				if included[rec.name] ~= false then
					selTotal = selTotal + v
					selItems[#selItems + 1] = { rec = rec, v = v, sel = true }
				else
					exItems[#exItems + 1] = { rec = rec, v = v, sel = false }
				end
			end

			barTotal:setText(
				budgetMetric == "bytes"
					and string.format("%s total (%s active)", fmtBytes(selTotal), fmtBytes(activeBytes))
					or string.format("%d key sends (%d pings)", selTotal, stats.sentPings)
			)

			table.sort(selItems, function(a, b)
				if a.v ~= b.v then return a.v > b.v end
				return a.rec.name:lower() < b.rec.name:lower()
			end)
			table.sort(exItems, function(a, b)
				return a.rec.name:lower() < b.rec.name:lower()
			end)

			local ts = barTrack:getFinalSize()
			local bw, bh = math.floor(ts.x + 0.5), math.max(1, math.floor(ts.y + 0.5))
			local used = 0
			if bw > 0 and selTotal > 0 then
				local cx, remW, rem = 0, bw, selTotal
				for i, item in ipairs(selItems) do
					if item.v > 0 and remW > 0 then
						used = used + 1
						local seg = getSeg(used)
						local sw = (i == #selItems or rem <= item.v) and remW
							or math.clamp(math.floor((item.v / rem) * remW + 0.5), 1, remW)
						local pct = (item.v / selTotal) * 100
						local pctTxt = string.format("%.0f%%", pct)
						local fullTxt = item.rec.name .. " " .. pctTxt
						local lbl = ""
						if #fullTxt * 6 + 8 <= sw then
							lbl = fullTxt
						elseif #item.rec.name * 6 + 8 <= sw then
							lbl = item.rec.name
						elseif #pctTxt * 6 + 6 <= sw then
							lbl = pctTxt
						end

						seg.key = item.rec.name
						seg.box
							:setVisible(true)
							:setColor(item.rec.color)
							:setText(lbl)
							:setTextColor(contrastText(item.rec.color))
							:setPos(cx, 0)
							:setSize(sw, bh)
						seg.box.tooltipText = string.format(
							"%s (%s)\n%s (%.1f%%)\nClick to toggle inclusion",
							item.rec.name,
							item.rec.idLabel,
							budgetMetric == "bytes" and fmtBytes(item.v) or (item.v .. " sends"),
							pct
						)
						cx, remW, rem = cx + sw, remW - sw, rem - item.v
					end
				end
			end
			for i = used + 1, #segPool do
				segPool[i].box:setVisible(false)
				segPool[i].key = nil
			end

			if budgetSub == "legend" then
				for i = 1, #logPool do
					logPool[i].row:setVisible(false)
				end
				local all = {}
				for i = 1, #selItems do all[#all + 1] = selItems[i] end
				for i = 1, #exItems do all[#all + 1] = exItems[i] end

				for i, item in ipairs(all) do
					local leg = getLeg(i)
					local isSel = item.sel
					local bg = GRAY * (not isSel and 0.08 or (i % 2 == 0 and 0.11 or 0.15))
					local frac = (isSel and selTotal > 0) and (item.v / selTotal) or 0
					local hbg, htc = bg, GRAY * 0.36
					if isSel then
						hbg, htc = heatBg(bg, frac)
					end
					leg.key = item.rec.name
					leg.row:setVisible(true)
					leg.dot:setColor(isSel and item.rec.color or GRAY * 0.24)
					leg.dot.tooltipText = item.rec.name .. " (" .. item.rec.idLabel .. ")\nClick to copy key"
					leg.nameBtn
						:setText(item.rec.name .. (item.rec.persistent and " *" or ""))
						:setColor(bg)
						:setTextColor(isSel and GRAY or GRAY * 0.36)
					leg.stateBtn
						:setText(item.rec.stateLabel)
						:setColor(bg)
						:setTextColor(isSel and (item.rec.stateColor or GRAY * 0.5) or GRAY * 0.36)
					leg.pctBtn
						:setText(isSel and string.format("%.1f%%", frac * 100) or "-")
						:setColor(hbg)
						:setTextColor(htc)
					leg.valBtn
						:setText(budgetMetric == "bytes" and fmtBytes(item.v) or (item.v .. "x"))
						:setColor(hbg)
						:setTextColor(htc)
				end
				for i = #all + 1, #legPool do
					legPool[i].row:setVisible(false)
					legPool[i].key = nil
				end
			else
				for i = 1, #legPool do
					legPool[i].row:setVisible(false)
					legPool[i].key = nil
				end
				local now = client:getSystemTime()
				for i, entry in ipairs(pingLog) do
					local lr = getLogRow(i)
					local bg = GRAY * (i % 2 == 0 and 0.11 or 0.15)
					local age = math.max(0, (now - entry.time) / 1000)
					local ageTxt = age < 60 and string.format("%.1fs", age) or string.format("%.0fm", age / 60)
					local isDirtyPing = (entry.kind == "dirty")
					local kClr = isDirtyPing and CLR_DIRTY or CLR_PASSIVE
					local kBg = math.lerp(bg, kClr, 0.45)

					lr.row:setVisible(true)
					lr.ageBtn:setText("-" .. ageTxt):setColor(bg):setTextColor(GRAY * 0.65)
					lr.kindBtn:setText(entry.kind:upper()):setColor(kBg):setTextColor(contrastText(kBg))
					lr.keysBtn:setText(clipUtf8(entry.keys, 44)):setColor(bg):setTextColor(GRAY)
					lr.keysBtn.tooltipText = string.format("Keys (%d):\n%s", entry.count, entry.keys)
					local sbg, stc = heatBg(bg, math.clamp(entry.bytes / math.max(1, stats.maxSize), 0, 1))
					lr.sizeBtn:setText(fmtBytes(entry.bytes)):setColor(sbg):setTextColor(stc)
				end
				for i = #pingLog + 1, #logPool do
					logPool[i].row:setVisible(false)
				end
			end
		end

		summary:setText(
			string.format(
				"%d keys%s | %s/s | %d pings (%s)",
				#records,
				dirtyCount > 0 and (" (" .. dirtyCount .. " pending)") or "",
				fmtBytes(rateBytes),
				stats.sentPings,
				fmtBytes(stats.sentBytes)
			)
		)
	end

	--────────────────────────-< Interactions >-────────────────────────--
	local function setTab(t)
		if tab == t then return end
		tab = t
		keysTab:setVisible(t == "table")
		budgetTab:setVisible(t == "budget")
		render()
	end

	tabTable.PRESSED:register(function() setTab("table") end)
	tabBudget.PRESSED:register(function() setTab("budget") end)

	pauseBtn.PRESSED:register(function()
		paused = not paused
		pauseBtn:setText(paused and "Paused" or "Live"):setColor(paused and GRAY * 0.7 or GRAY)
	end)

	modeBtn.PRESSED:register(function()
		local st = dbg.getStats()
		dbg.setUseSyncOnHost(not st.useSyncOnHost)
		sample()
		render()
	end)

	flushBtn.PRESSED:register(function()
		dbg.markDirty()
		sample()
		render()
	end)

	actCopy.PRESSED:register(function()
		if not focusedKey then return end
		for _, rec in ipairs(records) do
			if rec.name == focusedKey then
				host:setClipboard(rec.localFull)
				break
			end
		end
	end)

	actSync.PRESSED:register(function()
		if not focusedKey then return end
		dbg.markDirty(focusedKey)
		sample()
		render()
	end)

	actReset.PRESSED:register(function()
		if not focusedKey then return end
		local def = dbg.definitions[focusedKey]
		if def then
			Sync[focusedKey] = def.default
		else
			Sync[focusedKey] = nil
		end
		sample()
		render()
	end)

	mBytes.PRESSED:register(function()
		budgetMetric = "bytes"
		render()
	end)
	mSends.PRESSED:register(function()
		budgetMetric = "sends"
		render()
	end)
	subLegend.PRESSED:register(function()
		budgetSub = "legend"
		render()
	end)
	subLog.PRESSED:register(function()
		budgetSub = "log"
		render()
	end)

	barTrack.SIZE_CHANGED:register(function()
		if tab == "budget" then render() end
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
