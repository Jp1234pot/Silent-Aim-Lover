--[=[UNIVERSAL AIMBOT]=]
--==============================================================
-- deividcomsono/Obsidianp
--==============================================================
local Library
do
    local OK, cached = pcall(function()
        local g = (getgenv and getgenv()) or _G
        return (g and g.Library) or (shared and shared.Library)
    end)
    if OK and cached and type(cached) == "table" and cached.CreateWindow then
        Library = cached
    else
        if type(game.HttpGet) ~= "function" then
            error("[Aimbot] Executor missing game:HttpGet — cannot load Obsidian.")
        end
        if type(loadstring) ~= "function" and type(load) ~= "function" then
            error("[Aimbot] Executor missing loadstring/load — cannot load Obsidian.")
        end
        local URL = "https://raw.githubusercontent.com/deividcomsono/Obsidian/refs/heads/main/Library.lua"
        local fetched, src = pcall(game.HttpGet, game, URL)
        if not fetched or type(src) ~= "string" or #src < 64 then
            error("[Aimbot] Failed to fetch Obsidian from " .. URL)
        end
        local loader = loadstring or load
        local fn, lerr = loader(src)
        if not fn then error("[Aimbot] loadstring failed: " .. tostring(lerr)) end
        local ok, lib = pcall(fn)
        if not ok or type(lib) ~= "table" then
            error("[Aimbot] Obsidian returned invalid library: " .. tostring(lib))
        end
        Library = lib
        pcall(function()
            local g = (getgenv and getgenv()) or _G
            if g then g.Library = Library end
            if shared then shared.Library = Library end
        end)
    end
end

--==============================================================
-- services
--==============================================================
local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local UserInput    = game:GetService("UserInputService")
local Workspace    = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local LocalPlayer  = Players.LocalPlayer
local Camera       = Workspace.CurrentCamera

local getRawMetatable = getrawmetatable
local setReadOnly     = setreadonly
local isCaller        = checkcaller
local hookfunction    = hookfunction
local mousemoverel   = mousemoverel
local mousemoveabs   = mousemoveabs
local now             = os.clock
local V3              = Vector3.new
local V2              = Vector2.new
local deg             = math.deg
local acos            = math.acos
local sqrt            = math.sqrt
local rand            = math.random
local clamp           = math.clamp

local unhookRefs = {}
local function onUnload(fn) table.insert(unhookRefs, fn) end

--==============================================================
-- configurationz
--==============================================================
local CFG = {
    -- Aim
    Enabled            = true,
    Mode               = "Camera",     -- "Camera" | "Mouse" | "InputDelta"
    ShowFOV            = true,
    FOV                = 90,           -- degrees (full cone)
    MaxDistance        = 800,
    Smoothing          = {
        Enabled = true,
        Profile = "Linear",            -- "Linear" | "Exp" | "Humanized"
        Speed   = 0.25,                -- lerp factor 0..1
        MaxDegPerSec = 720,
    },
    Bone               = "Head",       -- preferred hit part

    -- filters
    TeamCheck          = true,
    AliveCheck         = true,
    KnockCheck         = false,
    NPC                = true,
    WallCheck          = true,
    ToolCheck          = false,        -- require target to have a Tool? (unusual but spec)
    SelfToolCheck      = false,        -- require *local* tool equipped to aim

    -- score
    Priority           = "Crosshair",  -- "Crosshair" | "LowestHealth" | "Exposed" | "Weighted"
    Hysteresis         = 0.15,

    -- predicts
    Prediction         = true,
    ProjectileSpeed    = 1500,
    Gravity            = 196.2,
    RecoilComp         = 0,

    -- humanization
    Humanization       = true,
    Strength           = 0.6,
    JitterRadius       = 0.28,
    TimingJitterMs     = 8,
    AccuracyCap        = 0.8,

    -- perf
    UpdateHz           = 45,
    OverlayHz          = 30,
    MaxCandidates      = 24,
    VisThrottleMs      = 80,

    -- hotkeys
    KeyToggle          = "E",
    KeyOverlay         = "F2",
    KeyPanic           = "F4",

    -- indicator
    HighlightTarget    = true,
}

