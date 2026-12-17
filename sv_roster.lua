local QBCore = nil

local function GetCore()
    if QBCore then return QBCore end
    local ok, core = pcall(function() return exports['mt_core']:GetCoreObject() end)
    if not ok or type(core) ~= "table" then
        ok, core = pcall(function() return exports['qb-core']:GetCoreObject() end)
    end
    if ok and type(core) == "table" then QBCore = core end
    return QBCore
end

local rosterEmployees = {}
local rosterViewing = {} -- [source] = "leo" | "ems"
local roleRequests = {}

local function GetPlayer(src)
    local core = GetCore()
    if core and core.Functions then
        return core.Functions.GetPlayer(src)
    end
    return nil
end

local function GetPlayerDepartment(job)
    if not job then return nil end
    local jName = ""
    local jType = ""
    if type(job) == "table" then
        jName = tostring(job.name or ""):lower()
        jType = tostring(job.type or ""):lower()
    else
        jName = tostring(job):lower()
    end

    if jType == "ems" or jName == "ambulance" or jName == "doctor" or jName == "paramedic" or jName == "ems" then
        return "ems"
    end

    if jType == "leo" or jName == "police" or jName == "lspd" or jName == "sheriff" or jName == "bcso" or jName == "sasp" or jName == "statepolice" or jName == "ranger" or jName == "doc" then
        return "leo"
    end

    return nil
end

local function IsJobAllowed(job)
    return GetPlayerDepartment(job) ~= nil
end

local function GetDepartmentLabel(dept, jobName)
    if dept == "ems" then
        return "Emergency Medical Services"
    end

    local j = tostring(jobName or ""):lower()
    if j == "sheriff" or j == "bcso" then
        return "Sheriff's Office"
    elseif j == "sasp" or j == "statepolice" then
        return "State Police"
    elseif j == "ranger" then
        return "Park Rangers"
    elseif j == "doc" then
        return "Department of Corrections"
    end

    return "Police Department"
end

local function GetEmployeeData(src)
    local player = GetPlayer(src)
    if not player or not player.PlayerData then
        return nil
    end

    local pData = player.PlayerData
    local charInfo = pData.charinfo or {}
    local job = pData.job or {}
    local metadata = pData.metadata or {}

    local dept = GetPlayerDepartment(job)
    if not dept then
        return nil
    end

    local fullName = string.format("%s %s", charInfo.firstname or "Unknown", charInfo.lastname or "User")
    local callsign = metadata.callsign or ("UNIT-" .. src)
    local rankName = (job.grade and (job.grade.name or job.grade.label)) or "Officer"
    local rankLevel = (job.grade and job.grade.level) or 0
    local onDuty = (job.onduty == true or job.onduty == 1)

    local citizenid = pData.citizenid or ("CID_" .. src)
    local jobCfg = RosterConfig.Jobs[job.name] or {}

    local emp = rosterEmployees[citizenid] or {
        citizenid   = citizenid,
        source      = src,
        name        = fullName,
        callsign    = callsign,
        rank        = rankName,
        rankLevel   = rankLevel,
        onDuty      = onDuty,
        isCommander = false,
        isDispatch  = false,
        onBreak     = false,
        dutyTime    = 0,
        badges      = {},
        location    = { kind = "other", label = "Patrol Area" },
        transport   = "foot",
    }

    emp.source          = src
    emp.name            = fullName
    emp.callsign        = callsign
    emp.rank            = rankName
    emp.rankLevel       = rankLevel
    emp.onDuty          = onDuty
    emp.job             = job.name
    emp.jobLabel        = job.label or job.name
    emp.department      = dept
    emp.departmentLabel = GetDepartmentLabel(dept, job.name)
    emp.badges          = emp.badges or {}
    emp.canCommander    = rankLevel >= (jobCfg.commanderGrade or 999)
    emp.canDispatch     = rankLevel >= (jobCfg.dispatchGrade or 999)

    rosterEmployees[citizenid] = emp
    return emp, job.name, dept
end

