-- ᓚᘏᗢ
local CONFIG = {
    -- Sets if you have to sneak to pat others.
    sneak_to_pat = true,
    require_empty_hands = true,
    -- How far away you can pat someone.
    range = 5,
    -- whitelists for player and skulls.
    -- can be a list of names/uuids, or true/false.
    -- is_blacklist inverts the behavior.
    whitelists = {
        -- player = {
        --     avatar:getUUID(),
        --     "Some Username",
        --     "Some Other Username",
        --     "Some UUID"
        -- },
        player = true,
        skull = true,
        is_blacklist = false
    }
}

local Event = {}
Event.__index = Event
local TerminableBoolEvent = setmetatable({}, Event)
TerminableBoolEvent.__index = Event

function Event:register(callback, id)
    self[#self+1] = {id=id or callback, invoke=callback}
end

function Event:remove(id)
    for i = #self, 1, -1 do
        if self[i].id == id or self[i].invoke == id then
            table.remove(self, i)
        end
    end
end

function Event:getRegisteredCount(id)
	if not id then return #self end
    local count = 0
    for i = 1, #self do
        if self[i].id == id then count = count + 1 end
    end
	return count
end

function Event:clear()
    for i = #self, 1, -1 do
        self[i] = nil
    end
end

---@package
function Event:__call(...)
    local ok, err = pcall(function (...)
        for index, value in ipairs(self) do
            value.invoke(...)
        end
    end, ...)
    if not ok then 
        if host:isHost() then
            print("[CompatPat] Error while running event!\n", err)
        end
    end
end

---@package
---@diagnostic disable-next-line: duplicate-set-field
function TerminableBoolEvent:__call(...)
    local ok, err = pcall(function (...)
        for index, value in ipairs(self) do
            local result = value.invoke(...)
            if result == false then
                return false
            end
        end
    end, ...)
    if ok then 
        if err ~= nil then return err end
        return true
    end
    if host:isHost() then
        print("[CompatPat] Error while running event!\n", err)
    end
    return false
end

---@package
---@return Event
function Event.new(terminatable)
    return setmetatable({}, terminatable and TerminableBoolEvent or Event)
end

-- rich intellisense for events.
-- if there's a better way to do this that doesnt rely on an `if false`,
-- please let me know.
if false then
    ---@alias ComPatPat.FailReason
    ---| "TARGET_MISMATCH"
    ---| "FAILED_WHITELIST"
    ---| "ENTITY_NOT_LOADED"
    ---| "EVENT_RETURNED_FALSE"
    ---| "RATELIMIT_EXCEEDED"
    
    ---@alias ComPatPat.Pattable Player | Entity | BlockState

    ---@class ComPatPat.Events.CancellableSkullEvent : Event
    local CancellableSkullEvent = {}
    ---@param func fun(patter: Player, pos: Vector3): boolean?
    ---@param name any?
    function CancellableSkullEvent:register(func, name)end

    ---@class ComPatPat.Events.SkullEvent : Event
    local SkullEvent = {}
    ---@param func fun(patter: Player?, uuid: string, pos: Vector3)
    ---@param name any?
    function SkullEvent:register(func, name)end

    ---@class ComPatPat.Events.CancellablePlayerEvent : Event
    local CancellablePlayerEvent = {}
    ---@param func fun(patter: Player): boolean?
    ---@param name any?
    function CancellablePlayerEvent:register(func, name)end

    ---@class ComPatPat.Events.PlayerEvent : Event
    local PlayerEvent = {}
    ---@param func fun(patter: Player?, uuid: string)
    ---@param name any?
    function PlayerEvent:register(func, name)end

    ---@class ComPatPat.Events.PatMobEvent : Event
    local PatMobEvent = {}
    ---@param func fun(entity: Entity): boolean?
    ---@param name any?
    function PatMobEvent:register(func, name)end

    ---@class ComPatPat.Events.PatOtherEvent : Event
    local PatOtherEvent = {}
    ---@param func fun(target: ComPatPat.Pattable)
    ---@param name any?
    function PatOtherEvent:register(func, name)end

    ---@class ComPatPat.Events.FailedEvent : Event
    local FailedPatEvent = {}
    ---@param func fun(patter: string, code: ComPatPat.FailReason, reason: string)
    ---@param name any?
    function FailedPatEvent:register(func, name)end
end

---@diagnostic disable: assign-type-mismatch
---@type ComPatPat.Events
local _event_storage = {
    ON_SKULL_START_PAT = Event.new(true),
    ON_SKULL_PAT = Event.new(true),
    ON_SKULL_STOP_PAT = Event.new(),
    ON_PLAYER_START_PAT = Event.new(true),
    ON_PLAYER_PAT = Event.new(true),
    ON_PLAYER_STOP_PAT = Event.new(),
    PAT_MOB = Event.new(true),
    PAT_OTHER = Event.new(),
    INVALID_INCOMING_PAT = Event.new()
}
---@diagnostic enable: assign-type-mismatch

---@class ComPatPat.Events
---@field ON_SKULL_START_PAT ComPatPat.Events.CancellableSkullEvent
---@field ON_SKULL_PAT ComPatPat.Events.CancellableSkullEvent
---@field ON_SKULL_STOP_PAT ComPatPat.Events.SkullEvent
---@field ON_PLAYER_START_PAT ComPatPat.Events.CancellablePlayerEvent
---@field ON_PLAYER_PAT ComPatPat.Events.CancellablePlayerEvent
---@field ON_PLAYER_STOP_PAT ComPatPat.Events.PlayerEvent
---@field PAT_MOB ComPatPat.Events.PatMobEvent
---@field PAT_OTHER ComPatPat.Events.PatOtherEvent
---@field INVALID_INCOMING_PAT ComPatPat.Events.FailedEvent
local _events = setmetatable({}, {
    __index = function (tbl, key)
        return _event_storage[key] or error("Unknown event " .. key .. "!")
    end,
    __newindex = function (tbl, key, value)
        local event = tbl[key]
        if not event then error("Unknown event " .. key .. "!") end
        return event:register(value)
    end,
    __pairs = function (tbl)
        return pairs(_event_storage)
    end
})

local ComPatPat = {
    config = CONFIG,
    events = _events,
    enums = {
        fail_reasons = {
            TARGET_MISMATCH = "Sender target does not match. This will happen if the sender uses an insecure patpat implementation.",
            FAILED_WHITELIST = "Sender is not whitelisted.",
            ENTITY_NOT_LOADED = "Sender is not loaded.",
            EVENT_RETURNED_FALSE = "The events returned false.",
            RATELIMIT_EXCEEDED = "Sender tried to pat, but they already patted you this tick."
        }
    },
    store = {},
    current_patters = {skull = {}, player = {}},
    cooldown = 5,
}

local client_uuid = client.getViewer():getUUID()
local self_uuid = avatar:getUUID()
local get_time = world.getTime

local function deepget(tbl, ...)
    local path = {...}
    local current = type(tbl) == "table" and tbl or {}
    local ok, res = pcall(function ()
        repeat
            current = current[table.remove(path, 1)]
        until (#path == 0) or (current == nil)
        return current
    end)
    if ok then return current end
    return nil
end

--- Written by Bitslayn, from #code-snippets
---Calls a scrict [pcall](command:extension.lua.doc?["en-us/52/manual.html/pdf-pcall"]) on the function. Protects against stack overflow errors.
---@param f function
---@param ... any
---@return boolean success
---@return any result
---@return any ...
local function strict_pcall(f, ...)
    local var = { ... }
    local out

    local vec = vectors.vec2()
    local ok, res = pcall(vec.applyFunc, vec, function(_, i)
        ---@diagnostic disable-next-line: missing-return-value, missing-return
        if i > 1 then return end; out = { f(table.unpack(var)) }
    end)

    if ok then
        return ok, table.unpack(out)
    else
        return ok, res
    end
end

local function get_variables(uuid)
    local ok, worldvars = strict_pcall(world.avatarVars)
    if ok then return worldvars[uuid] or {} end
end

local linepattern = "(........)(....)(....)(....)(............)"
local uuid_compression = {
    compress = function (uuid)
        return uuid:gsub("%-",""):gsub("(..)", function(a) return string.char(tonumber(a, 16)) end)
    end,
    uncompress = function (uuid_compr)
        -- 8, 4, 4, 4, 12
        return (uuid_compr:gsub("(.)", function (char)
            return string.format("%.2x", string.byte(char))
        end):gsub(linepattern, "%1-%2-%3-%4-%5"))
    end
}

function pings.ComPatPat(uuid, y, z)
    if not player:isLoaded() then return false end
    if type(uuid) == "number" then
        -- host pats are handled in the tick function, so this shouldn't run for host
        if host:isHost() then return end
        local pos = vec(uuid,y,z)
        local block = world.getBlockState(pos)
        ComPatPat:try_pat_skull(block)
    else
        local actual_uuid = uuid_compression.uncompress(uuid)
        local entity = world.getEntity(actual_uuid)
        if entity then
            if entity:isPlayer() then
                -- ditto
                if host:isHost() then return end
                --[[@cast entity Player]]
                ComPatPat:try_pat_player(entity)
            else
                if not host:isHost() then
                    ComPatPat.events.PAT_MOB(entity)
                end
            end
        end
    end
end

--- rawtype(), from auria in code-snippets
---@overload fun(value: any): string
local function rawtype(value)
   local success, err = pcall(rawget, value, "")
   return success and "table" or err:match('table expected, got (%w*)')
end

local patcubed_adapter = {}

patcubed_adapter.store = {
    protocol = 1,
    session_id = client.intUUIDToString(client.generateUUID()),
    ["X-ComPatPat-adapter"] = true,
    validate = function ()
        return deepget(player:getVariable(), "PatCubed", "session_id") == patcubed_adapter.store.session_id
    end,
    acceptor = function()end
}

function patcubed_adapter.store.prompter(uuid)
    if uuid then
        local vars = get_variables(uuid)
        local acceptor = deepget(vars, "PatCubed", "acceptor")
        strict_pcall(acceptor, {
            validate = patcubed_adapter.store.validate,
            skull = function (time, x, y, z)
                ComPatPat:receive_skull_pat(uuid, x, y, z, time)
            end,
            player = function (time)
                ComPatPat:receive_player_pat(uuid, time)
            end
        })
    else
        for key, value in pairs(world.getPlayers()) do
            patcubed_adapter.store.prompter(key)
        end
    end
end

function patcubed_adapter:prompt(uuid)
    local vars = get_variables(uuid)
    local patcubed = deepget(vars, "PatCubed", "prompter")
    local values = {}
    self.store.acceptor = function (tbl)
        local validate = rawget(tbl, "validate")
        if rawtype(validate) ~= "function" then
            validate = deepget(vars, "PatCubed", "validate")
            if rawtype(validate) ~= "function" then
                return
            end
        end
        local ok, valid = strict_pcall(validate)
        if ok and valid then
            if rawtype(rawget(tbl, "player")) == "function" then
                values.player = rawget(tbl,"player")
            end
            if rawtype(rawget(tbl, "skull")) == "function" then
                values.skull = rawget(tbl,"skull")
            end
        end
    end
    strict_pcall(patcubed, self_uuid)
    self.store.acceptor = function()end
    return values
end

function patcubed_adapter:player(uuid)
    local funcs = self:prompt(uuid)
    if not funcs.player then return false end
    local ok, err = strict_pcall(funcs.player, ComPatPat.cooldown * 2)
    if ok then
        if err ~= false then ComPatPat.events.PAT_OTHER(world.getEntity(uuid)) end
        return err ~= false
    else
        if host:isHost() or client_uuid == uuid then
            print("[ComPatPat/PatCubedAdapter] Error when patting\n", err)
        end
        return false
    end
end

function patcubed_adapter:skull(uuid, block)
    local funcs = self:prompt(uuid)
    if not funcs.skull then return false end
    local pos = block:getPos()
    local ok, err = strict_pcall(funcs.skull, ComPatPat.cooldown * 2, pos.x, pos.y, pos.z)
    if ok then
        if err ~= false then ComPatPat.events.PAT_OTHER(block) end
        return err ~= false
    else
        if host:isHost() or client_uuid == uuid then
            print("[ComPatPat/PatCubedAdapter] Error when patting\n", err)
        end
        return false
    end
end

avatar:store("PatCubed", patcubed_adapter.store)

---@param plr Player The player to try patting
---@return boolean success
function ComPatPat:try_pat_player(plr)
    local uuid = plr:getUUID()
    local vars = get_variables(uuid)
    local func = deepget(vars, "patpat", "player")
    if not func then 
        if vars.PatCubed then
            return patcubed_adapter:player(uuid)
        end
        return false
    end
    ComPatPat.store.target = uuid
    local ok, res = strict_pcall(func, self_uuid, ComPatPat.cooldown * 2)
    ComPatPat.store.target = nil
    if not ok then
        if host:isHost() or client_uuid == uuid then
            print(("[ComPatPat] Player %q errored while patting:\n§c%s"):format(plr:getName(), res))
        end
        return false
    end
    if res then
        ComPatPat.events.PAT_OTHER(plr)
    end
    return res
end

---@param mob Entity The mob to try patting
---@return boolean success
function ComPatPat:try_pat_mob(mob)
    local ok = ComPatPat.events.PAT_MOB(mob)
    if ok then
        ComPatPat.events.PAT_OTHER(mob)
    end
    return ok
end

local block_ids = {
    ["minecraft:player_head"] = true,
    ["minecraft:player_wall_head"] = true
}

---@param blk BlockState The skull to try patting
---@return boolean success
function ComPatPat:try_pat_skull(blk)
    if not block_ids[blk:getID()] then return false end

    local intUUID = deepget(blk:getEntityData(), "SkullOwner", "Id")
    if not intUUID then return false end

    local uuid = client.intUUIDToString(table.unpack(intUUID))
    local vars = get_variables(uuid)
    local func = deepget(vars, "patpat", "skull")
    if not func then 
        if vars.PatCubed then
            return patcubed_adapter:skull(uuid, blk)
        end
        return false
    end
    local pos = blk:getPos()
    ComPatPat.store.target = uuid
    local ok, res = strict_pcall(func, self_uuid, pos.x, pos.y, pos.z, ComPatPat.cooldown * 2)
    ComPatPat.store.target = nil
    if not ok then
        if host:isHost() or client_uuid == uuid then
            print(("[ComPatPat] Errored while patting skull at %d %d %d\n§c%s"):format(pos.x, pos.y, pos.z, res))
        end
        return false
    end
    if res then
        ComPatPat.events.PAT_OTHER(blk)
    end
    return res
end

function ComPatPat:is_patting(uuid)
    local vars = get_variables(uuid)
    return deepget(vars, "patpat", "target") == self_uuid
end

local function get_actual_caller()
    ---@diagnostic disable-next-line: undefined-field, undefined-global
    return (avatar.getCaller and avatar:getCaller()) or (silly and silly.backports:getCaller())
end

---@param list string
---@param entity Player
local function check_whitelist(list, entity)
    list = ComPatPat.config.whitelists[list]
    local uuid = entity:getUUID()
    local name = entity:getName()
    if type(list) == "boolean" then return list end
    local is_on_list = false
    for index, value in ipairs(list) do
        if value == uuid or value == name then 
            is_on_list = true 
            break 
        end
    end
    if ComPatPat.config.whitelists.is_blacklist then 
        return not is_on_list 
    end
    return is_on_list
end

events.TICK:register(function ()
    local patters = ComPatPat.current_patters.player
    local to_remove = {}
    local now = get_time()
    for key, value in pairs(patters) do
        if value.expires <= now then 
            to_remove[#to_remove+1] = key 
        end
    end
    for index, value in ipairs(to_remove) do
        patters[value] = nil
        ComPatPat.events.ON_PLAYER_STOP_PAT(world.getEntity(value), value)
    end
end, "CPP.TickPatCounters")

function ComPatPat:receive_player_pat(uuid, time)
    local patter = world.getEntity(uuid)--[[@as Player?]]
    if not patter then
        ComPatPat.events.INVALID_INCOMING_PAT(uuid, "ENTITY_NOT_LOADED", ComPatPat.enums.fail_reasons.ENTITY_NOT_LOADED)
        return false 
    end
    if not check_whitelist("player", patter) then 
        ComPatPat.events.INVALID_INCOMING_PAT(uuid, "FAILED_WHITELIST", ComPatPat.enums.fail_reasons.FAILED_WHITELIST)
        return false 
    end
    local disallowed = false
    if not ComPatPat.current_patters.player[uuid] then
        disallowed = not ComPatPat.events.ON_PLAYER_START_PAT(patter)
    else
        if ComPatPat.current_patters.player[uuid].started == get_time() then
            ComPatPat.events.INVALID_INCOMING_PAT(uuid, "RATELIMIT_EXCEEDED", ComPatPat.enums.fail_reasons.RATELIMIT_EXCEEDED)
            return false -- superpat-b-gone
        end
    end
    local allowed = (not disallowed) and ComPatPat.events.ON_PLAYER_PAT(patter)
    if allowed then
        ComPatPat.current_patters.player[uuid] = {started=get_time(), expires=get_time(time)}
    else
        ComPatPat.events.INVALID_INCOMING_PAT(uuid, "EVENT_RETURNED_FALSE", ComPatPat.enums.fail_reasons.EVENT_RETURNED_FALSE)
    end
    return allowed
end

function ComPatPat.store.player(uuid, time)
    if not player:isLoaded() then return false end
    time = math.min(20, time or 3)
    if not ComPatPat:is_patting(uuid) then
        ComPatPat.events.INVALID_INCOMING_PAT(get_actual_caller() or uuid, "TARGET_MISMATCH", ComPatPat.enums.fail_reasons.TARGET_MISMATCH)
        return false
    end
    return ComPatPat:receive_player_pat(uuid, time)
end

local last_processed_skull_render = get_time()
events.SKULL_RENDER:register(function (delta, block, item, entity, ctx)
    local now = get_time()
    if now > last_processed_skull_render then
        local patters = ComPatPat.current_patters.skull
        for i = 1, math.min(20, now-last_processed_skull_render), 1 do
            local to_remove = {}
            for key, value in pairs(patters) do
                if value.expires <= now then 
                    to_remove[#to_remove+1] = key 
                end
            end
            for index, value in ipairs(to_remove) do
                patters[value] = nil
                local uuid, x, y, z = value:match("(.-):{([0-9%-]+), ([0-9%-]+), ([0-9%-]+)}")
                local pos = vec(tonumber(x), tonumber(y), tonumber(z))
                ComPatPat.events.ON_SKULL_STOP_PAT(world.getEntity(uuid), uuid, pos)
            end
        end
        last_processed_skull_render = now
    end
end, "ComPatPat.SkullTick")

function ComPatPat:receive_skull_pat(uuid, x, y, z, time)
    local patter = world.getEntity(uuid)--[[@as Player?]]
    if not patter then
        ComPatPat.events.INVALID_INCOMING_PAT(uuid, ComPatPat.enums.fail_reasons.ENTITY_NOT_LOADED)
        return false 
    end
    if not check_whitelist("skull", patter) then 
        ComPatPat.events.INVALID_INCOMING_PAT(uuid, ComPatPat.enums.fail_reasons.FAILED_WHITELIST)
        return false 
    end
    local pos = vec(x,y,z)
    local state = world.getBlockState(pos)
    if not block_ids[state:getID()] then return false end
    do
        local intuuid = deepget(state:getEntityData(), "SkullOwner", "Id")
        if (not intuuid) or (client.intUUIDToString(table.unpack(intuuid)) ~= self_uuid) then return false end
    end
    
    local disallowed = false
    local key = uuid .. ":" .. pos:toString()
    if not ComPatPat.current_patters.skull[key] then
        disallowed = not ComPatPat.events.ON_SKULL_START_PAT(patter, pos)
    else
        if ComPatPat.current_patters.skull[key].started == get_time() then 
            ComPatPat.events.INVALID_INCOMING_PAT(uuid, "RATELIMIT_EXCEEDED", ComPatPat.enums.fail_reasons.RATELIMIT_EXCEEDED)
            return false -- prevent superpats
        end
    end
    local allowed = (not disallowed) and ComPatPat.events.ON_SKULL_PAT(patter, pos)
    if allowed then
        ComPatPat.current_patters.skull[key] = {started=get_time(), expires=get_time(time)}
    else
        ComPatPat.events.INVALID_INCOMING_PAT(uuid, "EVENT_RETURNED_FALSE", ComPatPat.enums.fail_reasons.EVENT_RETURNED_FALSE)
    end
    return allowed 
end

function ComPatPat.store.skull(uuid, x, y, z, time)
    if not player:isLoaded() then return false end
    time = math.min(20, time or 3)
    if not ComPatPat:is_patting(uuid) then
        ComPatPat.events.INVALID_INCOMING_PAT(get_actual_caller() or uuid, ComPatPat.enums.fail_reasons.TARGET_MISMATCH)
        return false
    end
    return ComPatPat:receive_skull_pat(uuid, x, y, z, time)
end

avatar:store("patpat", ComPatPat.store)
ComPatPat.events.PAT_MOB:register(function (entity)
    if entity:isLiving() then
        local bbox = entity:getBoundingBox() + .5
        local pos = entity:getPos()
        local x = (math.random()-0.5) * bbox.x
        local y = math.random() * bbox.y
        local z = (math.random()-0.5) * bbox.z
        particles:newParticle("minecraft:heart", pos + vec(x,y,z))
        local namespace, id = entity:getType():match("(.-):(.+)")
        sounds[("%s:entity.%s.ambient"):format(namespace,id)]:pos(entity:getPos()):play()
        return true
    end
    return false
end)

ComPatPat.events.PAT_OTHER:register(function (target)
    host:swingArm()
end)

ComPatPat.events.ON_PLAYER_PAT:register(function (patter)
    local bbox = player:getBoundingBox() + .5
    local pos = player:getPos()
    local x = (math.random()-0.5) * bbox.x
    local y = math.random() * bbox.y
    local z = (math.random()-0.5) * bbox.z
    particles:newParticle("minecraft:heart", pos + vec(x,y,z))
    return true
end)

if host:isHost() then
    local use = keybinds:fromVanilla("key.use")
    local cooldown = 0
    local ls = vec(0,0,0).lengthSquared

    ---@overload fun(): "SKULL", BlockState
    ---@overload fun(): "PLAYER", Player
    ---@overload fun(): "MOB", Entity
    ---@overload fun(): nil
    local function get_target()
        local startpos = client.getCameraPos()
        local endpos = startpos + client.getCameraDir()*ComPatPat.config.range
        local entity, entityPos = raycast:entity(startpos, endpos, function (entity)
            return entity:getUUID() ~= self_uuid
        end)
        local block, blockPos = raycast:block(startpos, endpos, "COLLIDER", "NONE")
        
        if entity then
            local mode = entity:isPlayer() and "PLAYER" or "MOB"
            if not block_ids[block:getID()] then return mode, entity end
            if ls(entityPos-startpos) < ls(blockPos-startpos) then
                return mode, entity
            else
                return "SKULL", block
            end
        end
        if block_ids[block:getID()] then return "SKULL", block end
    end

    events.TICK:register(function ()
        if cooldown == 0 then
            if use:isPressed() and (player:isSneaking() or (not ComPatPat.config.sneak_to_pat)) then
                if (not ComPatPat.config.require_empty_hands) or ((player:getHeldItem():getCount() == 0) and (player:getHeldItem(true):getCount() == 0)) then
                    local mode, target = get_target()
                    if mode == "PLAYER" then
                        --[[@cast target Player]]
                        if ComPatPat:try_pat_player(target) then
                            cooldown = ComPatPat.cooldown
                            ComPatPat.events.PAT_OTHER(target)
                            pings.ComPatPat(uuid_compression.compress(target:getUUID()))
                        end
                    elseif mode == "MOB" then
                        --[[@cast target Entity]]
                        if ComPatPat:try_pat_mob(target) then
                            cooldown = ComPatPat.cooldown
                            ComPatPat.events.PAT_OTHER(target)
                            pings.ComPatPat(uuid_compression.compress(target:getUUID()))
                        end
                    elseif mode == "SKULL" then
                        --[[@cast target BlockState]]
                        if ComPatPat:try_pat_skull(target) then
                            cooldown = ComPatPat.cooldown
                            ComPatPat.events.PAT_OTHER(target)
                            local x, y, z = target:getPos():floor():unpack()
                            pings.ComPatPat(x,y,z)
                        end
                    end
                end
            end
        end
        cooldown = math.max(0, cooldown - 1)
    end, "ComPatPat.patting")
end

return ComPatPat