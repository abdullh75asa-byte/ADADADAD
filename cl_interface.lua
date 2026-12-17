--- Everything this resource borrowed from the compiled UI bundle, implemented
--- against its own NUI page (web/build/index.html).

DSP = DSP or {}

local function SendUIMessage(actionType, actionData)
    SendNUIMessage({
        type = actionType,
        data = actionData or {},
    })
end

-- ---------------------------------------------------------------------------
-- Dispatch & Roster NUI Push
-- ---------------------------------------------------------------------------

local ALLOWED_PUSH = {
    ["dispatch:open"]    = true,
    ["dispatch:close"]   = true,
    ["dispatch:calls"]   = true,
    ["dispatch:units"]   = true,
    ["alert:new"]        = true,
    ["alert:remove"]     = true,
    ["roster:open"]      = true,
    ["roster:close"]     = true,
    ["roster:focus"]     = true,
    ["roster:employees"] = true,
    ["roster:self"]      = true,
    ["roster:toast"]     = true,
    ["roster:chat"]      = true,
}

function DSP.Push(msgType, data)
    if not ALLOWED_PUSH[msgType] then return false end
    SendUIMessage(msgType, data or {})
    return true
end

function DSP.RosterPush(msgType, data)
    return DSP.Push(msgType, data)
end

function DSP.SetFocus(focused)
    local state = (focused == true)
    SetNuiFocus(state, state)
    SetNuiFocusKeepInput(false)
    return true
end

function DSP.SetRosterFocus(focused)
    return DSP.SetFocus(focused)
end

-- ---------------------------------------------------------------------------
-- Notifications
-- ---------------------------------------------------------------------------

local function formatNotification(options)
    local config = (type(options) == "table") and options or { description = options }
    return {
        id            = config.id,
        title         = config.title,
        description   = config.description or config.message,
        type          = config.type or "success",
        timeout       = config.duration or config.timeout or 5000,
        showDuration  = config.showDuration ~= false,
        icon          = config.icon,
        iconAnimation = config.iconAnimation,
        iconColor     = config.iconColor,
        alignIcon     = config.alignIcon or "center",
        style         = config.style,
    }
end

function DSP.Notify(data, notifyType, duration)
    if type(data) == "table" then
        SendUIMessage("showNotification", formatNotification(data))
        return
    end
    SendUIMessage("showNotification", formatNotification({
        description = data,
        type        = notifyType,
        duration    = duration,
    }))
end

-- ---------------------------------------------------------------------------
-- Input Dialog
-- ---------------------------------------------------------------------------

local isInputOpen = false
local inputResult = nil

function DSP.InputDialog(heading, rows, options)
    if isInputOpen then return nil end

    inputResult = nil
    isInputOpen = true

    SetNuiFocus(true, true)
    SendUIMessage("input:show", {
        heading = heading,
        rows    = rows,
        options = options,
    })

    while inputResult == nil do Wait(0) end

    SetNuiFocus(false, false)

    local result = inputResult
    isInputOpen  = false
    inputResult  = nil

    return (result ~= false) and result or nil
end

function DSP.CloseInputDialog()
    if isInputOpen then
        SendUIMessage("input:close")
        inputResult = false
    end
end

RegisterNUICallback("input:submit", function(data, cb) inputResult = data;  cb(1) end)
RegisterNUICallback("input:cancel", function(_,    cb) inputResult = false; cb(1) end)

-- ---------------------------------------------------------------------------
-- Stub callbacks for all mt_interface bundle sub-modules.
--
-- The bundle (index.js) is the complete mt_interface framework UI. When hosted
-- under mt_dispatch it fires NUI→Lua posts for every sub-module on startup
-- (hud:ready, chat:ready) and on player events (vcClose from pma-voice).
-- Each one needs a Lua-side handler or the browser logs "Failed to fetch".
-- These stubs simply acknowledge the post so the JS Promise resolves cleanly.
-- ---------------------------------------------------------------------------

-- HUD sub-module
RegisterNUICallback("hud:ready",          function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("hud:close",          function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("hud:open",           function(_, cb) cb({ ok = true }) end)

-- Chat sub-module
RegisterNUICallback("chat:ready",         function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("chat:submit",        function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("chat:hide",          function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("chat:show",          function(_, cb) cb({ ok = true }) end)

-- Voice (pma-voice fires vcClose when a voice channel collapses)
RegisterNUICallback("vcClose",            function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("vcOpen",             function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("vc:close",           function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("vc:open",            function(_, cb) cb({ ok = true }) end)

-- Alert / notification sub-module
RegisterNUICallback("alert:response",     function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("alert:close",        function(_, cb) cb({ ok = true }) end)

-- Context menu sub-module
RegisterNUICallback("context:click",      function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("context:close",      function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("context:open",       function(_, cb) cb({ ok = true }) end)

-- List menu sub-module
RegisterNUICallback("list:change",        function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("list:check",         function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("list:close",         function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("list:scroll",        function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("list:select",        function(_, cb) cb({ ok = true }) end)

-- Skill check sub-module
RegisterNUICallback("skillCheck:cancel",  function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("skillCheck:result",  function(_, cb) cb({ ok = true }) end)

-- Text UI sub-module
RegisterNUICallback("textUi:hide",        function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("textUi:show",        function(_, cb) cb({ ok = true }) end)

-- Misc bundle sub-modules
RegisterNUICallback("mugshot:ready",      function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("mugshot:answer",     function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("clipboard:set",      function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("pauseMenu:close",    function(_, cb) cb({ ok = true }) end)
RegisterNUICallback("pauseMenu:open",     function(_, cb) cb({ ok = true }) end)

-- ---------------------------------------------------------------------------
-- Lifecycle
-- ---------------------------------------------------------------------------

AddEventHandler("onResourceStop", function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end
    if isInputOpen then inputResult = false end
    SetNuiFocus(false, false)
end)

exports("notify",           DSP.Notify)
exports("inputDialog",      DSP.InputDialog)
exports("closeInputDialog", DSP.CloseInputDialog)
exports("RosterPush",       DSP.RosterPush)
exports("SetRosterFocus",   DSP.SetRosterFocus)
exports("DispatchPush",     DSP.Push)
exports("SetDispatchFocus", DSP.SetFocus)
