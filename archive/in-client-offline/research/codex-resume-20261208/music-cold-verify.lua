return function(result,u)
 local base=CS.UnityEngine.Application.persistentDataPath
 local function read(name)local f=assert(io.open(base..'/'..name,'r'));local s=f:read('a');f:close();return s end
 local expectedRaw=read('offline_music_acceptance_profile.json')
 local expectedPath=base..'/StarfallOffline/music-cold-expected/profile.json'
 if CS.System.IO.File.Exists(expectedPath) then
  assert(CS.System.IO.File.ReadAllText(expectedPath)==expectedRaw,'expected slot differs')
 else
  CS.System.IO.Directory.CreateDirectory(base..'/StarfallOffline/music-cold-expected')
  local f=assert(io.open(expectedPath,'w'));f:write(expectedRaw);f:close()
 end
 local expected=assert(require('OfflineProfile').new_store('music-cold-expected').load())
 local saved=require('OfflineJson').decode(read('offline_music_acceptance_requests.json'))
 local now=result.store.load();assert(now.transactionSession~=saved.session)
 local fields={'actor','items','cardList','sceneInfos','chapters','teams','badges','wearInfos','infos','battleResults','processed_battles','processed_transactions','gachaState','gachaInfo','expedition','expeditionResults','expeditionPrepare','expeditionRuns','ownFashions','storyData'}
 for _,k in ipairs(fields) do assert(u.eq(now[k],expected[k]),'cold music changed '..k) end
 local raw=read('StarfallOffline/music-research/profile.json');local rev=result.store.revision()
 local music=require('OfflineMusicPreferences').new(result.store,result.archive,saved.session,'music-research')
 local pb=require('pb');local count=0
 for _,r in ipairs(saved.records) do
  local receipt=r.key and expected.processed_transactions[r.key]
  if receipt then
   local body=music.handlers[r.name](r.msg,r.head)
   assert(u.eq(body,receipt.result),'cold old receipt differs '..r.key)
   local response=saved.responses[tostring(r.head.sequence)] or saved.responses[r.head.sequence]
   assert(response and response.retCode==0)
   local rsp=r.name:gsub('Req$','Rsp')
   assert(u.eq(pb.decode(rsp,pb.encode(rsp,body)),response.body),'native codec receipt differs '..r.key)
   count=count+1
  end
 end
 assert(count==4 and rev==result.store.revision() and raw==read('StarfallOffline/music-research/profile.json'))
 assert(expectedRaw==read('offline_music_acceptance_profile.json'))
 assert(expectedRaw==CS.System.IO.File.ReadAllText(expectedPath))
 assert(u.eq(MusicPlaybackData.GetPlaylist(),{70160002}) and u.eq(MusicPlaybackData.GetFavorites(),{70160002}))
 assert(debug.getinfo(Net.Send).source=='OfflineBootstrap')
 u.log('MUSIC_COLD status=OK version=8489868 oldSession='..saved.session..' newSession='..now.transactionSession..' revision='..rev..' receipts=4 nativeCodecHistoricalBodiesEqual=true replayWholeProfileBytesUnchanged=true businessFields='..#fields..' expectedSnapshotBytesUnchanged=true preferencesAndCachesRestored=true bareProductionNet=true')
end
