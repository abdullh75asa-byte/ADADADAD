local activeBlips = {}
local activeAlerts = {}
local currentActiveCallId = nil

local DispatchPush = DSP.Push

local function RemoveAlertBlip(alertId)
    local blipData = activeBlips[alertId]
    if not blipData then return end

    if blipData.point and DoesBlipExist(blipData.point) then
        RemoveBlip(blipData.point)
    end

    if blipData.radius and DoesBlipExist(blipData.radius) then
        RemoveBlip(blipData.radius)
    end

    activeBlips[alertId] = nil
end

local function AddAlertBlip(alertData)
    local blipCfg = alertData.blip or {}
    local coords = alertData.coords

    if type(coords) ~= "table" then return end

    RemoveAlertBlip(alertData.id)

    local pointBlip = AddBlipForCoord(coords.x + 0.0, coords.y + 0.0, coords.z + 0.0)
    SetBlipSprite(pointBlip, tonumber(blipCfg.sprite) or 1)
    SetBlipScale(pointBlip, tonumber(blipCfg.scale) or 1.0)
    SetBlipColour(pointBlip, tonumber(blipCfg.colour) or 1)
    SetBlipAsShortRange(pointBlip, false)

    if blipCfg.flashes then
        SetBlipFlashes(pointBlip, true)
    end

    BeginTextCommandSetBlipName("STRING")
    local blipText = (blipCfg.text and blipCfg.text ~= "") and blipCfg.text or (alertData.type or "Alert")
    AddTextComponentString(blipText)
    EndTextCommandSetBlipName(pointBlip)

    local radiusBlip = nil
    local radiusVal = tonumber(blipCfg.radius)
    if radiusVal and radiusVal > 0 then
        radiusBlip = AddBlipForRadius(coords.x + 0.0, coords.y + 0.0, coords.z + 0.0, radiusVal + 0.0)
        SetBlipColour(radiusBlip, tonumber(blipCfg.colour) or 1)
        SetBlipAlpha(radiusBlip, 70)
    end

    activeBlips[alertData.id] = {
        point = pointBlip,
        radius = radiusBlip
    }

    local durationMinutes = tonumber(blipCfg.time) or 5
    SetTimeout(durationMinutes * 60000, function()
        RemoveAlertBlip(alertData.id)
    end)
end

RegisterNetEvent("mt_dispatch/client/alertAdded", function(alertData)
    if type(alertData) ~= "table" then return end

    -- Dynamically resolve real street and area name if missing or unknown
    local street = alertData.street
    if not street or street == "Unknown Location" or street == "" then
        if alertData.coords and alertData.coords.x and alertData.coords.y then
            local streetHash, crossingHash = GetStreetNameAtCoord(alertData.coords.x + 0.0, alertData.coords.y + 0.0, alertData.coords.z + 0.0)
            local sName = streetHash and GetStreetNameFromHashKey(streetHash)
            local cName = crossingHash and GetStreetNameFromHashKey(crossingHash)
            if sName and sName ~= "" then
                street = sName .. (cName and cName ~= "" and (" / " .. cName) or "")
            end
            local zone = GetLabelText(GetNameOfZone(alertData.coords.x + 0.0, alertData.coords.y + 0.0, alertData.coords.z + 0.0))
            if zone and zone ~= "NULL" and zone ~= "" then
                street = (street or "Area") .. " (" .. zone .. ")"
            end
        end
    end
    if not street or street == "" then
        street = "Los Santos"
    end
    alertData.street = street

    activeAlerts[alertData.id] = alertData
    currentActiveCallId = alertData.id

    AddAlertBlip(alertData)

    DispatchPush("alert:new", {
        id          = alertData.id,
        callId      = alertData.id,
        code        = alertData.code,
        type        = alertData.type,
        priority    = alertData.priority,
        street      = alertData.street,
        description = alertData.description or alertData.message,
        auto        = true,
        createdAt   = alertData.createdAt
    })

    if tonumber(alertData.sound) == 1 then
        PlaySoundFrontend(-1, "TIMER_STOP", "HUD_MINI_GAME_SOUNDSET", true)
    end
end)

RegisterNetEvent("mt_dispatch/client/alertRemoved", function(alertId)
    activeAlerts[alertId] = nil
    if currentActiveCallId == alertId then
        currentActiveCallId = nil
    end

    RemoveAlertBlip(alertId)

    DispatchPush("alert:remove", {
        id = alertId
    })
end)

RegisterNUICallback("dispatch:activeAlert", function(data, cb)
    local callId = data and data.callId
    if type(callId) == "string" and activeAlerts[callId] then
        currentActiveCallId = callId
    else
        currentActiveCallId = nil
    end
    cb({ ok = true })
end)

local function RespondToActiveAlert()
    local alert = currentActiveCallId and activeAlerts[currentActiveCallId]
    if not alert or type(alert.coords) ~= "table" then
        return
    end

    SetNewWaypoint(alert.coords.x + 0.0, alert.coords.y + 0.0)

    local callId = alert.id
    local res = lib.callback.await("mt_dispatch/server/respond", false, callId)

    if res and res.ok == false and res.message then
        DSP.Notify({
            type        = "error",
            title       = "Dispatch",
            description = res.message,
            duration    = 3000
        })
    end

    activeAlerts[callId] = nil
    if currentActiveCallId == callId then
        currentActiveCallId = nil
    end

    DispatchPush("alert:remove", { id = callId })
end

RegisterCommand("mt_dispatch_respond", RespondToActiveAlert, false)
RegisterKeyMapping("mt_dispatch_respond", "Respond to active dispatch alert", "keyboard", "G")

AddEventHandler("onResourceStop", function(resourceName)
    if resourceName == GetCurrentResourceName() then
        for alertId in pairs(activeBlips) do
            RemoveAlertBlip(alertId)
        end
        activeAlerts = {}
        currentActiveCallId = nil
    end
end)
