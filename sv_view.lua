--- Projection layer between this resource's state and the vendored CAD bundle.
---
--- The two do not share a vocabulary. The bundle was captured from its own
--- debug harness and expects, for a call: `status` (not `stage`),
--- `assignedUnits` (not `units`), a short `code` separate from a human `type`,
--- `createdAt` in milliseconds, a `timestamp` string, `gender` capitalised, and
--- `vehicle` as a display string rather than a table. Feeding it the raw state
--- is why the panel used to open on "No new calls" with calls sitting in memory.
---
--- Everything the UI reads is built here so the rest of the server can keep
--- storing whatever shape is convenient.

DSPView = DSPView or {}

local UNIT_STATUS = {
    available = "available",
    assigned  = "assigned",
    enroute   = "dispatched",
    dispatched = "dispatched",
}

--- "10-71 - Shots Fired" -> "10-71", "Shots Fired".
local function splitCode(title)
    title = tostring(title or "")

    local code, label = title:match("^%s*(.-)%s+%-%s+(.+)%s*$")
    if code and label and code ~= "" then
        return code, label
    end

    return "10-99", (title ~= "" and title) or "Dispatch Call"
end

local function vehicleLabel(vehicle)
    if type(vehicle) == "string" then
        return (vehicle ~= "" and vehicle) or nil
    end

    if type(vehicle) ~= "table" then
        return nil
    end

    local model = vehicle.model
    local plate = vehicle.plate

    if model and plate and plate ~= "" then
        return ("%s [%s]"):format(model, plate)
    end

    return model or nil
end

local function genderLabel(sex)
    if sex == "female" or sex == "Female" then
        return "Female"
    end
    if sex == "male" or sex == "Male" then
        return "Male"
    end
    return nil
end

--- pending / active / confirmed, derived from the flags the server actually keeps.
local function callStatus(call)
    if call.confirmed then
        return "confirmed"
    end

    if (call.units and #call.units > 0) or call.stage == "enroute" or call.stage == "active" then
        return "active"
    end

    return "pending"
end

--- The UI renders the case board from an ordered list carrying each unit's role.
local function caseUnits(call)
    local roles = call.unitRoles or {}
    local list = {}

    for index, unitId in ipairs(call.units or {}) do
        list[#list + 1] = {
            unitId = unitId,
            order  = index,
            role   = roles[tostring(unitId)],
        }
    end

    return list
end

function DSPView.Call(call)
    if type(call) ~= "table" then
        return nil
    end

    local code, label = splitCode(call.code or call.title)
    local createdAt = tonumber(call.createdAt) or os.time()

    return {
        id            = call.id,
        code          = code,
        type          = label,
        description   = call.description or call.message or label,
        priority      = call.priority or "normal",
        status        = callStatus(call),
        coords        = call.coords,
        street        = call.street or "Unknown Location",
        reporterName  = call.reporterName or "Automated Alert",
        assignedUnits = call.units or {},
        -- The bundle formats this with the JS Date constructor.
        createdAt     = createdAt * 1000,
        timestamp     = os.date("%H:%M", createdAt),
        gender        = genderLabel(call.sex),
        weapon        = call.weapon,
        vehicle       = vehicleLabel(call.vehicle),
        caseStage     = call.stage,
        supervisorId  = call.supervisor,
        radioChannel  = call.radioChannel,
        caseUnits     = caseUnits(call),
    }
end

--- `viewerSrc` decides `isMe`, so the unit list has to be built per recipient
--- rather than broadcast as one shared payload.
function DSPView.Unit(unit, viewerSrc)
    if type(unit) ~= "table" then
        return nil
    end

    return {
        id           = unit.id,
        name         = unit.name or "Unknown",
        callsign     = unit.callsign or ("UNIT-" .. tostring(unit.id)),
        grade        = unit.grade,
        job          = unit.job,
        status       = UNIT_STATUS[unit.status] or "available",
        coords       = unit.coords,
        assignedCall = unit.assignedCall,
        isMe         = unit.id == viewerSrc,
        vehicle      = vehicleLabel(unit.vehicle),
        speed        = math.floor(tonumber(unit.speed) or 0),
        street       = unit.street,
        radio        = unit.radio,
        certs        = unit.certs or {},
    }
end

function DSPView.Calls(activeCalls)
    local list = {}

    for _, call in pairs(activeCalls or {}) do
        list[#list + 1] = DSPView.Call(call)
    end

    return list
end

function DSPView.Units(activeUnits, viewerSrc)
    local list = {}

    for _, unit in pairs(activeUnits or {}) do
        list[#list + 1] = DSPView.Unit(unit, viewerSrc)
    end

    return list
end

--- Header block: without it the panel has no idea who is looking at it, so it
--- cannot highlight the viewer's own unit or title the board.
function DSPView.Player(src, name, callsign, job)
    return {
        id       = src,
        name     = name,
        callsign = callsign,
        grade    = job and job.grade and (job.grade.name or job.grade.label) or nil,
        job      = job and job.name or nil,
    }
end
