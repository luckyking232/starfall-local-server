return function(result,u)
 local p=result.store.load();local d=p.storyData
 assert(#d.storyList==4 and #d.staredSoundLst==1 and d.staredSoundLst[1]==70160002)
 assert(#d.soundPlaylist==1 and d.soundPlaylist[1]==70160002)
 assert(u.eq(MusicPlaybackData.GetPlaylist(),d.soundPlaylist) and u.eq(MusicPlaybackData.GetFavorites(),d.staredSoundLst))
 local w=package.loaded.MusicWindow;local ui
 for i=1,debug.getinfo(w.InitBtn).nups do local n,v=debug.getupvalue(w.InitBtn,i);if n=='uis' then ui=v end end
 local panel=assert(ui).Main.MusicChoiceRegion.MusicInfo
 assert(panel.MusicTxt.text=='星光' and panel.CollectBtn:GetController('button').selectedIndex==1)
 local e=assert(SoundUtil.GetCurMusic());assert(e:isValid())
 local result0,pos0=e:getTimelinePosition()
 local playingOK,playCode,playState=pcall(function()return e:getPlaybackState()end)
 local volumeOK,volumeCode,volume,finalVolume=pcall(function()return e:getVolume()end)
 u.log('MUSIC_NATIVE_AUDIO soundPathId='..tostring(SoundUtil.curMusicSoundId)..' validEvent=true position0='..pos0..' code='..tostring(result0)..' playbackAPI='..tostring(playingOK)..' playbackCode='..tostring(playCode)..' state='..tostring(playState)..' volumeAPI='..tostring(volumeOK)..' volume='..tostring(volume)..' finalVolume='..tostring(finalVolume)..' windowTitle='..panel.MusicTxt.text..' favoriteIcon=1 playlistAndCacheMatch=true')
 LeanTween.delayedCall(2,function()
  local code,pos=e:getTimelinePosition();assert(e:isValid() and pos~=pos0)
  u.log('MUSIC_NATIVE_AUDIO_PROGRESS position0='..pos0..' position1='..pos..' code='..tostring(code)..' timelineAdvanced=true revision='..result.store.revision())
 end)
end
