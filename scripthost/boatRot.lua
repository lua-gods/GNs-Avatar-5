events.TICK:register(function ()
	local vehicle = player:getVehicle()
	if vehicle and vehicle:getType():find("boat$") then
		silly.vehicle:setRot(0,player:getRot().y)
	end
end)