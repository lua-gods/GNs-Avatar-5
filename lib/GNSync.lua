--[[______   __
  / ____/ | / / Name: GN SYNC LIBRARY v2.0.0
 / / __/  |/ /  Desc: schema-backed + dirty-queued data syncer for Figura pings
/ /_/ / /|  / Author: GNanimates | https://gnon.top | @gn68s
\____/_/ |_/ License: Mozilla Public License Version 2.0 ]]

--────────────────────────-< DEPENDENCIES >-────────────────────────--

local Event = require("lib.GNEvent")

--────────────────────────-< CONFIG >-────────────────────────--

-- [DEFAULT : false] whether to read synced data instead of local data on the host.
local USE_SYNC_DATA_ON_HOST = false

-- [DEFAULT : 900] conservative byte budget per second (Figura limit: 1024 B/s).
local MAX_SIZE_PER_SEC = 900

-- [DEFAULT : 20] conservative ping call budget per second (Figura limit: 100 calls/s).
local MAX_CALLS_PER_SEC = 20

-- [DEFAULT : 0.05] global minimum delay in seconds between any two sync pings.
local GLOBAL_THROTTLE = 0.05

-- [DEFAULT : 1.0] interval in seconds between passive late-joiner heartbeat pings.
local PASSIVE_INTERVAL = 1.0

-- [DEFAULT : 16] estimated byte overhead per ping call.
local PING_OVERHEAD = 16

-- [DEFAULT : "GNSync"] ConfigAPI file name used for persistent keys.
local CONFIG_NAME = avatar:getName() .. "GNSync"

--────────────────────────-< END OF CONFIG >-────────────────────────--

local IS_HOST = host:isHost()
USE_SYNC_DATA_ON_HOST = USE_SYNC_DATA_ON_HOST and IS_HOST

local RESERVED_KEYS = {
	changes = true,
	define = true,
}

---@class GNSync.Definition
---@field id integer
---@field name string
---@field default any
---@field persistent boolean

---@class GNSync.V2
---@field changes table<any, GN.Event>
---@field define fun(name: string, default: any?, persistent: boolean?): GN.Event
---@field [string] any
local syncInterface = {} --- proxy table interface

---@type table<any, GN.Event>
local eventInterface = {} --- proxy table interface for events

local definitions = {} ---@type table<string, GNSync.Definition>
local definedNames = {} ---@type string[]
local idToName = {} ---@type table<integer, string>
local realData = {} ---@type table<string, any>
local syncData = {} ---@type table<string, any>
local syncEvents = {} ---@type table<string, GN.Event>
local pendingSets = {} ---@type table<integer, any>
local pendingClears = {} ---@type table<integer, boolean>

local dirtySets = {} ---@type table<string, boolean>
local dirtyClears = {} ---@type table<string, boolean>

---Loads a persistent key from ConfigAPI without clobbering the active config name.
---@param key string
---@return any
local function loadPersistent(key)
	local prev = config:getName()
	config:setName(CONFIG_NAME)
	local value = config:load(key)
	config:setName(prev)
	return value
end

---Saves a persistent key to ConfigAPI without clobbering the active config name.
---@param key string
---@param value any
local function savePersistent(key, value)
	local prev = config:getName()
	config:setName(CONFIG_NAME)
	config:save(key, value)
	config:setName(prev)
end

---@param name string
---@return GN.Event
local function getOrCreateEvent(name)
	local ev = syncEvents[name]
	if not ev then
		ev = Event.new()
		syncEvents[name] = ev
	end
	return ev
end

---@param name string
---@return integer|string
local function toWireKey(name)
	local def = definitions[name]
	return def and def.id or name
end

---@param wireKey integer|string
---@return string
local function fromWireKey(wireKey)
	if type(wireKey) == "number" then
		return idToName[wireKey] or tostring(wireKey)
	end
	return tostring(wireKey)
end

