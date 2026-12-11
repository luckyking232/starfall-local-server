return function(result,u)
 assert(debug.getinfo(Net.Send).source=='OfflineBootstrap')
 ld('MusicPlayback')
 UIMgr:OpenWindow(WinResConfig.MusicWindow.name)
 u.log('MUSIC_COLD_ORIGINAL_WINDOW_REQUESTED controlledOriginalWindowAPI=true revision='..result.store.revision())
end
