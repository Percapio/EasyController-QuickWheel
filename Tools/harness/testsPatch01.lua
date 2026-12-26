-- Patch 01's checks, revision 4 (Architecture/20261214-Patch01.md §9.1). run.py gives each
-- check a fresh runtime: fakes.lua, this file, the sources, then Harness.RunCheck(id). A
-- check boots its own world with Harness.Boot, so no check inherits another's state.

local ADDON = "EasyController - Quick Wheel"
local Checks = {}

local function check(id, title, body)
    Checks[#Checks + 1] = { id = id, title = title, body = body }
end

function Harness.CheckIds()
    local ids = {}
    for i, entry in ipairs(Checks) do ids[i] = entry.id end
    return ids
end

function Harness.RunCheck(id)
    for _, entry in ipairs(Checks) do
        if entry.id == id then
            local ok, problem = pcall(entry.body)
            if ok then return true, entry.title end
            return false, entry.title .. ": " .. tostring(problem)
        end
    end
    return false, "no check " .. tostring(id)
end

local function expect(condition, message)
    if not condition then error(message, 2) end
end

local function equal(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)), 2)
    end
end

local function contains(list, value)
    for _, item in ipairs(list or {}) do
        if item == value then return true end
    end
    return false
end

-- A fresh world: Easy Controller's wheel files (opts.tweak may change its W before the
-- companion loads, as an Easy Controller update could), the companion's files, then the
-- events in the order asked:
--   "login-build"  ADDON_LOADED, PLAYER_LOGIN, W:Build()   (as at a login)
--   "build-login"  ADDON_LOADED, W:Build(), PLAYER_LOGIN
--   "none"         nothing: the check fires what it needs
function Harness.Boot(opts)
    opts = opts or {}
    Harness.combat = opts.combat or false
    local CK = Harness.NewECNamespace()
    _G.ControllerKeyboard = CK
    for _, file in ipairs(Harness.sources.ec) do
        Harness.LoadChunk(file.text, file.name, "EasyController", CK)
    end
    local W = CK.ConsumableWheel
    if opts.tweak then opts.tweak(W, CK) end
    local ns = {}
    for _, file in ipairs(Harness.sources.companion) do
        Harness.LoadChunk(file.text, file.name, ADDON, ns)
    end
    EasyControllerQuickWheelDB = opts.saved
    local order = opts.order or "login-build"
    if order == "login-build" then
        Harness.Fire("ADDON_LOADED", ADDON)
        Harness.Fire("PLAYER_LOGIN")
        W:Build()
    elseif order == "build-login" then
        Harness.Fire("ADDON_LOADED", ADDON)
        W:Build()
        Harness.Fire("PLAYER_LOGIN")
    end
    return { CK = CK, W = W, ns = ns, walk = ns.Walk, state = ns.Walk.state }
end

-- The wheel frame's attributes, as TOGGLE and W:Fill set them
local function aimAt(world, wheelId, stick, cameraStick)
    local wheel = world.W.frame
    wheel:SetAttribute("wheel", wheelId)
    wheel:SetAttribute("ck-stick", stick)
    wheel:SetAttribute("ck-pstick", cameraStick)
end

-- A wheel opening, as TOGGLE does it: its attributes, the frame shown, the view's OnShow
local function open(world, wheelId, stick, cameraStick)
    aimAt(world, wheelId, stick, cameraStick)
    world.W.frame:Show()
    Harness.FireScript(world.W.view, "OnShow")
end

local function tick(frame)
    Harness.FireScript(frame, "OnUpdate", 0.016)
end

local function captured(frame)
    return frame:IsGamePadStickEnabled()
end

local function diag(world) return world.ns.db.diag end

