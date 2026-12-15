local _, ns = ...

-- Patch 01, revision 4: keep walking while a wheel is aimed with the right stick
-- (Architecture/20261214-Patch01.md). Easy Controller's wheel captures both sticks
-- through its drawing frame (W.view) and, after a wheel closes with its aiming stick
-- still pushed, its hold frame (W.hold). A frame takes every stick or none
-- (STICK-CAPTURE-ALL), and the client ignores an addon handler's answer (S6). So
-- while a right-stick wheel is open and the left stick is pushed, the capture is let
-- go, as Easy Controller itself does for its D-pad wheels, and taken back when the
-- left stick is at rest: standing still, the wheel is exactly Easy Controller's.

local Walk = {}
ns.Walk = Walk

local state = {
    hooked = {},             -- "view" / "hold" -> the frame our hooks are on
    watch = {                -- per frame: did Easy Controller capture at show; did we let go
        view = { ecCaptured = false, released = false },
        hold = { ecCaptured = false, released = false },
    },
    moveIndex = 1,           -- the movement stick's index in the gamepad state
    pendingInstall = false,
    pendingReason = nil,     -- "combat" or "saved"
    toldMissing = false,
    stoodDown = false,
    lookup = nil,            -- the last lookup: { kind = "Ready" | "NotBuilt" | "Missing", ... }
    internals = nil,
}
Walk.state = state

local LINE_ON = "walking on right-stick wheels is on."
local LINE_OFF = "walking on right-stick wheels is off: Easy Controller's wheels keep both sticks, as without this addon."

local events = CreateFrame("Frame")

---------------------------------------------------------------------------
-- Which stick a wheel aims with (§4.1)
---------------------------------------------------------------------------
-- From Easy Controller's own attributes: "ck-pstick" is always the camera stick
local function wheelAim(internals)
    local W, wheel = internals.wheelModule, internals.wheel
    local wheelId = wheel:GetAttribute("wheel") or "c"
    if W.isDpad(wheelId) then return "NoStick" end
    if W.isSmall(wheelId) then return "RightStick" end
    local aim, camera = wheel:GetAttribute("ck-stick"), wheel:GetAttribute("ck-pstick")
    if type(aim) == "number" and type(camera) == "number" and aim == camera then return "RightStick" end
    return "LeftStick"
end
Walk.WheelAim = wheelAim

---------------------------------------------------------------------------
-- The movement stick (§4.2): its index by its config name, as Easy Controller
-- and Blizzard's axis listener find it (MOVEMENT-STICK-READABLE); its length now
---------------------------------------------------------------------------
local function gamepadState()
    local get = C_GamePad and C_GamePad.GetDeviceMappedState
    if type(get) ~= "function" then return nil end
    local ok, pad = pcall(get)
    if ok and type(pad) == "table" then return pad end
    return nil
end

local function movementIndex()
    local pad = gamepadState()
    local name = C_GamePad and C_GamePad.StickIndexToConfigName
    if not pad or type(name) ~= "function" then return 1 end
    local count = pad.stickCount
    if not ns.Plain(count) or type(count) ~= "number" then return 1 end
    for i = 1, count do
        local ok, config = pcall(name, i - 1)
        if ok and ns.Plain(config) and config == "Movement" then return i end
    end
    return 1
end

-- The movement stick's length, or nil when it can't be read
local function movementPush()
    local pad = gamepadState()
    local sticks = pad and pad.sticks
    if type(sticks) ~= "table" then return nil end
    local stick = sticks[state.moveIndex]
    if type(stick) ~= "table" then return nil end
    local length = stick.len
    if not ns.Plain(length) or type(length) ~= "number" then return nil end
    return length
end

