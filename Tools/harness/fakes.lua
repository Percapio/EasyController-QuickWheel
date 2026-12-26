-- The client, faked for Patch 01's harness (Architecture/20261214-Patch01.md §9.1):
-- just enough of it for Easy Controller's own wheel files to load and run W:Build() and
-- W:Fill(), and for the companion to load. Never edit Easy Controller's files to make
-- them run: give the call they need a stub here.

Harness = {
    combat = false,
    chat = {},
    frames = {},
    timers = {},
    SECRET = "\1a secret value",
    -- A secret number, as the client gives one: a number that issecretvalue names secret
    SECRET_LENGTH = 0.777,
    sources = { ec = {}, companion = {} },
    metadata = { EasyController = { Version = "1.28.4" } },
    -- The gamepad as C_GamePad.GetDeviceMappedState gives it (nil: no gamepad), and
    -- the config name of each stick index (StickIndexToConfigName, 0-based there)
    pad = nil,
    stickConfig = { "Movement", "Camera" },
    -- EnableGamePadStick raises while true (a refusal); every call is recorded
    refuseCapture = false,
    captureCalls = 0,
}

-- The two sticks' lengths, movement first as configured by default
function Harness.SetSticks(movement, camera)
    Harness.pad = {
        stickCount = 2,
        sticks = {
            { x = 0, y = movement, len = movement },
            { x = 0, y = camera, len = camera },
        },
    }
end

