local E, L = unpack(ART)

-- Bosses in encounter order; abilities will be added as they become known.
E.NewRaidAbilityData = {
    { bossKey = "Boss1", bossName = L["BossMods_NewRaid_Boss1"], bossOrder = 10, abilities = {} },
    { bossKey = "Boss2", bossName = L["BossMods_NewRaid_Boss2"], bossOrder = 20, abilities = {} },
    { bossKey = "Boss3", bossName = L["BossMods_NewRaid_Boss3"], bossOrder = 30, abilities = {} },
    { bossKey = "Boss4", bossName = L["BossMods_NewRaid_Boss4"], bossOrder = 40, abilities = {} },
    { bossKey = "Boss5", bossName = L["BossMods_NewRaid_Boss5"], bossOrder = 50, abilities = {} },
    { bossKey = "Boss6", bossName = L["BossMods_NewRaid_Boss6"], bossOrder = 60, abilities = {} },
    { bossKey = "Boss7", bossName = L["BossMods_NewRaid_Boss7"], bossOrder = 70, abilities = {} },
    { bossKey = "Boss8", bossName = L["BossMods_NewRaid_Boss8"], bossOrder = 80, abilities = {} },
    { bossKey = "Boss9", bossName = L["BossMods_NewRaid_Boss9"], bossOrder = 90, abilities = {} },
}

-- Match the grouped boss navigation used by Venomous Abyss and Kith'ix.
for _, boss in ipairs(E.NewRaidAbilityData) do
    boss.raidKey = "NewRaid"
    boss.featureKey = "NewRaid" .. boss.bossKey
    local bossLabelKey = "BossMods_NewRaid_" .. boss.bossKey

    E:RegisterBossModFeature(boss.featureKey, {
        tab = "NewRaid",
        order = 1,
        bossKey = boss.bossKey,
        bossLabelKey = bossLabelKey,
        bossOrder = boss.bossOrder,
        navLabelKey = "BossMods_BossGeneral",
        labelKey = bossLabelKey,
        moduleName = "BossMods_NewRaidAbilityAlerts"
    })
end
