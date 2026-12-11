return function(result,util)
local g=CS.FairyGUI.GRoot.inst
local function walk(v,d)
 local com=v.asCom
 if not com or d>4 then return end
 for i=0,math.min(com.numChildren-1,15) do
  local c=com:GetChildAt(i)
  util.log("tree "..d.." name="..tostring(c.name).." vis="..tostring(c.visible).." touch="..tostring(c.touchable).." pos="..c.x..","..c.y.." size="..c.width..","..c.height)
  if d<3 or c.width>1000 and c.height>500 then walk(c,d+1) end
 end
end
walk(g,0)
local methods=CS.FairyGUI.Stage.inst:GetType():GetMethods()
for i=0,methods.Length-1 do local m=methods[i];if m.Name:find("TouchTarget") or m.Name:find("HitTest") then util.log("stageMethod "..tostring(m)) end end
end
