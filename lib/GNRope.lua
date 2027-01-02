--[[______   __
  / ____/ | / / Name: GN ROPE PHYSICS LIBRARY v1.2.0
 / / __/  |/ /  Desc: high-damping Verlet rope/spring-bone physics with twist-free ZYX rotation & constraints
/ /_/ / /|  / Author: GNanimates | https://gnon.top | @gn68s
\____/_/ |_/ License: Mozilla Public License Version 2.0 ]]


---@class GNRope.JointLimit
---@field minX number? Minimum X angle in degrees (-X = backward/+Z, +X = forward/-Z)
---@field maxX number? Maximum X angle in degrees
---@field minZ number? Minimum Z angle in degrees (-Z = -X, +Z = +X)
---@field maxZ number? Maximum Z angle in degrees

---@class GNRope.Config
---@field drag number? Per-tick velocity damping in [0, 1] (default: 0.34)
---@field gravity number|Vector3? Downward gravity in blocks/s^2 or custom world force vector (default: 14.0)
---@field stiffness number|number[]? Rest-pose spring factor per joint in [0, 1] (default: 0.2)
---@field tipLength number? Length of the last bone segment in Blockbench units (default: 8)
---@field axis Vector3? Optional local bone axis override (auto-detected from child pivot or downward rest orientation)
---@field teleportDist number? Snap-to-rest threshold in blocks per tick (default: 6.0)
---@field limits (GNRope.JointLimit|table<integer, GNRope.JointLimit>)? Per-joint or shared X/Z rotation limits in degrees
---@field windScale number? Overall airflow multiplier for both GNRope.wind push and flutter (default: 1.0, 0 for heavy/rigid objects)
---@field flutter number? Aerodynamic flutter/shake strength from relative airspeed (default: 0.35, 0 to disable)
---@field motionScale number? How much the node's own movement counts as airflow for flutter (default: 1.0, 0 to only flutter from GNRope.wind)
---@field enabled boolean? Whether simulation starts active (default: true)

---@class GNRope.Chain
---@field ref ModelPart
---@field parts ModelPart[]
---@field lengths number[]
---@field boneAxes Vector3[]
---@field restRots Vector3[]
---@field restMats Matrix3[]
---@field baseMats Matrix3[]
---@field restDirs Vector3[]
---@field stiffness number[]
---@field limits table<integer, GNRope.JointLimit>
---@field drag number
---@field gravity Vector3
---@field windScale number
---@field flutter number
---@field motionScale number
---@field flutterSeed number
---@field flutterPhase number
---@field flutterPhase2 number
---@field teleportDist number
---@field enabled boolean
---@field curr Vector3[]
---@field prev Vector3[]
---@field renderPrev Vector3[]
---@field lastRz number[]
---@field initialized boolean
---@field debugLines table?
---@field lastClamped boolean[]?
---@field lastRestDirs Vector3[]?
---@field lastVel Vector3[]?
---@field lastAccMats Matrix3[]?
local Chain = {}
Chain.__index = Chain

local GNRope = {
	---Global world-space wind velocity in blocks/second.
	---@type Vector3
	wind = vec(0, 0, 0),
}

local GNLine ---@type GN.WorldLine
local DT = 1 / 20
local DT2 = DT * DT
local DOWN = vec(0, -1, 0)
local UP = vec(0, 1, 0)
local RIGHT = vec(1, 0, 0)
local ZERO = vec(0, 0, 0)
local refCounter = 0

---@type GNRope.Chain[]
local activeChains = {}

local DEBUG_MODE = false
--────────────────────────-< Matrix3 & ZYX Math >-────────────────────────--

---Decomposes a Figura Matrix3 into ZYX Euler angles (degrees).
---@param m Matrix3
---@return number rx, number ry, number rz
local function zyxFromMat(m)
	local ry = math.asin(math.clamp(-m.v31, -1, 1))
	local rx, rz
	if math.abs(math.cos(ry)) > 1e-6 then
		rx = math.atan2(m.v32, m.v33)
		rz = math.atan2(m.v21, m.v11)
	else
		rx = math.atan2(-m.v23, m.v22)
		rz = 0
	end
	return math.deg(rx), math.deg(ry), math.deg(rz)
end

