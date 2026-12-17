local isRosterOpen = false
local isRosterFocused = false
local myJobName = nil
local mySelf = nil
local employeesMap = {}
local timerToken = 0
local lastPresenceString = nil

local PATROL_ZONES = {
    { kind = "police",   label = "Mission Row Station", coords = vec3(425.1, -979.5, 30.7),  radius = 120.0 },
    { kind = "hospital", label = "Pillbox Hospital",   coords = vec3(307.2, -595.3, 43.3),  radius = 130.0 },
    { kind = "prison",   label = "Bolingbroke Prison", coords = vec3(1845.0, 2585.0, 45.7), radius = 320.0 },
    { kind = "military", label = "Fort Zancudo",       coords = vec3(-2047.0, 3132.0, 32.8),radius = 600.0 },
    { kind = "sandy",    label = "Sandy Shores",       coords = vec3(1847.0, 3671.0, 33.7), radius = 700.0 },
    { kind = "paleto",   label = "Paleto Bay",         coords = vec3(-110.0, 6467.0, 31.6),  radius = 750.0 },
}

-- Helpers
local function IsAuthorizedToView()
    local pData = DSP.GetPlayerData()
    local job = (pData and pData.job) or {}
    local jName = tostring(job.name or ""):lower()
    local jType = tostring(job.type or ""):lower()
    return (jType == "leo" or jType == "ems" or (RosterConfig.Departments and RosterConfig.Departments[jName] ~= nil) or RosterConfig.Jobs[jName] ~= nil)
end

local function GetPatrolArea(coords)
    for _, zone in ipairs(PATROL_ZONES) do
        if #(coords - zone.coords) <= zone.radius then
            return { kind = zone.kind, label = zone.label }
        end
    end

    local zoneName = GetNameOfZone(coords.x, coords.y, coords.z)
    local zoneLabel = zoneName and GetLabelText(zoneName)

    if not zoneLabel or zoneLabel == "NULL" or zoneLabel == "" then
        zoneLabel = "Patrol Area"
    end

    return { kind = "other", label = zoneLabel }
end

local function GetTransportType(ped)
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 then
        return "foot"
    end

    local vehClass = GetVehicleClass(veh)
    if vehClass == 14 then
        return "boat"
    elseif vehClass == 15 or vehClass == 16 then
        return "aircraft"
    elseif vehClass == 6 or vehClass == 7 then
        return "sports"
    end

    return "vehicle"
end

-- Presence Loop
CreateThread(function()
    while true do
        if IsAuthorizedToView() then
            local ped = PlayerPedId()
            local coords = GetEntityCoords(ped)
            local area = GetPatrolArea(coords)
            local transport = GetTransportType(ped)

            local presenceKey = string.format("%s:%s:%s", area.kind, area.label, transport)
            if presenceKey ~= lastPresenceString then
                lastPresenceString = presenceKey
                TriggerServerEvent("mt_dispatch/server/updatePresence", {
                    location  = area,
                    transport = transport,
                })
            end
        end

        Wait(2500)
    end
end)

local function RosterPush(action, payload)
    if DSP and DSP.Push then
        return DSP.Push(action, payload or {})
    end
    return nil
end

local function ShowToast(data)
    if isRosterOpen then
        RosterPush("roster:toast", data)
    elseif DSP and DSP.Notify then
        DSP.Notify({
            type        = data.type,
            title       = data.title,
            description = data.message,
            duration    = 5000,
        })
    end
end

local function SetRosterFocus(focus)
    isRosterFocused = isRosterOpen and (focus == true)
    SetNuiFocus(isRosterFocused, isRosterFocused)
    SetNuiFocusKeepInput(false)
    RosterPush("roster:focus", { focused = isRosterFocused })
end

-- Disable attack/punch controls when focused so left-clicking clicks NUI, not ped punch
CreateThread(function()
    while true do
        local sleep = 500
        if isRosterOpen and isRosterFocused then
            sleep = 0
            DisableControlAction(0, 1, true)   -- Look Left/Right
            DisableControlAction(0, 2, true)   -- Look Up/Down
            DisableControlAction(0, 24, true)  -- Attack
            DisableControlAction(0, 25, true)  -- Aim
            DisableControlAction(0, 140, true) -- Light Attack (Punch)
            DisableControlAction(0, 141, true) -- Heavy Attack
            DisableControlAction(0, 142, true) -- Melee Attack (Punch)
            DisablePlayerFiring(PlayerPedId(), true)
        end
        Wait(sleep)
    end
end)

