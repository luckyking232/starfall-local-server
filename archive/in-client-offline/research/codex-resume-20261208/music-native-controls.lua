return function(result,u)
 local w=package.loaded.MusicWindow;local ui
 for i=1,debug.getinfo(w.InitBtn).nups do local n,v=debug.getupvalue(w.InitBtn,i);if n=='uis' then ui=v end end
 local panel=assert(ui).Main.MusicChoiceRegion.MusicInfo
 for _,name in ipairs({'CollectBtn','AddLiveBtn','PlayListBtn'}) do
  local b=panel[name];local p=b:LocalToGlobal(Vector2.zero);local q=b:LocalToGlobal(Vector2(b.width,b.height))
  u.log('MUSIC_NATIVE_CONTROL name='..name..' x='..p.x..' y='..p.y..' x2='..q.x..' y2='..q.y..' visible='..tostring(b.visible)..' touchable='..tostring(b.touchable))
 end
 local list=ui.Main.MusicChoiceRegion.MusicList.TipsList
 assert(#MusicPlaybackData.GetFavorites()==1 and list.numItems==1)
 u.log('MUSIC_FAVORITE_TAB actualItems=1 cacheFavorites=1 revision='..result.store.revision())
end
