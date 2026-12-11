return function(result,u)
 assert(codexArenaNative and codexArenaNative.done and codexArenaNative.summary.status=='complete' and not codexArenaGuard)
 assert(UIMgr:GetTopWindow()==WinResConfig.HomeWindow.name and debug.getinfo(Net.Send).source=='OfflineBootstrap')
 local base=CS.UnityEngine.Application.persistentDataPath;local folder=base..'/arena-solver-research/e608c337b335'
 local assets=base..'/arena-solver-research/native-assets/134405862109014364'
 local function read(p)local f=assert(io.open(p,'rb'));local v=f:read('a');f:close();return v end
 local function source(name,env)return assert(load(read(folder..'/'..name..'.lua'),'@arena-native-guard/'..name,'t',env))()end
 local index=source('OfflineArenaModules',{})
 local Solver=source('OfflineArenaSolver',setmetatable({require=function(name)assert(name=='OfflineArenaModules');return index end},{__index=_G}))
 local function readModule(name)local f=io.open(assets..'/'..name..'.lua','rb');if not f then return end;local v=f:read('a');f:close();return v end
 local cfg={};for _,name in ipairs({'BaseArenaLevel','BaseCard'})do assert(load(assert(readModule(name)),name,'b',cfg))()end
 local seeds=source('OfflineBattleFixture',{}).initData.randomSeeds;local spec=cfg.BaseArenaLevel[50300101]
 local now=function()return CS.UnityEngine.Time.realtimeSinceStartup end
 local solver=Solver.new({read_module=readModule,clock=now});local UID=9007199254741001
 local function input(left,right)
  local data={seqId=UID,sceneType=5,stageId=2,mapId=50301101,limitFrame=5400,randomSeeds=seeds,enemyUin=UID+1,simulate=true,neutral={uin=0,unitList={}}}
  local function team(uin,level,mirror)
   local t={uin=uin,unitList={},burstId=1001,leaderCardId=spec.card_list[1],burstOrderSetting={},allSealIds={},sealBigAttrs={},attrItemIds={}}
   for i,id in ipairs(spec.card_list)do local p=spec.card_site[i];if mirror then p=(18-p//100)*100+p%100 end
    t.unitList[i]={uid=uin*10+i,uin=uin,id=id,pos=p,level=level,quality=0,grade=0,fashionId=cfg.BaseCard[id].fashion_id,skillLevels={},badgeSuitIds={},badgeAttributes={}}
   end
   return t
  end
  data.actorLeft=team(UID,left,true);data.actorRight=team(UID+1,right,false);return data
 end
 local function summon(collision)
  local d=input(40,40);local c=d.actorLeft.unitList[1];c.id=10000204;c.fashionId=cfg.BaseCard[c.id].fashion_id;c.skillLevels={{skillId=41012204,level=1}}
  if collision then d.actorRight.unitList[1].uid=110009 end;return d
 end
 local function seals(values)
  local d=input(40,40);local c=d.actorLeft.unitList[1];c.id=10000116;c.fashionId=cfg.BaseCard[c.id].fashion_id;c.skillLevels={{skillId=cfg.BaseCard[c.id].special_skill,level=1}}
  d.actorLeft.sealBigAttrs=values;return d
 end
 local cases={
  {name='summon-high-uid',make=function()return summon(false)end,win=true,frames=1034,left=7327,right=2742},
  {name='summon-uid110009-collision',make=function()return summon(true)end,error='arena unit uid collision: 110009',frame=1},
  {name='unknown-seal-job999',make=function()return seals({'999:1:0:0'})end,error='unknown arena sealBigAttrs job 999',frame=0},
  {name='uid110009-without-collision',make=function()local d=input(40,1);d.actorRight.unitList[1].uid=110009;return d end},
  {name='all-four-jobs-zero-placeholder',make=function()return seals({'1:0:0:0','2:0:0:0','4:0:0:0','5:0:0:0'})end},
  {name='all-four-jobs-valid-growth',make=function()return seals({'1:1:0:0','2:1:0:0','4:15:1:1','5:1:0:0'})end},
 }
 local p=base..'/StarfallOffline/mini1-ui-calibration/profile.json'
 local o={before=read(p),revision=result.store.revision(),reports={},index=1,done=false,began=now(),references={},cache={}}
 codexArenaGuard=o
 for _,name in ipairs({'BattleMgr','BattleData','BattleControl','BattleScene','TableData','ProtoEnum','MessageSendToGameServer','IsBattleServer','IsBattleTest'})do o.references[name]=rawget(_G,name)end
 for name,value in pairs(package.loaded)do o.cache[name]=value end
 local function unchanged()
  for name,value in pairs(o.references)do assert(rawequal(value,rawget(_G,name)),name..' changed')end
  for name,value in pairs(o.cache)do assert(rawequal(value,package.loaded[name]),name..' cache changed')end
  for name in pairs(package.loaded)do assert(o.cache[name]~=nil,name..' cache added')end
 end
 local function write(name,value)local f=assert(io.open(base..'/'..name,'wb'));f:write(value);f:close()end
 local function complete(problem)
  o.done=true;UpdateManager.RemoveUpdateHandler(o.watch)
  if problem and o.task then pcall(o.task.cancel,'native guard probe error')end
  o.summary={status=problem and 'failed' or 'complete',error=problem,sourceCommit='e608c337b335c7a2bfabae6f3fe11d72d90062ce',reports=o.reports,elapsedSeconds=now()-o.began,wholeProfileBytesUnchanged=read(p)==o.before,revisionUnchanged=result.store.revision()==o.revision,liveGlobalsAndCacheUnchanged=true,originalTopUnchanged=UIMgr:GetTopWindow()==WinResConfig.HomeWindow.name,revision=result.store.revision()}
  write('offline_arena_native_guard_summary.json',Json.encode(o.summary));u.log('ARENA_NATIVE_GUARDS '..Json.encode(o.summary))
  assert(not problem and o.summary.wholeProfileBytesUnchanged and o.summary.revisionUnchanged and o.summary.originalTopUnchanged)
 end
 o.watch=function()
  if o.done then return end
  local ok,err=xpcall(function()
   unchanged();local case=cases[o.index]
   if not o.task then o.task=solver.start(case.make());return end
   local s=o.task.step({maxSteps=32,maxSeconds=.01});if s.status=='pending' then return end
   local report={name=case.name,status=s.status,stats=s.stats,error=s.error}
   if case.error then
    assert(s.status=='failed' and not s.result and s.error:find(case.error,1,true) and s.stats.frame==case.frame)
    report.noOutcome=true
   else
    assert(s.status=='complete');local value=s.result;local d=value.battleData;local damage={[1]=0,[2]=0}
    for _,r in ipairs(d.unitDamage)do damage[r.camp]=damage[r.camp]+r.damage end
    if case.frames then assert(value.win==case.win and d.totalFrame==case.frames and damage[1]==case.left and damage[2]==case.right)end
    local pb=assert(package.loaded.pb);local wire=pb.encode('BattleCompleteData',d);local decoded=pb.decode('BattleCompleteData',wire)
    assert(decoded.initData.seqId==UID and math.type(decoded.initData.seqId)=='integer')
    write('offline_arena_native_extra_'..o.index..'.pb',wire)
    report.win=value.win;report.frames=d.totalFrame;report.damageLeft=damage[1];report.damageRight=damage[2];report.wireBytes=#wire;report.nativeCodec=true
   end
   o.reports[#o.reports+1]=report;u.log('ARENA_NATIVE_GUARD_CASE '..Json.encode(report));o.task=nil;o.index=o.index+1
   unchanged();if o.index>#cases then complete()end
  end,debug.traceback)
  if not ok and not o.done then complete(err)elseif not ok then u.log('ARENA_NATIVE_GUARD_FINAL_ASSERT '..tostring(err))end
 end
 UpdateManager.AddUpdateHandler(o.watch);u.log('ARENA_NATIVE_GUARDS_ARMED cases=6 source=e608c33 profileRevision='..o.revision)
end
