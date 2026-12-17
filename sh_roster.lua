RosterConfig = {
    Jobs = {
        police = {
            commanderGrade = 4,
            dispatchGrade = 2,
        },
        lspd = {
            commanderGrade = 4,
            dispatchGrade = 2,
        },
        sheriff = {
            commanderGrade = 4,
            dispatchGrade = 2,
        },
        bcso = {
            commanderGrade = 4,
            dispatchGrade = 2,
        },
        sasp = {
            commanderGrade = 4,
            dispatchGrade = 2,
        },
        statepolice = {
            commanderGrade = 4,
            dispatchGrade = 2,
        },
        ranger = {
            commanderGrade = 4,
            dispatchGrade = 2,
        },
        doc = {
            commanderGrade = 4,
            dispatchGrade = 2,
        },
        ambulance = {
            commanderGrade = 4,
            dispatchGrade = 2,
        },
        doctor = {
            commanderGrade = 4,
            dispatchGrade = 2,
        },
    },

    Departments = {
        police      = "leo",
        lspd        = "leo",
        sheriff     = "leo",
        bcso        = "leo",
        sasp        = "leo",
        statepolice = "leo",
        ranger      = "leo",
        doc         = "leo",
        ambulance   = "ems",
        doctor      = "ems",
    },

    DepartmentLabels = {
        leo = "Police Department",
        ems = "Emergency Medical Services",
    },

    Keybinds = {
        roster = "EQUALS",
        focus  = "F11",
    },

    ShowOffDuty        = true,
    AllowDualRoles     = false,
    BreakDuration      = 5,
    PanicDuration      = 30,
    RoleRequestTimeout = 15,

    ChatHistoryLimit   = 100,
    ChatMaxLength      = 280,
    ChatCooldown       = 1000,

    Callsign = {
        minLength = 2,
        maxLength = 8,
        pattern   = "^[A-Z0-9%-]+$",
    },

    Badges = {
        fto        = { label = "Field Training Officer", icon = "chalkboard-user",  color = "#38bdf8" },
        swat       = { label = "SWAT",                   icon = "shield-halved",    color = "#ef4444" },
        k9         = { label = "K9 Handler",             icon = "dog",              color = "#a855f7" },
        detective  = { label = "Detective",              icon = "magnifying-glass", color = "#f59e0b" },
        traffic    = { label = "Traffic",                icon = "car-burst",        color = "#84cc16" },
        pilot      = { label = "Air Unit",               icon = "helicopter",       color = "#22d3ee" },
        medic      = { label = "Field Medic",            icon = "kit-medical",      color = "#f43f5e" },
        supervisor = { label = "Supervisor",             icon = "star",             color = "#dcaa3e" },
    },
}
