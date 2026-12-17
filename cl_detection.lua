local currentJob = nil
local lastShootingTime = 0
local lastHeartbeatTime = 0
local isOnDuty = false

local WEAPON_GROUPS = {
    [`GROUP_PISTOL`] = "a handgun",
    [`GROUP_SMG`]    = "a submachine gun",
    [`GROUP_RIFLE`]  = "a rifle",
    [`GROUP_MG`]     = "a machine gun",
    [`GROUP_SHOTGUN`]= "a shotgun",
    [`GROUP_SNIPER`] = "a sniper rifle",
    [`GROUP_HEAVY`]  = "a heavy weapon",
    [`GROUP_THROWN`] = "an explosive"
}

local function IsJobAuthorized(jobName)
    if not jobName or type(jobName) ~= "string" then return false end
    if DispatchConfig.Jobs[jobName] ~= nil then return true end
    local lower = jobName:lower()
    return lower == "police" or lower == "sheriff" or lower == "bcso" or lower == "sasp" or lower == "doc" or lower == "ambulance" or lower == "doctor" or lower == "lspd" or lower == "statepolice" or lower == "ranger"
end

local function UpdatePlayerJob()
    local playerData = DSP.GetPlayerData()
    local job = playerData.job or {}
    currentJob = job.name

    local dutyState = job.onduty
    isOnDuty = (dutyState == true or dutyState == 1)
end

local function SendUnitHeartbeat(ped, nowTimer)
    if not isOnDuty or not currentJob or not IsJobAuthorized(currentJob) then
        return
    end

    if nowTimer and nowTimer < lastHeartbeatTime then
        return
    end

    local playerInfo = DSP.GetPlayerInfo()
    local inVehicle = GetVehiclePedIsIn(ped, false)
    local isMoving = GetEntitySpeed(ped) > 0.5

    local interval = isMoving and (DispatchConfig.UnitHeartbeat or 2000) or (DispatchConfig.UnitIdleHeartbeat or 5000)
    lastHeartbeatTime = (nowTimer or GetGameTimer()) + interval

    local vehName = nil
    if playerInfo.vehicle then
        local modelName = playerInfo.vehicle.model or "Vehicle"
        local plateName = playerInfo.vehicle.plate or ""
        vehName = string.format("%s %s", modelName, plateName)
    end

    local speedMph = (inVehicle ~= 0) and (GetEntitySpeed(inVehicle) * 2.236936) or 0

    TriggerServerEvent("mt_dispatch/server/unitHeartbeat", {
        coords  = playerInfo.coords,
        street  = playerInfo.street,
        vehicle = vehName,
        speed   = speedMph
    })
end

local function ShouldIgnoreShooting()
    if DispatchConfig.Detection.IgnorePolice and currentJob and (currentJob == "police" or currentJob == "sheriff" or currentJob == "bcso" or currentJob == "sasp") then
        return true
    end
    return false
end

local function GetWeaponGroupLabel(weaponHash)
    local group = GetWeapontypeGroup(weaponHash)
    return WEAPON_GROUPS[group] or "a firearm"
end

local function CheckShooting(ped, nowTimer)
    if nowTimer < lastShootingTime or ShouldIgnoreShooting() then
        return
    end

    local weaponHash = GetSelectedPedWeapon(ped)
    if DispatchConfig.Detection.IgnoredWeapons[weaponHash] then
        return
    end

    if DispatchConfig.Detection.IgnoreSilenced and IsPedCurrentWeaponSilenced(ped) then
        return
    end

    local cooldownMs = (DispatchConfig.Detection.ShootingCooldown or 30) * 1000
    lastShootingTime = nowTimer + cooldownMs

    local playerInfo = DSP.GetPlayerInfo()
    local inVehicle = IsPedInAnyVehicle(ped, false)
    local alertType = inVehicle and "vehicle_shots" or "shots_fired"
    local streetName = playerInfo.street

    local message = nil
    local weaponLabel = GetWeaponGroupLabel(weaponHash)

    if inVehicle then
        local vehModel = (playerInfo.vehicle and playerInfo.vehicle.model) or "vehicle"
        message = string.format("A %s firing %s from a %s near %s, heading %s",
            playerInfo.sex, weaponLabel, vehModel, streetName, playerInfo.direction)
    else
        message = string.format("A %s firing %s near %s",
            playerInfo.sex, weaponLabel, streetName)
    end

    TriggerEvent("mt_dispatch/client/createAlert", {
        type    = alertType,
        message = message,
        weapon  = weaponLabel,
        vehicle = playerInfo.vehicle
    })
end

-- Main Detection Thread
CreateThread(function()
    UpdatePlayerJob()

    while true do
        local sleep = 1000
        local isLoggedIn = true
        if LocalPlayer and LocalPlayer.state and LocalPlayer.state.isLoggedIn == false then
            isLoggedIn = false
        end

        if isLoggedIn then
            local ped = PlayerPedId()
            local isArmed = IsPedArmed(ped, 4)

            if isArmed then
                sleep = 0
            else
                sleep = 500
            end

            local nowTimer = GetGameTimer()
            SendUnitHeartbeat(ped, nowTimer)

            if isArmed and IsPedShooting(ped) then
                CheckShooting(ped, nowTimer)
            end
        end

        Wait(sleep)
    end
end)

-- Framework Event Handlers
RegisterNetEvent("QBCore:Client:OnPlayerLoaded", function()
    UpdatePlayerJob()
    if isOnDuty then
        lastHeartbeatTime = 0
        SendUnitHeartbeat(PlayerPedId(), GetGameTimer())
    end
end)

RegisterNetEvent("mt_core:client:onPlayerDataUpdate", function(pData)
    if pData and pData.job then
        currentJob = pData.job.name
        local dutyState = pData.job.onduty
        isOnDuty = (dutyState == true or dutyState == 1)
        if isOnDuty then
            lastHeartbeatTime = 0
            SendUnitHeartbeat(PlayerPedId(), GetGameTimer())
        end
    end
end)

RegisterNetEvent("QBCore:Client:OnJobUpdate", function(jobData)
    currentJob = jobData and jobData.name
    local dutyState = jobData and jobData.onduty
    isOnDuty = (dutyState == true or dutyState == 1)
    if isOnDuty then
        lastHeartbeatTime = 0
        SendUnitHeartbeat(PlayerPedId(), GetGameTimer())
    end
end)

RegisterNetEvent("QBCore:Client:SetDuty", function(dutyState)
    isOnDuty = (dutyState == true or dutyState == 1)
    if isOnDuty then
        lastHeartbeatTime = 0
        SendUnitHeartbeat(PlayerPedId(), GetGameTimer())
    end
end)

RegisterNetEvent("QBCore:Client:OnPlayerUnload", function()
    currentJob = nil
    isOnDuty = false
end)

RegisterNetEvent("mt_roster/client/employeePatch", function(data)
    if data and data.employee and data.employee.source == GetPlayerServerId(PlayerId()) then
        isOnDuty = (data.employee.onDuty == true)
        if isOnDuty then
            lastHeartbeatTime = 0
            SendUnitHeartbeat(PlayerPedId(), GetGameTimer())
        end
    end
end)

RegisterNetEvent("mt_dispatch/client/rosterEmployeePatch", function(data)
    if data and data.employee and data.employee.source == GetPlayerServerId(PlayerId()) then
        isOnDuty = (data.employee.onDuty == true)
        if isOnDuty then
            lastHeartbeatTime = 0
            SendUnitHeartbeat(PlayerPedId(), GetGameTimer())
        end
    end
end)
