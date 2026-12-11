return function(result,util)
 ld("Badge")
 BadgeMgr.Init()
 local ids=TableData.GetConfig(70010036,"BaseFixed").array_value
 util.log("badgeMaterials="..ids)
 for value in ids:gmatch("[^|]+") do
  local id=tonumber(value);local c=TableData.GetConfig(id,"BaseItem")
  util.log("badgeMaterial "..id.." count="..ActorData.GetItemCount(id).." effect="..tostring(c.effect_value).." name="..c.name())
 end
 OpenWindow(WinResConfig.BadgeWindow.name,nil,10000117)
end
