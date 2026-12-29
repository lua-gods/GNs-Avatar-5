--[[______   __
  / ____/ | / /  by: GNanimates / https://gnon.top / Discord: @gn68s
 / / __/  |/ / name: GNlineLib v2.3.1
/ /_/ / /|  /  desc: Allows you to draw lines in the world at ease.
\____/_/ |_/ source: https://github.com/lua-gods/GNs-Avatar-4/blob/main/lib/line.lua ]]
---@diagnostic disable: param-type-mismatch
--[────────────────────────────────────────-< CONFIG >-────────────────────────────────────────]--
local MAX_LINE_UPDATES = 100000

local MODEL = models:newPart("gnlinelibline", "WORLD"):scale(16, 16, 16)

local TEXTURE = textures["1x1white"] or textures:newTexture("1x1white", 1, 1):setPixel(0, 0, vec(1, 1, 1))
local MAX_MS = 1000 / 200 -- replace 200 with max fps cap process

--[────────────────────────────────────────-< END OF CONFIG >-────────────────────────────────────────]--

local lines = {} ---@type GN.WorldLine[]
local queueUpdate = {} ---@type GN.WorldLine[]
local queueCount = 0
local nextModelId = 0

local cpos = client:getCameraPos()

---@class GN.WorldLine # A straight path from point A to B
---@field id integer
---@field visible boolean
---@field a Vector3? # First end of the line
---@field b Vector3? # Second end of the line
---@field dir Vector3? # The difference between the first and second ends position
---@field dir_norm Vector3? # Cached normalized direction
---@field dir_override Vector3? # Overrides the dir of the line, useful for non world parent parts
---@field length number # The distance between the first and second ends
---@field width number # The width of the line in meters
---@field color Vector3 # The color of the line in RGBA
---@field opacity number # how transparent the line is
---@field depth number # The offset depth of the line. 0 is normal, 0.5 is farther and -0.5 is closer
---@field package _queue_update boolean # Whether or not the line should be updated in the next frame
---@field model SpriteTask
local Line = {}
Line.__index = Line
Line.__type = "gn.line"
Line._VERSION = "2.2.1"

---@param self GN.WorldLine
---@return GN.WorldLine
local function updateDir(self)
	self.dir = self.b - self.a
	self.length = self.dir:length()
	self.dir_norm = self.dir:normalized()
	return self:update()
end

---Creates a new line.
---@param preset GN.WorldLine?
---@return GN.WorldLine
function Line.new(preset)
	preset = preset or {}
	local next_free = #lines + 1
	nextModelId = nextModelId + 1
	local new = setmetatable({}, Line)
	new.visible = true
	new.a = preset.a and preset.a:copy() or vec(0, 0, 0)
	new.b = preset.b and preset.b:copy() or vec(0, 0, 0)
	new.dir = new.b - new.a
	new.length = new.dir:length()
	new.dir_norm = new.dir:normalized()
	new.width = preset.width or 0.125
	new.color = preset.color and preset.color:copy() or vec(1, 1, 1)
	new.opacity = preset.opacity or 1
	new.depth = preset.depth or 1
	new._queue_update = false
	new.model = MODEL:newSprite("line" .. nextModelId):setTexture(TEXTURE, 1, 1):setRenderType("CUTOUT_EMISSIVE_SOLID"):setScale(0, 0, 0)
	new.id = next_free
	lines[next_free] = new
	return new
end

---Sets both points of the line.
---@overload fun(self : GN.WorldLine, from : Vector3, to :Vector3): GN.WorldLine
---@param x1 number|Vector3
---@param y1 number|Vector3
---@param z1 number
---@param x2 number
---@param y2 number
---@param z2 number
---@return GN.WorldLine
function Line:setAB(x1, y1, z1, x2, y2, z2)
	if type(x1) == "Vector3" then
		self.a:set(x1)
		self.b:set(y1)
	else
		self.a:set(x1, y1, z1)
		self.b:set(x2, y2, z2)
	end
	return updateDir(self)
end

---Sets the first point of the line.
---@overload fun(self: GN.WorldLine ,pos : Vector3): GN.WorldLine
---@param x number
---@param y number
---@param z number
---@return GN.WorldLine
function Line:setA(x, y, z)
	self.a:set(x, y, z)
	return updateDir(self)
end

---Sets the second point of the line.
---@overload fun(self: GN.WorldLine ,pos : Vector3): GN.WorldLine
---@param x number
---@param y number
---@param z number
---@return GN.WorldLine
function Line:setB(x, y, z)
	self.b:set(x, y, z)
	return updateDir(self)
end

---Sets the width of the line.
---Note: This is in minecraft blocks/meters.
---@param w number
---@return GN.WorldLine
function Line:setWidth(w)
	self.width = w
	self:update()
	return self
end

---Sets the render type of the line.
---by default this is "CUTOUT_EMISSIVE_SOLID".
---@param render_type ModelPart.renderType
---@return GN.WorldLine
function Line:setRenderType(render_type)
	self.model:setRenderType(render_type)
	return self
end


---set how transparent the line is.
---@param a number
---@return GN.WorldLine
function Line:setOpacity(a)
	self.opacity = a
	self.model:setColor(self.color:augmented(a))
	return self
end


---Sets the color of the line. accepts RGB, RGBA or HEX string
---@overload fun(self : GN.WorldLine, rgb : Vector3): GN.WorldLine
---@overload fun(self : GN.WorldLine, string : string): GN.WorldLine
---@param r number
---@param g number
---@param b number
---@return GN.WorldLine
function Line:setColor(r, g, b)
	local rt, yt, bt = type(r), type(g), type(b)
	if rt == "number" and yt == "number" and bt == "number" then
		self.color =  vec(r, g, b)
	elseif rt == "Vector3" then
		self.color = r
	elseif rt == "string" then
		self.color = vectors.hexToRGB(r)
	else
		error(
		"Invalid Color parameter, expected Vector3, (number, number, number) or Hexcode, instead got (" ..
		rt .. ", " .. yt .. ", " .. bt .. ")")
	end
	self.model:setColor(self.color:augmented(self.opacity))
	return self
end

---Sets the depth of the line.
---
---this is an offset to the depth of the object. meaning 0 is normal, `0.5` is farther and `-0.5` is closer
---
---NOTE: dont put it too far from `0`, go in `0.01` steps
---@param z number
---@return GN.WorldLine
function Line:setDepth(z)
	self.depth = 1 + z
	return self
end

---Frees the line from memory.
function Line:free()
	local idx = self.id
	if idx then
		local lastIdx = #lines
		if idx ~= lastIdx then
			local last = lines[lastIdx]
			lines[idx] = last
			last.id = idx
		end
		lines[lastIdx] = nil
		self.id = nil
	end
	self.model:remove()
	self._queue_update = false
end


---Sets the visibility of the line.
---@param visible boolean
---@return GN.WorldLine
function Line:setVisible(visible)
	self.visible = visible
	self.model:setVisible(visible)
	if visible then
		self:immediateUpdate()
	end
	return self
end

---Queues itself to be updated in the next frame.
---
---gets called automatically if you change a property of the line.
---@return GN.WorldLine
function Line:update()
	if self.visible and not self._queue_update then
		self._queue_update = true
		queueCount = queueCount + 1
		queueUpdate[queueCount] = self
	end
	return self
end

---Immediately updates the line without queuing it.
---
---call this if you want to update the line immidiately.
---@return GN.WorldLine
function Line:immediateUpdate()
	local a = self.a
	local offset = a - cpos
	local w, d = self.width, self.dir_norm
	local p = (offset - d * offset:dot(d)):normalize()
	local c = p:copy():cross(d) * w
	local mat = matrices.mat3(
		c,
		-d * (self.length + w),
		p
	):augmented():translate(a + c * 0.5 - d * (w * 0.5))
	if self.depth ~= 1 then
		mat = mat * self.depth
	end
	self.model:setMatrix(mat)
	return self
end

MODEL:setPreRender(function()
	local c = client:getCameraPos()
	if (c - cpos):lengthSquared() > 0.001 then
		cpos = c
		for i = 1, #lines do
			local l = lines[i]
			if l.visible and not l._queue_update then
				l._queue_update = true
				queueCount = queueCount + 1
				queueUpdate[queueCount] = l
			end
		end
	end

	if queueCount == 0 then return end

	local time = client:getSystemTime() -- gets the starting time
	local processed = 0
	while queueCount > 0 and processed < MAX_LINE_UPDATES do
		local l = queueUpdate[queueCount]
		queueUpdate[queueCount] = nil
		queueCount = queueCount - 1
		if l._queue_update then
			l._queue_update = false
			l:immediateUpdate()
			processed = processed + 1
			if processed % 16 == 0 and client:getSystemTime() - time > MAX_MS then -- checks if the update took too long
				break
			end
		end
	end
end)


return Line