---------------------------------------------------------------------------
-- Following the left stick (§4.2, §4.3)
---------------------------------------------------------------------------
-- "Release" lets the sticks go, "Retake" captures them again as Easy Controller
-- had them, "Leave" changes nothing. Only a capture Easy Controller made is ever
-- let go; at every other moment the frame's capture is Easy Controller's own.
local function captureDecision(watch)
    if not watch.ecCaptured then return "Leave" end
    local db = ns.db
    local active = db ~= nil and db.walk == true and not state.stoodDown and state.internals ~= nil
    if not active or wheelAim(state.internals) ~= "RightStick" then
        return watch.released and "Retake" or "Leave"
    end
    local push = movementPush()
    if push == nil then return "Leave" end
    if watch.released then
        if push < ns.WALK_REST then return "Retake" end
        return "Leave"
    end
    if push > ns.WALK_PUSH then return "Release" end
    return "Leave"
end
Walk.CaptureDecision = captureDecision

local function apply(role, frame, decision)
    if decision == "Leave" then return end
    local watch = state.watch[role]
    local capture = decision == "Retake"
    local diag = ns.db and ns.db.diag
    local ok = pcall(frame.EnableGamePadStick, frame, capture)
    if not ok then
        if diag then diag.failed = diag.failed + 1 end
        return
    end
    watch.released = not capture
    if diag then
        if capture then
            diag.retaken = diag.retaken + 1
        else
            diag.released = diag.released + 1
        end
    end
end

-- After Easy Controller's OnShow: what it captured is its own state
function Walk.OnShow(role, frame)
    local watch = state.watch[role]
    local ok, captured = pcall(frame.IsGamePadStickEnabled, frame)
    watch.ecCaptured = ok and ns.Plain(captured) and captured == true
    watch.released = false
    state.moveIndex = movementIndex()
    apply(role, frame, captureDecision(watch))
end

