local OPACITY_FROM = 0.5
local OPACITY_TO = 0.05
local FADE_DURATION = 20

local fade = 0

local lastPos = vec(0,0,0)
local lastBlock
local color

local ltime = client:getSystemTime()
events.WORLD_RENDER:register(function ()
	local time = client:getSystemTime() / 1000
	local delta = (time-ltime)
	ltime = time
	local block,pos = player:getTargetedBlock(true,5)
	
	if (not lastBlock) or (lastBlock:getPos() ~= block:getPos()) then
		color = block:getMapColor()
		local g = color.r * 0.299 + color.g * 0.587 + color.b * 0.114
		g = 1 - g
		color = vec(g,g,g):add(0.5,0.5,0.5):floor()
		lastBlock = block
	end
	
	if lastPos ~= pos then
		lastPos = pos
		fade = FADE_DURATION
	end
	local t = math.clamp(fade/FADE_DURATION,0,1)
	
	
	renderer:setBlockOutlineColor(color:augmented(math.lerp(OPACITY_TO,OPACITY_FROM,t)))
	if fade > 0 then
		fade = fade - delta * 20
	end
end)