local QBCore = nil

local function GetCore()
    if QBCore then
        return QBCore
    end

    local ok, core = pcall(function()
        return exports['mt_core']:GetCoreObject()
    end)

    if not ok or type(core) ~= "table" then
        ok, core = pcall(function()
            return exports['qb-core']:GetCoreObject()
        end)
    end

    if ok and type(core) == "table" then
        QBCore = core
    end

    return QBCore
end

local activeCalls = {}
DSP_ActiveUnits = DSP_ActiveUnits or {}
local activeUnits = DSP_ActiveUnits
local viewingPlayers = {}
local historyCases = {}

-- Helper: Get Player Object & Data
local function GetPlayer(src)
    local core = GetCore()
    if not core or not core.Functions then
        return nil
    end

    local ok, player = pcall(core.Functions.GetPlayer, src)
    if ok then
        return player
    end

    return nil
end

local function GetPlayerJob(src)
    local player = GetPlayer(src)
    if player and player.PlayerData and player.PlayerData.job then
        return player.PlayerData.job
    end
    return { name = "unemployed", label = "Unemployed" }
end

local function GetPlayerNameAndCallsign(src)
    local player = GetPlayer(src)
    if not player then
        return GetPlayerName(src) or "Officer", "UNIT-" .. src
    end

    local charInfo = player.PlayerData.charinfo or {}
    local metadata = player.PlayerData.metadata or {}

    local firstName = charInfo.firstname or "Unknown"
    local lastName  = charInfo.lastname or "User"
    local fullName  = string.format("%s %s", firstName, lastName)

    local callsign = metadata.callsign or ("UNIT-" .. src)
    return fullName, callsign
end

function DSP_IsJobAuthorized(job)
    if not job then return false end
    if type(job) == "table" then
        if job.type == "leo" or job.type == "ems" then return true end
        job = job.name
    end
    if not job or type(job) ~= "string" then return false end
    if DispatchConfig.Jobs[job] ~= nil then return true end
    local lower = job:lower()
    return lower == "police" or lower == "sheriff" or lower == "bcso" or lower == "sasp" or lower == "doc" or lower == "ambulance" or lower == "doctor" or lower == "lspd" or lower == "statepolice" or lower == "ranger"
end

local IsJobAuthorized = DSP_IsJobAuthorized

local function BroadcastCallSync()
    local callList = DSPView.Calls(activeCalls)

    for src in pairs(viewingPlayers) do
        TriggerClientEvent("mt_dispatch/client/callSync", src, callList)
    end
end

function DSP_BroadcastUnitSync()
    for src in pairs(viewingPlayers) do
        TriggerClientEvent("mt_dispatch/client/unitSync", src, DSPView.Units(activeUnits, src))
    end
end

local BroadcastUnitSync = DSP_BroadcastUnitSync

