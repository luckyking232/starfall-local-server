return function(result,util)
local function ui_of(fn)
 if type(fn)~="function" then return end
 for i=1,40 do local n,v=debug.getupvalue(fn,i);if not n then break end;if n=="uis" and v then return v end end
end
local function pos(label,b)
 if not b then return end
 local a=b:LocalToGlobal(Vector2.zero);local z=b:LocalToGlobal(Vector2(b.width,b.height))
 util.log(label.." x="..((a.x+z.x)/2).." y="..((a.y+z.y)/2).." visible="..tostring(b.visible).." touchable="..tostring(b.touchable))
end
local h=package.loaded.HomeWindow
if h then local ui=ui_of(h.InitBtn);if ui then pos("home.settings",ui.Main.TotalOpr.SetBtn);pos("home.watch",ui.Main.LookBtn) end end
local a=package.loaded.ActorInfoWindow
if a then
 local ui=ui_of(a.UpdateTipsList)
 if ui then
  local tabs=ui.Main.TabRegion.TabList
  for i=0,tabs.numChildren-1 do pos("settingsTab"..i,tabs:GetChildAt(i)) end
  local list=ui.Main.GameSet.SetUI.SetTipsList
  for i=0,list.numChildren-1 do
   local tip=GetActorInfo_SetTipsUis(list:GetChildAt(i))
   util.log("settingsRow"..i.." name="..tostring(tip.NameTxt.text));pos("settingsRow"..i..".switch",tip.SetSwitchBtn)
  end
 end
end
local key=PLAYER_PREF_ENUM.ANNOUNCEMENT_ALWAYS_ENABLE
util.log("announcement="..PlayerPrefsUtil.GetInt(key,PLAYER_PREF_DEFAULT_VALUE.ANNOUNCEMENT_ALWAYS_ENABLE))
local path=CS.UnityEngine.Application.persistentDataPath.."/offline_actor_settings_before.json"
local old=io.open(path,"r")
if old then old:close() else
 local f=assert(io.open(path,"w"));f:write(Json.encode({setting=SettingUtil.savedSetting,announcement=PlayerPrefsUtil.GetInt(key,PLAYER_PREF_DEFAULT_VALUE.ANNOUNCEMENT_ALWAYS_ENABLE)}));f:close();util.log("settingsBaselineSaved=true")
end
end