local function BroadcastEmployeePatch(op, citizenid, emp)
    local dept = emp and emp.department
    for src, vDept in pairs(rosterViewing) do
        if not dept or vDept == dept then
            TriggerClientEvent("mt_roster/client/employeePatch", src, {
                operation = op,
                citizenid = citizenid,
                employee  = emp,
            })
            TriggerClientEvent("mt_dispatch/client/rosterEmployeePatch", src, {
                operation = op,
                citizenid = citizenid,
                employee  = emp,
            })
        end
    end
end

local function GetEmployeesForDepartment(targetDept)
    local list = {}
    local seen = {}
    local core = GetCore()

    if core and core.Functions then
        local players = {}
        if type(core.Functions.GetQBPlayers) == "function" then
            players = core.Functions.GetQBPlayers() or {}
        elseif type(core.Functions.GetPlayers) == "function" then
            local pIds = core.Functions.GetPlayers()
            for _, pId in ipairs(pIds or {}) do
                local p = core.Functions.GetPlayer(tonumber(pId))
                if p then players[tonumber(pId)] = p end
            end
        end

        for src, p in pairs(players) do
            src = tonumber(src) or (p.PlayerData and p.PlayerData.source)
            if src and p and p.PlayerData then
                local pDept = GetPlayerDepartment(p.PlayerData.job)
                if pDept == targetDept then
                    GetEmployeeData(src)
                end
            end
        end
    end

    for cid, emp in pairs(rosterEmployees) do
        if emp.department == targetDept and not seen[cid] then
            seen[cid] = true
            list[#list + 1] = emp
        end
    end
    return list
end

-- Roster Bootstrap Callback
local function HandleGetBootstrap(source)
    local emp, jobName, dept = GetEmployeeData(source)
    if not emp or not dept then
        return nil
    end

    rosterViewing[source] = dept

    return {
        job       = jobName or "police",
        jobLabel  = emp.departmentLabel or GetDepartmentLabel(dept, jobName),
        self      = emp,
        employees = GetEmployeesForDepartment(dept) or {},
        badges    = {},
        chat      = {},
        breakTime = 5,
    }
end

lib.callback.register("mt_roster/server/getBootstrap", HandleGetBootstrap)
lib.callback.register("mt_dispatch/server/getRosterBootstrap", HandleGetBootstrap)

-- Update Presence
local function HandleUpdatePresence(source, data)
    local emp = GetEmployeeData(source)
    if not emp or type(data) ~= "table" then return end

    emp.location  = data.location or emp.location
    emp.transport = data.transport or emp.transport

    BroadcastEmployeePatch("upsert", emp.citizenid, emp)
end

RegisterNetEvent("mt_roster/server/updatePresence", function(data)
    HandleUpdatePresence(source, data)
end)

RegisterNetEvent("mt_dispatch/server/updatePresence", function(data)
    HandleUpdatePresence(source, data)
end)

-- Toggle Duty
local function HandleToggleDuty(source)
    local player = GetPlayer(source)
    if not player or not player.PlayerData then
        return { ok = false, message = "Player not found" }
    end

    local pData = player.PlayerData
    local citizenid = pData.citizenid or ("CID_" .. source)
    local emp = rosterEmployees[citizenid]
    if not emp then
        emp = GetEmployeeData(source)
    end

    local currentDuty = false
    if emp and emp.onDuty ~= nil then
        currentDuty = (emp.onDuty == true)
    elseif pData.job and pData.job.onduty ~= nil then
        currentDuty = (pData.job.onduty == true or pData.job.onduty == 1)
    end

    local newDuty = not currentDuty

    if pData.job then
        pData.job.onduty = newDuty
    end

    if player.Functions then
        if type(player.Functions.SetDuty) == "function" then
            pcall(function() player.Functions.SetDuty(newDuty) end)
        elseif type(player.Functions.SetJobDuty) == "function" then
            pcall(function() player.Functions.SetJobDuty(newDuty) end)
        end
        if type(player.Functions.UpdatePlayerData) == "function" then
            pcall(function() player.Functions.UpdatePlayerData() end)
        end
    end

    TriggerClientEvent("QBCore:Client:SetDuty", source, newDuty)

    if emp then
        emp.onDuty = newDuty
        rosterEmployees[citizenid] = emp
        BroadcastEmployeePatch("upsert", citizenid, emp)
    end

    -- Synchronize Active Dispatch CAD Units immediately
    if DSP_SyncAllOnlineDutyUnits then
        DSP_SyncAllOnlineDutyUnits()
    end
    if DSP_BroadcastUnitSync then
        DSP_BroadcastUnitSync()
    end

    return { ok = true, message = newDuty and "Now On Duty" or "Now Off Duty" }
end

lib.callback.register("mt_roster/server/toggleDuty", HandleToggleDuty)
lib.callback.register("mt_dispatch/server/rosterToggleDuty", HandleToggleDuty)

-- Direct event to set duty state from external resources (e.g. mt_bossmenu)
RegisterNetEvent("mt_dispatch:server:setDuty", function(targetSrc, dutyState)
    local src = tonumber(targetSrc) or source
    if not src then return end
    local player = GetPlayer(src)
    if not player or not player.PlayerData then return end

    local cid = player.PlayerData.citizenid or ("CID_" .. src)
    local emp = rosterEmployees[cid] or GetEmployeeData(src)
    if emp then
        emp.onDuty = (dutyState == true)
        rosterEmployees[cid] = emp
        BroadcastEmployeePatch("upsert", cid, emp)
    end

    if DSP_SyncAllOnlineDutyUnits then
        DSP_SyncAllOnlineDutyUnits()
    end
    if DSP_BroadcastUnitSync then
        DSP_BroadcastUnitSync()
    end
end)

RegisterNetEvent("mt_dispatch/server/setDuty", function(targetSrc, dutyState)
    TriggerEvent("mt_dispatch:server:setDuty", targetSrc, dutyState)
end)

-- Change Callsign
local function HandleChangeCallsign(source, newCallsign)
    local player = GetPlayer(source)
    if not player or not newCallsign then
        return { ok = false, message = "Invalid callsign input" }
    end

    local clean = tostring(newCallsign):gsub("^%s*(.-)%s*$", "%1"):upper()
    if #clean < 1 or #clean > 16 then
        return { ok = false, message = "Callsign must be 1-16 characters" }
    end

    player.Functions.SetMetaData("callsign", clean)

    local emp = GetEmployeeData(source)
    if emp then
        emp.callsign = clean
        rosterEmployees[emp.citizenid] = emp
        BroadcastEmployeePatch("upsert", emp.citizenid, emp)
    end

    TriggerClientEvent('mt_interface:client:rosterPush', source, 'roster:self', { self = emp })

    if DSP_SyncAllOnlineDutyUnits then pcall(DSP_SyncAllOnlineDutyUnits) end
    if DSP_BroadcastUnitSync then pcall(DSP_BroadcastUnitSync) end

    return { ok = true, message = "Callsign updated to " .. clean }
end

lib.callback.register("mt_roster/server/changeCallsign", HandleChangeCallsign)
lib.callback.register("mt_dispatch/server/rosterChangeCallsign", HandleChangeCallsign)

-- Request Commander / Dispatch Roles
local function HandleRequestCommander(source)
    local emp = GetEmployeeData(source)
    if not emp then return { ok = false, message = "Player data not found" } end

    if not emp.canCommander then
        return { ok = false, message = "Your rank cannot assume Commander role" }
    end

    emp.isCommander = not emp.isCommander
    BroadcastEmployeePatch("upsert", emp.citizenid, emp)
    return { ok = true, message = emp.isCommander and "Assumed Commander role" or "Relinquished Commander role" }
end

lib.callback.register("mt_roster/server/requestCommander", HandleRequestCommander)
lib.callback.register("mt_dispatch/server/rosterRequestCommander", HandleRequestCommander)

local function HandleRequestDispatch(source)
    local emp = GetEmployeeData(source)
    if not emp then return { ok = false, message = "Player data not found" } end

    if not emp.canDispatch then
        return { ok = false, message = "Your rank cannot assume Dispatch role" }
    end

    emp.isDispatch = not emp.isDispatch
    BroadcastEmployeePatch("upsert", emp.citizenid, emp)
    return { ok = true, message = emp.isDispatch and "Assumed Dispatch role" or "Relinquished Dispatch role" }
end

lib.callback.register("mt_roster/server/requestDispatch", HandleRequestDispatch)
lib.callback.register("mt_dispatch/server/rosterRequestDispatch", HandleRequestDispatch)

-- Toggle Break
local function HandleToggleBreak(source)
    local emp = GetEmployeeData(source)
    if not emp then return { ok = false, message = "Player data not found" } end

    emp.onBreak = not emp.onBreak
    BroadcastEmployeePatch("upsert", emp.citizenid, emp)
    return { ok = true, message = emp.onBreak and "Went on break" or "Returned from break" }
end

lib.callback.register("mt_roster/server/toggleBreak", HandleToggleBreak)
lib.callback.register("mt_dispatch/server/rosterToggleBreak", HandleToggleBreak)

-- Toggle Panic
local function HandleTogglePanic(source, clientPayload)
    local emp = GetEmployeeData(source)
    if not emp then return { ok = false, message = "Player data not found" } end

    local coords = clientPayload and clientPayload.coords
    local street = clientPayload and clientPayload.street
    if not coords then
        local ped = GetPlayerPed(source)
        local rawCoords = (ped and ped ~= 0) and GetEntityCoords(ped) or vec3(0, 0, 0)
        coords = { x = rawCoords.x, y = rawCoords.y, z = rawCoords.z }
    end

    -- Trigger Panic Alert in Dispatch & Police
    TriggerEvent("mt_dispatch/server/createAlert", {
        type     = "panic",
        title    = "911 - Panic Button",
        message  = string.format("%s PANIC: %s (%s)", (emp.department == "ems" and "MEDIC" or "OFFICER"), emp.name, emp.callsign),
        coords   = coords,
        street   = street or "Emergency Location",
        source   = source,
    })

    -- Broadcast Panic sound & toast to department roster viewers
    local dept = emp.department
    for src, vDept in pairs(rosterViewing) do
        if not dept or vDept == dept then
            TriggerClientEvent("mt_dispatch/client/rosterToast", src, {
                type    = "error",
                title   = "PANIC BUTTON",
                message = string.format("%s (%s) pressed Panic Button!", emp.name, emp.callsign)
            })
        end
    end

    return { ok = true, message = "Panic signal transmitted!" }
end

lib.callback.register("mt_roster/server/togglePanic", HandleTogglePanic)
lib.callback.register("mt_dispatch/server/rosterTogglePanic", HandleTogglePanic)

-- Send Chat
local function HandleSendChat(source, message)
    local emp = GetEmployeeData(source)
    if not emp or type(message) ~= "string" or message == "" then
        return { ok = false, message = "Invalid message" }
    end

    local chatPayload = {
        sender   = emp.name,
        callsign = emp.callsign,
        message  = message:sub(1, RosterConfig.ChatMaxLength or 280),
        time     = os.date("%H:%M"),
    }

    local dept = emp.department
    for src, vDept in pairs(rosterViewing) do
        if not dept or vDept == dept then
            TriggerClientEvent("mt_roster/client/chat", src, chatPayload)
            TriggerClientEvent("mt_dispatch/client/rosterChat", src, chatPayload)
        end
    end

    return { ok = true }
end

lib.callback.register("mt_roster/server/sendChat", HandleSendChat)
lib.callback.register("mt_dispatch/server/rosterSendChat", HandleSendChat)

-- Set Roster Viewing
RegisterNetEvent("mt_roster/server/setViewing", function(isViewing)
    local src = source
    if isViewing then
        local emp = GetEmployeeData(src)
        rosterViewing[src] = emp and emp.department or "leo"
    else
        rosterViewing[src] = nil
    end
end)

RegisterNetEvent("mt_dispatch/server/setRosterViewing", function(isViewing)
    local src = source
    if isViewing then
        local emp = GetEmployeeData(src)
        rosterViewing[src] = emp and emp.department or "leo"
    else
        rosterViewing[src] = nil
    end
end)

-- Player Disconnect Cleanup
AddEventHandler("playerDropped", function()
    local src = source
    rosterViewing[src] = nil

    for cid, emp in pairs(rosterEmployees) do
        if emp.source == src then
            emp.onDuty = false
            BroadcastEmployeePatch("upsert", cid, emp)
            break
        end
    end
end)


function DSP_GetRosterEmployee(cid)
    return rosterEmployees and rosterEmployees[cid]
end

function DSP_GetAllRosterEmployees()
    return rosterEmployees or {}
end