-- After Easy Controller's OnUpdate, each frame while the frame shows
function Walk.OnUpdate(role, frame)
    local watch = state.watch[role]
    local ok, shown = pcall(frame.IsShown, frame)
    if not ok or shown ~= true then
        -- (hidden by its own OnUpdate: Easy Controller's OnHide set its capture)
        watch.released = false
        return
    end
    apply(role, frame, captureDecision(watch))
end

---------------------------------------------------------------------------
-- Installing (§4.4) and standing down (§4.6)
---------------------------------------------------------------------------
local function waitOutCombat(on)
    if on then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
    else
        events:UnregisterEvent("PLAYER_REGEN_ENABLED")
    end
end

local function clearPending()
    state.pendingInstall, state.pendingReason = false, nil
    waitOutCombat(false)
end

local function standDown(names)
    local list = {}
    for i = 1, math.min(#names, ns.MISSING_CAP) do list[i] = names[i] end
    if ns.db then ns.db.diag.missing = list end
    if state.toldMissing then return end
    state.toldMissing = true
    ns.Say("walking on right-stick wheels is off: Easy Controller has changed (missing: "
        .. table.concat(list, ", ") .. "). /ecqw for details.")
end

-- Our hooks on one frame, once per frame: after Easy Controller's own scripts
local function hook(role, frame)
    local okShow = pcall(frame.HookScript, frame, "OnShow", function(self) Walk.OnShow(role, self) end)
    local okUpdate = okShow and pcall(frame.HookScript, frame, "OnUpdate", function(self) Walk.OnUpdate(role, self) end)
    return okShow and okUpdate
end

function Walk.Install()
    if not ns.db then
        state.pendingInstall, state.pendingReason = true, "saved"
        return "Deferred"
    end
    if InCombatLockdown() then
        state.pendingInstall, state.pendingReason = true, "combat"
        waitOutCombat(true)
        return "Deferred"
    end
    local lookup = ns.FindInternals()
    state.lookup = lookup
    clearPending()
    if lookup.kind == "NotBuilt" then return "NotBuilt" end
    if lookup.kind == "Missing" then
        standDown(lookup.names)
        return "Missing"
    end
    local internals = lookup.internals
    state.internals = internals
    local count = 0
    for _, role in ipairs({ "view", "hold" }) do
        local frame = internals[role]
        if state.hooked[role] ~= frame then
            if not hook(role, frame) then
                -- (a hook already placed stays inert: stood down, it never lets go)
                state.stoodDown = true
                state.lookup = { kind = "Missing", names = { "ConsumableWheel." .. role .. ": hooks" } }
                standDown(state.lookup.names)
                return "Missing"
            end
            state.hooked[role] = frame
            ns.db.diag.installs = ns.db.diag.installs + 1
            count = count + 1
        end
    end
    return count > 0 and "Installed" or "AlreadyInstalled"
end

-- After each W:Fill that did its work (out of combat, with Easy Controller's
-- settings loaded), the attributes the aim reads must be there (D20)
function Walk.CheckAimAttributes()
    if state.stoodDown or not state.internals or InCombatLockdown() then return "Skipped" end
    local CK = _G.ControllerKeyboard
    if type(CK) ~= "table" or type(CK.db) ~= "table" then return "Skipped" end
    local wheel = state.internals.wheel
    local missing = {}
    for _, name in ipairs({ "ck-stick", "ck-pstick" }) do
        local ok, value = pcall(wheel.GetAttribute, wheel, name)
        if not ok or not ns.Plain(value) or type(value) ~= "number" then
            missing[#missing + 1] = "ConsumableWheel.frame: " .. name
        end
    end
    if #missing == 0 then return "Present" end
    state.stoodDown = true
    state.lookup = { kind = "Missing", names = missing }
    standDown(missing)
    return "Missing"
end

function Walk.OnSavedLoaded()
    if state.pendingInstall and state.pendingReason == "saved" then Walk.Install() end
end

---------------------------------------------------------------------------
-- The switch and the status (§4.5)
---------------------------------------------------------------------------
function Walk.SetOn(on)
    if not ns.db then return end
    ns.db.walk = on and true or false
    ns.Say(ns.db.walk and LINE_ON or LINE_OFF)
end

function Walk.StatusLines()
    local lines = {}
    local lookup = state.lookup
    if state.stoodDown and lookup and lookup.kind == "Missing" then
        lines[#lines + 1] = "Easy Controller's wheel: missing after a fill: " .. table.concat(lookup.names, ", ")
    elseif lookup == nil then
        lines[#lines + 1] = "Easy Controller's wheel: not looked up yet"
    elseif lookup.kind == "Ready" then
        lines[#lines + 1] = "Easy Controller's wheel: Ready"
    elseif lookup.kind == "NotBuilt" then
        lines[#lines + 1] = "Easy Controller's wheel: not built yet"
    else
        lines[#lines + 1] = "Easy Controller's wheel: missing: " .. table.concat(lookup.names, ", ")
    end
    if state.pendingInstall then
        lines[#lines + 1] = "Install: waiting for " .. (state.pendingReason == "combat" and "the end of combat" or "the saved variable")
    end
    lines[#lines + 1] = "Drawing frame: " .. (state.hooked.view and "hooked" or "not hooked")
        .. "; hold frame: " .. (state.hooked.hold and "hooked" or "not hooked")
    local db = ns.db
    if db then
        lines[#lines + 1] = "Walk while the right stick aims: " .. (db.walk and "on" or "off")
        local diag = db.diag
        lines[#lines + 1] = "Sticks let go: " .. diag.released .. "; taken back: " .. diag.retaken
            .. "; refused: " .. diag.failed
    end
    return lines
end

---------------------------------------------------------------------------
-- Events and hooks (§4.4, D11, D21)
---------------------------------------------------------------------------
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_LOGIN" then
        self:UnregisterEvent("PLAYER_LOGIN")
        Walk.Install()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if state.pendingInstall and state.pendingReason == "combat" then
            Walk.Install()
        else
            waitOutCombat(false)
        end
    end
end)

-- Easy Controller loads first (## Dependencies) and calls these as self:Build()
-- and self:Fill(), so post-hooks on its table see every call (§2.4)
local CK = _G.ControllerKeyboard
local W = type(CK) == "table" and CK.ConsumableWheel or nil
if type(W) == "table" and type(W.Build) == "function" then
    hooksecurefunc(W, "Build", function() Walk.Install() end)
end
if type(W) == "table" and type(W.Fill) == "function" then
    hooksecurefunc(W, "Fill", function() Walk.CheckAimAttributes() end)
end
