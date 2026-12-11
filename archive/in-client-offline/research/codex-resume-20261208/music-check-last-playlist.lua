return function(result,u)
 local a=assert(_G.codexMusicZero);local p=CS.UnityEngine.Application.persistentDataPath..'/StarfallOffline/music-research/profile.json'
 local f=assert(io.open(p,'r'));assert(f:read('a')==a.raw);f:close()
 assert(result.store.revision()==a.revision and #codexMusicObserver.records==a.requests)
 assert(#MusicPlaybackData.GetPlaylist()==1)
 u.log('MUSIC_LAST_PLAYLIST_REMOVE originalFrontendRejected=true actualNewRPC=0 wholeProfileUnchanged=true revision='..a.revision..' originalWarn='..T(20656))
end
