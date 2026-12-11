return function(result,u)
 local id=CardMgr.cardId;assert(id==10000144)
 local p=result.store.load();local c=assert(CardData.GetCardDataById(id));local s
 for _,v in ipairs(p.cardList) do if v.cardId==id then s=v end end
 assert(u.eq(c.attributes,s.attributes) and c.power==s.power)
 local w=package.loaded.CardDetailsWindow;local ui
 for i=1,debug.getinfo(w.InitAttribute).nups do local n,v=debug.getupvalue(w.InitAttribute,i);if n=='uis' then ui=v end end
 assert(ui)
 local book=CardData.GetAllHandBookAttrList(p.actor.activeHandBookGrowId)
 local badge=CardData.GetBadgeAddAttribute();local seal=CardData.GetSealAddAttribute();local items=CardData.GetItemAddAttribute(id)
 local keys={ProtoEnum.ATTR_ID.ATK,ProtoEnum.ATTR_ID.DEF,ProtoEnum.ATTR_ID.MAX_HP};local vals={}
 local list=ui.Main.Details.CardAttributeStrip.CardAttributeList
 for i,k in ipairs(keys) do
  local actual=tonumber(list:GetChildAt(i-1):GetChild('NumberTxt').text)
  local expected=c.attributes[k]+(book[k] or 0)+(badge[k] or 0)+(seal[k] or 0)+(items[k] or 0)
  assert(actual==expected,'native detail attribute mismatch')
  vals[i]=actual
 end
 u.log('NATIVE_DETAILS_CHECK cardId='..id..' attrs='..table.concat(vals,'/')..' baseAttributesAndPowerUnchanged=true handbookIncludedOnce=true')
end
