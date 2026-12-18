local ModelUtils = require("lib.modelUtils")
local Spring = require("lib.GNSpring")
local Quaternion = require("lib.quaternion")

local SOURCE_MODEL = models.player.Base.Torso.Waist.Chest.Head.Hat
local COPY_MODEL = ModelUtils.deepCopy(SOURCE_MODEL)

local OFFSET = vec(0,0,0)

ModelUtils.apply(SOURCE_MODEL,function (modelPart)
	modelPart:setVisible(false)
end)
SOURCE_MODEL:setVisible(true)

models:addChild(COPY_MODEL)
COPY_MODEL:setParentType("WORLD")

local posSpring = Spring.newVec3(1,0.2,0)
local rotSpring = Spring.newVec4(1,0.2,0)
posSpring:setGuardrailRadius(3)

COPY_MODEL.postRender = function (delta, context, part)
	OFFSET = COPY_MODEL:partToWorldMatrix():apply() * 16
	COPY_MODEL.postRender = nil
end

local first = true
events.TICK:register(function ()
	local mat = SOURCE_MODEL:partToWorldMatrix()
	local dir = (mat:apply()-mat:apply(0,0,1)):normalize()
	local target = Quaternion.new():setFromMatrix(mat):getVector()
	if first then
		posSpring:setPos(mat:apply())
		rotSpring:setPos(target)
		first = false
	end
	if target:dot(rotSpring.pos) < 0 then
		target = -target
	end
	
	local rot = math.deg(math.atan2(-dir.z,dir.x))
	
	rotSpring:setTarget(target)
	posSpring:setTarget(mat:apply())
end)

local hasFirstPersoned = false
events.RENDER:register(function (delta, ctx, matrix)
	if ctx == "FIRST_PERSON" then hasFirstPersoned = true end
	if ctx ~= "RENDER" then return end
	
	COPY_MODEL
	:setPos(posSpring:samplePos(delta) * 16 - OFFSET)
	:setRot(Quaternion.new(rotSpring:samplePos(delta)):getEular())
end)

events.WORLD_RENDER:register(function (delta)
	COPY_MODEL:setVisible(not hasFirstPersoned)
	hasFirstPersoned = false
end)