return function(result,util)
local player=assert(package.loaded.PlayerWindow)
local ui
for _,fn in ipairs({player.UpdatePlayerInformation,player.UpdateResources}) do
 for i=1,15 do local n,v=debug.getupvalue(fn,i);if n=="uis" and v then ui=v end end
end
assert(ui,"player window not ready")
local b=ui.Main.Right.Title2.HideBtn
local a=b:LocalToGlobal(Vector2.zero)
local z=b:LocalToGlobal(Vector2(b.width,b.height))
util.log("HideResourcesBtn x="..((a.x+z.x)/2).." y="..((a.y+z.y)/2).." visible="..tostring(b.visible).." touchable="..tostring(b.touchable))
assert(ActorData.GetBirthday()==101,"birthday did not refresh")
util.log("birthdayVisibleWithoutRestart=true birthday="..ActorData.GetBirthday())
local state=result.store.load()
util.log("syncKeysEqual="..tostring(ActorData.GetItemSyncKey()==state.itemSyncKey).." key="..tostring(state.itemSyncKey))
end
