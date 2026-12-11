return function(result,util)
 local path=CS.UnityEngine.Application.persistentDataPath
 local f=assert(io.open(path.."/offline_seals_ui_cold_report.txt","r"));local text=f:read("a");f:close()
 util.log("coldReportRelayBegin\n"..text.."coldReportRelayEnd")
 util.log("currentNetChunk="..debug.getinfo(Net.Send).source.." bareProductionNet="..tostring(debug.getinfo(Net.Send).source=="OfflineBootstrap"))
end
