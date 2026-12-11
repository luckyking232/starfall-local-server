return function(result,u)
 local p=CS.UnityEngine.Application.persistentDataPath..'/StarfallOffline/music-research/profile.json'
 local f=assert(io.open(p,'r'));local raw=f:read('a');f:close()
 _G.codexMusicZero={raw=raw,revision=result.store.revision(),requests=#codexMusicObserver.records}
 u.log('MUSIC_ZERO_WRITE_ARMED revision='..result.store.revision()..' requests='..#codexMusicObserver.records)
end
