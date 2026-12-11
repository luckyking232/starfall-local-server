return function(result,u)
 local d=result.store.load().storyData
 assert(#d.staredSoundLst==0 and #d.soundPlaylist==1 and d.soundPlaylist[1]==70160002)
 assert(#MusicPlaybackData.GetFavorites()==0 and #MusicPlaybackData.GetPlaylist()==1)
 local w=package.loaded.MusicWindow;local ui
 for i=1,debug.getinfo(w.InitBtn).nups do local n,v=debug.getupvalue(w.InitBtn,i);if n=='uis' then ui=v end end
 local list=assert(ui).Main.MusicChoiceRegion.MusicList.TipsList
 assert(list.numItems==0)
 u.log('MUSIC_EMPTY_FAVORITES actualVisibleListItems=0 cacheAndStoreEmpty=true playlistRetained=true revision='..result.store.revision())
 for _,name in ipairs({'UpBtn','DownBtn','DeleteBtn'}) do
  local b=ui.Main.MusicPlayList[name]
  if b then local p=b:LocalToGlobal(Vector2.zero);local q=b:LocalToGlobal(Vector2(b.width,b.height));u.log('MUSIC_PLAYLIST_CONTROL name='..name..' x='..p.x..' y='..p.y..' x2='..q.x..' y2='..q.y..' visible='..tostring(b.visible)) end
 end
end
