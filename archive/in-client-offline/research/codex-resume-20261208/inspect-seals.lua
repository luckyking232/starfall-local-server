return function(result,util)
local p=result.store.load()
for _,r in ipairs(p.wearInfos) do
 util.log("wear job="..r.job.." ids="..table.concat(r.sealIds,",").." level="..r.bigSealLevel.." quality="..r.bigSealQuality.." amplify="..r.bigSealAddUpLevel)
end
local a,b=require("OfflineSeals").battle_fields(p)
local planned=CardData.GetAllSealAttrList(a,1,b)
local shown=CardData.GetAllSealAttrList(SealData.GetAllSealIds(),1,SealData.GetSealBigAttrs())
assert(util.eq(planned,shown),"battle and original preview seal fields disagree")
util.log("originalAttributeCalculationMatchesBattle=true atk="..tostring(shown[ProtoEnum.ATTR_ID.ATK]).." def="..tostring(shown[ProtoEnum.ATTR_ID.DEF]).." hp="..tostring(shown[ProtoEnum.ATTR_ID.MAX_HP]))
end