--==============================================================
-- state
--==============================================================
local State = {
    target       = nil,   -- Model
    targetPart   = nil,   -- BasePart to aim at
    targetPos    = V3(0,0,0),
    targetVel    = V3(0,0,0),
    targetScore  = 0,
    lastUpdate   = 0,
    lastVisCheck = 0,
    method       = "Camera",
    memOffsets   = setmetatable({}, { __mode = "k" }),
    disabled     = false,
    lastFOVHash  = -1,
    panel        = nil,
}
local Candidates, CAND_N = {}, 0

--==============================================================
-- 👀
--==============================================================
local HIT_PARTS = {
    "Head","UpperTorso","Torso","LowerTorso","HumanoidRootPart",
    "RightUpperArm","LeftUpperArm","RightUpperLeg","LeftUpperLeg",
    "RightArm","LeftArm","RightLeg","LeftLeg",
}
local function getHumanoid(m) return m and m:FindFirstChildOfClass("Humanoid") end
local function alive(m) local h = getHumanoid(m) return h and h.Health > 0 end
local function knocked(m)
    local h = getHumanoid(m)
    if not h then return false end
    if h.PlatformStand then return true end
    local stateName = "Unknown"
    pcall(function() stateName = h:GetState().Name end)
    return stateName == "Physics" or stateName == "FallingDown" or stateName == "Ragdoll"
end
local function getTeam(p) local ok, t = pcall(function() return p.Team end) return ok and t or nil end
local function localTool() return LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Tool") end
local function targetHasTool(m) return m and m:FindFirstChildOfClass("Tool") end
local function isPlayerModel(m) return Players:GetPlayerFromCharacter(m) ~= nil end
local function isNPCModel(m)
    return m and m:FindFirstChildOfClass("Humanoid") and not isPlayerModel(m)
end

local function getPart(model, preferred)
    if preferred then
        local p = model:FindFirstChild(preferred)
        if p and p:IsA("BasePart") then return p end
    end
    for i = 1, #HIT_PARTS do
        local p = model:FindFirstChild(HIT_PARTS[i])
        if p and p:IsA("BasePart") then return p end
    end
    return model:FindFirstChildWhichIsA("BasePart")
end

local function angleTo(pos, from, look)
    local d = pos - from
    local l1, l2 = d.Magnitude, look.Magnitude
    if l1 == 0 or l2 == 0 then return 180 end
    local dot = (d.X*look.X + d.Y*look.Y + d.Z*look.Z) / (l1*l2)
    return deg(acos(clamp(dot, -1, 1)))
end

local function wallVisible(part)
    if not part or not part.Parent then return false end
    local cam = Camera.CFrame.Position
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { LocalPlayer.Character, part.Parent }
    local hit = Workspace:Raycast(cam, part.Position - cam, params)
    return hit == nil or hit.Instance:IsDescendantOf(part.Parent)
end

--==============================================================
-- scanners
--==============================================================
local function scoreFor(model, part, myPos, look, myTeam)
    local dist = (part.Position - myPos).Magnitude
    if dist > CFG.MaxDistance then return -1 end
    local ang = angleTo(part.Position, myPos, look)
    if ang > CFG.FOV * 0.5 then return -1 end

    local player = Players:GetPlayerFromCharacter(model)
    if player then
        if CFG.TeamCheck and myTeam and getTeam(player) == myTeam then return -1 end
    else
        if not CFG.NPC then return -1 end
    end
    if CFG.AliveCheck and not alive(model) then return -1 end
    if CFG.KnockCheck and knocked(model) then return -1 end
    if CFG.ToolCheck and not targetHasTool(model) then return -1 end

    local healthScore = 1
    local hum = getHumanoid(model)
    if hum then healthScore = 1 - (hum.Health / math.max(hum.MaxHealth, 1)) end

    local fovScore  = 1 - (ang / (CFG.FOV * 0.5 + 0.001))
    local distScore = 1 - (dist / CFG.MaxDistance)

    local score
    if CFG.Priority == "Crosshair" then
        score = fovScore * 0.7 + distScore * 0.3
    elseif CFG.Priority == "LowestHealth" then
        score = healthScore * 0.7 + fovScore * 0.3
    elseif CFG.Priority == "Exposed" then
        score = fovScore * 0.5 + distScore * 0.5
    else -- weighted
        score = fovScore * 0.4 + distScore * 0.3 + healthScore * 0.3
    end

    if CFG.Humanization and CFG.Strength > 0 then
        score = score + (rand() - 0.5) * 0.15 * CFG.Strength
    end
    return score
