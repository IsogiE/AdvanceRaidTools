local E, L = unpack(ART)

E.WorldcoreAbilityData = {
    {
        bossKey = "Azhemoth",
        bossName = L["BossMods_WC_Boss_Azhemoth"],
        bossOrder = 10,
        encounterID = 3540,
        abilities = {}
    },
    {
        bossKey = "Kethrezar",
        bossName = L["BossMods_WC_Boss_Kethrezar"],
        bossOrder = 20,
        encounterID = 3541,
        abilities = {
            {
                spellID = -1306631,
                triggerSpellIDs = {1306631, 1306638},
                kind = "assignmentText",
                assignmentType = "kethrezarSoak",
                textOnly = true,
                settingsKey = "Abyssal Domain Soak",
                name = L["BossMods_KethrezarSoak"],
                description = L["BossMods_KethrezarSoakDesc"],
                shortName = L["BossMods_KethrezarSoak"],
                castTimeAdjustment = 5,
                defaultBarEnabled = false,
                defaultTextEnabled = true,
                defaultTextSecondsBefore = 7,
                order = 10
            }
        }
    },
    {
        bossKey = "Eccutus",
        bossName = L["BossMods_WC_Boss_Eccutus"],
        bossOrder = 30,
        encounterID = 3542,
        abilities = {
            {
                spellID = -3542001,
                kind = "followupBar",
                settingsKey = "Arrows",
                name = L["BossMods_EccutusArrows"],
                description = L["BossMods_EccutusArrowsDesc"],
                shortName = L["BossMods_EccutusArrowsShort"],
                mechanic = {duration = 10},
                defaultBarEnabled = false,
                defaultTextEnabled = true,
                defaultTextSecondsBefore = 10,
                order = 10
            }
        }
    },
    {
        bossKey = "Vixilath",
        bossName = L["BossMods_WC_Boss_Vixilath"],
        bossOrder = 40,
        encounterID = 3543,
        abilities = {
            {
                spellID = -1308560,
                triggerSpellID = 1308560,
                kind = "assignmentText",
                assignmentType = "vixilathCannon",
                textOnly = true,
                settingsKey = "Cannon Assignment",
                name = L["BossMods_VixilathCannon"],
                description = L["BossMods_VixilathCannonDesc"],
                shortName = L["BossMods_VixilathCannon"],
                defaultBarEnabled = false,
                defaultTextEnabled = true,
                defaultTextSecondsBefore = 10,
                order = 10
            }
        }
    },
    {
        bossKey = "GemellusPrime",
        bossName = L["BossMods_WC_Boss_GemellusPrime"],
        bossOrder = 50,
        encounterID = 3545,
        abilities = {
            {
                spellID = 1318160,
                settingsKey = "Gravity Pulse",
                name = L["BossMods_GemellusGravityPulse"],
                shortName = L["BossMods_GemellusPushback"],
                defaultBarColor = "FFCC1A",
                defaultBarEnabled = true,
                defaultTextEnabled = false,
                postHitStages = {
                    countDown = true,
                    stages = {
                        {duration = 4, text = L["BossMods_GemellusGravityPulse"], markers = {{time = 1}}}
                    }
                },
                order = 10
            },
            {
                spellID = -1318509,
                triggerSpellID = 1318509,
                kind = "assignmentText",
                assignmentType = "gemellusProliferate",
                textOnly = true,
                settingsKey = "Proliferate Assignment",
                name = L["BossMods_GemellusProliferate"],
                description = L["BossMods_GemellusProliferateDesc"],
                shortName = L["BossMods_GemellusProliferate"],
                castTimeAdjustment = 9,
                defaultBarEnabled = false,
                defaultTextEnabled = true,
                defaultTextSecondsBefore = 14,
                order = 20
            }
        }
    },
    {
        bossKey = "Oracle",
        bossName = L["BossMods_WC_Boss_Oracle"],
        bossOrder = 60,
        encounterID = 3544,
        abilities = {
            {
                spellID = 1316609,
                settingsKey = "Cosmic Threads",
                name = L["BossMods_OracleCosmicThreads"],
                shortName = L["BossMods_OracleBeamHits"],
                castTimeAdjustment = 3,
                defaultBarColor = "FFCC1A",
                defaultBarEnabled = true,
                defaultTextEnabled = false,
                order = 10
            },
            {
                spellID = 1326343,
                settingsKey = "Mind Crush",
                name = L["BossMods_OracleMindCrush"],
                defaultBarColor = "A335EE",
                defaultBarEnabled = true,
                defaultTextEnabled = false,
                postHitStages = {
                    countDown = true,
                    stages = {{duration = 7.8, text = L["BossMods_OracleTankSoak"]}}
                },
                order = 20
            }
        }
    },
    {
        bossKey = "EchoOfArchaedas",
        bossName = L["BossMods_WC_Boss_EchoOfArchaedas"],
        bossOrder = 70,
        encounterID = 3546,
        abilities = {
            {
                spellID = 1333721,
                settingsKey = "Eradicate Waves",
                name = L["BossMods_ArchaedasEradicateWaves"],
                defaultBarColor = "00FFC3",
                defaultBarEnabled = true,
                defaultTextEnabled = false,
                postHitStages = {
                    countDown = true,
                    stages = {{duration = 5, text = L["BossMods_ArchaedasWaves"]}}
                },
                order = 10
            }
        }
    },
    {
        bossKey = "Xalatath",
        bossName = L["BossMods_WC_Boss_Xalatath"],
        bossOrder = 80,
        encounterID = 3547,
        abilities = {}
    }
}

for _, boss in ipairs(E.WorldcoreAbilityData) do
    boss.raidKey = "Worldcore"
    boss.featureKey = "Worldcore" .. boss.bossKey
    if #boss.abilities > 0 then
        E:RegisterBossModFeature(boss.featureKey, {
            tab = "Worldcore",
            order = 1,
            bossKey = boss.bossKey,
            bossLabelKey = "BossMods_WC_Boss_" .. boss.bossKey,
            bossOrder = boss.bossOrder,
            navLabelKey = "BossMods_BossGeneral",
            labelKey = "BossMods_WC_Boss_" .. boss.bossKey,
            moduleName = "BossMods_WorldcoreAbilityAlerts"
        })
    end
end