---Builds the shortest-arc (twist-free) Matrix3 rotating unit vector `a` to unit vector `b`.
---@param a Vector3
---@param b Vector3
---@return Matrix3
local function shortestArcMat(a, b)
	local dot = math.clamp(a:dot(b), -1, 1)
	local c = a:crossed(b)
	local s = c:length()
	if s < 1e-7 then
		if dot > 0 then return matrices.mat3() end
		local u = a:crossed(math.abs(a.x) < 0.9 and vec(1, 0, 0) or vec(0, 1, 0)):normalized()
		local ux, uy, uz = u.x, u.y, u.z
		return matrices.mat3(
			vec(2 * ux * ux - 1, 2 * uy * ux,     2 * uz * ux),
			vec(2 * ux * uy,     2 * uy * uy - 1, 2 * uz * uy),
			vec(2 * ux * uz,     2 * uy * uz,     2 * uz * uz - 1)
		)
	end
	local ux, uy, uz = c.x / s, c.y / s, c.z / s
	local omc = 1 - dot
	return matrices.mat3(
		vec(dot + ux * ux * omc,  uy * ux * omc + uz * s, uz * ux * omc - uy * s),
		vec(ux * uy * omc - uz * s, dot + uy * uy * omc,  uz * uy * omc + ux * s),
		vec(ux * uz * omc + uy * s, uy * uz * omc - ux * s, dot + uz * uz * omc)
	)
end

---Converts a parent-space unit direction (relative to -Y) to (rx, rz) degrees with ry = 0.
---@param d Vector3
---@param fallbackRz number?
---@return number rx, number rz
local function dirToXZ(d, fallbackRz)
	local horiz = math.sqrt(d.x * d.x + d.y * d.y)
	local rx = math.deg(math.atan2(-d.z, horiz))
	local rz = horiz > 1e-4 and math.deg(math.atan2(d.x, -d.y)) or (fallbackRz or 0)
	return rx, rz
end

---@param mat Matrix4
---@return boolean
local function isValidMatrix(mat)
	local d = mat:det()
	return d == d and math.abs(d) > 1e-10
end

---Clamps a parent-space direction against a joint's X/Z limits.
---@param localDir Vector3
---@param lim GNRope.JointLimit?
---@param fallbackRz number?
---@return Vector3 dir, boolean clamped, number rz
local function constrainDir(localDir, lim, fallbackRz)
	local rx, rz = dirToXZ(localDir, fallbackRz)
	if not lim then return localDir, false, rz end
	local orx, orz = rx, rz
	if lim.minX and rx < lim.minX then rx = lim.minX end
	if lim.maxX and rx > lim.maxX then rx = lim.maxX end
	if lim.minZ and rz < lim.minZ then rz = lim.minZ end
	if lim.maxZ and rz > lim.maxZ then rz = lim.maxZ end
	if rx ~= orx or rz ~= orz then
		return (matrices.mat3():rotate(rx, 0, rz) * DOWN):normalized(), true, rz
	end
	return localDir, false, rz
end

---Solves a single joint's constrained target direction and final Matrix3.
---@param chain GNRope.Chain
---@param i integer
---@param worldDir Vector3
---@param invRef Matrix4
---@param accMat Matrix3
---@return Vector3 targetDir, Matrix3 finalMat, boolean clamped, number rz
local function solveJoint(chain, i, worldDir, invRef, accMat)
	local refDir = invRef:applyDir(worldDir):normalized()
	local localDir = (accMat:transposed() * refDir):normalized()
	local baseMat = chain.baseMats[i]
	local restDir = (baseMat:transposed() * localDir):normalized()
	local clampedRestDir, clamped, rz = constrainDir(restDir, chain.limits[i], chain.lastRz[i])
	local targetDir = clamped and (baseMat * clampedRestDir):normalized() or localDir
	local finalMat = shortestArcMat(chain.restDirs[i], targetDir) * chain.restMats[i]
	return targetDir, finalMat, clamped, rz
end

--────────────────────────-< Debug Helpers >-────────────────────────--

---@param chain GNRope.Chain
local function freeDebugLines(chain)
	local dbg = chain.debugLines
	if not dbg then return end
	for _, group in pairs(dbg) do
		if type(group) == "table" then
			for _, item in pairs(group) do
				if type(item) == "table" and not item.free then
					for _, sub in pairs(item) do sub:free() end
				else
					item:free()
				end
			end
		end
	end
	chain.debugLines = nil
end

---@param chain GNRope.Chain
---@param visible boolean
local function setDebugVisible(chain, visible)
	local dbg = chain.debugLines
	if not dbg then return end
	for _, group in pairs(dbg) do
		if type(group) == "table" then
			for _, item in pairs(group) do
				if type(item) == "table" and not item.setVisible then
					for _, sub in pairs(item) do sub:setVisible(visible) end
				else
					item:setVisible(visible)
				end
			end
		end
	end