end

local function rebuildCandidates()
    CAND_N = 0
    local char = LocalPlayer.Character
    if not char then return end
    local myTeam = getTeam(LocalPlayer)
    local myPos  = Camera.CFrame.Position
    local look   = Camera.CFrame.LookVector

    for _, player in ipairs(Players:GetPlayers()) do
        if CAND_N >= CFG.MaxCandidates then break end
        if player ~= LocalPlayer then
            local c = player.Character
            if c then
                local part = getPart(c, CFG.Bone)
                if part then
                    local ok, s = pcall(scoreFor, c, part, myPos, look, myTeam)
                    if ok and s > 0 then
                        CAND_N = CAND_N + 1
                        local slot = Candidates[CAND_N] or {}
                        Candidates[CAND_N] = slot
                        slot.model, slot.part, slot.score = c, part, s
                    end
                end
            end
        end
    end
    if CFG.NPC then
        for _, obj in ipairs(Workspace:GetChildren()) do
            if CAND_N >= CFG.MaxCandidates then break end
            if obj:IsA("Model") and isNPCModel(obj) then
                local part = getPart(obj, CFG.Bone)
                if part then
                    local ok, s = pcall(scoreFor, obj, part, myPos, look, myTeam)
                    if ok and s > 0 then
                        CAND_N = CAND_N + 1
                        local slot = Candidates[CAND_N] or {}
                        Candidates[CAND_N] = slot
                        slot.model, slot.part, slot.score = obj, part, s
                    end
                end
            end
        end
    end
end

local function chooseTarget()
    if CAND_N == 0 then return nil end
    local t = now() * 1000
    local canRay = (t - State.lastVisCheck) >= CFG.VisThrottleMs
    local totalW = 0
    for i = 1, CAND_N do
        local c = Candidates[i]
        local vis = true
        if CFG.WallCheck and canRay then
            vis = wallVisible(c.part)
            State.lastVisCheck = t
        end
        c._vis = vis
        if vis then totalW = totalW + math.max(c.score, 0.001) end
    end
    if totalW <= 0 then return nil end

    -- hysteris
    local current = State.target
    if current then
        for i = 1, CAND_N do
            local c = Candidates[i]
            if c.model == current and c._vis then
                local thresh = State.targetScore * (1 + CFG.Hysteresis * CFG.Strength)
                local better
                for j = 1, CAND_N do
                    local d = Candidates[j]
                    if d._vis and d.model ~= current and d.score > thresh then
                        if not better or d.score > better.score then better = d end
                    end
                end
                if not better then
                    return current, c.part, c.score, c.part.Position,
                        c.part.AssemblyLinearVelocity
                end
            end
        end
    end

    local pick, acc = rand() * totalW, 0
    for i = 1, CAND_N do
        local c = Candidates[i]
        if c._vis then
            acc = acc + math.max(c.score, 0.001)
            if acc >= pick then
                return c.model, c.part, c.score, c.part.Position,
                    c.part.AssemblyLinearVelocity or V3(0,0,0)
            end
        end
    end
end

--==============================================================
-- math/humanization
--==============================================================
local function sampleTri(minV, maxV, mode)
    local u = rand()
    local f = (mode - minV) / (maxV - minV)
    if u < f then return minV + sqrt(u * (maxV - minV) * (mode - minV))
    else return maxV - sqrt((1 - u) * (maxV - minV) * (maxV - mode)) end
end

local function humanizePartPos(part, model)
    if not CFG.Humanization or CFG.Strength <= 0 then return part.Position end
    local r = CFG.JitterRadius * CFG.Strength
    local mem = State.memOffsets[model]
    local last = mem and mem.last
    local ox, oy, oz, tries = 0, 0, 0, 0
    repeat
        ox = sampleTri(-r, r, 0)
        oy = sampleTri(-r, r, 0)
        oz = sampleTri(-r, r, 0)
        tries = tries + 1
    until (not last) or tries >= 3 or (V3(ox,oy,oz) - last).Magnitude > r * 0.05
    local sz = part.Size
    local maxOff = math.min(sz.X, sz.Y, sz.Z) * CFG.AccuracyCap
    local off = V3(ox, oy, oz)
    if off.Magnitude > maxOff then off = off * (maxOff / off.Magnitude) end
    State.memOffsets[model] = { last = off, count = (mem and mem.count or 0) + 1 }
    return part.Position + off
