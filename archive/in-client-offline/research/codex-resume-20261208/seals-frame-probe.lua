return function(result,util)
util.log("timeScale="..CS.UnityEngine.Time.timeScale.." fps="..CS.UnityEngine.Application.targetFrameRate.." frames="..CS.UnityEngine.Time.frameCount)
for _,name in ipairs({"SealWindow","SealSynthesisWindow"}) do
 local m=package.loaded[name]
 if m and type(m.OnInit)=="function" then
  for i=1,30 do local n,v=debug.getupvalue(m.OnInit,i);if not n then break end;if n=="uis" then util.log("uis "..name.."="..tostring(v~=nil)) end end
 end
end
end