---------------------------------------------------------------------------
-- Universal objects: any field and any call give another one, so drawing code
-- (textures, font strings, Easy Controller's slots) runs. Arithmetic or a
-- comparison on one raises: such a call needs a stub of its own.
---------------------------------------------------------------------------
local universalMeta = {}
local function Universal()
    return setmetatable({}, universalMeta)
end
universalMeta.__index = function(object, key)
    local value = Universal()
    rawset(object, key, value)
    return value
end
universalMeta.__call = function()
    return Universal()
end
Harness.Universal = Universal

-- A font string: its text takes no room, a number Easy Controller's drawing adds up
local function FontString()
    local text = Universal()
    text.GetStringWidth = function() return 0 end
    text.GetStringHeight = function() return 0 end
    return text
end

---------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------
local FrameMethods = {}
local frameMeta = {}
frameMeta.__index = function(frame, key)
    local found = FrameMethods[key]
    if found then return found end
    -- Any other method (CamelCase): does nothing, gives a universal object
    if type(key) == "string" and key:match("^%u") then
        return function() return Universal() end
    end
    return nil
end

local function lower(name)
    if type(name) == "string" then return name:lower() end
    return name
end

function FrameMethods:SetAttribute(name, value) rawget(self, "__attrs")[lower(name)] = value end
function FrameMethods:GetAttribute(name) return rawget(self, "__attrs")[lower(name)] end
function FrameMethods:SetScript(name, handler) rawget(self, "__scripts")[lower(name)] = handler end
function FrameMethods:GetScript(name) return rawget(self, "__scripts")[lower(name)] end
function FrameMethods:HasScript() return true end
function FrameMethods:HookScript(name, handler)
    local hooks = rawget(self, "__hooks")
    local key = lower(name)
    hooks[key] = hooks[key] or {}
    table.insert(hooks[key], handler)
end
function FrameMethods:Show() rawset(self, "__shown", true) end
function FrameMethods:Hide() rawset(self, "__shown", false) end
function FrameMethods:SetShown(shown) rawset(self, "__shown", shown and true or false) end
function FrameMethods:IsShown() return rawget(self, "__shown") end
function FrameMethods:IsVisible() return rawget(self, "__shown") end
function FrameMethods:SetParent(parent) rawset(self, "__parent", parent) end
function FrameMethods:GetParent() return rawget(self, "__parent") end
function FrameMethods:GetName() return rawget(self, "__name") end
function FrameMethods:RegisterEvent(event) rawget(self, "__events")[event] = true end
function FrameMethods:RegisterUnitEvent(event) rawget(self, "__events")[event] = true end
function FrameMethods:UnregisterEvent(event) rawget(self, "__events")[event] = nil end
function FrameMethods:UnregisterAllEvents() rawset(self, "__events", {}) end
function FrameMethods:IsEventRegistered(event) return rawget(self, "__events")[event] == true end
function FrameMethods:EnableGamePadStick(enable)
    Harness.captureCalls = Harness.captureCalls + 1
    if Harness.refuseCapture then error("EnableGamePadStick refused", 0) end
    rawset(self, "__stick", enable and true or false)
end
function FrameMethods:IsGamePadStickEnabled() return rawget(self, "__stick") end
function FrameMethods:IsProtected() return false, false end
function FrameMethods:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
function FrameMethods:GetWidth() return 0 end
function FrameMethods:GetHeight() return 0 end
function FrameMethods:GetCenter() return 0, 0 end
function FrameMethods:GetScale() return 1 end
function FrameMethods:GetEffectiveScale() return 1 end
function FrameMethods:CreateTexture() return Universal() end
function FrameMethods:CreateFontString() return FontString() end
function FrameMethods:CreateMaskTexture() return Universal() end
function FrameMethods:CreateAnimationGroup() return Universal() end
function FrameMethods:CreateLine() return Universal() end

function CreateFrame(frameType, name, parent, template)
    local frame = setmetatable({
        __type = frameType, __name = name, __parent = parent, __template = template,
        __attrs = {}, __scripts = {}, __hooks = {}, __events = {}, __shown = true, __stick = false,
    }, frameMeta)
    if name then _G[name] = frame end
    table.insert(Harness.frames, frame)
    return frame
end

-- Calls the OnEvent script of every frame registered for the event
function Harness.Fire(event, ...)
    local frames = {}
    for i, frame in ipairs(Harness.frames) do frames[i] = frame end
    for _, frame in ipairs(frames) do
        if rawget(frame, "__events")[event] then
            local handler = rawget(frame, "__scripts").onevent
            if handler then handler(frame, event, ...) end
        end
    end
end

-- Runs a frame's script as the client would: its own handler, then its hooks in order
function Harness.FireScript(frame, name, ...)
    local key = name:lower()
    local handler = rawget(frame, "__scripts")[key]
    if handler then handler(frame, ...) end
    for _, hook in ipairs(rawget(frame, "__hooks")[key] or {}) do hook(frame, ...) end
end

-- How many hooks a frame's script carries
function Harness.HookCount(frame, name)
    return #(rawget(frame, "__hooks")[name:lower()] or {})
end

-- Whether any frame is registered for the event
function Harness.Registered(event)
    for _, frame in ipairs(Harness.frames) do
        if rawget(frame, "__events")[event] then return true end
    end
    return false
end

---------------------------------------------------------------------------
-- Globals
---------------------------------------------------------------------------
UIParent = CreateFrame("Frame", "UIParent")
WorldFrame = CreateFrame("Frame", "WorldFrame")

function InCombatLockdown() return Harness.combat end
function issecretvalue(value) return value == Harness.SECRET or value == Harness.SECRET_LENGTH end

-- Post-hooks with the client's behaviour: the original runs, then the hook with the
-- same arguments; the original's answers are returned; an error in the original
-- skips the hook
function hooksecurefunc(first, second, third)
    local owner, name, hook = first, second, third
    if type(first) ~= "table" then owner, name, hook = _G, first, second end
    local original = owner[name]
    owner[name] = function(...)
        local answers = { original(...) }
        hook(...)
        return unpack(answers)
    end
end

function SecureHandlerWrapScript() end
function SecureHandlerSetFrameRef() end
function SecureHandlerExecute() end
function ClearOverrideBindings() end

C_Timer = {
    After = function(_, callback) table.insert(Harness.timers, callback) end,
    NewTimer = function() return Universal() end,
    NewTicker = function() return Universal() end,
}
function Harness.RunTimers()
    local queued = Harness.timers
    Harness.timers = {}
    for _, callback in ipairs(queued) do callback() end
end

function GetTime() return 1000 end
date = os.date
time = os.time
format = string.format
strsub, strfind, strmatch, strlower, strupper, strlen, strrep = string.sub, string.find, string.match,
    string.lower, string.upper, string.len, string.rep
gmatch, gsub = string.gmatch, string.gsub
tinsert, tremove = table.insert, table.remove
function wipe(t)
    for key in pairs(t) do t[key] = nil end
    return t
end

C_Texture = { GetAtlasInfo = function() return nil end }
C_GamePad = {
    GetDeviceMappedState = function() return Harness.pad end,
    StickIndexToConfigName = function(index) return Harness.stickConfig[index + 1] end,
}
NUM_BAG_SLOTS = 4
C_Container = {
    GetContainerNumSlots = function() return 0 end,
    GetContainerItemID = function() return nil end,
    GetContainerItemInfo = function() return nil end,
}
C_Item = {
    GetItemCount = function() return 0 end,
    GetItemSpell = function() return nil end,
    GetItemNameByID = function() return nil end,
    GetItemInfo = function() return nil end,
    GetItemInfoInstant = function() return nil end,
}
C_Spell = { GetSpellName = function() return nil end }
C_AddOns = {
    GetAddOnMetadata = function(addon, field)
        local fields = Harness.metadata[addon]
        return fields and fields[field] or nil
    end,
}
C_CVar = { GetCVar = function() return nil end, SetCVar = function() end }
function GetCVar() return nil end
function SetCVar() end
function GetBindingAction() return "" end
function UnitLevel() return 60 end
function UnitExists() return false end
function GetLocale() return "enUS" end

DEFAULT_CHAT_FRAME = {
    AddMessage = function(_, text) table.insert(Harness.chat, text) end,
}
SlashCmdList = {}
GameTooltip = Universal()
NumberFontNormal = Universal()
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
function geterrorhandler() return function(message) error(message, 0) end end

---------------------------------------------------------------------------
-- Easy Controller's namespace (its CK), as its other files would leave it
---------------------------------------------------------------------------
-- 1.28.4's DEFAULTS.wheel (Reference/EasyController-1.28.4/Core.lua:110-130)
function Harness.WheelDefaults()
    return {
        enabled = true, variants = true, locked = true,
        hold = false,
        aimStick = "left",
        stickRelease = false,
        usableHidden = { [6948] = true },
        usableEnabled = true,
        staySeated = true,
        stillBandaging = true,
        categories = { food = true, drink = true, healthPotion = true, manaPotion = true, healthstone = true,
            manaGem = true, bandage = true, buffFood = true, elixir = true, scroll = true },
    }
end

function Harness.NewECNamespace()
    local CK = {}
    CK.L = setmetatable({}, { __index = function(_, key) return key end })
    -- As Easy Controller's Input.lua: created without a parent, then reparented
    function CK.NewFrame(frameType, name, parent, template)
        local frame = CreateFrame(frameType, name, nil, template)
        if parent then frame:SetParent(parent) end
        return frame
    end
    CK.Paddles = {
        CreateSlot = function() return Universal() end,
        SetIcon = function() end,
    }
    -- (from 1.29.0, WheelLooks.lua draws the wheel's texts with it)
    CK.ConfigKit = { Text = function() return FontString() end, C = Universal() }
    CK.db = { settings = { wheel = Harness.WheelDefaults() } }
    function CK.GlyphMarkup() return "" end
    function CK.Print() end
    function CK.Plain(value) return value end
    return CK
end

function Harness.LoadChunk(text, name, ...)
    local chunk, problem = loadstring(text, "@" .. name)
    if not chunk then error(problem, 0) end
    return chunk(...)
end

function Harness.AddECFile(name, text)
    table.insert(Harness.sources.ec, { name = name, text = text })
end

function Harness.AddCompanionFile(name, text)
    table.insert(Harness.sources.companion, { name = name, text = text })
end
