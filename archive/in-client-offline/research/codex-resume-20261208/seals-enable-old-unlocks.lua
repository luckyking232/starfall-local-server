return function(result,util)
assert(result.store.load().testFixture.localSimulation)
local ids={FEATURE_ENUM.SEAL_EXPAND,FEATURE_ENUM.SEAL_EXPAND_AMPLIFY}
ActorData.SaveOpenFeature({featureIds=ids,openFeatureIds=ids})
util.log("researchFixtureOldAccountUnlocks=true sealExpand="..ids[1].." sealAmplify="..ids[2])
end
