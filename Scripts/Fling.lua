--[=[ FLING SCRIPTS ]=]

--===========================================================================
-- deibidcomsono/Obsidian
--===========================================================================
local Library
do
    local ok, c = pcall(function()
        local g = (getgenv and getgenv()) or _G
        return (g and g.Library) or (shared and shared.Library)
    end)
    if ok and type(c) == "table" and c.CreateWindow then
        Library = c
    else
        local URL = "https://raw.githubusercontent.com/deividcomsono/Obsidian/refs/heads/main/Library.lua"
        local fok, src = pcall(game.HttpGet, game, URL)
        if not fok or type(src) ~= "string" or #src < 64 then
            warn("[Fling] Obsidian fetch failed.") return
        end
        local fn, err = (loadstring or load)(src)
        if not fn then warn("[Fling] compile: " .. tostring(err)) return end
        local rok, lib = pcall(fn)
        if not rok or type(lib) ~= "table" then
            warn("[Fling] invalid lib: " .. tostring(lib)) return
        end
        Library = lib
        pcall(function()
            local g = (getgenv and getgenv()) or _G
            if g then g.Library = Library end
            if shared then shared.Library = Library end
        end)
    end
end

--===========================================================================
-- same seevices type shit
--===========================================================================
local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS        = game:GetService("UserInputService")
local Workspace  = game:GetService("Workspace")
local LP         = Players.LocalPlayer

local V3          = Vector3.new
local CFnew       = CFrame.new
local CFangle     = CFrame.Angles
local rad         = math.rad
local rand        = math.random
local clamp       = math.clamp
local now         = os.clock

local unhookRefs  = {}
local function onUnload(fn) table.insert(unhookRefs, fn) end

local function myChar() return LP.Character end
local function myRoot()
    local c = myChar()
    if not c then return nil end
    return c:FindFirstChild("HumanoidRootPart")
        or c:FindFirstChild("UpperTorso")
        or c:FindFirstChild("Torso")
        or c:FindFirstChildWhichIsA("BasePart")
end
local function myHum()
    local c = myChar()
    return c and c:FindFirstChildOfClass("Humanoid")
end

--===========================================================================
-- config
--===========================================================================
local CFG = {
    -- Fling power
    Power         = 1500,        -- impulse magnitude (studs/s equivalent)
    VerticalBias  = 0.15,        -- 0..1 how much to lift target
    SpinPower     = 0,           -- angular impulse (0 = off)

    -- Timing
    ChargeMs      = 120,         -- how long to charge before release
    HoldMs        = 400,         -- how long to keep applying (re-apply window)
    NumPulses     = 3,           -- how many impulses applied across HoldMs
    ReapplyOnScrub = true,       -- re-apply if anti-fling zeroes velocity

    -- Target
    Radius        = 20,
    IncludeNPC    = true,
    TeamCheck     = true,

    -- Bypass ither antifling
    UseImpulse    = true,        -- ApplyImpulse (bypasses Velocity watchers)
    UseLinearVel  = true,        -- LinearVelocity with random name (bypasses Body* scrubber)
    UsePlatform   = true,        -- PlatformStand trick (breaks ragdoll anti-fling)
    UseRenderStep = true,        -- write in RenderStepped (after Stepped cleaners)
    BreakWalkSpeed= true,        -- force WalkSpeed during fling (breaks derag pin)
    RandomName    = true,        -- randomize LinearVelocity name
    RehookClean   = true,        -- re-hook GetPropertyChangedSignal on Velocity

    -- Hotkey
    Key           = "R",
}

--===========================================================================
-- state
--===========================================================================
local State = {
    target       = nil,
    targetRoot   = nil,
    active       = false,
    pulsesLeft   = 0,
    holdEnd      = 0,
    impulseDir   = V3(0,0,0),
    impulseMag   = 0,
    attachedBV   = nil,          -- LinearVelocity instance we own
    attachedBF   = nil,          -- VectorForce companion
    savedPlatform= false,
    savedWalk    = nil,
    scrubCount   = 0,            -- diagnostic
    disabled     = false,
}

--===========================================================================
-- targetting
--===========================================================================
local function getTeam(p)
    local ok, t = pcall(function() return p.Team end)
    return ok and t or nil
end

local function partOf(m)
    return m:FindFirstChild("HumanoidRootPart") or m:FindFirstChildWhichIsA("BasePart")
end

