DSP = DSP or {}

local qbCore = nil

--- Resolves the qb-core object once and caches it.
---
--- Indexing `exports.someResource.someExport` *raises* when the resource is not
--- running - it does not return nil - so the classic `if exports.x and
--- exports.x.y then` guard throws the very error it was written to avoid. Every
--- framework lookup in this resource goes through a pcall for that reason.
function DSP.GetCore()
    if qbCore then
        return qbCore
    end

    local ok, core = pcall(function()
        return exports['mt_core']:GetCoreObject()
    end)
    if ok and type(core) == "table" then
        qbCore = core
        return qbCore
    end

    local ok2, core2 = pcall(function()
        return exports['qb-core']:GetCoreObject()
    end)
    if ok2 and type(core2) == "table" then
        qbCore = core2
    end

    return qbCore
end

function DSP.GetPlayerData()
    local ok, pData = pcall(function() return exports.mt_core:GetPlayerData() end)
    if ok and type(pData) == "table" and next(pData) then
        return pData
    end

    local core = DSP.GetCore()
    if not core or not core.Functions then
        return {}
    end

    local ok2, data = pcall(core.Functions.GetPlayerData)
    if ok2 and type(data) == "table" then
        return data
    end

    return {}
end

local COMPASS_DIRECTIONS = {
    "North",
    "North East",
    "East",
    "South East",
    "South",
    "South West",
    "West",
    "North West"
}

local function GetDirection(heading)
    local index = math.floor((heading + 22.5) / 45.0) % 8 + 1
    return COMPASS_DIRECTIONS[index] or "North"
end

local function GetStreetName(coords)
    local mainHash, crossHash = GetStreetNameAtCoord(coords.x, coords.y, coords.z)
    local mainStreet = GetStreetNameFromHashKey(mainHash)
    local crossStreet = ""

    if crossHash and crossHash ~= 0 then
        crossStreet = GetStreetNameFromHashKey(crossHash) or ""
    end

    if crossStreet ~= "" then
        return string.format("%s / %s", mainStreet, crossStreet)
    end

    if not mainStreet or mainStreet == "" then
        return "Unknown location"
    end

    return mainStreet
end

local function GetVehicleInfo(ped)
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 then
        veh = GetVehiclePedIsTryingToEnter(ped)
    end

    if veh == 0 then
        return nil
    end

    local modelHash = GetEntityModel(veh)
    local modelName = GetLabelText(GetDisplayNameFromVehicleModel(modelHash))

    if modelName == "NULL" or modelName == "" then
        modelName = GetDisplayNameFromVehicleModel(modelHash)
    end

    local primaryColor, secondaryColor = GetVehicleColours(veh)
    local rawPlate = GetVehicleNumberPlateText(veh) or ""
    local cleanPlate = rawPlate:gsub("^%s*(.-)%s*$", "%1")

    return {
        entity         = NetworkGetNetworkIdFromEntity(veh),
        model          = modelName,
        plate          = cleanPlate,
        primaryColor   = primaryColor,
        secondaryColor = secondaryColor
    }
end

local function GetPlayerInfo()
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)

    local playerData = DSP.GetPlayerData()
    local charInfo = playerData.charinfo or {}
    local genderNum = tonumber(charInfo.gender)
    local sexStr = (genderNum == 1) and "female" or "male"

    local heading = GetEntityHeading(ped)
    local uniqueId = string.format("%s-%s-%s", GetPlayerServerId(PlayerId()), GetGameTimer(), math.random(1000, 9999))

    return {
        coords    = { x = coords.x, y = coords.y, z = coords.z, heading = heading },
        street    = GetStreetName(coords),
        direction = GetDirection(heading),
        sex       = sexStr,
        unique_id = uniqueId,
        weapon    = GetSelectedPedWeapon(ped),
        vehicle   = GetVehicleInfo(ped)
    }
end

local function CreateAlert(data)
    if type(data) ~= "table" then
        return false
    end

    local playerInfo = GetPlayerInfo()

    data.coords    = data.coords or playerInfo.coords
    data.street    = data.street or playerInfo.street
    data.direction = data.direction or playerInfo.direction
    data.sex       = data.sex or playerInfo.sex
    data.unique_id = data.unique_id or playerInfo.unique_id
    data.weapon    = data.weapon or playerInfo.weapon
    data.vehicle   = data.vehicle or playerInfo.vehicle

    TriggerServerEvent("mt_dispatch/server/createAlert", data)
    return data.unique_id
end

RegisterNetEvent("mt_dispatch/client/createAlert", CreateAlert)

-- Shared in-process too: the detection thread calls this every heartbeat and an
-- export round trip there is pure overhead.
DSP.GetPlayerInfo = GetPlayerInfo
DSP.CreateAlert = CreateAlert

exports("GetPlayerInfo", GetPlayerInfo)
exports("CreateAlert", CreateAlert)
exports("createAlert", CreateAlert)
exports("SendAlert", CreateAlert)
exports("sendAlert", CreateAlert)
exports("addCall", CreateAlert)
exports("AddCall", CreateAlert)
exports("CustomAlert", CreateAlert)
exports("customAlert", CreateAlert)

