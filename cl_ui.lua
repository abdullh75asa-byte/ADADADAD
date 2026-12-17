local isDispatchOpen = false
local cachedCalls = {}
local cachedUnits = {}

local DispatchPush = DSP.Push

local function SetDispatchFocus(enabled)
    DSP.SetFocus(enabled == true)
end

local function MapCalls(callList)
    cachedCalls = {}
    for _, call in ipairs(callList or {}) do
        if call and call.id then
            cachedCalls[call.id] = call
        end
    end
end

local function MapUnits(unitList)
    cachedUnits = {}
    for _, unit in ipairs(unitList or {}) do
        if unit and unit.id then
            cachedUnits[unit.id] = unit
        end
    end
end

local function IsAuthorizedToView()
    local pData = DSP.GetPlayerData()
    local job = (pData and pData.job) or {}
    local jName = tostring(job.name or ""):lower()
    local jType = tostring(job.type or ""):lower()
    return (jType == "leo" or jType == "ems" or (DispatchConfig.Jobs and DispatchConfig.Jobs[jName] ~= nil))
end

local function OpenDispatch()
    if isDispatchOpen then return true end

    if not IsAuthorizedToView() then
        DSP.Notify({
            type        = "error",
            title       = "Access Denied",
            description = "Dispatch CAD is restricted to active Emergency Services personnel.",
            duration    = 4000
        })
        return false
    end

    local bootstrap = lib.callback.await("mt_dispatch/server/getBootstrap", false)
    if not bootstrap then
        DSP.Notify({
            type        = "error",
            title       = "Access Denied",
            description = "Your current job is not authorized to access the Dispatch CAD.",
            duration    = 4000
        })
        return false
    end

    MapCalls(bootstrap.calls)
    MapUnits(bootstrap.units)

    isDispatchOpen = true
    DispatchPush("dispatch:open", bootstrap)
    SetDispatchFocus(true)

    return true
end

local function CloseDispatch()
    if not isDispatchOpen then return false end

    TriggerServerEvent("mt_dispatch/server/setViewing", false)
    SetDispatchFocus(false)
    DispatchPush("dispatch:close", {})

    isDispatchOpen = false
    cachedCalls = {}
    cachedUnits = {}

    return true
end

-- Commands & Keybinds for Dispatch Map
RegisterCommand("cadmap", function()
    if isDispatchOpen then
        CloseDispatch()
    else
        OpenDispatch()
    end
end, false)

RegisterCommand("cad", function()
    if isDispatchOpen then
        CloseDispatch()
    else
        OpenDispatch()
    end
end, false)

RegisterKeyMapping("cadmap", "Open Dispatch Map", "keyboard", "F9")

-- NUI Callbacks
RegisterNUICallback("dispatch:open", function(data, cb)
    local bootstrap = lib.callback.await("mt_dispatch/server/getBootstrap", false)
    if bootstrap then
        MapCalls(bootstrap.calls)
    end
    cb(bootstrap or {})
end)

RegisterNUICallback("dispatch:close", function(_, cb)
    CloseDispatch()
    cb({ ok = true })
end)

RegisterNUICallback("dispatch:respond", function(data, cb)
    local callId = data and data.callId
    local res = lib.callback.await("mt_dispatch/server/respond", false, callId)
    cb(res)
end)

RegisterNUICallback("dispatch:assignUnit", function(data, cb)
    local callId = data and data.callId
    local unitId = data and data.unitId
    local res = lib.callback.await("mt_dispatch/server/assignUnits", false, callId, { unitId })
    cb(res)
end)

RegisterNUICallback("dispatch:assignUnits", function(data, cb)
    local callId = data and data.callId
    local unitIds = data and data.unitIds
    local res = lib.callback.await("mt_dispatch/server/assignUnits", false, callId, unitIds)
    cb(res)
end)

RegisterNUICallback("dispatch:unassignUnit", function(data, cb)
    local unitId = tonumber(data and data.unitId)
    local unit = unitId and cachedUnits[unitId]
    local callId = unit and unit.assignedCall

    local res = lib.callback.await("mt_dispatch/server/removeUnit", false, callId, data and data.unitId)
    cb(res)
end)

RegisterNUICallback("dispatch:removeUnit", function(data, cb)
    local callId = data and data.callId
    local unitId = data and data.unitId
    local res = lib.callback.await("mt_dispatch/server/removeUnit", false, callId, unitId)
    cb(res)
end)

RegisterNUICallback("dispatch:confirm", function(data, cb)
    local callId = data and data.callId
    local radioChannel = data and data.radioChannel
    local res = lib.callback.await("mt_dispatch/server/confirmCall", false, callId, radioChannel)
    cb(res)
end)

RegisterNUICallback("dispatch:setSupervisor", function(data, cb)
    local callId = data and data.callId
    local unitId = data and data.unitId
    local res = lib.callback.await("mt_dispatch/server/setSupervisor", false, callId, unitId)
    cb(res)
end)

RegisterNUICallback("dispatch:setUnitRole", function(data, cb)
    local callId = data and data.callId
    local unitId = data and data.unitId
    local role = data and data.role
    local res = lib.callback.await("mt_dispatch/server/setUnitRole", false, callId, unitId, role)
    cb(res)
end)

RegisterNUICallback("dispatch:reorderCaseUnits", function(data, cb)
    local callId = data and data.callId
    local unitIds = data and data.unitIds
    local res = lib.callback.await("mt_dispatch/server/reorderCaseUnits", false, callId, unitIds)
    cb(res)
end)

