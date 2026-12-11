return function(result,util)
 local uid=800000000000000501
 local item=assert(ActorData.GetItemInfoByUid(uid))
 assert(item.itemId==21090101 and item.count==2)
 OpenWindow(WinResConfig.ItemTipsWindow.name,nil,uid)
 util.log("opened original random box for short reason measurement")
end