end

local function humanizeDelay()
    if not CFG.Humanization or CFG.Strength <= 0 or CFG.TimingJitterMs <= 0 then
        return 0
    end
    local d = sampleTri(0, CFG.TimingJitterMs, CFG.TimingJitterMs * 0.4)
    return clamp(d, 0, CFG.TimingJitterMs) * CFG.Strength / 1000
end

--==============================================================
-- projection
--==============================================================
local function predictPos(part, basePos, timeAheadMs)
    if not CFG.Prediction or not part then return basePos end
    local dist = (basePos - Camera.CFrame.Position).Magnitude
    local speed = math.max(CFG.ProjectileSpeed, 1)
    local t = dist / speed
    if timeAheadMs then t = t + timeAheadMs / 1000 end
    local vel = part.AssemblyLinearVelocity
    local p = basePos + vel * t
    p = p - V3(0, 0.5 * CFG.Gravity * t * t, 0)
    return p
end

--==============================================================
-- methods
--==============================================================
local function aimCamera(targetPos, dt)
    local camPos = Camera.CFrame.Position
    local cur = Camera.CFrame
    local want = CFrame.lookAt(camPos, targetPos)
    local smoothing = CFG.Smoothing
    if smoothing.Enabled then
        local alpha = smoothing.Speed
        if smoothing.Profile == "Exp" then
            alpha = 1 - math.exp(-smoothing.Speed * 12 * (dt or 1/60))
        elseif smoothing.Profile == "Humanized" then
            local base = 1 - math.exp(-smoothing.Speed * 12 * (dt or 1/60))
            alpha = clamp(base * (0.8 + rand() * 0.4), 0, 1)
        end
        local angle = clamp(smoothing.MaxDegPerSec * (dt or 1/60), 0, 180)
        alpha = math.min(alpha, angle / math.max(angleTo(targetPos, camPos, cur.LookVector), 0.001))
        Camera.CFrame = cur:Lerp(want, alpha)
    else
        Camera.CFrame = want
    end
end

local function aimMouse(targetPos, dt)
    local camPos = Camera.CFrame.Position
    local cur = Camera.CFrame
    local want = CFrame.lookAt(camPos, targetPos)
    local alpha = CFG.Smoothing.Enabled and CFG.Smoothing.Speed or 1
    local blended = cur:Lerp(want, alpha)
    -- move mouse via engine API so view follows
    if mousemoverel then
        local _, scrPos = Camera:WorldToViewportPoint(targetPos)
        local center = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y * 0.5)
        local delta = scrPos - center
        mousemoverel(delta.X * alpha * 0.2, delta.Y * alpha * 0.2)
    end
    Camera.CFrame = blended
end

local function aimInputDelta(targetPos, dt)
    -- Keep camera fixed; nudge mouse input through UserInputService if possible
    if CFG.Smoothing.Enabled then
        local camPos = Camera.CFrame.Position
        local cur = Camera.CFrame
        local want = CFrame.lookAt(camPos, targetPos)
        Camera.CFrame = cur:Lerp(want, CFG.Smoothing.Speed)
    else
        Camera.CFrame = CFrame.lookAt(Camera.CFrame.Position, targetPos)
    end
end

local METHOD_TABLE = {
    Camera     = aimCamera,
    Mouse      = aimMouse,
    InputDelta = aimInputDelta,
}

--==============================================================
-- fallback options 
--==============================================================
local METHOD_ORDER = { "Camera", "Mouse", "InputDelta" }
local function runAimLayer(targetPos, dt)
    local chosen = CFG.Mode
    local ok, err = pcall(METHOD_TABLE[chosen], targetPos, dt)
    if ok then State.method = chosen return end
    for _, alt in ipairs(METHOD_ORDER) do
        if alt ~= chosen and METHOD_TABLE[alt] then
            local ok2 = pcall(METHOD_TABLE[alt], targetPos, dt)
            if ok2 then State.method = alt return end
        end
    end
    State.method = "None"