function DSP_SyncAllOnlineDutyUnits()
    local core = GetCore()
    local players = {}

    if core and core.Players and type(core.Players) == "table" then
        for src, p in pairs(core.Players) do
            local num = tonumber(src)
            if num then players[num] = p end
        end
    end

    if core and core.Functions then
        if type(core.Functions.GetPlayers) == "function" then
            local pIds = core.Functions.GetPlayers()
            for _, pId in ipairs(pIds or {}) do
                local sId = tonumber(pId)
                if sId and not players[sId] then
                    local p = core.Functions.GetPlayer(sId)
                    if p then players[sId] = p end
                end
            end
        elseif type(core.Functions.GetQBPlayers) == "function" then
            local qbPlayers = core.Functions.GetQBPlayers() or {}
            for sId, p in pairs(qbPlayers) do
                local num = tonumber(sId) or (p.PlayerData and p.PlayerData.source)
                if num and not players[num] then players[num] = p end
            end
        end
    end

    -- Fallback with FiveM GetPlayers() native
    local activeSvPlayers = GetPlayers()
    for _, sId in ipairs(activeSvPlayers or {}) do
        local numSrc = tonumber(sId)
        if numSrc and not players[numSrc] and core and core.Functions and core.Functions.GetPlayer then
            local p = core.Functions.GetPlayer(numSrc)
            if p then players[numSrc] = p end
        end
    end

    local currentOnlineSources = {}

    for pSrc, player in pairs(players) do
        pSrc = tonumber(pSrc) or (player.PlayerData and player.PlayerData.source)
        if pSrc and player and player.PlayerData then
            local job = player.PlayerData.job or {}
            local cid = player.PlayerData.citizenid

            local isDuty = (job.onduty == true or job.onduty == 1)
            if cid and type(DSP_GetRosterEmployee) == "function" then
                local emp = DSP_GetRosterEmployee(cid)
                if emp and emp.onDuty ~= nil then
                    isDuty = (emp.onDuty == true)
                end
            end

            if IsJobAuthorized(job) and isDuty then
                currentOnlineSources[pSrc] = true
                local name, callsign = GetPlayerNameAndCallsign(pSrc)
                local ped = GetPlayerPed(pSrc)
                local coords = nil
                if DoesEntityExist(ped) then
                    local pedCoords = GetEntityCoords(ped)
                    coords = { x = pedCoords.x, y = pedCoords.y, z = pedCoords.z, heading = GetEntityHeading(ped) }
                end

                if not activeUnits[pSrc] then
                    activeUnits[pSrc] = {
                        id           = pSrc,
                        source       = pSrc,
                        name         = name,
                        callsign     = callsign,
                        job          = job.name or "police",
                        jobLabel     = job.label or job.name or "Police",
                        grade        = (job.grade and (job.grade.name or job.grade.label)) or "Officer",
                        coords       = coords,
                        assignedCall = nil,
                        status       = "available",
                        speed        = 0,
                        updatedAt    = os.time()
                    }
                else
                    activeUnits[pSrc].name = name
                    activeUnits[pSrc].callsign = callsign
                    activeUnits[pSrc].job = job.name or activeUnits[pSrc].job
                    activeUnits[pSrc].jobLabel = job.label or job.name or activeUnits[pSrc].jobLabel
                    activeUnits[pSrc].grade = (job.grade and (job.grade.name or job.grade.label)) or activeUnits[pSrc].grade
                    if coords then
                        activeUnits[pSrc].coords = coords
                    end
                end
            else
                if activeUnits[pSrc] then
                    activeUnits[pSrc] = nil
                end
            end
        end
    end

    for uSrc in pairs(activeUnits) do
        if not currentOnlineSources[uSrc] then
            activeUnits[uSrc] = nil
        end
    end
end

-- Net Event: Create Alert
RegisterNetEvent("mt_dispatch/server/createAlert", function(data)
    local src = source
    if type(data) ~= "table" then return end

    local alertType = data.type
    if not alertType or alertType == "shots_fired" or not DispatchConfig.AlertTypes[alertType] then
        local code = tostring(data.code or "")
        local title = tostring(data.title or ""):lower()
        local msg = tostring(data.message or ""):lower()
        local job = tostring(data.job or ""):lower()
        if code == "10-47" or job == "ambulance" or title:find("medic") or title:find("injur") or title:find("ems") or title:find("help") or title:find("distress") or title:find("assistance") or msg:find("medic") or msg:find("assistance") or msg:find("injur") then
            alertType = "ambulance"
        elseif data.type and DispatchConfig.AlertTypes[data.type] then
            alertType = data.type
        else
            alertType = data.type or "shots_fired"
        end
    end

    local alertCfg  = DispatchConfig.AlertTypes[alertType] or DispatchConfig.AlertTypes["shots_fired"] or {}

    local callId = data.unique_id or ("call-" .. math.random(10000, 99999))
    local code   = data.code or alertCfg.title or "10-99"
    local title  = data.title or alertCfg.title or "Dispatch Call"

    local callObj = {
        id          = callId,
        callId      = callId,
        code        = code,
        type        = alertType,
        priority    = data.priority or alertCfg.priority or "normal",
        sound       = data.sound or alertCfg.sound or 1,
        title       = title,
        description = data.message or data.description or alertCfg.title or "Alert reported",
        message     = data.message,
        street      = data.street or "Unknown Location",
        coords      = data.coords,
        weapon      = data.weapon,
        vehicle     = data.vehicle,
        sex         = data.sex,
        blip        = alertCfg.blip or {},
        units       = {},
        stage       = "pending",
        createdAt   = os.time()
    }

    activeCalls[callId] = callObj

    -- Broadcast alert blip / notification to all online authorized job players
    local targetJobs = data.job_table or (data.job and { data.job }) or alertCfg.job_table or { "police" }
    local jobMap = {}
    for _, j in ipairs(targetJobs) do jobMap[j] = true end

    for _, playerSrc in ipairs(GetPlayers()) do
        playerSrc = tonumber(playerSrc)
        local job = GetPlayerJob(playerSrc)
        local jName = job.name or ""
        local jType = job.type or ""
        local isLeoEms = jType == 'leo' or jType == 'ems' or jName == 'police' or jName == 'ambulance' or jName == 'sheriff' or jName == 'bcso' or jName == 'sasp' or jName == 'doc' or jName == 'lspd'
        if isLeoEms or jobMap[jName] then
            TriggerClientEvent("mt_dispatch/client/alertAdded", playerSrc, callObj)
        end
    end

    BroadcastCallSync()
end)