RegisterNUICallback("dispatch:setCaseStage", function(data, cb)
    local callId = data and data.callId
    local stage = data and data.stage
    local res = lib.callback.await("mt_dispatch/server/setCaseStage", false, callId, stage)
    cb(res)
end)

RegisterNUICallback("dispatch:deleteCall", function(data, cb)
    local callId = data and data.callId
    local res = lib.callback.await("mt_dispatch/server/closeCall", false, callId)
    cb(res)
end)

RegisterNUICallback("dispatch:history", function(data, cb)
    local query = data and data.query
    local page = data and data.page
    local res = lib.callback.await("mt_dispatch/server/searchHistory", false, query, page)
    cb(res)
end)

RegisterNUICallback("dispatch:historyDetail", function(data, cb)
    local caseId = data and data.caseId
    local res = lib.callback.await("mt_dispatch/server/getHistoryCase", false, caseId)
    cb(res)
end)

RegisterNUICallback("dispatch:setWaypoint", function(data, cb)
    local callId = data and data.callId
    local call = cachedCalls[callId]

    if not call then
        call = lib.callback.await("mt_dispatch/server/getCall", false, callId)
    end

    if call and call.coords then
        SetNewWaypoint(call.coords.x + 0.0, call.coords.y + 0.0)
        cb({ ok = true })
    else
        cb({ ok = false, code = "not_found" })
    end
end)

RegisterNUICallback("dispatch:locateUnit", function(data, cb)
    local unitId = tonumber(data and data.unitId)
    local unit = unitId and cachedUnits[unitId]

    if unit and unit.coords then
        SetNewWaypoint(unit.coords.x + 0.0, unit.coords.y + 0.0)
        cb({ ok = true })
    else
        cb({ ok = false, code = "not_found" })
    end
end)

RegisterNUICallback("dispatch:messageUnit", function(data, cb)
    local dialog = DSP.InputDialog("Message Unit", {
        {
            type     = "textarea",
            label    = "Message",
            required = true,
            max      = DispatchConfig.MaxMessageLength or 280
        }
    })

    -- The dialog drops NUI focus on close; the board underneath still needs it.
    SetDispatchFocus(true)

    if not dialog or not dialog[1] then
        cb({ ok = false, code = "cancelled" })
        return
    end

    local unitId = data and data.unitId
    local res = lib.callback.await("mt_dispatch/server/messageUnit", false, unitId, dialog[1])
    cb(res)
end)

RegisterNUICallback("dispatch:playSound", function(data, cb)
    local soundName = (data and data.sound) or "SELECT"
    local soundSet = (data and data.soundSet) or "HUD_FRONTEND_DEFAULT_SOUNDSET"

    PlaySoundFrontend(-1, soundName, soundSet, true)
    cb({ ok = true })
end)

-- Unimplemented / Stubbed NUI Callbacks
for _, cbName in ipairs({ "dispatch:watchCamera", "dispatch:changeCamera", "dispatch:camZoom", "dispatch:camRadar" }) do
    RegisterNUICallback(cbName, function(_, cb)
        cb({ ok = false, code = "unavailable" })
    end)
end

-- Network Sync Events
RegisterNetEvent("mt_dispatch/client/callSync", function(calls)
    MapCalls(calls)
    if isDispatchOpen then
        DispatchPush("dispatch:calls", { calls = calls })
    end
end)

RegisterNetEvent("mt_dispatch/client/unitSync", function(units)
    MapUnits(units)
    if isDispatchOpen then
        DispatchPush("dispatch:units", { units = units })
    end
end)

RegisterNetEvent("mt_dispatch/client/assignment", function(data)
    DSP.Notify({
        type        = "inform",
        title       = data.title or "Dispatch assignment",
        description = data.message or "Your assignment has changed.",
        duration    = 4000
    })
end)

RegisterNetEvent("mt_dispatch/client/open", OpenDispatch)
RegisterNetEvent("mt_dispatch/client/close", CloseDispatch)

RegisterNetEvent("QBCore:Client:OnPlayerUnload", CloseDispatch)

AddEventHandler("onResourceStop", function(resourceName)
    if resourceName == GetCurrentResourceName() then
        if isDispatchOpen then
            TriggerServerEvent("mt_dispatch/server/setViewing", false)
            SetDispatchFocus(false)
        end
    end
end)

exports("OpenDispatch", OpenDispatch)
exports("CloseDispatch", CloseDispatch)
exports("IsDispatchOpen", function() return isDispatchOpen end)

-- Dispatch Alerts Repositioning System
local isMoveModeActive = false

local function ToggleDispatchMoveMode()
    isMoveModeActive = not isMoveModeActive
    SetNuiFocus(isMoveModeActive, isMoveModeActive)
    SendNUIMessage({ action = "dispatch:toggleMoveAlerts" })
end

RegisterCommand("movedispatch", ToggleDispatchMoveMode, false)
RegisterCommand("dispatchpos", ToggleDispatchMoveMode, false)
RegisterKeyMapping("movedispatch", "Move / Reposition Dispatch Alerts", "keyboard", "F10")

RegisterNUICallback("dispatch:closeMoveMode", function(_, cb)
    isMoveModeActive = false
    SetNuiFocus(false, false)
    cb({ ok = true })
end)

TriggerEvent('chat:addSuggestion', '/movedispatch', 'Move and reposition the dispatch alerts on your screen (or press F10)', {})
TriggerEvent('chat:addSuggestion', '/dispatchpos', 'Move and reposition the dispatch alerts on your screen', {})
