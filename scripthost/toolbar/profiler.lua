---@diagnostic disable: param-type-mismatch
local Macro = require("lib.GNMacros")
local Window = require("scripthost.ui.window")

local WIN_SIZE = vec(492, 224*2)
local UPDATE_RATE = 4
local HEADER_H = 15
local ROW_H = 13
local PLAYER_W = 108
local GAP = 2
local GRAY = vec(1, 1, 1)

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

local COLS = {
	{ key = "total", label = "Total", w = 52 },
	{ key = "tick", label = "Tick", w = 48 },
	{ key = "wtick", label = "WTick", w = 48 },
	{ key = "render", label = "Render", w = 50 },
	{ key = "revent", label = "REvt", w = 48 },
	{ key = "wrender", label = "WRend", w = 50 },
	{ key = "mem", label = "Mem", w = 48, mem = true },
}

local COL_MAP = {}
local SHEET_W = PLAYER_W
for _, c in ipairs(COLS) do
	COL_MAP[c.key] = c
	SHEET_W = SHEET_W + GAP + c.w
end

local function fmtTime(ns)
	if not ns or ns < 0 then
		return "-"
	end
	if ns == 0 then
		return "0ns"
	end
	if ns < 1e3 then
		return string.format("%.0fns", ns)
	end
	if ns < 1e4 then
		return string.format("%.1fus", ns / 1e3)
	end
	if ns < 1e6 then
		return string.format("%.0fus", ns / 1e3)
	end
	if ns < 1e7 then
		return string.format("%.2fms", ns / 1e6)
	end
	return string.format("%.1fms", ns / 1e6)
end

local function fmtMem(b)
	if not b or b < 0 then
		return "n/a"
	end
	if b == 0 then
		return "0B"
	end
	if b < 1024 then
		return string.format("%.0fB", b)
	end
	if b < 1048576 then
		local k = b / 1024
		return k < 10 and string.format("%.1fK", k) or string.format("%.0fK", k)
	end
	local m = b / 1048576
	return m < 10 and string.format("%.2fM", m) or string.format("%.1fM", m)
end

local function fmtVal(col, v)
	return col.mem and fmtMem(v) or fmtTime(v)
end

local function avg(t)
	if type(t) ~= "table" or #t == 0 then
		return 0
	end
	local s = 0
	for i = 1, #t do
		s = s + (t[i] or 0)
	end
	return s / #t
end

local function safe(obj, fn)
	local f = obj[fn]
	if not f then
		return nil
	end
	local ok, res = pcall(f, obj)
	return ok and res or nil
end

local myApp