---------------------------------------------------------------------------
-- Installing
---------------------------------------------------------------------------
check("P01-01", "at login, both frames are hooked", function()
    local world = Harness.Boot()
    local state = world.state
    equal(state.lookup and state.lookup.kind, "Ready", "lookup")
    expect(state.hooked.view == world.W.view, "view hooked")
    expect(state.hooked.hold == world.W.hold, "hold hooked")
    equal(Harness.HookCount(world.W.view, "OnShow"), 1, "view: OnShow hooks")
    equal(Harness.HookCount(world.W.view, "OnUpdate"), 1, "view: OnUpdate hooks")
    equal(Harness.HookCount(world.W.hold, "OnShow"), 1, "hold: OnShow hooks")
    equal(Harness.HookCount(world.W.hold, "OnUpdate"), 1, "hold: OnUpdate hooks")
    equal(diag(world).installs, 2, "installs")
    equal(#Harness.chat, 0, "chat lines")
end)

check("P01-02", "a build before PLAYER_LOGIN installs the same", function()
    local world = Harness.Boot({ order = "build-login" })
    equal(world.state.lookup and world.state.lookup.kind, "Ready", "lookup")
    expect(world.state.hooked.view and world.state.hooked.hold, "both hooked")
    equal(diag(world).installs, 2, "installs")
end)

check("P01-03", "a build before the saved variable waits for it", function()
    local world = Harness.Boot({ order = "none" })
    world.W:Build()
    local state = world.state
    expect(state.pendingInstall and state.pendingReason == "saved", "waiting for the saved variable")
    expect(state.hooked.view == nil and state.hooked.hold == nil, "nothing hooked yet")
    Harness.Fire("ADDON_LOADED", ADDON)
    expect(state.hooked.view and state.hooked.hold, "both hooked at ADDON_LOADED")
    equal(diag(world).installs, 2, "installs")
    Harness.Fire("PLAYER_LOGIN")
    equal(diag(world).installs, 2, "installs after PLAYER_LOGIN")
end)

check("P01-04", "installing again hooks nothing twice", function()
    local world = Harness.Boot()
    world.W:Build()
    equal(world.walk.Install(), "AlreadyInstalled", "install again")
    equal(diag(world).installs, 2, "installs")
    equal(Harness.HookCount(world.W.view, "OnShow"), 1, "view: OnShow hooks")
    equal(Harness.HookCount(world.W.hold, "OnUpdate"), 1, "hold: OnUpdate hooks")
end)

---------------------------------------------------------------------------
-- Following the left stick on the drawing frame
---------------------------------------------------------------------------
check("P01-05", "standing still, a stick mini wheel keeps Easy Controller's capture", function()
    local world = Harness.Boot()
    Harness.SetSticks(0, 0.7)
    open(world, "m1", 1, 2)
    expect(captured(world.W.view), "captured at the opening")
    for _ = 1, 5 do tick(world.W.view) end
    expect(captured(world.W.view), "still captured")
    equal(diag(world).released, 0, "released")
end)

check("P01-06", "walking lets the sticks go, resting takes them back", function()
    local world = Harness.Boot()
    Harness.SetSticks(0.8, 0.7)
    open(world, "m1", 1, 2)
    expect(not captured(world.W.view), "let go at the opening while walking")
    equal(diag(world).released, 1, "released")
    Harness.SetSticks(0, 0.7)
    tick(world.W.view)
    expect(captured(world.W.view), "taken back at rest")
    equal(diag(world).retaken, 1, "retaken")
    Harness.SetSticks(0.6, 0)
    tick(world.W.view)
    expect(not captured(world.W.view), "let go again")
    equal(diag(world).released, 2, "released")
end)

check("P01-07", "the gap between pushed and at rest", function()
    local world = Harness.Boot()
    Harness.SetSticks(0, 0)
    open(world, "m1", 1, 2)
    Harness.SetSticks(0.18, 0)
    tick(world.W.view)
    expect(captured(world.W.view), "0.18 is not pushed")
    Harness.SetSticks(0.25, 0)
    tick(world.W.view)
    expect(not captured(world.W.view), "0.25 is pushed")
    Harness.SetSticks(0.17, 0)
    tick(world.W.view)
    expect(not captured(world.W.view), "0.17 is not yet at rest")
    Harness.SetSticks(0.1, 0)
    tick(world.W.view)
    expect(captured(world.W.view), "0.1 is at rest")
end)

check("P01-08", "a party spell's wheel follows the left stick", function()
    local world = Harness.Boot()
    Harness.SetSticks(0.8, 0)
    open(world, "p2061", 1, 2)
    expect(not captured(world.W.view), "let go while walking")
end)

check("P01-09", "a big wheel aimed with the left stick is never let go", function()
    local world = Harness.Boot()
    Harness.SetSticks(0.9, 0)
    open(world, "c", 1, 2)
    expect(captured(world.W.view), "captured at the opening")
    for _ = 1, 3 do tick(world.W.view) end
    expect(captured(world.W.view), "still captured")
    equal(diag(world).released, 0, "released")
end)

check("P01-10", "a big wheel aimed with the right stick follows the left stick", function()
    local world = Harness.Boot()
    Harness.SetSticks(0.9, 0)
    open(world, "3", 2, 2)
    expect(not captured(world.W.view), "let go while walking")
end)

check("P01-11", "an uncaptured frame stays Easy Controller's, even when a stick wheel replaces a D-pad one", function()
    local world = Harness.Boot()
    Harness.SetSticks(0.9, 0)
    open(world, "d1", 1, 2)
    expect(not captured(world.W.view), "Easy Controller doesn't capture for a D-pad wheel")
    local calls = Harness.captureCalls
    Harness.SetSticks(0, 0)
    tick(world.W.view)
    Harness.SetSticks(0.9, 0)
    tick(world.W.view)
    expect(not captured(world.W.view), "never captured")
    -- A stick mini wheel opened over it: TOGGLE changes the wheel without an OnShow (§2.3)
    aimAt(world, "m1", 1, 2)
    tick(world.W.view)
    Harness.SetSticks(0, 0)
    tick(world.W.view)
    expect(not captured(world.W.view), "still Easy Controller's: not captured")
    equal(Harness.captureCalls, calls, "no capture call of ours")
end)

check("P01-12", "the switch", function()
    local world = Harness.Boot()
    SlashCmdList.ECQW("walk off")
    equal(world.ns.db.walk, false, "db.walk")
    Harness.SetSticks(0.8, 0)
    open(world, "m1", 1, 2)
    expect(captured(world.W.view), "kept while off")
    SlashCmdList.ECQW("walk on")
    tick(world.W.view)
    expect(not captured(world.W.view), "let go once on")
    SlashCmdList.ECQW("walk off")
    tick(world.W.view)
    expect(captured(world.W.view), "taken back when turned off")
end)

check("P01-13", "a wheel switched while open takes the sticks back", function()
    local world = Harness.Boot()
    Harness.SetSticks(0.8, 0)
    open(world, "m1", 1, 2)
    expect(not captured(world.W.view), "let go on the stick mini wheel")
    aimAt(world, "c", 1, 2)
    tick(world.W.view)
    expect(captured(world.W.view), "taken back for the left-stick wheel")
end)

check("P01-14", "a secret stick length changes nothing", function()
    local world = Harness.Boot()
    Harness.SetSticks(0, 0)
    open(world, "m1", 1, 2)
    Harness.pad.sticks[1].len = Harness.SECRET_LENGTH
    tick(world.W.view)
    expect(captured(world.W.view), "still captured: a secret length is never compared")
end)

check("P01-15", "no gamepad state changes nothing", function()
    local world = Harness.Boot()
    Harness.pad = nil
    open(world, "m1", 1, 2)
    tick(world.W.view)
    expect(captured(world.W.view), "still captured")
end)

check("P01-16", "the hold frame follows the left stick after a right-stick wheel", function()
    local world = Harness.Boot()
    aimAt(world, "m1", 1, 2)
    Harness.SetSticks(0.8, 0.8)
    Harness.FireScript(world.W.hold, "OnShow")
    expect(not captured(world.W.hold), "after a stick mini wheel: let go while walking")
    aimAt(world, "c", 1, 2)
    Harness.FireScript(world.W.hold, "OnShow")
    expect(captured(world.W.hold), "after a left-stick wheel: kept")
end)

check("P01-17", "a refused capture call is counted, not raised", function()
    local world = Harness.Boot()
    Harness.SetSticks(0, 0)
    open(world, "m1", 1, 2)
    Harness.refuseCapture = true
    Harness.SetSticks(0.8, 0)
    tick(world.W.view)
    equal(diag(world).failed, 1, "failed")
    expect(not world.state.watch.view.released, "not marked let go")
end)

check("P01-18", "the movement stick is found by its config name", function()
    local world = Harness.Boot()
    Harness.stickConfig = { "Camera", "Movement" }
    Harness.SetSticks(0.8, 0)
    open(world, "m1", 1, 2)
    expect(captured(world.W.view), "stick 1 is the camera's here")
    Harness.SetSticks(0, 0.8)
    tick(world.W.view)
    expect(not captured(world.W.view), "stick 2, the movement stick, pushed")
end)

---------------------------------------------------------------------------
-- Standing down, and malformed internals
---------------------------------------------------------------------------
check("P01-19", "without the hold frame, nothing is hooked", function()
    local world = Harness.Boot({ tweak = function(W) W.BuildHold = function() end end })
    local state = world.state
    equal(state.lookup and state.lookup.kind, "Missing", "lookup")
    expect(contains(state.lookup.names, "ConsumableWheel.hold"), "names the hold")
    expect(state.hooked.view == nil, "the view not hooked")
    equal(Harness.HookCount(world.W.view, "OnShow"), 0, "view: no hook")
    equal(#Harness.chat, 1, "one chat line")
    expect(contains(diag(world).missing, "ConsumableWheel.hold"), "diag.missing")
    world.walk.Install()
    equal(#Harness.chat, 1, "still one chat line")
end)

check("P01-20", "a hold that is not a frame is missing, not an error", function()
    local world = Harness.Boot({ tweak = function(W) W.BuildHold = function(self) self.hold = 7 end end })
    equal(world.state.lookup and world.state.lookup.kind, "Missing", "lookup")
    expect(contains(world.state.lookup.names, "ConsumableWheel.hold"), "names the hold")
end)

check("P01-21", "a hold that can't be watched is missing, not an error", function()
    local region = setmetatable({}, { __index = {
        HasScript = function() return false end,
        HookScript = function() error("HookScript: unsupported script", 0) end,
        IsShown = function() return false end,
        EnableGamePadStick = function() end,
        IsGamePadStickEnabled = function() return false end,
    } })
    local world = Harness.Boot({ tweak = function(W) W.BuildHold = function(self) self.hold = region end end })
    equal(world.state.lookup and world.state.lookup.kind, "Missing", "lookup")
    expect(contains(world.state.lookup.names, "ConsumableWheel.hold"), "names the hold")
end)

check("P01-22", "a stand-down after a fill takes the sticks back and lets nothing go", function()
    local world = Harness.Boot({ tweak = function(W)
        local fill = W.Fill
        W.Fill = function(self, ...)
            fill(self, ...)
            self.frame:SetAttribute("ck-pstick", nil)
        end
    end })
    Harness.SetSticks(0.8, 0)
    open(world, "m1", 1, 2)
    expect(not captured(world.W.view), "let go before the fill")
    world.W:Fill()
    expect(world.state.stoodDown, "stood down")
    world.W.frame:SetAttribute("wheel", "m1")
    tick(world.W.view)
    expect(captured(world.W.view), "taken back after the stand-down")
    equal(#Harness.chat, 1, "one chat line")
end)

---------------------------------------------------------------------------
-- The saved variable and the events
---------------------------------------------------------------------------
check("P01-23", "no saved variable: walk on, fresh diagnostics", function()
    local world = Harness.Boot({ saved = nil })
    equal(world.ns.db.walk, true, "walk")
    equal(diag(world).version, "0.1.1-patch01", "version")
    equal(diag(world).ecVersion, "1.28.4", "ecVersion")
    equal(diag(world).released, 0, "released")
    equal(EasyControllerQuickWheelDB, world.ns.db, "the saved variable is the db")
end)

check("P01-24", "a saved variable: walk kept, diagnostics afresh", function()
    local world = Harness.Boot({ saved = { walk = false, diag = { released = 9 } } })
    equal(world.ns.db.walk, false, "walk")
    equal(diag(world).released, 0, "released")
    equal(diag(world).version, "0.1.1-patch01", "version")
end)

check("P01-25", "a saved variable that is not a table", function()
    local world = Harness.Boot({ saved = 42 })
    equal(world.ns.db.walk, true, "walk")
end)

check("P01-26", "events: another addon's ADDON_LOADED, then ours once, PLAYER_LOGIN once", function()
    local world = Harness.Boot({ order = "none" })
    Harness.Fire("ADDON_LOADED", "SomeOtherAddon")
    expect(world.ns.db == nil, "another addon's ADDON_LOADED is ignored")
    Harness.Fire("ADDON_LOADED", ADDON)
    local db = world.ns.db
    expect(db ~= nil, "loaded at ours")
    EasyControllerQuickWheelDB = { walk = false }
    Harness.Fire("ADDON_LOADED", ADDON)
    expect(world.ns.db == db, "ADDON_LOADED handled once")
    local installs = 0
    local install = world.walk.Install
    world.walk.Install = function(...)
        installs = installs + 1
        return install(...)
    end
    Harness.Fire("PLAYER_LOGIN")
    Harness.Fire("PLAYER_LOGIN")
    equal(installs, 1, "PLAYER_LOGIN handled once")
end)

check("P01-27", "in combat, the install waits for its end", function()
    local world = Harness.Boot({ combat = true })
    local state = world.state
    expect(state.pendingInstall and state.pendingReason == "combat", "waiting for the end of combat")
    expect(state.hooked.view == nil and state.hooked.hold == nil, "nothing hooked in combat")
    expect(Harness.Registered("PLAYER_REGEN_ENABLED"), "PLAYER_REGEN_ENABLED registered")
    Harness.combat = false
    Harness.Fire("PLAYER_REGEN_ENABLED")
    expect(state.hooked.view and state.hooked.hold, "both hooked after combat")
    expect(not state.pendingInstall, "no longer waiting")
    expect(not Harness.Registered("PLAYER_REGEN_ENABLED"), "PLAYER_REGEN_ENABLED unregistered")
end)

check("P01-28", "a missing part after combat settles the install", function()
    local world = Harness.Boot({ combat = true, tweak = function(W) W.BuildHold = function() end end })
    local lookups = 0
    local find = world.ns.FindInternals
    world.ns.FindInternals = function()
        lookups = lookups + 1
        return find()
    end
    Harness.combat = false
    Harness.Fire("PLAYER_REGEN_ENABLED")
    equal(world.state.lookup and world.state.lookup.kind, "Missing", "lookup")
    expect(not world.state.pendingInstall, "no longer waiting")
    expect(not Harness.Registered("PLAYER_REGEN_ENABLED"), "PLAYER_REGEN_ENABLED unregistered")
    Harness.Fire("PLAYER_REGEN_ENABLED")
    equal(lookups, 1, "no lookup after the install settled")
end)

---------------------------------------------------------------------------
-- After W:Fill
---------------------------------------------------------------------------
check("P01-29", "Easy Controller's own W:Fill sets the attributes the aim reads", function()
    local world = Harness.Boot()
    world.W:Fill()
    local wheel = world.W.frame
    equal(type(wheel:GetAttribute("wheel")), "string", "wheel")
    equal(type(wheel:GetAttribute("ck-stick")), "number", "ck-stick")
    equal(type(wheel:GetAttribute("ck-pstick")), "number", "ck-pstick")
    expect(not world.state.stoodDown, "not stood down")
    equal(#Harness.chat, 0, "chat lines")
end)

check("P01-30", "a fill that leaves ck-pstick unset stands the patch down", function()
    local world = Harness.Boot({ tweak = function(W)
        local fill = W.Fill
        W.Fill = function(self, ...)
            fill(self, ...)
            self.frame:SetAttribute("ck-pstick", nil)
        end
    end })
    world.W:Fill()
    expect(world.state.stoodDown, "stood down")
    expect(contains(world.state.lookup.names, "ConsumableWheel.frame: ck-pstick"), "names the attribute")
    equal(#Harness.chat, 1, "one chat line")
end)

check("P01-31", "a fill in combat checks nothing", function()
    local world = Harness.Boot()
    Harness.combat = true
    world.W:Fill()
    expect(not world.state.stoodDown, "not stood down")
    equal(#Harness.chat, 0, "chat lines")
end)

---------------------------------------------------------------------------
-- The command, and silence
---------------------------------------------------------------------------
check("P01-32", "/ecqw", function()
    Harness.Boot()
    SlashCmdList.ECQW("")
    local all = table.concat(Harness.chat, "\n")
    for _, needle in ipairs({ "0.1.1", "Easy Controller 1.28.4 (checked with 1.31.0)", "Ready", "Drawing frame: hooked", "hold frame: hooked",
        "aims: on", "Sticks let go: 0" }) do
        expect(all:find(needle, 1, true), "the status shows " .. needle)
    end
    local before = #Harness.chat
    SlashCmdList.ECQW("walk")
    SlashCmdList.ECQW("foo")
    equal(#Harness.chat, before + 2, "two usage lines")
    expect(Harness.chat[before + 1]:find("/ecqw walk on|off", 1, true), "usage")
end)

check("P01-33", "following the stick says nothing", function()
    local world = Harness.Boot()
    for _, case in ipairs({ { "m1", 1, 2 }, { "p2061", 1, 2 }, { "c", 1, 2 }, { "3", 2, 2 }, { "d1", 1, 2 } }) do
        Harness.SetSticks(0, 0.5)
        open(world, case[1], case[2], case[3])
        for _, push in ipairs({ 0.8, 0.1, 0.9, 0 }) do
            Harness.SetSticks(push, 0.5)
            tick(world.W.view)
            Harness.FireScript(world.W.hold, "OnShow")
            tick(world.W.hold)
        end
    end
    expect(diag(world).released > 0, "it did let go")
    equal(#Harness.chat, 0, "chat lines")
end)
