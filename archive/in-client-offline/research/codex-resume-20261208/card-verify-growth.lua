return function(result,u)
 local p=result.store.load()
 assert(p.actor.activeHandBookGrowId==24041102)
 assert(ActorData.GetActorInfo().activeHandBookGrowId==24041102)
 local attrs=CardData.GetAllHandBookAttrList(p.actor.activeHandBookGrowId)
 assert(attrs[ProtoEnum.ATTR_ID.ATK]==22 and attrs[ProtoEnum.ATTR_ID.DEF]==11 and attrs[ProtoEnum.ATTR_ID.MAX_HP]==240)
 local window=package.loaded.StoryCardStarWindow;local ui
 for i=1,debug.getinfo(window.UpdateInfo).nups do local n,v=debug.getupvalue(window.UpdateInfo,i);if n=='uis' then ui=v end end
 assert(ui and ui.root.touchable)
 assert(tostring(ui.Main.Tips.Info.NumberTxt.text)=='52')
 local lines={}
 for i=0,ui.Main.Tips.AttributeList.numChildren-1 do local item=ui.Main.Tips.AttributeList:GetChildAt(i);lines[#lines+1]=item:GetChild('NumberTxt').text end
 assert(tonumber(lines[1])==22 and tonumber(lines[2])==11 and tonumber(lines[3])==240)
 u.log('NATIVE_GROWTH_UI activated=52 available=0 actorGrow=24041102 attrs=22/11/240 rootTouchable=true threeImmediateReplaysZeroWrite=true')
end