end

--==============================================================
-- FOV
--==============================================================
local FOVOverlay = {} do
    local gui = Instance.new("ScreenGui")
    gui.Name = "AimbotFOVOverlay"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 50
    gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")

    local ring = Instance.new("Frame")
    ring.Name = "Ring"
    ring.BackgroundTransparency = 1
    ring.BorderSizePixel = 0
    ring.Parent = gui

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(255, 118, 61)
    stroke.Thickness = 2
    stroke.Transparency = 0.15
    stroke.Parent = ring

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(1, 0)
    corner.Parent = ring

    local lastHash = -1
    local accum = 0
    local overlayDt = 1 / CFG.OverlayHz
    local function cfgHash() return CFG.FOV * 13 end

    function FOVOverlay.update(dt)
        if not CFG.ShowFOV then
            if ring.Visible then ring.Visible = false end
            return
        end
        accum = accum + dt
        if accum < overlayDt then return end
        accum = 0
        local vp = Camera.ViewportSize
        local fovRad = math.rad(CFG.FOV * 0.5)
        local radius = math.tan(fovRad) * (vp.X * 0.5) / math.tan(math.rad(Camera.FieldOfView * 0.5))
        local size = math.max(radius * 2, 8)
        local cx = vp.X * 0.5 - size * 0.5
        local cy = vp.Y * 0.5 - size * 0.5
        if not ring.Visible then ring.Visible = true end
        local hash = size * 7 + vp.X * 3 + cfgHash()
        if hash ~= lastHash then
            ring.Size = UDim2.fromOffset(size, size)
            ring.Position = UDim2.fromOffset(cx, cy)
            lastHash = hash
        end
    end

    function FOVOverlay.destroy()
        if gui then gui:Destroy() end
    end
end

--==============================================================
-- indicator
--==============================================================
local Indicator = {} do
    local live = setmetatable({}, { __mode = "k" })
    function Indicator.set(model)
        if not CFG.HighlightTarget then
            for m, h in pairs(live) do if h.Parent then h:Destroy() end live[m] = nil end
            return
        end
        for m, h in pairs(live) do
            if m ~= model then
                if h.Parent then h:Destroy() end
                live[m] = nil
            end
        end
        if model then
            local h = live[model]
            if not h or not h.Parent then
                h = Instance.new("Highlight")
                h.Name = "AimbotTarget"
                h.FillColor = Color3.fromRGB(255, 118, 61)
                h.OutlineColor = Color3.fromRGB(255, 255, 255)
                h.FillTransparency = 0.6
                h.OutlineTransparency = 0
                h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                h.Parent = model
                live[model] = h
            end
        end
    end
    function Indicator.clear()
        for m, h in pairs(live) do if h.Parent then h:Destroy() end live[m] = nil end
    end
end

--==============================================================
-- cam hooking
--==============================================================
do
    if getRawMetatable and setReadOnly and hookmetamethod then
        local ok, err = pcall(function()
            local mt = getRawMetatable(game)
            local oldIndex = mt.__index
            setReadOnly(mt, false)
            mt.__index = newcclosure(function(self, key)
                return oldIndex(self, key)
            end)
            setReadOnly(mt, true)
            onUnload(function()
                setReadOnly(mt, false); mt.__index = oldIndex; setReadOnly(mt, true)
            end)
        end)
        if not ok then warn("[Aimbot] cam hook skipped:", err) end
    end
end

--==============================================================
-- hmm
--==============================================================
local accum = 0
local INPUT_DT = 1 / CFG.UpdateHz
local function step(dt)
    if State.disabled then return end
    local currentCamera = Workspace.CurrentCamera
    if not currentCamera then return end
    Camera = currentCamera
    FOVOverlay.update(dt)
    accum = accum + dt
    if accum < INPUT_DT then return end
    accum = 0

    rebuildCandidates()
    local model, part, score, pos, vel = chooseTarget()
    if model and part then
        State.target     = model
        State.targetPart = part
        State.targetScore = score or 0
        State.targetPos  = pos
        State.targetVel  = vel or V3(0,0,0)
        Indicator.set(model)
    else
        State.target, State.targetPart = nil, nil
        Indicator.clear()
    end

    if CFG.Enabled and State.targetPart then
        local base = humanizePartPos(State.targetPart, State.target)
        local delayed = humanizeDelay()
        local aimPos = predictPos(State.targetPart, base, delayed * 1000)
        if CFG.RecoilComp > 0 and State.targetPart then
            aimPos = aimPos + V3(0, CFG.RecoilComp, 0)
        end
        runAimLayer(aimPos, dt)
    end