---@param events GN.Macros.EventsAPI
---@param screen GNUI.Canvas
---@param GNUI GNUIAPI
---@param btn GNUI.Widget.Button?
myApp = Macro.new(function(self, events, screen, GNUI, btn)
	local win = Window.new(screen)
	local ss = screen:getFinalSize()
	win:setTitle("Avatar Profiler")
		:setSizing("FIXED", "FIXED")
		:setSize(WIN_SIZE.x, WIN_SIZE.y)
		:setPos(math.max(4, math.floor((ss.x - WIN_SIZE.x) * 0.5)), math.max(4, math.floor((ss.y - WIN_SIZE.y) * 0.45)))

	local closed = false
	win.ON_CLOSE:register(function()
		closed = true
		if btn and btn.down then
			btn:release()
		end
		myApp:setActive(false)
	end)
	events.ON_EXIT:register(function()
		-- Guard against double-free when ON_CLOSE triggers ON_EXIT.
		if not closed then
			closed = true
			win:close()
		end
	end)

	local content = win:getChild("content")
	content:setSizing("FILL", "FILL"):setLayout("VERTICAL"):setChildGap(3):setPadding(3, 3, 3, 3)

	if not silly then
		content:parse({
			sizing = { "FILL", "FILL" },
			text = "SillyPlugin is required.",
			textAlign = { 0, 0 },
			textColor = GRAY * 0.7,
		})
		return
	end

	local tab = "table"
	local paused = false
	local activeKey = "total"
	local sortKey = "total"
	local sortDesc = true
	local selected = {}
	local colors = {}
	local colorIdx = 1
	local records = {}

	local function colorOf(uuid)
		local c = colors[uuid]
		if not c then
			c = PALETTE[((colorIdx - 1) % #PALETTE) + 1]
			colorIdx = colorIdx + 1
			colors[uuid] = c
		end
		return c
	end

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
				text = "Table",
				textAlign = { 0, 0 },
				sizing = { "FIXED", "FILL" },
				size = vec(44, 0),
				wrapText = false,
			},
			{
				type = "button",
				style = "secondary",
				name = "tabGraph",
				text = "Graph",
				textAlign = { 0, 0 },
				sizing = { "FIXED", "FILL" },
				size = vec(44, 0),
				wrapText = false,
			},
			{ sizing = { "FIXED", "FILL" }, size = vec(6, 0), captureInput = false },
			{
				type = "button",
				style = "secondary",
				name = "pauseBtn",
				text = "Live",
				textAlign = { 0, 0 },
				sizing = { "FIXED", "FILL" },
				size = vec(46, 0),
				wrapText = false,
			},
			{
				type = "button",
				style = "secondary",
				name = "selBtn",
				text = "Solo",
				textAlign = { 0, 0 },
				sizing = { "FIXED", "FILL" },
				size = vec(34, 0),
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
	local tabGraph = topBar:getChild("tabGraph") ---@cast tabGraph GNUI.Widget.Button
	local pauseBtn = topBar:getChild("pauseBtn") ---@cast pauseBtn GNUI.Widget.Button
	local selBtn = topBar:getChild("selBtn") ---@cast selBtn GNUI.Widget.Button
	local summary = topBar:getChild("summary")

	local tableView = content:parse({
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
				-- Extra right/bottom padding keeps scrollbars from covering the last column/row.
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
	}) ---@cast tableView GNUI.Widget.Container
	tableView:setScrollSpeed(14)

	local sheet = tableView:getChild("sheet")
	local headerRow = sheet:getChild("headerRow")

	local graphView = content:parse({
		name = "graphTab",
		layout = "VERTICAL",
		sizing = { "FILL", "FILL" },
		gap = 3,
		{
			{
				name = "metricBar",
				layout = "HORIZONTAL",
				sizing = { "FILL", "FIXED" },
				size = vec(0, HEADER_H),
				padding = vec(1, 0, 1, 0),
				gap = GAP,
			},
			{
				name = "graphBody",
				layout = "VERTICAL",
				sizing = { "FILL", "FILL" },
				gap = 3,
				{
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
						name = "legendContainer",
						style = "opaque",
						layout = "VERTICAL",
						sizing = { "FILL", "FILL" },
						padding = vec(2, 2, 2, 2),
						{
							{
								name = "legendSheet",
								layout = "VERTICAL",
								sizing = { "FILL", "FIT" },
								padding = vec(2, 2, 10, 4),
								gap = GAP,
							},
						},
					},
				},
			},
		},
	})
	graphView:setVisible(false)

	local metricBar = graphView:getChild("metricBar")
	local graphBody = graphView:getChild("graphBody")
	local barTrack = graphBody:getChild("barFrame"):getChild("barTrack")
	local legendContainer = graphBody:getChild("legendContainer") ---@cast legendContainer GNUI.Widget.Container
	legendContainer:setScrollSpeed(14)
	local legendSheet = legendContainer:getChild("legendSheet")

	local render

	local headers = {}
	local playerHdr = headerRow:parse({
		type = "button",
		style = "secondary",
		text = " Player",
		textAlign = { -1, 0 },
		sizing = { "FIXED", "FILL" },
		size = vec(PLAYER_W, 0),
		wrapText = false,
	}) ---@cast playerHdr GNUI.Widget.Button
	playerHdr.PRESSED:register(function()
		if sortKey == "name" then
			sortDesc = not sortDesc
		else
			sortKey, sortDesc = "name", false
		end
		render()
	end)

	local metricBtns = {}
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
			activeKey = c.key
			if sortKey == c.key then
				sortDesc = not sortDesc
			else
				sortKey, sortDesc = c.key, true
			end
			render()
		end)
		headers[c.key] = h

		local m = metricBar:parse({
			type = "button",
			style = "secondary",
			text = c.label,
			textAlign = { 0, 0 },
			sizing = { "FIXED", "FILL" },
			size = vec(c.w, 0),
			wrapText = false,
		}) ---@cast m GNUI.Widget.Button
		m.PRESSED:register(function()
			activeKey = c.key
			sortKey = c.key
			sortDesc = true
			render()
		end)
		metricBtns[c.key] = m
	end

	local graphTotal = metricBar:parse({
		text = "0ns",
		textAlign = { 1, 0 },
		textColor = GRAY,
		sizing = { "FILL", "FILL" },
		padding = vec(4, 0, 2, 0),
		wrapText = false,
		captureInput = false,
	})

	local rowPool, segPool, legPool = {}, {}, {}
	local exOrder = {}
	local exSeq = 0

	local function setSelected(uuid, val)
		selected[uuid] = val
		if not val then
			if not exOrder[uuid] then
				exSeq = exSeq + 1
				exOrder[uuid] = exSeq
			end
		else
			exOrder[uuid] = nil
		end
	end

	local function toggle(uuid)
		if not uuid then
			return
		end
		setSelected(uuid, not (selected[uuid] ~= false))
		render()
	end

	local function copyUUID(uuid)
		if uuid then
			host:setClipboard(uuid)
		end
	end

	local function getRow(i)
		if rowPool[i] then
			return rowPool[i]
		end
		local box =
			sheet:parse({ layout = "HORIZONTAL", sizing = { "FIXED", "FIXED" }, size = vec(SHEET_W, ROW_H), gap = GAP })
		local pCell = box:parse({
			layout = "HORIZONTAL",
			sizing = { "FIXED", "FILL" },
			size = vec(PLAYER_W, 0),
			gap = GAP,
			clipChildren = true,
		})
		local swatch =
			pCell:parse({ type = "button", style = "flat", sizing = { "FIXED", "FILL" }, size = vec(4, 0) }) ---@cast swatch GNUI.Widget.Button
		local nameBtn = pCell:parse({
			type = "button",
			style = "flat",
			text = "",
			textAlign = { -1, 0 },
			padding = vec(3, 0, 3, 0),
			sizing = { "FILL", "FILL" },
			wrapText = false,
		}) ---@cast nameBtn GNUI.Widget.Button

		local cells = {}
		for _, col in ipairs(COLS) do
			local c = col
			local cell = box:parse({
				type = "button",
				style = "flat",
				text = "-",
				textAlign = { 1, 0 },
				padding = vec(4, 0, 4, 0),
				sizing = { "FIXED", "FILL" },
				size = vec(c.w, 0),
				wrapText = false,
			}) ---@cast cell GNUI.Widget.Button
			cell.PRESSED:register(function()
				activeKey = c.key
				if sortKey ~= c.key then
					sortKey, sortDesc = c.key, true
				end
				render()
			end)
			cells[c.key] = cell
		end

		local r = { box = box, swatch = swatch, nameBtn = nameBtn, cells = cells }
		swatch.PRESSED:register(function()
			copyUUID(r.uuid)
		end)
		nameBtn.PRESSED:register(function()
			toggle(r.uuid)
		end)
		rowPool[i] = r
		return r
	end

	local function getSeg(i)
		if segPool[i] then
			return segPool[i]
		end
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
			toggle(s.uuid)
		end)
		segPool[i] = s
		return s
	end

	local function getLeg(i)
		if legPool[i] then
			return legPool[i]
		end
		local row =
			legendSheet:parse({ layout = "HORIZONTAL", sizing = { "FILL", "FIXED" }, size = vec(0, ROW_H), gap = GAP })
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
		local pctBtn = row:parse({
			type = "button",
			style = "flat",
			text = "",
			textAlign = { 1, 0 },
			padding = vec(3, 0, 3, 0),
			sizing = { "FIXED", "FILL" },
			size = vec(46, 0),
			wrapText = false,
		}) ---@cast pctBtn GNUI.Widget.Button
		local valBtn = row:parse({
			type = "button",
			style = "flat",
			text = "",
			textAlign = { 1, 0 },
			padding = vec(3, 0, 3, 0),
			sizing = { "FIXED", "FILL" },
			size = vec(54, 0),
			wrapText = false,
		}) ---@cast valBtn GNUI.Widget.Button

		local l = { row = row, dot = dot, nameBtn = nameBtn, pctBtn = pctBtn, valBtn = valBtn }
		dot.PRESSED:register(function()
			copyUUID(l.uuid)
		end)
		local function click()
			toggle(l.uuid)
		end
		nameBtn.PRESSED:register(click)
		pctBtn.PRESSED:register(click)
		valBtn.PRESSED:register(click)
		legPool[i] = l
		return l
	end

	local function sample()
		local names = safe(silly, "getPlayerNames") or {}
		local vars = world.avatarVars()
		local out = {}

		for uuid in pairs(vars) do
			local ok, prof = pcall(silly.getProfiler, silly, uuid)
			if ok and prof then
				if selected[uuid] == nil then
					selected[uuid] = true
				end
				local tick = avg(safe(prof, "getTickTimes"))
				local wtick = avg(safe(prof, "getWorldTickTimes"))
				local rend = avg(safe(prof, "getRenderTimes"))
				local revent = avg(safe(prof, "getRenderEventTimes"))
				local wrend = avg(safe(prof, "getWorldRenderTimes"))
				local memRaw = safe(prof, "getMemoryUsage")
				local name = names[uuid]
				if not name and player:isLoaded() and player:getUUID() == uuid then
					name = player:getName()
				end
				out[#out + 1] = {
					uuid = uuid,
					name = name or uuid:sub(1, 8),
					color = colorOf(uuid),
					total = tick + wtick + rend + revent + wrend,
					tick = tick,
					wtick = wtick,
					render = rend,
					revent = revent,
					wrender = wrend,
					mem = (type(memRaw) == "number" and memRaw >= 0) and memRaw or -1,
				}
			end
		end
		records = out
	end

	render = function()
		local col = COL_MAP[activeKey] or COLS[1]
		tabTable:setColor(tab == "table" and GRAY or GRAY * 0.7):setTextColor(tab == "table" and GRAY or GRAY * 0.7)
		tabGraph:setColor(tab == "graph" and GRAY or GRAY * 0.7):setTextColor(tab == "graph" and GRAY or GRAY * 0.7)

		local selItems, exItems = {}, {}
		local selTotal = 0
		for _, rec in ipairs(records) do
			local raw = rec[col.key] or 0
			local v = raw > 0 and raw or 0
			if selected[rec.uuid] ~= false then
				selTotal = selTotal + v
				selItems[#selItems + 1] = { rec = rec, v = v, raw = raw, sel = true }
			else
				exItems[#exItems + 1] = { rec = rec, v = v, raw = raw, sel = false }
			end
		end

		if tab == "table" then
			playerHdr
				:setText(" Player" .. (sortKey == "name" and (sortDesc and " ↓" or " ↑") or ""))
				:setColor(sortKey == "name" and GRAY or GRAY * 0.7)
				:setTextColor(sortKey == "name" and GRAY or GRAY * 0.7)

			for _, c in ipairs(COLS) do
				local act = (c.key == activeKey)
				headers[c.key]
					:setText(c.label .. (sortKey == c.key and (sortDesc and " ↓" or " ↑") or ""))
					:setColor(act and GRAY or GRAY * 0.7)
					:setTextColor(act and GRAY or GRAY * 0.7)
			end

			local sorted = {}
			for i = 1, #records do
				sorted[i] = records[i]
			end
			table.sort(sorted, function(a, b)
				local sa = selected[a.uuid] ~= false
				local sb = selected[b.uuid] ~= false
				if sa ~= sb then
					return sa
				end
				if not sa then
					local ea, eb = exOrder[a.uuid] or 0, exOrder[b.uuid] or 0
					if ea ~= eb then
						return ea < eb
					end
					return a.uuid < b.uuid
				end
				local an, bn = a.name:lower(), b.name:lower()
				if sortKey == "name" then
					if an ~= bn then
						-- Avoid `sortDesc and an > bn or an < bn`: when sortDesc is true and an < bn,
						-- `an > bn` is false, causing `or an < bn` to return true for both (a,b) and (b,a).
						if sortDesc then
							return an > bn
						end
						return an < bn
					end
					return a.uuid < b.uuid
				end
				local av, bv = a[sortKey] or 0, b[sortKey] or 0
				if av ~= bv then
					if sortDesc then
						return av > bv
					end
					return av < bv
				end
				if an ~= bn then
					return an < bn
				end
				return a.uuid < b.uuid
			end)

			local colTotals = {}
			for _, c in ipairs(COLS) do
				local sum = 0
				for _, rec in ipairs(sorted) do
					if selected[rec.uuid] ~= false then
						local v = rec[c.key] or 0
						if v > 0 then sum = sum + v end
					end
				end
				colTotals[c.key] = sum
			end

			for i, rec in ipairs(sorted) do
				local r = getRow(i)
				local isSel = selected[rec.uuid] ~= false
				local bg = GRAY * (not isSel and 0.08 or (i % 2 == 0 and 0.11 or 0.15))

				r.uuid = rec.uuid
				r.box:setVisible(true)
				r.swatch:setColor(isSel and rec.color or GRAY * 0.24)
				r.swatch.tooltipText = "UUID: " .. rec.uuid .. "\nClick to copy"
				r.nameBtn
					:setText(#rec.name > 16 and (rec.name:sub(1, 15) .. "~") or rec.name)
					:setColor(bg)
					:setTextColor(isSel and GRAY or GRAY * 0.36)
				r.nameBtn.tooltipText = rec.name .. (isSel and "\nClick to exclude" or "\nClick to include")

				for _, c in ipairs(COLS) do
					local cell = r.cells[c.key]
					local v = rec[c.key]
					local tot = colTotals[c.key]
					local frac = (isSel and tot > 0 and v and v > 0) and (v / tot) or 0
					local cbg, tc
					if not isSel then
						cbg, tc = bg, GRAY * 0.36
					else
						cbg, tc = heatBg(bg, frac)
					end
					cell:setText(fmtVal(c, v)):setColor(cbg):setTextColor(tc)
					cell.tooltipText = (frac > 0)
						and string.format("%s - %s\n%s (%.1f%%)", rec.name, c.label, fmtVal(c, v), frac * 100)
						or string.format("%s - %s\n%s", rec.name, c.label, fmtVal(c, v))
				end
			end
			for i = #sorted + 1, #rowPool do
				rowPool[i].box:setVisible(false)
				rowPool[i].uuid = nil
			end
		else
			for _, c in ipairs(COLS) do
				local act = (c.key == activeKey)
				metricBtns[c.key]:setColor(act and GRAY or GRAY * 0.7):setTextColor(act and GRAY or GRAY * 0.7)
			end
			graphTotal:setText(fmtVal(col, selTotal))

			local function byVal(a, b)
				if a.v ~= b.v then
					return a.v > b.v
				end
				local an, bn = a.rec.name:lower(), b.rec.name:lower()
				if an ~= bn then
					return an < bn
				end
				return a.rec.uuid < b.rec.uuid
			end
			table.sort(selItems, byVal)
			table.sort(exItems, function(a, b)
				local ea, eb = exOrder[a.rec.uuid] or 0, exOrder[b.rec.uuid] or 0
				if ea ~= eb then
					return ea < eb
				end
				return a.rec.uuid < b.rec.uuid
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
						-- Only show inline text when wide enough so 3D text tasks never bleed into neighbors.
						local lbl = ""
						if #fullTxt * 6 + 8 <= sw then
							lbl = fullTxt
						elseif #item.rec.name * 6 + 8 <= sw then
							lbl = item.rec.name
						elseif #pctTxt * 6 + 6 <= sw then
							lbl = pctTxt
						end
						local clr = item.rec.color
						local luma = clr.x * 0.299 + clr.y * 0.587 + clr.z * 0.114

						seg.uuid = item.rec.uuid
						seg.box
							:setVisible(true)
							:setColor(clr)
							:setText(lbl)
							:setTextColor(luma > 0.52 and (GRAY * 0.08) or GRAY)
							:setPos(cx, 0)
							:setSize(sw, bh)
						seg.box.tooltipText = string.format(
							"%s\n%s: %s (%.1f%%)",
							item.rec.name,
							col.label,
							fmtVal(col, item.raw),
							pct
						)
						cx, remW, rem = cx + sw, remW - sw, rem - item.v
					end
				end
			end
			for i = used + 1, #segPool do
				segPool[i].box:setVisible(false)
				segPool[i].uuid = nil
			end

			local all = {}
			for i = 1, #selItems do
				all[#all + 1] = selItems[i]
			end
			for i = 1, #exItems do
				all[#all + 1] = exItems[i]
			end

			for i, item in ipairs(all) do
				local leg = getLeg(i)
				local isSel = item.sel
				local bg = GRAY * (not isSel and 0.08 or (i % 2 == 0 and 0.11 or 0.15))
				local frac = (isSel and selTotal > 0) and (item.v / selTotal) or 0
				local hbg, htc = bg, GRAY * 0.36
				if isSel then
					hbg, htc = heatBg(bg, frac)
				end
				leg.uuid = item.rec.uuid
				leg.row:setVisible(true)
				leg.dot:setColor(isSel and item.rec.color or GRAY * 0.24)
				leg.dot.tooltipText = "UUID: " .. item.rec.uuid .. "\nClick to copy"
				leg.nameBtn:setText(item.rec.name):setColor(bg):setTextColor(isSel and GRAY or GRAY * 0.36)
				leg.pctBtn
					:setText(isSel and string.format("%.1f%%", frac * 100) or "-")
					:setColor(hbg)
					:setTextColor(htc)
				leg.valBtn:setText(fmtVal(col, item.raw)):setColor(hbg):setTextColor(htc)
			end
			for i = #all + 1, #legPool do
				legPool[i].row:setVisible(false)
				legPool[i].uuid = nil
			end
		end

		summary:setText(string.format("%d/%d | %s: %s", #selItems, #records, col.label, fmtVal(col, selTotal)))
		selBtn:setText((#selItems == #records and #records > 0) and "Solo" or "All")
	end

	local function setTab(t)
		if tab == t then
			return
		end
		tab = t
		tableView:setVisible(t == "table")
		graphView:setVisible(t == "graph")
		render()
	end

	tabTable.PRESSED:register(function()
		setTab("table")
	end)
	tabGraph.PRESSED:register(function()
		setTab("graph")
	end)

	pauseBtn.PRESSED:register(function()
		paused = not paused
		pauseBtn:setText(paused and "Paused" or "Live"):setColor(paused and GRAY * 0.7 or GRAY)
	end)

	selBtn.PRESSED:register(function()
		local allSel = true
		for _, rec in ipairs(records) do
			if selected[rec.uuid] == false then
				allSel = false
				break
			end
		end
		local selfUUID = player:isLoaded() and player:getUUID() or nil
		local solo = allSel and selfUUID and #records > 1
		for _, rec in ipairs(records) do
			setSelected(rec.uuid, not solo or rec.uuid == selfUUID)
		end
		render()
	end)

	barTrack.SIZE_CHANGED:register(function()
		if tab == "graph" then
			render()
		end
	end)

	local ticks = 0
	sample()
	render()

	events.TICK:register(function()
		if paused then
			return
		end
		ticks = ticks + 1
		if ticks >= UPDATE_RATE then
			ticks = 0
			sample()
			render()
		end
	end)
end)

return myApp