local function findTarget()
    local myRootP = myRoot()
    if not myRootP then return nil end
    local myTeam = getTeam(LP)
    local best, bestDist = nil, CFG.Radius

    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character then
            local isTeam = myTeam and getTeam(p) == myTeam
            if (not CFG.TeamCheck) or (not isTeam) then
                local r = partOf(p.Character)
                if r then
                    local dist = (r.Position - myRootP.Position).Magnitude
                    if dist < bestDist then best, bestDist = r, dist end
                end
            end
        end
    end
    if not best and CFG.IncludeNPC then
        for _, obj in ipairs(Workspace:GetChildren()) do
            if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid")
               and Players:GetPlayerFromCharacter(obj) == nil then
                local r = partOf(obj)
                if r then
                    local dist = (r.Position - myRootP.Position).Magnitude
                    if dist < bestDist then best, bestDist = r, dist end
                end
            end
        end
    end
    return best
end

--===========================================================================
-- bypass 1
--===========================================================================
local function applyImpulse(root, dir, mag, vertical)
    if not root then return end
    local total = dir * mag
    if vertical > 0 then
        total = total + V3(0, mag * vertical, 0)
    end
    -- ApplyImpulse bypasses Velocity property watchers
    pcall(function() root:ApplyImpulse(total) end)
    -- Also apply an angular impulse for spin
    if CFG.SpinPower > 0 then
        pcall(function() root:ApplyAngularImpulse(V3(0, CFG.SpinPower, 0)) end)
    end
end

--===========================================================================
-- bypass 2
--===========================================================================
local function attachLinearVelocity(root, dir, mag, vertical)
    local name = CFG.RandomName
        and ("_LV" .. tostring(rand(1000, 9999)))
        or "LinearVelocity"
    local lv = Instance.new("LinearVelocity")
    lv.Name = name
    local att = root:FindFirstChildWhichIsA("Attachment")
    local ownsAttachment = false
    if not att then
        att = Instance.new("Attachment")
        att.Name = "_A" .. tostring(rand(1000, 9999))
        att.Parent = root
        ownsAttachment = true
    end
    lv.Attachment0 = att
    lv:SetAttribute("_CreatedAttachment", ownsAttachment)
    lv.Parent = root
    lv.MaxForce = 1e9
    lv.VectorVelocity = dir * mag + V3(0, mag * vertical, 0)
    lv.ForceLimitMode = Enum.ForceLimitMode.PerAxis
    lv.MaxAxesForce = V3(1e9, 1e9, 1e9)
    return lv
end

local function detachLinearVelocity(lv)
    if not lv then return end
    local att = lv.Attachment0
    local ownsAttachment = lv:GetAttribute("_CreatedAttachment") == true
    pcall(function() lv:Destroy() end)
    if ownsAttachment and att and att.Parent then
        pcall(function() att:Destroy() end)
    end
end

--===========================================================================
-- bypass 3
--===========================================================================
local function applyPlatformTrick()
    local h = myHum()
    if not h then return end
    State.savedPlatform = h.PlatformStand
    State.savedWalk = h.WalkSpeed
    -- Setting PlatformStand=true breaks most anti-ragdoll anti-fling
    h.PlatformStand = true
end

local function releasePlatformTrick()
    local h = myHum()
    if not h then return end
    if State.savedPlatform ~= nil then h.PlatformStand = State.savedPlatform end
    if CFG.BreakWalkSpeed and State.savedWalk ~= nil then
        h.WalkSpeed = State.savedWalk
    end
end

--===========================================================================
-- bypass 4
--===========================================================================
local scrubConn
local function installScrubDetector(root)
    if scrubConn then pcall(function() scrubConn:Disconnect() end) end
    if not CFG.RehookClean then return end
    scrubConn = root:GetPropertyChangedSignal("AssemblyLinearVelocity"):Connect(function()
        -- If anti-fling zeroes mid-fling, count it and re-impulse
        if State.active and State.pulsesLeft > 0 then
            local v = root.AssemblyLinearVelocity
            if v.Magnitude < 5 then
                State.scrubCount = State.scrubCount + 1
                applyImpulse(root, State.impulseDir, State.impulseMag, CFG.VerticalBias)
            end
        end
    end)
end

--===========================================================================
-- fling
--===========================================================================
local function damageTarget(root)
    -- Real "fling" impact are from physics collision
    if not root then return end
    local tRoot = State.targetRoot
    if tRoot then
        local dir = (tRoot.Position - root.Position)
        if dir.Magnitude > 0.1 then
            local push = dir.Unit * (CFG.Power * 1.5)
            pcall(function() tRoot:ApplyImpulse(push) end)
        end
    end