end

local conn = RunService.RenderStepped:Connect(step)
onUnload(function() conn:Disconnect() end)

--==============================================================
-- hotkeys
--==============================================================
local kconn = UserInput.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode[CFG.KeyToggle] then
        CFG.Enabled = not CFG.Enabled
    elseif input.KeyCode == Enum.KeyCode[CFG.KeyOverlay] then
        CFG.ShowFOV = not CFG.ShowFOV
        if not CFG.ShowFOV then FOVOverlay.update(1) end
    elseif input.KeyCode == Enum.KeyCode[CFG.KeyPanic] then
        State.disabled = true
        Indicator.clear()
        print("[Aimbot] PANIC — aimbot disabled.")
    end
end)
onUnload(function() kconn:Disconnect() end)

--==============================================================
-- deividcomsono/Obsidian
--==============================================================
local Window = Library:CreateWindow({
    Title = "Universal Aimbot",
    AutoShow = true,
    TabPadding = 8,
    MenuFadeTime = 0.2,
})

local Tabs = {
    Aim    = Window:AddTab("Aim"),
    Visual = Window:AddTab("Visual"),
    Hum    = Window:AddTab("Humanize"),
    Perf   = Window:AddTab("Perf"),
    Info   = Window:AddTab("Info"),
}

-- AIM tab
local aimGB = Tabs.Aim:AddLeftGroupbox("Aim")
aimGB:AddToggle("Enabled", {
    Text = "Aimbot is enabled",
    Default = CFG.Enabled,
    Callback = function(v) CFG.Enabled = v end,
})
aimGB:AddSlider("FOV", {
    Text = "FOV (deg)",
    Min = 10, Max = 360, Rounding = 0,
    Default = CFG.FOV,
    Callback = function(v) CFG.FOV = v end,
})
aimGB:AddSlider("MaxDist", {
    Text = "Max distance",
    Min = 50, Max = 1500, Rounding = 0,
    Default = CFG.MaxDistance,
    Callback = function(v) CFG.MaxDistance = v end,
})
aimGB:AddDropdown("Mode", {
    Text = "Aim method",
    Values = { "Camera", "Mouse", "InputDelta" },
    Default = CFG.Mode,
    Callback = function(v) CFG.Mode = v end,
})
aimGB:AddDropdown("Bone", {
    Text = "Target bone",
    Values = HIT_PARTS,
    Default = CFG.Bone,
    Callback = function(v) CFG.Bone = v end,
})

local smoothGB = Tabs.Aim:AddRightGroupbox("Smoothing")
smoothGB:AddToggle("SmoothEn", {
    Text = "Enable smoothing",
    Default = CFG.Smoothing.Enabled,
    Callback = function(v) CFG.Smoothing.Enabled = v end,
})
smoothGB:AddDropdown("SmoothProf", {
    Text = "Profile",
    Values = { "Linear", "Exp", "Humanized" },
    Default = CFG.Smoothing.Profile,
    Callback = function(v) CFG.Smoothing.Profile = v end,
})
smoothGB:AddSlider("SmoothSpeed", {
    Text = "Speed",
    Min = 0.05, Max = 1, Rounding = 2,
    Default = CFG.Smoothing.Speed,
    Callback = function(v) CFG.Smoothing.Speed = v end,
})
smoothGB:AddSlider("SmoothDeg", {
    Text = "Max °/sec",
    Min = 60, Max = 1440, Rounding = 0,
    Default = CFG.Smoothing.MaxDegPerSec,
    Callback = function(v) CFG.Smoothing.MaxDegPerSec = v end,
})

