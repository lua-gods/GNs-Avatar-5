if not client.isModLoaded("sable") then
   return
end

local fixCameraRot = false
function events.tick()
   local shouldFixCameraRot = false
   if player:getVehicle() then
      shouldFixCameraRot = true
   end
   if shouldFixCameraRot ~= fixCameraRot then
      if fixCameraRot then
         renderer:setCameraRot()
      end
      fixCameraRot = shouldFixCameraRot
   end
end

function events.world_render(delta)
   if not player:isLoaded() or not fixCameraRot then
      return
   end
   local rot = player:getRot(delta).xy_
   if renderer:isCameraBackwards() then
      rot.x = -rot.x
      rot.y = rot.y + 180
   end
   renderer:setCameraRot(rot)
end