end

---@param r number
---@param g number
---@param b number
---@param w number
---@param opacity number?
---@return GN.WorldLine
local function makeDebugLine(r, g, b, w, opacity)
	local l = GNLine.new()
		:setAB(0, 0, 0, 0, 0, 0)
		:setDepth(-0.5)
		:setColor(r, g, b)
		:setWidth(w)
	if opacity then l:setOpacity(opacity) end
	return l
end

---@param chain GNRope.Chain
local function initDebugLines(chain)
	freeDebugLines(chain)
	local dbg = {
		segs = {},
		rests = {},
		vels = {},
		parts = {},
		limits = {},
		refAxes = {
			makeDebugLine(1, 0.2, 0.2, 0.012),
			makeDebugLine(0.2, 1, 0.2, 0.012),
			makeDebugLine(0.2, 0.4, 1, 0.012),
		},
	}
	for i = 1, #chain.parts do
		dbg.segs[i] = makeDebugLine(0, 0.4, 1, 0.02)
		dbg.rests[i] = makeDebugLine(0.7, 1, 0.2, 0.008, 0.65)
		dbg.vels[i] = makeDebugLine(0.2, 0.9, 1, 0.008)
		dbg.parts[i] = makeDebugLine(1, 1, 1, 0.008, 0.75)
		if chain.limits[i] then
			dbg.limits[i] = {
				makeDebugLine(0.9, 0.2, 0.9, 0.007, 0.65),
				makeDebugLine(0.9, 0.2, 0.9, 0.007, 0.65),
				makeDebugLine(0.9, 0.2, 0.9, 0.007, 0.65),
				makeDebugLine(0.9, 0.2, 0.9, 0.007, 0.65),
			}
		end
	end
	chain.debugLines = dbg
	chain.lastClamped = {}
	chain.lastRestDirs = {}
	chain.lastVel = {}
	chain.lastAccMats = {}
end

--────────────────────────-< Chain Methods >-────────────────────────--

---Resets all rope nodes back to the bone chain's rest pose in world space.
---@return GNRope.Chain
function Chain:reset()
	local refMat = self.ref:partToWorldMatrix()
	if not isValidMatrix(refMat) then
		self.initialized = false
		return self
	end

	local anchor = refMat:apply()
	self.curr[1] = anchor:copy()
	self.prev[1] = anchor:copy()
	self.renderPrev[1] = anchor:copy()

	local accMat = matrices.mat3()
	for i = 1, #self.parts do
		accMat = accMat * self.restMats[i]
		local worldDir = refMat:applyDir(accMat * self.boneAxes[i]):normalized()
		local nextPos = self.curr[i] + worldDir * self.lengths[i]
		self.curr[i + 1] = nextPos
		self.prev[i + 1] = nextPos:copy()
		self.renderPrev[i + 1] = nextPos:copy()
		self.lastRz[i] = 0
	end

	if DEBUG_MODE then
		initDebugLines(self)
	end
	
	self.initialized = true
	return self
end

---Enables or disables simulation & rendering (restores Blockbench rest pose when disabled).
---@param enabled boolean
---@return GNRope.Chain
function Chain:setEnabled(enabled)
	enabled = not not enabled
	if self.enabled == enabled then return self end
	self.enabled = enabled
	if not enabled then
		for i = 1, #self.parts do
			self.parts[i]:setRot(self.restRots[i])
		end
		setDebugVisible(self, false)
	else
		self.initialized = false
		setDebugVisible(self, true)
	end
	return self
end

---Removes this chain from the update loop, restores rest rotations, and cleans up the reference part.
function Chain:free()
	self:setEnabled(false)
	freeDebugLines(self)
	if self.ref then
		self.ref:remove()
		self.ref = nil
	end
	for i = #activeChains, 1, -1 do
		if activeChains[i] == self then
			table.remove(activeChains, i)
			break
		end
	end
end