-- Net Event: Unit Heartbeat
RegisterNetEvent("mt_dispatch/server/unitHeartbeat", function(data)
    local src = source
    local job = GetPlayerJob(src)
    local onDuty = (job.onduty == true or job.onduty == 1)

    if not IsJobAuthorized(job) or not onDuty then
        if activeUnits[src] then
            activeUnits[src] = nil
            BroadcastUnitSync()
        end
        return
    end

    local name, callsign = GetPlayerNameAndCallsign(src)

    local unitObj = activeUnits[src] or {
        id           = src,
        source       = src,
        name         = name,
        callsign     = callsign,
        job          = job.name,
        jobLabel     = job.label or job.name,
        assignedCall = nil,
        status       = "available"
    }

    if type(data.coords) == "table" then
        unitObj.coords = {
            x       = data.coords.x,
            y       = data.coords.y,
            z       = data.coords.z,
            heading = data.coords.heading,
        }
    end

    unitObj.name    = name
    unitObj.callsign = callsign
    unitObj.job     = job.name
    unitObj.jobLabel = job.label or job.name
    unitObj.grade   = job.grade and (job.grade.name or job.grade.label) or unitObj.grade
    unitObj.street  = data.street or unitObj.street
    unitObj.vehicle = data.vehicle or unitObj.vehicle
    unitObj.speed   = data.speed or 0
    unitObj.updatedAt = os.time()

    activeUnits[src] = unitObj
    BroadcastUnitSync()
end)

-- Net Event: Set Viewing
RegisterNetEvent("mt_dispatch/server/setViewing", function(isViewing)
    local src = source
    if isViewing then
        viewingPlayers[src] = true
    else
        viewingPlayers[src] = nil
    end
end)

-- Callback: Get Bootstrap Data
lib.callback.register("mt_dispatch/server/getBootstrap", function(source)
    local job = GetPlayerJob(source)
    if not IsJobAuthorized(job) then
        return nil
    end

    DSP_SyncAllOnlineDutyUnits()
    viewingPlayers[source] = true

    local name, callsign = GetPlayerNameAndCallsign(source)
    local jobConfig = DispatchConfig.Jobs[job.name] or {}

    return {
        player   = DSPView.Player(source, name, callsign, job),
        jobLabel = job.label or jobConfig.label or job.name or "Emergency Services",
        calls    = DSPView.Calls(activeCalls),
        units    = DSPView.Units(activeUnits, source),
        cameras  = {},
    }
end)

