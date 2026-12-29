local E = unpack(ART)
local BossMods = E:GetModule("BossMods")
local both = {[15] = true, [16] = true}
local tanks = {TANK = true}
local mainPhases = {[1] = true, [2] = true}

local function register(boss, order, encounter, displays)
    for _, display in ipairs(displays) do
        display.defaultEnabled = true
        display.difficulties = display.difficulties or both
        display.allStages = not display.stages
        display.stages = display.stages or {}
    end
    BossMods:RegisterUnitFrameAuraFeature({
        featureKey = boss .. "WorldcoreAuras", moduleName = "BossMods_" .. boss .. "WorldcoreAuras",
        encounterID = encounter, tab = "Worldcore", bossKey = boss,
        bossLabelKey = "BossMods_WC_Boss_" .. boss, bossOrder = order,
        labelKey = "BossMods_WorldcoreAuras", descKey = "BossMods_WorldcoreAurasDesc",
        reminderStages = encounter == 3544, displays = displays
    })
end

local function aura(filter, candidates)
    if candidates.isFromPlayerOrPlayerPet == nil then candidates.isFromPlayerOrPlayerPet = false end
    return {filters = {filter}, candidateFilters = candidates}
end

local cc = {1, 0.55, 0.1, 1}
register("Vixilath", 40, 3543, {
    {
        key = "canister", label = "Aegisguard Canister", caption = "Boss Buffed",
        unit = "boss1", roles = tanks, x = -160, y = 140, previewSpellIDs = {1308611},
        aura = aura("HARMFUL", {includeSpellIDs = {[1308611] = true}})
    }, {
        key = "titanshell", label = "Colossal Titanshell", caption = "Damage Amp",
        unit = "boss1", x = 160, y = 140, previewSpellIDs = {1308577},
        aura = aura("HARMFUL", {includeSpellIDs = {[1308577] = true}})
    }, {
        key = "leap", label = "Frantic Leap", glow = cc, previewSpellIDs = {1312506},
        aura = aura("HARMFUL|CROWD_CONTROL", {maxDuration = 2})
    }
})

register("GemellusPrime", 50, 3545, {
    {
        key = "hunger", label = "Hunger", caption = "Hunger", unit = "player", y = 140,
        difficulties = {[16] = true}, previewSpellIDs = {1327159, 1327136, 1327119},
        aura = aura("HARMFUL", {isFromPlayerOrPlayerPet = true, isBossAura = true, maxDuration = 8})
    }, {
        key = "cinders", label = "Astral Cinders", glow = {0, 0.75, 1, 1}, previewSpellIDs = {1315895},
        aura = aura("HARMFUL|!CROWD_CONTROL", {includeDispelTypes = {Magic = true}})
    }
})

register("Oracle", 60, 3544, {
    {
        key = "bleed", label = "Ardent Leap", glow = {1, 0.15, 0.15, 1}, x = -28,
        previewSpellIDs = {1317557}, aura = aura("HARMFUL", {includeDispelTypes = {Bleed = true}, maxDuration = 10})
    }, {
        key = "control", label = "Consume / Shattered Mind", glow = cc, stages = mainPhases,
        previewSpellIDs = {1326672, 1319387}, aura = aura("HARMFUL|CROWD_CONTROL", {maxDuration = 10})
    }, {
        key = "soak", label = "Mindshatter Assault", glow = {0.7, 0.3, 1, 1}, x = 28,
        stages = {[2] = true}, previewSpellIDs = {1319370},
        aura = aura("HARMFUL", {isBossAura = true, maxDuration = 6})
    }
})

register("EchoOfArchaedas", 70, 3546, {{
    key = "might", label = "Stellar Might", caption = "Stellar Might", unit = "boss1",
    roles = tanks, stacks = true, x = -160, y = 140, previewSpellIDs = {1331627},
    aura = aura("HELPFUL", {isRoleAura = true, maxDuration = 30})
}})