---Advances one fixed tick of high-damping Verlet rope physics.
function Chain:step()
	if not self.enabled or not self.ref then return end

	local refMat = self.ref:partToWorldMatrix()
	if not isValidMatrix(refMat) then return end
	local invRef = refMat:inverted()
	local anchor = refMat:apply()

	if not self.initialized or (anchor - self.curr[1]):length() > self.teleportDist then
		self:reset()
		return
	end

	self.renderPrev[1] = self.curr[1]
	self.prev[1] = self.curr[1]
	self.curr[1] = anchor

	local damp = 1 - self.drag
	local gravStep = self.gravity * DT2
	local rawWind = GNRope.wind or ZERO
	local windStep = rawWind * (DT * self.drag * self.windScale)
	local flutter = self.flutter * self.windScale
	local velToAir = 20 * self.motionScale
	local count = #self.parts
	local maxAirSpeed = 0

	-- 1. Verlet integration + gravity + wind + velocity-based flutter + rest-pose spring-back
	for i = 1, count do
		local idx = i + 1
		local c = self.curr[idx]
		local actualVel = c - self.renderPrev[idx]
		local vel = (c - self.prev[idx]) * damp
		self.renderPrev[idx] = c
		self.prev[idx] = c
		c = c + vel + gravStep + windStep

		if flutter > 0 then
			local relVel = rawWind - actualVel * velToAir
			local airSpeedSq = relVel:lengthSquared()
			if airSpeedSq > 1e-4 then
				local airSpeed = math.sqrt(airSpeedSq)
				if airSpeed > maxAirSpeed then maxAirSpeed = airSpeed end
				local airDir = relVel / airSpeed
				local perp1 = airDir:crossed(math.abs(airDir.y) < 0.9 and UP or RIGHT):normalized()
				local perp2 = airDir:crossed(perp1)

				local s1 = math.sin(self.flutterPhase + self.flutterSeed + i * 1.6)
				local s2 = math.cos(self.flutterPhase2 + self.flutterSeed * 1.7 + i * 2.1)
				local chaos = math.min(airSpeed * 0.04, 0.7)
				local j1 = s1 * (1 - chaos) + (math.random() * 2 - 1) * chaos
				local j2 = s2 * (1 - chaos) + (math.random() * 2 - 1) * chaos
				local amp = flutter * airSpeed * DT * (1 + math.min(airSpeed * 0.05, 1.5))
				c = c + (perp1 * j1 + perp2 * j2) * amp
			end
		end

		local restWorldDir
		if i == 1 then
			restWorldDir = refMat:applyDir(self.restDirs[1]):normalized()
		else
			local parentSeg = self.curr[i] - self.curr[i - 1]
			restWorldDir = parentSeg:lengthSquared() > 1e-8
				and parentSeg:normalized()
				or refMat:applyDir(self.restDirs[1]):normalized()
		end
		self.curr[idx] = math.lerp(c, self.curr[i] + restWorldDir * self.lengths[i], self.stiffness[i])
		if DEBUG_MODE and self.debugLines then
			self.lastVel[i] = vel
			self.lastRestDirs[i] = restWorldDir
		end
	end

	if flutter > 0 and maxAirSpeed > 0 then
		self.flutterPhase = self.flutterPhase + math.min(0.18 + maxAirSpeed * 0.14, 2.55)
		self.flutterPhase2 = self.flutterPhase2 + math.min(0.27 + maxAirSpeed * 0.19, 2.85)
	end

	-- 2. Distance & physics-space angular constraints
	local accMat = matrices.mat3()
	for i = 1, count do
		local a = self.curr[i]
		local diff = self.curr[i + 1] - a
		local len = diff:length()
		local worldDir = len > 1e-6 and (diff / len) or refMat:applyDir(self.restDirs[1]):normalized()

		if DEBUG_MODE and self.debugLines then
			self.lastAccMats[i] = accMat:copy()
		end

		local targetDir, finalMat, clamped = solveJoint(self, i, worldDir, invRef, accMat)
		if DEBUG_MODE and self.debugLines then
			self.lastClamped[i] = clamped
		end
		if clamped then
			worldDir = refMat:applyDir(accMat * targetDir):normalized()
			local projected = a + worldDir * self.lengths[i]
			self.curr[i + 1] = projected
			self.prev[i + 1] = projected
		else
			self.curr[i + 1] = a + worldDir * self.lengths[i]
		end
		accMat = accMat * finalMat
	end
end