-- ESC key detection: closes focus when user presses ESC while roster is focused.
CreateThread(function()
    while true do
        Wait(0)
        if not isRosterOpen then
            Wait(500)
        elseif isRosterFocused and IsControlJustPressed(0, 322) then
            SetRosterFocus(false)
        end
    end
end)

local function GetEmployeesList()
    local list = {}
    for _, emp in pairs(employeesMap) do
        list[#list + 1] = emp
    end
    return list
end

local function UpdateSelf(selfData)
    if not mySelf or selfData.citizenid ~= mySelf.citizenid then
        return
    end

    local jobCfg = RosterConfig.Jobs[myJobName]
    local updated = {
        citizenid    = selfData.citizenid,
        name         = selfData.name,
        callsign     = selfData.callsign,
        rank         = selfData.rank,
        rankLevel    = selfData.rankLevel,
        onDuty       = selfData.onDuty,
        isCommander  = selfData.isCommander,
        isDispatch   = selfData.isDispatch,
        onBreak      = selfData.onBreak,
        canCommander = selfData.rankLevel >= (jobCfg and jobCfg.commanderGrade or 999),
        canDispatch  = selfData.rankLevel >= (jobCfg and jobCfg.dispatchGrade or 999),
    }

    mySelf = updated
    RosterPush("roster:self", { self = mySelf })
end

local function SetBootstrapData(bootstrap)
    myJobName = bootstrap.job
    mySelf    = bootstrap.self
    employeesMap = {}

    for _, emp in ipairs(bootstrap.employees or {}) do
        emp.isMe = (mySelf and emp.citizenid == mySelf.citizenid)
        employeesMap[emp.citizenid] = emp
    end
end

local function StartDutyTimer(token)
    SetTimeout(60000, function()
        if not isRosterOpen or token ~= timerToken then
            return
        end

        for _, emp in pairs(employeesMap) do
            if emp.onDuty then
                emp.dutyTime = (emp.dutyTime or 0) + 1
            end
        end

        RosterPush("roster:employees", { employees = GetEmployeesList() })
        StartDutyTimer(token)
    end)
end

local function OpenRoster()
    if isRosterOpen then
        return true
    end

    if not IsAuthorizedToView() then
        if DSP and DSP.Notify then
            DSP.Notify({
                type        = "error",
                title       = "Access Denied",
                description = "Department Roster is restricted to active Emergency Services personnel.",
                duration    = 4000,
            })
        end
        return false
    end

    local bootstrap = lib.callback.await("mt_dispatch/server/getRosterBootstrap", false)
    if not bootstrap then
        bootstrap = lib.callback.await("mt_roster/server/getBootstrap", false)
    end

    if not bootstrap then
        if DSP and DSP.Notify then
            DSP.Notify({
                type        = "error",
                title       = "Access Denied",
                description = "Your current job is not authorized to access the Department Roster.",
                duration    = 4000,
            })
        end
        return false
    end

    SetBootstrapData(bootstrap)
    isRosterOpen    = true
    isRosterFocused = false

    RosterPush("roster:open", bootstrap)

    timerToken = timerToken + 1
    StartDutyTimer(timerToken)

    return true
end

local function CloseRoster()
    if not isRosterOpen then
        return false
    end

    TriggerServerEvent("mt_dispatch/server/setRosterViewing", false)
    TriggerServerEvent("mt_roster/server/setViewing", false)
    SetRosterFocus(false)
    RosterPush("roster:close", {})

    isRosterOpen    = false
    myJobName       = nil
    mySelf          = nil
    employeesMap    = {}

    timerToken = timerToken + 1
    return true
end

local function RefreshRoster()
    if not IsAuthorizedToView() then
        CloseRoster()
        return nil
    end

    local bootstrap = lib.callback.await("mt_dispatch/server/getRosterBootstrap", false)
    if not bootstrap then
        bootstrap = lib.callback.await("mt_roster/server/getBootstrap", false)
    end

    if not bootstrap then
        CloseRoster()
        return nil
    end

    SetBootstrapData(bootstrap)
    return bootstrap
end


local function HandleRosterResponse(res, skipToast)
    if type(res) ~= "table" then
        ShowToast({
            type    = "error",
            title   = "Roster error",
            message = "The roster did not return a valid response.",
        })
        return
    end

    if res.ok and skipToast then
        return
    end

    ShowToast({
        type    = res.ok and "success" or "error",
        title   = res.ok and "Roster updated" or "Action refused",
        message = res.message or "",
    })
end

local function RestoreRosterFocus()
    if isRosterFocused and isRosterOpen then
        SetRosterFocus(true)
    end
end

-- Keybinds & Commands
RegisterCommand("roster", function()
    if isRosterOpen then
        CloseRoster()
    else
        OpenRoster()
    end
end, false)

RegisterKeyMapping("roster", "Toggle Police Hub Roster", "keyboard", "EQUALS")

RegisterCommand("rosterfocus", function()
    if isRosterOpen then
        SetRosterFocus(not isRosterFocused)
    end
end, false)

RegisterKeyMapping("rosterfocus", "Toggle Roster Cursor Focus", "keyboard", "F11")

-- NUI Callbacks
RegisterNUICallback("roster:close", function(_, cb)
    CloseRoster()
    cb({ ok = true })
end)

RegisterNUICallback("roster:unfocus", function(_, cb)
    SetRosterFocus(false)
    cb({ ok = true })
end)

-- roster:focus is sent by the JS bundle when clicking interactive elements
RegisterNUICallback("roster:focus", function(_, cb)
    SetRosterFocus(true)
    cb({ ok = true })
end)

RegisterNUICallback("roster:refresh", function(_, cb)
    cb(RefreshRoster())
end)

RegisterNUICallback("roster:toggleDuty", function(_, cb)
    local res = lib.callback.await("mt_dispatch/server/rosterToggleDuty", false)
    if not res then res = lib.callback.await("mt_roster/server/toggleDuty", false) end
    HandleRosterResponse(res)
    cb(res)
end)

RegisterNUICallback("roster:changeCallsign", function(data, cb)
    local newCallsign = nil
    if type(data) == "table" and (data.callsign or data.value or data.text) then
        newCallsign = data.callsign or data.value or data.text
    elseif type(data) == "string" and data ~= "" then
        newCallsign = data
    else
        local dialog = lib.inputDialog("Change Callsign", {
            {
                type        = "input",
                label       = "New Callsign / Unit Code",
                placeholder = "e.g. 101, A-12, UNIT-1",
                required    = true,
            }
        })
        RestoreRosterFocus()
        if dialog and dialog[1] then
            newCallsign = dialog[1]
        end
    end

    if not newCallsign or newCallsign == "" then
        cb({ ok = false, message = "Cancelled" })
        return
    end

    local res = lib.callback.await("mt_dispatch/server/rosterChangeCallsign", false, newCallsign)
    if not res then res = lib.callback.await("mt_roster/server/changeCallsign", false, newCallsign) end
    HandleRosterResponse(res)
    cb(res or { ok = true })
end)

RegisterNUICallback("roster:takeCommander", function(_, cb)
    local res = lib.callback.await("mt_dispatch/server/rosterRequestCommander", false)
    if not res then res = lib.callback.await("mt_roster/server/requestCommander", false) end
    HandleRosterResponse(res)
    cb(res)
end)

RegisterNUICallback("roster:takeDispatch", function(_, cb)
    local res = lib.callback.await("mt_dispatch/server/rosterRequestDispatch", false)
    if not res then res = lib.callback.await("mt_roster/server/requestDispatch", false) end
    HandleRosterResponse(res)
    cb(res)
end)

RegisterNUICallback("roster:takeBreak", function(_, cb)
    local res = lib.callback.await("mt_dispatch/server/rosterToggleBreak", false)
    if not res then res = lib.callback.await("mt_roster/server/toggleBreak", false) end
    HandleRosterResponse(res)
    cb(res)
end)

RegisterNUICallback("roster:panic", function(_, cb)
    local coords = GetEntityCoords(cache.ped)
    local streetHash, crossingHash = GetStreetNameAtCoord(coords.x, coords.y, coords.z)
    local street = GetStreetNameFromHashKey(streetHash) or "Los Santos"
    local crossing = crossingHash and GetStreetNameFromHashKey(crossingHash)
    if crossing and crossing ~= "" then
        street = street .. " / " .. crossing
    end
    local zone = GetLabelText(GetNameOfZone(coords.x, coords.y, coords.z))
    if zone and zone ~= "NULL" and zone ~= "" then
        street = street .. " (" .. zone .. ")"
    end

    local payload = {
        coords = { x = coords.x, y = coords.y, z = coords.z },
        street = street
    }

    local res = lib.callback.await("mt_dispatch/server/rosterTogglePanic", false, payload)
    if not res then res = lib.callback.await("mt_roster/server/togglePanic", false, payload) end
    HandleRosterResponse(res)
    cb(res)
end)

RegisterNUICallback("roster:chat", function(data, cb)
    local message = data and data.message
    local res = lib.callback.await("mt_dispatch/server/rosterSendChat", false, message)
    if not res then res = lib.callback.await("mt_roster/server/sendChat", false, message) end
    HandleRosterResponse(res, true)
    cb(res)
end)

RegisterNUICallback("roster:playSound", function(data, cb)
    local soundName = (data and data.sound) or "SELECT"
    local soundSet  = (data and data.soundSet) or "HUD_FRONTEND_DEFAULT_SOUNDSET"
    PlaySoundFrontend(-1, soundName, soundSet, true)
    cb({ ok = true })
end)

-- Net Events
RegisterNetEvent("mt_roster/client/employeePatch", function(patch)
    if not isRosterOpen or type(patch) ~= "table" then
        return
    end

    if patch.operation == "remove" then
        employeesMap[patch.citizenid] = nil
    elseif patch.operation == "upsert" then
        if type(patch.employee) == "table" then
            local emp = patch.employee
            emp.isMe = (mySelf and emp.citizenid == mySelf.citizenid)
            employeesMap[emp.citizenid] = emp
            UpdateSelf(emp)
        end
    end

    RosterPush("roster:employees", { employees = GetEmployeesList() })
end)

RegisterNetEvent("mt_dispatch/client/rosterEmployeePatch", function(patch)
    TriggerEvent("mt_roster/client/employeePatch", patch)
end)

RegisterNetEvent("mt_roster/client/chat", function(chatMessage)
    if isRosterOpen and type(chatMessage) == "table" then
        RosterPush("roster:chat", chatMessage)
    end
end)

RegisterNetEvent("mt_dispatch/client/rosterChat", function(chatMessage)
    TriggerEvent("mt_roster/client/chat", chatMessage)
end)

RegisterNetEvent("mt_roster/client/toast", function(toastData)
    if type(toastData) == "table" then
        ShowToast(toastData)
    end
end)

RegisterNetEvent("mt_dispatch/client/rosterToast", function(toastData)
    if type(toastData) == "table" then
        ShowToast(toastData)
    end
end)

RegisterNetEvent("mt_dispatch/client/toast", function(toastData)
    if type(toastData) == "table" then
        ShowToast(toastData)
    end
end)

RegisterNetEvent("mt_dispatch/client/rosterOpen", OpenRoster)
RegisterNetEvent("mt_dispatch/client/rosterClose", CloseRoster)

RegisterNetEvent("QBCore:Client:OnPlayerUnload", CloseRoster)

RegisterNetEvent("QBCore:Client:OnJobUpdate", function(jobData)
    if not isRosterOpen then
        return
    end

    if not jobData or not RosterConfig.Jobs[jobData.name] then
        CloseRoster()
        return
    end

    local bootstrap = RefreshRoster()
    if bootstrap then
        RosterPush("roster:open", bootstrap)
    end
end)

AddEventHandler("onResourceStop", function(resourceName)
    if resourceName == GetCurrentResourceName() then
        if isRosterOpen then
            TriggerServerEvent("mt_dispatch/server/setRosterViewing", false)
        end
        SetRosterFocus(false)
    end
end)

-- Exports
exports("OpenRoster", OpenRoster)
exports("CloseRoster", CloseRoster)
exports("SetRosterFocus", SetRosterFocus)
exports("IsRosterOpen", function() return isRosterOpen end)
