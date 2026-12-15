local ADDON, ns = ...

-- Easy Controller - Quick Wheel (Architecture/20261214-Patch01.md). This file: the saved
-- variable, the chat line, the /ecqw command, and the lookup of the parts of
-- Easy Controller the patch reads (Architecture/PROJECT.md, "EasyController internals").

ns.VERSION = "0.1.1-patch01"
ns.VERIFIED_EC = "1.28.4"
ns.WALK_DEFAULT = true
-- The movement stick counts as pushed past WALK_PUSH, and at rest again below
-- WALK_REST (§4.1): the gap keeps a stick held near one value from flickering
ns.WALK_PUSH = 0.2
ns.WALK_REST = 0.15
ns.MISSING_CAP = 16
ns.TITLE = "Easy Controller - Quick Wheel"

local USAGE = "/ecqw: status. /ecqw walk on|off: keep walking while a wheel is aimed with the right stick."

-- One line in the chat, through the chat frame: never the global print (R6)
function ns.Say(text)
    local chat = DEFAULT_CHAT_FRAME
    if type(chat) == "table" and type(chat.AddMessage) == "function" then
        chat:AddMessage("|cff33ccff" .. ns.TITLE .. "|r: " .. text)
    end
end

-- A value that is not secret (R9): only such a value is compared or tested
local function plain(value)
    return not (issecretvalue and issecretvalue(value))
end
ns.Plain = plain

-- An addon's TOC field, or nil
local function metadata(addon, field)
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if type(get) ~= "function" then return nil end
    local ok, value = pcall(get, addon, field)
    if ok and plain(value) and type(value) == "string" then return value end
    return nil
end

function ns.ECVersion()
    return metadata("EasyController", "Version") or "?"
end

-- The saved variable as the client loaded it: only `walk` is kept; the
-- diagnostics start afresh at each login (§4.7)
function ns.LoadDB(saved, ecVersion)
    local walk = ns.WALK_DEFAULT
    if type(saved) == "table" and type(saved.walk) == "boolean" then walk = saved.walk end
    return {
        walk = walk,
        diag = {
            version = ns.VERSION,
            ecVersion = ecVersion,
            installs = 0,
            released = 0,
            retaken = 0,
            failed = 0,
            missing = {},
        },
    }
end

---------------------------------------------------------------------------
-- Easy Controller's parts, as they are now (§4.4). Never raises: a part
-- that is absent or not what it should be is Missing.
---------------------------------------------------------------------------
local function method(object, name)
    return type(object) == "table" and type(object[name]) == "function"
end

-- Whether a frame can be watched: its capture read and set, its showing and its
-- frames followed. HookScript needs a script the region can take, so HasScript
-- first (SCRIPTS-NEED-SUPPORT)
function ns.Watchable(frame)
    for _, name in ipairs({ "HasScript", "HookScript", "IsShown", "EnableGamePadStick", "IsGamePadStickEnabled" }) do
        if not method(frame, name) then return false end
    end
    for _, script in ipairs({ "OnShow", "OnUpdate" }) do
        local ok, has = pcall(frame.HasScript, frame, script)
        if not ok or not plain(has) or has ~= true then return false end
    end
    return true
end

function ns.FindInternals()
    local missing = {}
    local function miss(name)
        if #missing < ns.MISSING_CAP then missing[#missing + 1] = name end
    end
    local CK = _G.ControllerKeyboard
    if type(CK) ~= "table" then
        miss("ControllerKeyboard")
        return { kind = "Missing", names = missing }
    end
    local W = CK.ConsumableWheel
    if type(W) ~= "table" then
        miss("ConsumableWheel")
        return { kind = "Missing", names = missing }
    end
    for _, name in ipairs({ "Build", "Fill", "isSmall", "isDpad" }) do
        if type(W[name]) ~= "function" then miss("ConsumableWheel." .. name) end
    end
    if #missing > 0 then return { kind = "Missing", names = missing } end
    local wheel = W.frame
    if wheel == nil then return { kind = "NotBuilt" } end
    if not method(wheel, "GetAttribute") then
        miss("ConsumableWheel.frame")
    else
        local ok, wheelId = pcall(wheel.GetAttribute, wheel, "wheel")
        if not ok or not plain(wheelId) or type(wheelId) ~= "string" then
            miss("ConsumableWheel.frame: wheel")
        end
    end
    for _, name in ipairs({ "view", "hold" }) do
        if not ns.Watchable(W[name]) then miss("ConsumableWheel." .. name) end
    end
    if #missing > 0 then return { kind = "Missing", names = missing } end
    return { kind = "Ready", internals = { wheelModule = W, wheel = wheel, view = W.view, hold = W.hold } }
end

---------------------------------------------------------------------------
-- /ecqw (§4.5)
---------------------------------------------------------------------------
function ns.StatusLines()
    local ec = ns.ECVersion()
    local lines = {
        ns.TITLE .. " " .. ns.VERSION,
        "Easy Controller " .. ec .. " (checked with " .. ns.VERIFIED_EC .. ")",
    }
    if ns.Walk and ns.Walk.StatusLines then
        for _, line in ipairs(ns.Walk.StatusLines()) do lines[#lines + 1] = line end
    end
    return lines
end

function ns.Slash(text)
    local words = {}
    for word in string.gmatch(string.lower(tostring(text or "")), "%S+") do words[#words + 1] = word end
    if #words == 0 then
        for _, line in ipairs(ns.StatusLines()) do ns.Say(line) end
        return
    end
    if #words == 2 and words[1] == "walk" and (words[2] == "on" or words[2] == "off") and ns.Walk then
        ns.Walk.SetOn(words[2] == "on")
        return
    end
    ns.Say(USAGE)
end

SLASH_ECQW1 = "/ecqw"
SlashCmdList["ECQW"] = function(text) ns.Slash(text) end

---------------------------------------------------------------------------
-- The saved variable, at this addon's ADDON_LOADED (D19, D21)
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, name)
    if event ~= "ADDON_LOADED" or name ~= ADDON then return end
    self:UnregisterEvent("ADDON_LOADED")
    ns.db = ns.LoadDB(EasyControllerQuickWheelDB, ns.ECVersion())
    EasyControllerQuickWheelDB = ns.db
    if ns.Walk and ns.Walk.OnSavedLoaded then ns.Walk.OnSavedLoaded() end
end)