---Applies interpolated rope positions to the ModelPart chain as twist-free ZYX rotations.
---@param delta number
function Chain:apply(delta)
	if not self.enabled or not self.initialized or not self.ref then return end

	local refMat = self.ref:partToWorldMatrix()
	if not isValidMatrix(refMat) then return end
	local invRef = refMat:inverted()

	local interp = {}
	for i = 1, #self.curr do
		interp[i] = math.lerp(self.renderPrev[i], self.curr[i], delta)
	end

	local accMat = matrices.mat3()
	for i = 1, #self.parts do
		local worldSeg = interp[i + 1] - interp[i]
		if worldSeg:lengthSquared() > 1e-8 then
			local _, finalMat, _, rz = solveJoint(self, i, worldSeg:normalized(), invRef, accMat)
			self.lastRz[i] = rz
			self.parts[i]:setRot(zyxFromMat(finalMat))
			accMat = accMat * finalMat
		end
	end
end

--────────────────────────-< Public API & Loop >-────────────────────────--

---Enables world-space debug rendering for all active GNRope chains.
function GNRopeDebug()
	if DEBUG_MODE then return end
	DEBUG_MODE = true
	
	GNLine = require("./GNLine") ---@type GN.WorldLine
	events.WORLD_RENDER:register(function (dt)
		for _, chain in ipairs(activeChains) do
			if chain.enabled and chain.initialized and chain.ref then
				if not chain.debugLines then
					initDebugLines(chain)
				end
				local dbg = chain.debugLines
				local refMat = chain.ref:partToWorldMatrix()
				local validRef = isValidMatrix(refMat)

				if validRef then
					local origin = refMat:apply()
					dbg.refAxes[1]:setA(origin):setB(origin + refMat:applyDir(vec(2, 0, 0)))
					dbg.refAxes[2]:setA(origin):setB(origin + refMat:applyDir(vec(0, 2, 0)))
					dbg.refAxes[3]:setA(origin):setB(origin + refMat:applyDir(vec(0, 0, 2)))
				end

				for i = 1, #chain.parts do
					local a = math.lerp(chain.renderPrev[i], chain.curr[i], dt)
					local b = math.lerp(chain.renderPrev[i + 1], chain.curr[i + 1], dt)

					local seg = dbg.segs[i]
					seg:setA(a):setB(b)
					if chain.lastClamped[i] then
						seg:setColor(1, 0.25, 0.1)
					else
						seg:setColor(0, 0.4, 1)
					end

					local restDir = chain.lastRestDirs[i]
					if restDir then
						local rayLen = math.min(0.25, chain.lengths[i] * 0.6)
						dbg.rests[i]:setA(a):setB(a + restDir * rayLen)
					end

					local vel = chain.lastVel[i]
					if vel then
						dbg.vels[i]:setA(b):setB(b + vel * 4)
					end

					local partMat = chain.parts[i]:partToWorldMatrix()
					if isValidMatrix(partMat) then
						dbg.parts[i]:setA(partMat:apply()):setB(a)
					end

					local limLines = dbg.limits[i]
					local lim = chain.limits[i]
					local accMat = chain.lastAccMats[i]
					if limLines and lim and accMat and validRef then
						local rayLen = math.min(0.25, chain.lengths[i] * 0.75)
						local minX, maxX = lim.minX or 0, lim.maxX or 0
						local minZ, maxZ = lim.minZ or 0, lim.maxZ or 0
						local corners = {
							{ minX, minZ },
							{ maxX, minZ },
							{ maxX, maxZ },
							{ minX, maxZ },
						}
						for k = 1, 4 do
							local c = corners[k]
							local dir = refMat:applyDir(accMat * chain.baseMats[i] * (matrices.mat3():rotate(c[1], 0, c[2]) * DOWN)):normalized()
							limLines[k]:setA(a):setB(a + dir * rayLen)
						end
					end
				end
			end
		end
	end)
end



