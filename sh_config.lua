DispatchConfig = {
    Jobs = {
        police = {
            label = "LSPD",
            dispatch = true,
            alerts = true
        },
        lspd = {
            label = "LSPD",
            dispatch = true,
            alerts = true
        },
        sheriff = {
            label = "BCSO",
            dispatch = true,
            alerts = true
        },
        bcso = {
            label = "BCSO",
            dispatch = true,
            alerts = true
        },
        sasp = {
            label = "SASP",
            dispatch = true,
            alerts = true
        },
        statepolice = {
            label = "State Police",
            dispatch = true,
            alerts = true
        },
        ranger = {
            label = "Park Ranger",
            dispatch = true,
            alerts = true
        },
        doc = {
            label = "DOC",
            dispatch = true,
            alerts = true
        },
        ambulance = {
            label = "EMS",
            dispatch = true,
            alerts = true
        },
        doctor = {
            label = "Doctor",
            dispatch = true,
            alerts = true
        }
    },

    Keybind = "F9",
    CallLifetime = 300,
    AlertLifetime = 20,
    SourceCooldown = 3,
    DuplicateDistance = 35.0,
    DuplicateWindow = 8,
    UnitHeartbeat = 2000,
    UnitIdleHeartbeat = 5000,
    HistoryPageSize = 12,
    MaxMessageLength = 280,

    Detection = {
        ShootingCooldown = 30,
        IgnorePolice = true,
        IgnoreSilenced = true,
        IgnoredWeapons = {
            [`weapon_stungun`] = true,
            [`weapon_fireextinguisher`] = true,
            [`weapon_petrolcan`] = true
        }
    },

    AlertTypes = {
        shots_fired = {
            job_table = {"police"},
            title = "10-71 - Shots Fired",
            priority = "high",
            sound = 1,
            flash = 0,
            blip = {
                sprite = 110,
                scale = 1.0,
                colour = 1,
                flashes = true,
                text = "10-71 - Shots Fired",
                time = 5,
                radius = 65
            }
        },
        vehicle_shots = {
            job_table = {"police"},
            title = "10-71 - Shots Fired From Vehicle",
            priority = "high",
            sound = 1,
            flash = 0,
            blip = {
                sprite = 229,
                scale = 1.0,
                colour = 1,
                flashes = true,
                text = "10-71 - Vehicle Shooting",
                time = 5,
                radius = 80
            }
        },
        carjacking = {
            job_table = {"police"},
            title = "10-35 - Vehicle Carjacking",
            priority = "normal",
            sound = 1,
            flash = 0,
            blip = {
                sprite = 225,
                scale = 1.0,
                colour = 3,
                flashes = false,
                text = "10-35 - Carjacking",
                time = 5,
                radius = 45
            }
        },
        vehicle_theft = {
            job_table = {"police"},
            title = "10-35 - Vehicle Theft",
            priority = "normal",
            sound = 1,
            flash = 0,
            blip = {
                sprite = 225,
                scale = 1.0,
                colour = 3,
                flashes = false,
                text = "10-35 - Vehicle Theft",
                time = 5,
                radius = 45
            }
        },
        panic = {
            job_table = {"police", "ambulance"},
            title = "911 - Panic Button",
            priority = "high",
            sound = 1,
            flash = 1,
            blip = {
                sprite = 280,
                scale = 1.2,
                colour = 1,
                flashes = true,
                text = "911 - Panic Button",
                time = 8,
                radius = 0
            }
        },
        ambulance = {
            job_table = {"ambulance", "police"},
            title = "10-47 - Medical Assistance",
            priority = "high",
            sound = 1,
            flash = 1,
            blip = {
                sprite = 153,
                scale = 1.1,
                colour = 1,
                flashes = true,
                text = "10-47 - Medical Assistance",
                time = 8,
                radius = 40
            }
        },
        help_request = {
            job_table = {"ambulance", "police"},
            title = "10-47 - Medical Assistance",
            priority = "high",
            sound = 1,
            flash = 1,
            blip = {
                sprite = 153,
                scale = 1.1,
                colour = 1,
                flashes = true,
                text = "10-47 - Medical Assistance",
                time = 8,
                radius = 40
            }
        },
        injured_person = {
            job_table = {"ambulance", "police"},
            title = "10-47 - Injured Person",
            priority = "high",
            sound = 1,
            flash = 1,
            blip = {
                sprite = 153,
                scale = 1.1,
                colour = 1,
                flashes = true,
                text = "10-47 - Injured Person",
                time = 8,
                radius = 40
            }
        },
        house_robbery = {
            job_table = {"police"},
            title = "10-31 - House Robbery",
            priority = "high",
            sound = 1,
            flash = 1,
            blip = {
                sprite = 40,
                scale = 1.1,
                colour = 1,
                flashes = true,
                text = "10-31 - House Robbery",
                time = 8,
                radius = 45
            }
        },
        burglary = {
            job_table = {"police"},
            title = "10-31 - Burglary in Progress",
            priority = "high",
            sound = 1,
            flash = 1,
            blip = {
                sprite = 40,
                scale = 1.1,
                colour = 1,
                flashes = true,
                text = "10-31 - Burglary",
                time = 8,
                radius = 45
            }
        },
        store_robbery = {
            job_table = {"police"},
            title = "10-90 - Store Robbery",
            priority = "high",
            sound = 1,
            flash = 1,
            blip = {
                sprite = 52,
                scale = 1.1,
                colour = 1,
                flashes = true,
                text = "10-90 - Store Robbery",
                time = 8,
                radius = 45
            }
        }
    }
}
