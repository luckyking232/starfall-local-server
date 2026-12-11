return function(result,util)
for _,name in ipairs({"TestOne","TestTwo","QzUnitA","QzUnitB","RiverSky","CloudSky","秋岚甲","秋岚乙","山野清风","云舟远行"}) do
 util.log("candidate="..name.." blocked="..tostring(SensitiveWordsUtil.IsContainBlockedWord(name)))
end
end