---Gathers a bone chain from `root` following `name`, `name2`, `name3`, ...
---@param root ModelPart
---@return ModelPart[]
function GNRope.getModelChain(root)
	assert(root, "GNRope.getModelChain requires a root ModelPart")
	local chain = { root }
	local name = root:getName()
	local curr = root
	local digit = name:match("(%d+)$")
	local i = 2
	if digit then
		i = tonumber(digit) + 1
		name = name:sub(1,-#digit-1)
	end
	while true do
		local nextPart = curr[name .. i]
		if not nextPart then break end
		chain[#chain + 1] = nextPart
		curr = nextPart
		i = i + 1
	end
	return chain
end

---Creates and registers a new twist-free Verlet rope chain.
---If given a single ModelPart, automatically chains `name`, `name2`, `name3`, ...
---@param parts ModelPart|ModelPart[]
---@param cfg GNRope.Config?
---@return GNRope.Chain
function GNRope.new(parts, cfg)
	if type(parts) ~= "table" then
		parts = GNRope.getModelChain(parts)
	end
	cfg = cfg or {}
	local n = #parts
	assert(n >= 1, "GNRope.new requires at least one ModelPart")

	-- if the last part is just an empty group, use it as the tip
	if #parts[#parts]:getChildren() == 0 then
		n = n - 1
		local tipPart = parts[#parts]
		parts[#parts] = nil
		cfg.tipLength = (tipPart:getPivot()-parts[#parts]:getPivot()):length()
	end
	
	local root = parts[1]
	local parent = root:getParent()
	assert(parent, "GNRope.new: root ModelPart must have a parent")

	refCounter = refCounter + 1
	local ref = parent:newPart("GNRope_ref_" .. refCounter)
	ref:setPivot(root:getPivot())

	local lengths, boneAxes, restRots, restMats, baseMats, restDirs, stiffness = {}, {}, {}, {}, {}, {}, {}
	local customAxis = cfg.axis and cfg.axis:normalized() or nil
	local cfgStiff = cfg.stiffness

	for i = 1, n do
		local p = parts[i]
		local origRot = p:getRot()
		local rMat = matrices.mat3():rotate(origRot.x, origRot.y, origRot.z)
		restRots[i] = origRot:copy()
		restMats[i] = rMat

		local axis
		if customAxis then
			axis = customAxis
		elseif i < n then
			local delta = parts[i + 1]:getPivot() - p:getPivot()
			axis = delta:lengthSquared() > 1e-6 and delta:normalized() or DOWN
		elseif i > 1 then
			axis = boneAxes[i - 1]
		else
			axis = (rMat * DOWN).y > 0 and UP or DOWN
		end

		boneAxes[i] = axis
		baseMats[i] = rMat * shortestArcMat(DOWN, axis)
		restDirs[i] = (rMat * axis):normalized()
		lengths[i] = (i < n and (parts[i + 1]:getPivot() - p:getPivot()):length() or (cfg.tipLength or 8)) / 16
		stiffness[i] = type(cfgStiff) == "table" and (cfgStiff[i] or cfgStiff[#cfgStiff] or 0.16)
			or (type(cfgStiff) == "number" and cfgStiff or 0.2)
	end

	local cfgLimits = cfg.limits
	local limits
	if cfgLimits and (cfgLimits.minX ~= nil or cfgLimits.maxX ~= nil or cfgLimits.minZ ~= nil or cfgLimits.maxZ ~= nil) then
		limits = {}
		for i = 1, n do
			limits[i] = cfgLimits
		end
	elseif cfgLimits and #cfgLimits > 0 then
		limits = {}
		local lastLimit = cfgLimits[#cfgLimits]
		for i = 1, n do
			if cfgLimits[i] ~= nil then
				limits[i] = cfgLimits[i]
			else
				limits[i] = lastLimit
			end
		end
	else
		limits = cfgLimits or {}
	end

	local g = cfg.gravity
	local chain = setmetatable({
		ref = ref,
		parts = parts,
		lengths = lengths,
		boneAxes = boneAxes,
		restRots = restRots,
		restMats = restMats,
		baseMats = baseMats,
		restDirs = restDirs,
		stiffness = stiffness,
		limits = limits,
		drag = math.clamp(cfg.drag or 0.34, 0, 1),
		gravity = type(g) == "Vector3" and g:copy() or vec(0, -(type(g) == "number" and g or 14.0), 0),
		windScale = cfg.windScale or 1.0,
		flutter = cfg.flutter or 0.35,
		motionScale = cfg.motionScale or 0.1,
		flutterSeed = refCounter * 1.6180339887,
		flutterPhase = 0,
		flutterPhase2 = 0,
		teleportDist = cfg.teleportDist or 6.0,
		enabled = cfg.enabled ~= false,
		curr = {},
		prev = {},
		renderPrev = {},
		lastRz = {},
		initialized = false,
	}, Chain)

	activeChains[#activeChains + 1] = chain
	return chain
end

events.TICK:register(function()
	if not player:isLoaded() then return end
	for i = 1, #activeChains do
		activeChains[i]:step()
	end
end)

events.RENDER:register(function(delta, ctx)
	if ctx ~= "RENDER" and ctx ~= "FIRST_PERSON" then return end
	for i = 1, #activeChains do
		activeChains[i]:apply(delta)
	end
end)

return GNRope
