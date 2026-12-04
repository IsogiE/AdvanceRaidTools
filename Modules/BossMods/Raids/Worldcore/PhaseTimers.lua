local E = unpack(ART)

local PHASE_TIMER_DATA = {
    encounters = {
        [3540] = {
            name = "Azhemoth",
            difficulties = {
                Normal = {phases = {[1] = 0}},
                Heroic = {phases = {[1] = 0}},
                Mythic = {phases = {[1] = 0}}
            }
        },
        [3541] = {
            name = "Keth'rezar, Oblivion's Grasp",
            difficulties = {
                Normal = {phases = {[1] = 0}},
                Heroic = {phases = {[1] = 0}},
                Mythic = {phases = {[1] = 0}}
            }
        },
        [3542] = {
            name = "Forgewatcher Eccutus",
            difficulties = {
                Normal = {phases = {[1] = 0}},
                Heroic = {phases = {[1] = 0}},
                Mythic = {phases = {[1] = 0}}
            }
        },
        [3543] = {
            name = "Vixilath",
            difficulties = {
                Normal = {phases = {[1] = 0}},
                Heroic = {phases = {[1] = 0}},
                Mythic = {phases = {[1] = 0}}
            }
        },
        [3545] = {
            name = "Gemellus Prime",
            difficulties = {
                Normal = {phases = {[1] = 0}},
                Heroic = {phases = {[1] = 0}},
                Mythic = {phases = {[1] = 0}}
            }
        },
        [3544] = {
            name = "The Oracle",
            difficulties = {
                Normal = {phases = {[1] = 0}},
                Heroic = {phases = {[1] = 0}},
                Mythic = {phases = {[1] = 0}}
            }
        },
        [3546] = {
            name = "Echo of Archaedas",
            difficulties = {
                Normal = {phases = {[1] = 0}},
                Heroic = {phases = {[1] = 0}},
                Mythic = {phases = {[1] = 0}}
            }
        },
        [3547] = {
            name = "Xal'atath",
            difficulties = {
                Normal = {phases = {[1] = 0}},
                Heroic = {phases = {[1] = 0}},
                Mythic = {phases = {[1] = 0}}
            }
        }
    }
}

for encounterID, data in pairs(PHASE_TIMER_DATA.encounters) do
    E:RegisterEncounterPhaseTimers(encounterID, data)
end
