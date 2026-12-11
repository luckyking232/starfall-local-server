return function(result,u)
 local c=assert(package.loaded.Activity2_MiniGameController)
 local function up(fn,key)for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if n==key then return v end end end
 local create=assert(up(c.CreateReadyFruit,'CreateFruit'));local fruits=assert(up(create,'fruits'))
 local min=up(c.SetMinMax,'clampMin');local max=up(c.SetMinMax,'clampMax')
 local cam=StageCamera.main
 u.log('MINI_NATIVE_PHYSICS scaleFactor='..UIContentScaler.scaleFactor..' StageScaleX='..Stage.inst.scaleX..' cameraOrtho='..tostring(cam.orthographic)..' cameraSize='..cam.orthographicSize..' screen='..Screen.width..'x'..Screen.height..' timeScale='..Time.timeScale..' delta='..Time.deltaTime..' nativeDelta='..CS.UnityEngine.Time.deltaTime..' paused='..tostring(up(c.Pause,'pause'))..' clampMin='..tostring(min)..' clampMax='..tostring(max))
 for i=1,math.min(#fruits,12) do
  local f=fruits[i];local p=f.transform.position;local lp=f.transform.localPosition;local b=f.body
  local values={};for k,v in pairs(b) do if type(v)=='number' then values[#values+1]=tostring(k)..'='..tostring(v) end end;table.sort(values)
  u.log('MINI_NATIVE_BODY index='..i..' level='..f.level..' radius='..f.radius..' world='..tostring(p)..' local='..tostring(lp)..' bodyX='..tostring(b.x)..' bodyY='..tostring(b.y)..' numeric='..table.concat(values,','))
 end
 local n,total,lowest,highest=0,0,math.huge,0
 local function sample()
  local d=CS.UnityEngine.Time.deltaTime;n=n+1;total=total+d;lowest=math.min(lowest,d);highest=math.max(highest,d)
  if n<20 then LeanTween.delayedCall(.05,sample) else u.log('MINI_NATIVE_FRAME_DELTA n=20 min='..lowest..' max='..highest..' mean='..total/n..' pause='..tostring(up(c.Pause,'pause'))) end
 end
 sample()
end