local filterGB = Tabs.Aim:AddLeftGroupbox("Filters")
filterGB:AddToggle("TeamChk", {
    Text = "Team check", Default = CFG.TeamCheck,
    Callback = function(v) CFG.TeamCheck = v end,
})
filterGB:AddToggle("AliveChk", {
    Text = "Alive check", Default = CFG.AliveCheck,
    Callback = function(v) CFG.AliveCheck = v end,
})
filterGB:AddToggle("KnockChk", {
    Text = "Dead check", Default = CFG.KnockCheck,
    Callback = function(v) CFG.KnockCheck = v end,
})
filterGB:AddToggle("NPCChk", {
    Text = "Aim NPCs", Default = CFG.NPC,
    Callback = function(v) CFG.NPC = v end,
})
filterGB:AddToggle("WallChk", {
    Text = "Wall check", Default = CFG.WallCheck,
    Callback = function(v) CFG.WallCheck = v end,
})
filterGB:AddToggle("ToolChk", {
    Text = "Target Has Tool", Default = CFG.ToolCheck,
    Callback = function(v) CFG.ToolCheck = v end,
})

local prioGB = Tabs.Aim:AddRightGroupbox("Priority")
prioGB:AddDropdown("Priority", {
    Text = "Scoring",
    Values = { "Crosshair", "LowestHealth", "Exposed", "Weighted" },
    Default = CFG.Priority,
    Callback = function(v) CFG.Priority = v end,
})
prioGB:AddSlider("Hysteresis", {
    Text = "Switch margin", Min = 0, Max = 1, Rounding = 2,
    Default = CFG.Hysteresis,
    Callback = function(v) CFG.Hysteresis = v end,
})

-- VISUAL tab 
local fovGB = Tabs.Visual:AddLeftGroupbox("FOV Overlay")
fovGB:AddToggle("ShowFOV", {
    Text = "Visible FOV Ring", Default = CFG.ShowFOV,
    Callback = function(v) CFG.ShowFOV = v end,
})
fovGB:AddSlider("OverlayHz", {
    Text = "Overlay Hz", Min = 5, Max = 45, Rounding = 0,
    Default = CFG.OverlayHz,
    Callback = function(v) CFG.OverlayHz = v end,
})

local indGB = Tabs.Visual:AddRightGroupbox("Target Indicator")
indGB:AddToggle("HiTgt", {
    Text = "Highlight Target", Default = CFG.HighlightTarget,
    Callback = function(v) CFG.HighlightTarget = v; if not v then Indicator.clear() end end,
})

-- HUMANIZE tab
local humGB = Tabs.Hum:AddLeftGroupbox("Humanization")
humGB:AddToggle("HumEn", {
    Text = "Enabled", Default = CFG.Humanization,
    Callback = function(v) CFG.Humanization = v end,
})
humGB:AddSlider("Str", {
    Text = "Strength (0–1)", Min = 0, Max = 1, Rounding = 2,
    Default = CFG.Strength,
    Callback = function(v) CFG.Strength = v end,
})
humGB:AddSlider("Jitter", {
    Text = "Jitter radius", Min = 0, Max = 1.5, Rounding = 2,
    Default = CFG.JitterRadius,
    Callback = function(v) CFG.JitterRadius = v end,
})
humGB:AddSlider("DelayMs", {
    Text = "Timing jitter (ms)", Min = 0, Max = 30, Rounding = 1,
    Default = CFG.TimingJitterMs,
    Callback = function(v) CFG.TimingJitterMs = v end,
})
humGB:AddSlider("AccCap", {
    Text = "Accuracy cap", Min = 0.1, Max = 1, Rounding = 2,
    Default = CFG.AccuracyCap,
    Callback = function(v) CFG.AccuracyCap = v end,
})

local predGB = Tabs.Hum:AddRightGroupbox("Prediction")
predGB:AddToggle("PredEn", {
    Text = "Velocity prediction", Default = CFG.Prediction,
    Callback = function(v) CFG.Prediction = v end,
})
predGB:AddSlider("ProjSpeed", {
    Text = "Projectile speed", Min = 100, Max = 5000, Rounding = 0,
    Default = CFG.ProjectileSpeed,
    Callback = function(v) CFG.ProjectileSpeed = v end,
})
predGB:AddSlider("Grav", {
    Text = "Gravity", Min = 0, Max = 500, Rounding = 1,
    Default = CFG.Gravity,
    Callback = function(v) CFG.Gravity = v end,
})
predGB:AddSlider("Recoil", {
    Text = "Recoil Comp (studs)", Min = 0, Max = 5, Rounding = 2,
    Default = CFG.RecoilComp,
    Callback = function(v) CFG.RecoilComp = v end,
})

