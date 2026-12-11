return function(result,u)
 local c=package.loaded.Activity2_MiniGameController
 local function up(fn,key)for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if n==key then return v end end end
 local a=assert(up(c.SetMinMax,'clampMin'));local b=assert(up(c.SetMinMax,'clampMax'))
 local data={clampMin={x=a.x,y=a.y,z=a.z},clampMax={x=b.x,y=b.y,z=b.z},uiContentScale=CS.FairyGUI.UIContentScaler.scaleFactor,stageScaleX=CS.FairyGUI.Stage.inst.scaleX}
 assert(codexSecondPhysicsMonitor).artifact.geometry=data
 u.log('MINI_SECOND_CAPTURE_GEOMETRY '..Json.encode(data))
end