end

local function startFling(target)
    local root = myRoot()
    if not root or not target then
        State.active = false
        return
    end
    State.target = target
    State.targetRoot = target
    State.active = true
    State.pulsesLeft = CFG.NumPulses
    State.holdEnd = now() + CFG.HoldMs / 1000
    State.scrubCount = 0

    local dir = (target.Position - root.Position)
    if dir.Magnitude < 0.01 then
        local camera = Workspace.CurrentCamera
        dir = camera and camera.CFrame.LookVector or V3(0, 0, -1)
    else
        dir = dir.Unit
    end
    State.impulseDir = dir
    State.impulseMag = CFG.Power

    -- layer 1: ApplyImpulse
    if CFG.UseImpulse then
        applyImpulse(root, dir, CFG.Power, CFG.VerticalBias)
    end
    -- layer 2: LinearVelocity
    if CFG.UseLinearVel then
        detachLinearVelocity(State.attachedBV)
        State.attachedBV = attachLinearVelocity(root, dir, CFG.Power * 0.9, CFG.VerticalBias)
    end
    -- layer 3: PlatformStand (also lifts out of ragdoll pin)
    if CFG.UsePlatform then
        applyPlatformTrick()
    end
    -- layer 4: ScrubDetector
    installScrubDetector(root)
end

local function stopFling()
    if not State.active then return end
    State.active = false
    State.pulsesLeft = 0

    detachLinearVelocity(State.attachedBV)
    State.attachedBV = nil

    releasePlatformTrick()
    if scrubConn then pcall(function() scrubConn:Disconnect() end) scrubConn = nil end

    State.target = nil
    State.targetRoot = nil
end

--===========================================================================
-- updating loops
--===========================================================================
local accum = 0
local function loop(dt)
    if State.disabled then return end
    accum += dt

    if not State.active then
        -- auto-target preview
        if State.targetRoot and not State.targetRoot.Parent then State.target = nil State.targetRoot = nil end
        return
    end

    local root = myRoot()
    if not root then stopFling() return end

    -- re-apply impulse on holds (bounded per frame)
    if State.pulsesLeft > 0 and now() < State.holdEnd then
        if CFG.UseImpulse then
            -- small nudge each frame
            applyImpulse(root, State.impulseDir, State.impulseMag * 0.15, CFG.VerticalBias * 0.5)
        end
        if CFG.UseLinearVel and State.attachedBV then
            -- re-assert velocity
            pcall(function()
                State.attachedBV.VectorVelocity =
                    State.impulseDir * (CFG.Power * 0.9) + V3(0, CFG.Power * 0.9 * CFG.VerticalBias, 0)
            end)
        end
        -- countdown
        if accum >= (CFG.HoldMs / 1000) / math.max(CFG.NumPulses, 1) then
            accum = 0
            State.pulsesLeft -= 1
            damageTarget(root)
        end
    else
        stopFling()
    end
end

local loopConn
local function bindLoop()
    if loopConn then
        loopConn:Disconnect()
        loopConn = nil
    end
    if CFG.UseRenderStep then
        loopConn = RunService.RenderStepped:Connect(loop)
    else
        loopConn = RunService.Stepped:Connect(function(_, dt) loop(dt) end)
    end
end
bindLoop()
onUnload(function()
    if loopConn then loopConn:Disconnect(); loopConn = nil end
end)

--===========================================================================
-- manual trigger
--===========================================================================
local function doFling()
    local target = findTarget()
    if not target then
        print("[Fling] no target in range")
        return
    end
    startFling(target)
end

local hk = UIS.InputBegan:Connect(function(i, gp)
    if gp then return end
    if i.KeyCode == Enum.KeyCode[CFG.Key] then doFling() end
end)
onUnload(function() hk:Disconnect() end)

--===========================================================================
-- deividcomsono/Obsidian
--===========================================================================
local Window = Library:CreateWindow({
    Title = "Fling",
    AutoShow = true, TabPadding = 8, MenuFadeTime = 0.2,
})
local Tabs = {
    Fling  = Window:AddTab("Fling"),
    Bypass = Window:AddTab("Bypass"),
    Info   = Window:AddTab("Info"),
}

