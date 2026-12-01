local E = unpack(ART)

E:CreateAbilityAlertsModule({
    moduleName = "BossMods_NewRaidAbilityAlerts",
    featurePrefix = "NewRaid",
    getAbilityData = function()
        return E.NewRaidAbilityData
    end,
})