---Conservative byte size estimator for Figura's native ping serialization.
---@param value any
---@param seen table?
---@return integer
local function estimateSize(value, seen)
	local t = type(value)
	if t == "nil" then
		return 1
	elseif t == "boolean" then
		return 2
	elseif t == "number" then
		return 9
	elseif t == "string" then
		return 3 + #value
	elseif t == "Vector2" then
		return 17
	elseif t == "Vector3" then
		return 25
	elseif t == "Vector4" then
		return 33
	elseif t == "table" then
		seen = seen or {}
		if seen[value] then return 4 end
		seen[value] = true
		local total = 4
		for k, v in pairs(value) do
			total = total + estimateSize(k, seen) + estimateSize(v, seen)
		end
		return total
	end
	return 16
end

---Deterministic 15-bit positive integer hash for a key name (fits in a 2-byte short).
---@param name string
---@return integer
local function hashName(name)
	local h = 5381
	for i = 1, #name do
		h = (h * 33 + string.byte(name, i)) % 2147483647
	end
	return (h % 32767) + 1
end

---Defines a synced key with an optional default value and persistence flag.
---Uses a deterministic hash ID derived from the key name, so definition order does not need to match.
---@param name string
---@param default any?
---@param persistent boolean?
---@return GN.Event
local function define(name, default, persistent)
	name = tostring(name)
	assert(not RESERVED_KEYS[name], "Cannot define reserved GNSync key: " .. name)
	assert(not definitions[name], "GNSync key already defined: " .. name)

	local id = hashName(name)
	assert(not idToName[id], "GNSync key hash collision between '" .. name .. "' and '" .. tostring(idToName[id]) .. "'")
	idToName[id] = name
	definedNames[#definedNames + 1] = name

	local def = {
		id = id,
		name = name,
		default = default,
		persistent = not not persistent,
	}
	definitions[name] = def

	local initial = default
	if def.persistent and IS_HOST then
		local saved = loadPersistent(name)
		if saved ~= nil then
			initial = saved
		end
	end

	local synced = default
	if pendingSets[id] ~= nil then
		synced = pendingSets[id]
		pendingSets[id] = nil
	elseif pendingClears[id] then
		synced = nil
		pendingClears[id] = nil
	end

	syncData[name] = synced
	realData[name] = initial

	if IS_HOST and initial ~= default then
		if initial == nil then
			dirtyClears[name] = true
		else
			dirtySets[name] = true
		end
	end

	return getOrCreateEvent(name)
end

--────────────────────────-< PING RECEIVER >-────────────────────────--

function pings.gnsync(sets, clears)
	if sets then
		for wireKey, value in pairs(sets) do
			if type(wireKey) == "number" and not idToName[wireKey] then
				pendingSets[wireKey] = value
				pendingClears[wireKey] = nil
			else
				local name = fromWireKey(wireKey)
				if syncData[name] ~= value then
					syncData[name] = value
					if USE_SYNC_DATA_ON_HOST or not IS_HOST then
						getOrCreateEvent(name):invoke(value)
					end
				end
			end
		end
	end

	if clears then
		for i = 1, #clears do
			local wireKey = clears[i]
			if type(wireKey) == "number" and not idToName[wireKey] then
				pendingClears[wireKey] = true
				pendingSets[wireKey] = nil
			else
				local name = fromWireKey(wireKey)
				if syncData[name] ~= nil then
					syncData[name] = nil
					if USE_SYNC_DATA_ON_HOST or not IS_HOST then
						getOrCreateEvent(name):invoke(nil)
					end
				end
			end
		end
	end
end

--────────────────────────-< PROXY INTERFACES >-────────────────────────--

setmetatable(eventInterface, {
	__index = function(_, key)
		return getOrCreateEvent(tostring(key))
	end,
	__newindex = function()
		error("Cannot assign directly to Sync.changes", 2)
	end,
})

setmetatable(syncInterface, {
	__index = function(_, key)
		if key == "changes" then
			return eventInterface
		elseif key == "define" then
			return define
		end
		local name = tostring(key)
		if USE_SYNC_DATA_ON_HOST or not IS_HOST then
			return syncData[name]
		end
		return realData[name]
	end,
	__newindex = function(_, key, value)
		local name = tostring(key)
		assert(not RESERVED_KEYS[name], "Cannot overwrite reserved GNSync key: " .. name)

		if realData[name] == value then return end
		realData[name] = value

		if IS_HOST then
			local def = definitions[name]
			if def and def.persistent then
				savePersistent(name, value)
			end

			if value == nil then
				dirtyClears[name] = true
				dirtySets[name] = nil
			else
				dirtySets[name] = true
				dirtyClears[name] = nil
			end

			if not USE_SYNC_DATA_ON_HOST then
				getOrCreateEvent(name):invoke(value)
			end
		end
	end,
})

if not IS_HOST then return syncInterface end

--────────────────────────-< HOST SCHEDULER >-────────────────────────--

local availableSize = MAX_SIZE_PER_SEC
local availableCalls = MAX_CALLS_PER_SEC
local throttleTimer = 0
local passiveTimer = PASSIVE_INTERVAL
local totalSentBytes = 0
local totalSentPings = 0
local lastPingTime = 0
local lastPingSize = 0

-- Passive cursor: first sweeps defined IDs (1..#definedNames), then any dynamic keys in realData.
local passiveDefIndex = 0
local passiveDynKey = nil
local debugHook

---@param sets table?
---@param clears table?
---@param usedSize integer
---@param kind string?
local function dispatch(sets, clears, usedSize, kind)
	availableSize = math.max(0, availableSize - usedSize)
	availableCalls = math.max(0, availableCalls - 1)
	throttleTimer = GLOBAL_THROTTLE
	passiveTimer = PASSIVE_INTERVAL
	totalSentBytes = totalSentBytes + usedSize
	totalSentPings = totalSentPings + 1
	lastPingTime = client:getSystemTime()
	lastPingSize = usedSize
	if debugHook and debugHook.onPing then
		debugHook.onPing(sets, clears, usedSize, kind or "dirty")
	end
	pings.gnsync(sets, clears)
end

---Flushes dirty sets and clears with priority over passive heartbeat.
---@return boolean sent
local function flushDirty()
	if next(dirtySets) == nil and next(dirtyClears) == nil then
		return false
	end

	local sets, clears
	local usedSize = PING_OVERHEAD
	local count = 0
	local sentSetKeys = {}
	local sentClearKeys = {}

	for name in pairs(dirtySets) do
		local wireKey = toWireKey(name)
		local value = realData[name]
		local entrySize = estimateSize(wireKey) + estimateSize(value)
		if usedSize + entrySize <= availableSize or (count == 0 and availableSize >= MAX_SIZE_PER_SEC) then
			sets = sets or {}
			sets[wireKey] = value
			usedSize = usedSize + entrySize
			count = count + 1
			sentSetKeys[count] = name
		else
			break
		end
	end

	local clearCount = 0
	for name in pairs(dirtyClears) do
		local wireKey = toWireKey(name)
		local entrySize = estimateSize(wireKey)
		if usedSize + entrySize <= availableSize or (count == 0 and clearCount == 0 and availableSize >= MAX_SIZE_PER_SEC) then
			clears = clears or {}
			clearCount = clearCount + 1
			clears[clearCount] = wireKey
			usedSize = usedSize + entrySize
			sentClearKeys[clearCount] = name
		else
			break
		end
	end

	if count == 0 and clearCount == 0 then
		return false
	end

	for i = 1, count do
		dirtySets[sentSetKeys[i]] = nil
	end
	for i = 1, clearCount do
		dirtyClears[sentClearKeys[i]] = nil
	end

	dispatch(sets, clears, usedSize, "dirty")
	return true
end

---Collects non-default state for late joiners in a single bounded ping.
local function flushPassive()
	local sets, clears
	local usedSize = PING_OVERHEAD
	local hasAny = false

	-- 1. Sweep defined keys (including non-nil defaults cleared to nil)
	local defCount = #definedNames
	if defCount > 0 then
		local checked = 0
		while checked < defCount do
			passiveDefIndex = (passiveDefIndex % defCount) + 1
			checked = checked + 1
			local name = definedNames[passiveDefIndex]
			local def = definitions[name]
			local value = realData[name]
			if value ~= def.default then
				local wireKey = def.id
				if value == nil then
					local entrySize = estimateSize(wireKey)
					if usedSize + entrySize > availableSize then
						passiveDefIndex = passiveDefIndex - 1
						break
					end
					clears = clears or {}
					clears[#clears + 1] = wireKey
					usedSize = usedSize + entrySize
					hasAny = true
				else
					local entrySize = estimateSize(wireKey) + estimateSize(value)
					if usedSize + entrySize > availableSize then
						passiveDefIndex = passiveDefIndex - 1
						break
					end
					sets = sets or {}
					sets[wireKey] = value
					usedSize = usedSize + entrySize
					hasAny = true
				end
			end
		end
	end

	-- 2. Sweep any dynamic (non-defined) keys currently in realData
	local startDynKey = passiveDynKey
	while true do
		local nextKey, value = next(realData, passiveDynKey)
		if nextKey == nil then
			passiveDynKey = nil
			break
		end
		if not definitions[nextKey] then
			local entrySize = estimateSize(nextKey) + estimateSize(value)
			if usedSize + entrySize > availableSize then
				break
			end
			sets = sets or {}
			sets[nextKey] = value
			usedSize = usedSize + entrySize
			hasAny = true
		end
		passiveDynKey = nextKey
		if passiveDynKey == startDynKey then break end
	end

	if hasAny then
		dispatch(sets, clears, usedSize, "passive")
	end
end

debugHook = {
	definitions = definitions,
	definedNames = definedNames,
	idToName = idToName,
	realData = realData,
	syncData = syncData,
	dirtySets = dirtySets,
	dirtyClears = dirtyClears,
	estimateSize = estimateSize,
	toWireKey = toWireKey,
	fromWireKey = fromWireKey,
	pingOverhead = PING_OVERHEAD,
	onPing = nil,
	getStats = function()
		return {
			availSize = availableSize,
			maxSize = MAX_SIZE_PER_SEC,
			availCalls = availableCalls,
			maxCalls = MAX_CALLS_PER_SEC,
			throttle = throttleTimer,
			maxThrottle = GLOBAL_THROTTLE,
			passive = passiveTimer,
			maxPassive = PASSIVE_INTERVAL,
			sentBytes = totalSentBytes,
			sentPings = totalSentPings,
			lastPingTime = lastPingTime,
			lastPingSize = lastPingSize,
			useSyncOnHost = USE_SYNC_DATA_ON_HOST,
		}
	end,
	setUseSyncOnHost = function(state)
		local nextState = not not state
		if USE_SYNC_DATA_ON_HOST == nextState then return end
		USE_SYNC_DATA_ON_HOST = nextState
		local seen = {}
		for k in pairs(definitions) do seen[k] = true end
		for k in pairs(realData) do seen[k] = true end
		for k in pairs(syncData) do seen[k] = true end
		for k in pairs(seen) do
			if realData[k] ~= syncData[k] then
				getOrCreateEvent(k):invoke(nextState and syncData[k] or realData[k])
			end
		end
	end,
	markDirty = function(target)
		local function queueOne(k)
			if realData[k] == nil then
				dirtyClears[k] = true
				dirtySets[k] = nil
			else
				dirtySets[k] = true
				dirtyClears[k] = nil
			end
		end
		if target ~= nil then
			queueOne(tostring(target))
			return
		end
		for _, k in ipairs(definedNames) do
			if realData[k] ~= definitions[k].default then
				queueOne(k)
			end
		end
		for k in pairs(realData) do
			if not definitions[k] then
				queueOne(k)
			end
		end
	end,
}
getmetatable(syncInterface)._debug = debugHook

local lastTime = client:getSystemTime()
events.WORLD_RENDER:register(function()
	local time = client:getSystemTime()
	local delta = math.min((time - lastTime) / 1000, 1)
	lastTime = time

	availableSize = math.min(availableSize + delta * MAX_SIZE_PER_SEC, MAX_SIZE_PER_SEC)
	availableCalls = math.min(availableCalls + delta * MAX_CALLS_PER_SEC, MAX_CALLS_PER_SEC)
	throttleTimer = math.max(0, throttleTimer - delta)
	passiveTimer = passiveTimer - delta

	if throttleTimer > 0 or availableCalls < 1 then return end

	if flushDirty() then return end

	if passiveTimer <= 0 then
		passiveTimer = PASSIVE_INTERVAL
		flushPassive()
	end
end)

return syncInterface