-- PERF tab
local perfGB = Tabs.Perf:AddLeftGroupbox("Performance")
perfGB:AddSlider("UpdateHz", {
    Text = "Target Update Hz", Min = 10, Max = 60, Rounding = 0,
    Default = CFG.UpdateHz,
    Callback = function(v) CFG.UpdateHz = v; INPUT_DT = 1 / v end,
})
perfGB:AddSlider("MaxCand", {
    Text = "Max Candidates", Min = 4, Max = 64, Rounding = 0,
    Default = CFG.MaxCandidates,
    Callback = function(v) CFG.MaxCandidates = v end,
})
perfGB:AddSlider("VisMs", {
    Text = "Visibility Throttle (ms)", Min = 0, Max = 400, Rounding = 0,
    Default = CFG.VisThrottleMs,
    Callback = function(v) CFG.VisThrottleMs = v end,
})

local hkGB = Tabs.Perf:AddRightGroupbox("Hotkeys")
hkGB:AddKeyPicker("KeyToggle", {
    Text = "Toggle Aimbot", Mode = "Toggle",
    Default = CFG.KeyToggle,
    ChangedCallback = function(keyCode) CFG.KeyToggle = keyCode and keyCode.Name or "E" end,
})
hkGB:AddKeyPicker("KeyOverlay", {
    Text = "Toggle FOV Ring", Mode = "Toggle",
    Default = CFG.KeyOverlay,
    ChangedCallback = function(keyCode) CFG.KeyOverlay = keyCode and keyCode.Name or "F2" end,
})
hkGB:AddKeyPicker("KeyPanic", {
    Text = "Panic (disable)", Mode = "Toggle",
    Default = CFG.KeyPanic,
    ChangedCallback = function(keyCode) CFG.KeyPanic = keyCode and keyCode.Name or "F4" end,
})

-- INFO TAB
local infoGB = Tabs.Info:AddLeftGroupbox("State")
local statusLabel = infoGB:AddLabel("Target: —\nMethod: —")
infoGB:AddButton({
    Text = "Print Status",
    Func = function()
        print(string.format("[Aimbot] target=%s method=%s fov=%.0f str=%.2f shots=%d",
            State.target and State.target.Name or "nil",
            State.method, CFG.FOV, CFG.Strength, State.shots or 0))
    end,
})
infoGB:AddButton({
    Text = "Compatibility Probe",
    Func = function()
        local report = {}
        for _, m in ipairs(METHOD_ORDER) do
            local ok = pcall(METHOD_TABLE[m], Camera.CFrame.Position + Camera.CFrame.LookVector * 30, 1/60)
            table.insert(report, m .. "=" .. (ok and "OK" or "FAIL"))
        end
        print("[Aimbot] Probe:", table.concat(report, " "))
    end,
})

local unloadGB = Tabs.Info:AddRightGroupbox("Lifecycle")
unloadGB:AddButton({
    Text = "Unload (restore hooks)",
    Func = function()
        State.disabled = true
        Indicator.clear()
        FOVOverlay.destroy()
        for i = 1, #unhookRefs do pcall(unhookRefs[i]) end
        unhookRefs = {}
        if Window and Window.Destroy then pcall(Window.Destroy, Window) end
        print("[Aimbot] is unloaded.")
    end,
})
unloadGB:AddButton({
    Text = "Re-enable",
    Func = function() State.disabled = false end,
})

--==============================================================
-- status update
--==============================================================
local lastInfo = 0
local function updateInfo()
    local t = now()
    if t - lastInfo < 0.5 then return end
    lastInfo = t
    if statusLabel and statusLabel.SetText then
        pcall(statusLabel.SetText, statusLabel, string.format(
            "Target: %s\nMethod: %s\nFOV: %d  Str: %.2f",
            State.target and State.target.Name or "—",
            State.method, CFG.FOV, CFG.Strength))
    end
end
onUnload(function() end)
local infoConn = RunService.Heartbeat:Connect(updateInfo)
onUnload(function() infoConn:Disconnect() end)

print("[Aimbot] is ready. Obsidian UI built. FOV=" .. CFG.FOV)
