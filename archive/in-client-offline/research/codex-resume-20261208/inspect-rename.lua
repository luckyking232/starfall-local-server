return function(result,util)
local r=assert(package.loaded.RenameWindow)
for _,fn in ipairs({r.UpdateInfo,r.UpdateCost}) do
 for i=1,15 do
  local n,v=debug.getupvalue(fn,i)
  if n=="uis" and v then util.log("renameText="..tostring(v.Main.Rename1.NameTxt.text).." maxLength="..tostring(v.Main.Rename1.NameTxt.maxLength)) end
  if n=="costEnough" then util.log("renameCostEnough="..tostring(v)) end
 end
end
util.log("renameSensitive="..tostring(SensitiveWordsUtil.IsContainBlockedWord("LocalOne")))
end