-- FLING tab
local f1 = Tabs.Fling:AddLeftGroupbox("Power")
f1:AddSlider("Power", {
    Text = "Fling power", Min = 200, Max = 5000, Rounding = 0,
    Default = CFG.Power,
    Callback = function(v) CFG.Power = v end,
})
f1:AddSlider("Vertical", {
    Text = "Vertical bias", Min = 0, Max = 1, Rounding = 2,
    Default = CFG.VerticalBias,
    Callback = function(v) CFG.VerticalBias = v end,
})
f1:AddSlider("Spin", {
    Text = "Spin power", Min = 0, Max = 200, Rounding = 0,
    Default = CFG.SpinPower,
    Callback = function(v) CFG.SpinPower = v end,
})

local f2 = Tabs.Fling:AddRightGroupbox("Timing")
f2:AddSlider("HoldMs", {
    Text = "Hold time (ms)", Min = 100, Max = 1000, Rounding = 0,
    Default = CFG.HoldMs,
    Callback = function(v) CFG.HoldMs = v end,
})
f2:AddSlider("Pulses", {
    Text = "Pulse count", Min = 1, Max = 10, Rounding = 0,
    Default = CFG.NumPulses,
    Callback = function(v) CFG.NumPulses = v end,
})
f2:AddKeyPicker("Key", {
    Text = "Fling key", Mode = "Toggle",
    Default = CFG.Key,
    ChangedCallback = function(keyCode) CFG.Key = keyCode and keyCode.Name or "R" end,
})
f2:AddButton({
    Text = "FLING!!!",
    Func = function() doFling() end,
})

-- BYPASS tab
local b1 = Tabs.Bypass:AddLeftGroupbox("Anti-Fling Bypass")
b1:AddToggle("UseImpulse", {
    Text = "ApplyImpulse (bypasses Velocity watchers)",
    Default = CFG.UseImpulse,
    Callback = function(v) CFG.UseImpulse = v end,
})
b1:AddToggle("UseLV", {
    Text = "LinearVelocity (non-Body*, random name)",
    Default = CFG.UseLinearVel,
    Callback = function(v) CFG.UseLinearVel = v end,
})
b1:AddToggle("UsePlat", {
    Text = "PlatformStand trick",
    Default = CFG.UsePlatform,
    Callback = function(v) CFG.UsePlatform = v end,
})
b1:AddToggle("UseRender", {
    Text = "Write in RenderStepped",
    Default = CFG.UseRenderStep,
    Callback = function(v)
        CFG.UseRenderStep = v
        bindLoop()
    end,
})
b1:AddToggle("RandName", {
    Text = "Randomize LinearVelocity name",
    Default = CFG.RandomName,
    Callback = function(v) CFG.RandomName = v end,
})
b1:AddToggle("Rehook", {
    Text = "Re-impulse on velocity scrub",
    Default = CFG.RehookClean,
    Callback = function(v) CFG.RehookClean = v end,
})
b1:AddToggle("BreakWS", {
    Text = "Restore WalkSpeed after fling",
    Default = CFG.BreakWalkSpeed,
    Callback = function(v) CFG.BreakWalkSpeed = v end,
})

local b2 = Tabs.Bypass:AddRightGroupbox("Target")
b2:AddSlider("Radius", {
    Text = "Target Radius", Min = 5, Max = 60, Rounding = 0,
    Default = CFG.Radius,
    Callback = function(v) CFG.Radius = v end,
})
b2:AddToggle("Team", {
    Text = "Team check", Default = CFG.TeamCheck,
    Callback = function(v) CFG.TeamCheck = v end,
})
b2:AddToggle("NPC", {
    Text = "Include NPCs", Default = CFG.IncludeNPC,
    Callback = function(v) CFG.IncludeNPC = v end,
})

-- INFO tab
local i1 = Tabs.Info:AddLeftGroupbox("Status")
local statusLabel = i1:AddLabel("Target: — · Scrub: 0")
local statusConn = RunService.Heartbeat:Connect(function()
    if now() % 0.5 < 0.02 then
        pcall(statusLabel.SetText, statusLabel, string.format(
            "Target: %s · Scrub: %d",
            State.target and State.target.Parent and State.target.Parent.Name or "—",
            State.scrubCount))
    end
end)
onUnload(function() statusConn:Disconnect() end)

local i2 = Tabs.Info:AddRightGroupbox("Lifecycle")
i2:AddButton({
    Text = "Unload",
    Func = function()
        stopFling()
        State.disabled = true
        for i = 1, #unhookRefs do pcall(unhookRefs[i]) end
        unhookRefs = {}
        if Window and Window.Destroy then pcall(Window.Destroy, Window) end
        print("[Fling] Unloaded.")
    end,
})

print("[Fling] i am here for you1. Key=" .. CFG.Key .. "  Power=" .. CFG.Power)