-- Callback: Respond to Call
lib.callback.register("mt_dispatch/server/respond", function(source, callId)
    local call = callId and activeCalls[callId]
    if not call then
        return { ok = false, message = "Call no longer exists" }
    end

    local unit = activeUnits[source]
    if not unit then
        local name, callsign = GetPlayerNameAndCallsign(source)
        local job = GetPlayerJob(source)
        unit = {
            id = source, source = source, name = name, callsign = callsign,
            job = job.name, status = "enroute", assignedCall = callId
        }
        activeUnits[source] = unit
    end

    unit.assignedCall = callId
    unit.status = "enroute"

    -- Add to call units list if not present
    local exists = false
    for _, uId in ipairs(call.units) do
        if uId == source then exists = true; break end
    end
    if not exists then
        call.units[#call.units + 1] = source
    end

    call.stage = "enroute"

    BroadcastCallSync()
    BroadcastUnitSync()

    TriggerClientEvent("mt_dispatch/client/assignment", source, {
        title   = "Call Responded",
        message = ("En route to %s (%s)"):format(call.title or call.code, call.street or "")
    })

    return { ok = true }
end)

-- Callback: Assign Units
lib.callback.register("mt_dispatch/server/assignUnits", function(source, callId, unitIds)
    local call = callId and activeCalls[callId]
    if not call then return { ok = false, message = "Call not found" } end

    for _, unitId in ipairs(unitIds or {}) do
        unitId = tonumber(unitId)
        if unitId then
            local unit = activeUnits[unitId]
            if unit then
                unit.assignedCall = callId
                unit.status = "assigned"

                local exists = false
                for _, uId in ipairs(call.units) do
                    if uId == unitId then exists = true; break end
                end
                if not exists then
                    call.units[#call.units + 1] = unitId
                end

                TriggerClientEvent("mt_dispatch/client/assignment", unitId, {
                    title   = "Dispatched to Call",
                    message = ("You were assigned to %s at %s"):format(call.title or call.code, call.street or "")
                })
            end
        end
    end

    BroadcastCallSync()
    BroadcastUnitSync()
    return { ok = true }
end)

-- Callback: Remove Unit
lib.callback.register("mt_dispatch/server/removeUnit", function(source, callId, unitId)
    unitId = tonumber(unitId)
    local call = callId and activeCalls[callId]

    if call then
        local newUnits = {}
        for _, uId in ipairs(call.units) do
            if uId ~= unitId then newUnits[#newUnits + 1] = uId end
        end
        call.units = newUnits
    end

    if unitId and activeUnits[unitId] then
        activeUnits[unitId].assignedCall = nil
        activeUnits[unitId].status = "available"

        TriggerClientEvent("mt_dispatch/client/assignment", unitId, {
            title   = "Call Unassigned",
            message = "You were unassigned from your current call."
        })
    end

    BroadcastCallSync()
    BroadcastUnitSync()
    return { ok = true }
end)

-- Callback: Confirm Call
lib.callback.register("mt_dispatch/server/confirmCall", function(source, callId, radioChannel)
    local call = callId and activeCalls[callId]
    if not call then return { ok = false } end

    call.confirmed = true
    call.radioChannel = radioChannel

    BroadcastCallSync()
    return { ok = true }
end)

-- Callback: Set Supervisor
lib.callback.register("mt_dispatch/server/setSupervisor", function(source, callId, unitId)
    local call = callId and activeCalls[callId]
    if not call then return { ok = false } end

    call.supervisor = unitId
    BroadcastCallSync()
    return { ok = true }
end)

-- Callback: Set Unit Role
lib.callback.register("mt_dispatch/server/setUnitRole", function(source, callId, unitId, role)
    local call = callId and activeCalls[callId]
    if not call then return { ok = false } end

    call.unitRoles = call.unitRoles or {}
    call.unitRoles[tostring(unitId)] = role

    BroadcastCallSync()
    return { ok = true }
end)

-- Callback: Reorder Case Units
lib.callback.register("mt_dispatch/server/reorderCaseUnits", function(source, callId, unitIds)
    local call = callId and activeCalls[callId]
    if not call then return { ok = false } end

    call.units = unitIds or call.units
    BroadcastCallSync()
    return { ok = true }
end)

-- Callback: Set Case Stage
lib.callback.register("mt_dispatch/server/setCaseStage", function(source, callId, stage)
    local call = callId and activeCalls[callId]
    if not call then return { ok = false } end

    call.stage = stage or call.stage
    BroadcastCallSync()
    return { ok = true }
end)

-- Callback: Close Call
lib.callback.register("mt_dispatch/server/closeCall", function(source, callId)
    local call = callId and activeCalls[callId]
    if not call then return { ok = false } end

    -- Archive to history
    historyCases[#historyCases + 1] = {
        id          = call.id,
        code        = call.code,
        title       = call.title,
        description = call.description,
        street      = call.street,
        closedAt    = os.time()
    }

    -- Remove blip across clients
    for _, playerSrc in ipairs(GetPlayers()) do
        TriggerClientEvent("mt_dispatch/client/alertRemoved", tonumber(playerSrc), callId)
    end

    -- Free assigned units
    for _, unitId in ipairs(call.units or {}) do
        if activeUnits[unitId] then
            activeUnits[unitId].assignedCall = nil
            activeUnits[unitId].status = "available"
        end
    end

    activeCalls[callId] = nil

    BroadcastCallSync()
    BroadcastUnitSync()
    return { ok = true }
end)

-- Callback: Search History
lib.callback.register("mt_dispatch/server/searchHistory", function(source, query, page)
    page = math.max(1, tonumber(page) or 1)
    local pageSize = DispatchConfig.HistoryPageSize or 12

    local filtered = {}
    for _, case in ipairs(historyCases) do
        if not query or query == "" or (case.title and case.title:lower():find(query:lower())) then
            filtered[#filtered + 1] = case
        end
    end

    local startIndex = (page - 1) * pageSize + 1
    local pageItems = {}
    for i = startIndex, math.min(#filtered, startIndex + pageSize - 1) do
        pageItems[#pageItems + 1] = filtered[i]
    end

    return {
        items      = pageItems,
        totalItems = #filtered,
        page       = page,
        totalPages = math.ceil(#filtered / pageSize)
    }
end)

-- Callback: Get History Case
lib.callback.register("mt_dispatch/server/getHistoryCase", function(source, caseId)
    for _, case in ipairs(historyCases) do
        if case.id == caseId then
            return case
        end
    end
    return nil
end)

-- Callback: Get Single Call
lib.callback.register("mt_dispatch/server/getCall", function(source, callId)
    return activeCalls[callId]
end)

-- Callback: Direct Message Unit
lib.callback.register("mt_dispatch/server/messageUnit", function(source, targetUnitId, message)
    targetUnitId = tonumber(targetUnitId)
    if not targetUnitId then return { ok = false, message = "Invalid unit" } end

    local senderName = GetPlayerNameAndCallsign(source)

    TriggerClientEvent("mt_dispatch/client/assignment", targetUnitId, {
        title   = ("Dispatch Msg from %s"):format(senderName),
        message = message
    })

    return { ok = true }
end)

-- Player Disconnect & Duty Cleanup
RegisterNetEvent("QBCore:Server:SetDuty", function(duty)
    local src = source
    if DSP_SyncAllOnlineDutyUnits then
        DSP_SyncAllOnlineDutyUnits()
    end
    BroadcastUnitSync()
end)

RegisterNetEvent("QBCore:Server:OnJobUpdate", function(source, job)
    if DSP_SyncAllOnlineDutyUnits then
        DSP_SyncAllOnlineDutyUnits()
    end
    BroadcastUnitSync()
end)

AddEventHandler("playerDropped", function()
    local src = source
    activeUnits[src] = nil
    viewingPlayers[src] = nil

    BroadcastUnitSync()
end)

-- Server Exports
local function TriggerServerAlert(data)
    TriggerEvent("mt_dispatch/server/createAlert", data)
end

exports("CreateAlert", TriggerServerAlert)
exports("createAlert", TriggerServerAlert)
exports("SendAlert", TriggerServerAlert)
exports("sendAlert", TriggerServerAlert)
exports("addCall", TriggerServerAlert)
exports("AddCall", TriggerServerAlert)
exports("CustomAlert", TriggerServerAlert)
exports("customAlert", TriggerServerAlert)
