--[=[ UNIVERSAL AIMBOT ]=]
--==============================================================
-- deividcomsono/Obsidian (Debugged & Optimized)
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
            warn("[Aimbot] Executor missing game:HttpGet.")
        else
            if type(loadstring) ~= "function" and type(load) ~= "function" then
                warn("[Aimbot] Executor missing loadstring/load.")
            else
                local URL = "https://raw.githubusercontent.com/deividcomsono/Obsidian/refs/heads/main/Library.lua"
                local fetched, src = pcall(game.HttpGet, game, URL)
                if fetched and type(src) == "string" and #src > 64 then
                    local loader = loadstring or load
                    local fn, lerr = loader(src)
                    if fn then
                        local ok, lib = pcall(fn)
                        if ok and type(lib) == "table" then
                            Library = lib
                            pcall(function()
                                local g = (getgenv and getgenv()) or _G
                                if g then g.Library = Library end
                                if shared then shared.Library = Library end
                            end)
                        end
                    end
                end
            end
        end
    end

    if not Library then
        warn("[Aimbot] Failed to load Obsidian Library.")
        return
    end
end

--==============================================================
-- services
--==============================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInput = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer

local mousemoverel = mousemoverel or function() end
local now = os.clock
local V3 = Vector3.new
local V2 = Vector2.new
local deg = math.deg
local acos = math.acos
local sqrt = math.sqrt
local rand = math.random
local clamp = math.clamp

local unhookRefs = {}
local function onUnload(fn)
    if type(fn) == "function" then
        table.insert(unhookRefs, fn)
    end
end

--==============================================================
-- configuration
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
        Speed   = 0.25,                
        MaxDegPerSec = 720,
    },
    Bone               = "Head",       

    -- Filters
    TeamCheck          = true,
    AliveCheck         = true,
    KnockCheck         = false,
    NPC                = true,
    WallCheck          = true,
    ToolCheck          = false,
    SelfToolCheck      = false,

    -- Scoring
    Priority           = "Crosshair",  -- "Crosshair" | "LowestHealth" | "Exposed" | "Weighted"
    Hysteresis         = 0.15,

    -- Prediction
    Prediction         = true,
    ProjectileSpeed    = 1500,
    Gravity            = 196.2,
    RecoilComp         = 0,

    -- Humanization
    Humanization       = true,
    Strength           = 0.6,
    JitterRadius       = 0.28,
    TimingJitterMs     = 8,
    AccuracyCap        = 0.8,

    -- Performance
    UpdateHz           = 45,
    OverlayHz          = 30,
    MaxCandidates      = 24,
    VisThrottleMs      = 80,

    -- Hotkeys
    KeyToggle          = "E",
    KeyOverlay         = "F2",
    KeyPanic           = "F4",

    -- Indicator
    HighlightTarget    = true,
}

--==============================================================
-- state
--==============================================================
local State = {
    target       = nil,
    targetPart   = nil,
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
-- helpers
--==============================================================
local HIT_PARTS = {
    "Head","UpperTorso","Torso","LowerTorso","HumanoidRootPart",
    "RightUpperArm","LeftUpperArm","RightUpperLeg","LeftUpperLeg",
    "RightArm","LeftArm","RightLeg","LeftLeg",
}

local function getCamera()
    local cam = Workspace.CurrentCamera
    return cam or nil
end

local function getHumanoid(m) return m and m:FindFirstChildOfClass("Humanoid") end
local function alive(m)
    local h = getHumanoid(m)
    return h and h.Health > 0
end

local function knocked(m)
    local h = getHumanoid(m)
    if not h then return false end
    if h.PlatformStand then return true end
    local stateName = "Unknown"
    pcall(function() stateName = h:GetState().Name end)
    return stateName == "Physics" or stateName == "FallingDown" or stateName == "Ragdoll"
end

local function getTeam(p)
    local ok, t = pcall(function() return p.Team end)
    return ok and t or nil
end

local function localTool()
    local char = LocalPlayer.Character
    return char and char:FindFirstChildOfClass("Tool")
end

local function targetHasTool(m)
    return m and m:FindFirstChildOfClass("Tool")
end

local function isPlayerModel(m)
    return Players:GetPlayerFromCharacter(m) ~= nil
end

local function isNPCModel(m)
    return m and getHumanoid(m) and not isPlayerModel(m)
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
    if l1 < 0.001 or l2 < 0.001 then return 180 end
    local dot = (d.X*look.X + d.Y*look.Y + d.Z*look.Z) / (l1*l2)
    return deg(acos(clamp(dot, -1, 1)))
end

local function wallVisible(part, model)
    if not part or not part.Parent then return false end
    local cam = getCamera()
    if not cam then return false end
    local camPos = cam.CFrame.Position
    
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {}
    
    -- Exclude Self
    local char = LocalPlayer.Character
    if char then table.insert(params.FilterDescendantsInstances, char) end
    
    -- Exclude Target Model to avoid internal parts
    if model then table.insert(params.FilterDescendantsInstances, model) end
    
    local hit = Workspace:Raycast(camPos, part.Position - camPos, params)
    return hit == nil or hit.Instance:IsDescendantOf(model)
end

--==============================================================
-- scanners
--==============================================================
local function scoreFor(model, part, myPos, look, myTeam)
    if not model or not part or not part.Parent then return -1 end
    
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
    if hum and hum.MaxHealth > 0 then
        healthScore = 1 - (hum.Health / hum.MaxHealth)
    end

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
    
    return math.clamp(score, 0, 1)
end

local function rebuildCandidates()
    CAND_N = 0
    local char = LocalPlayer.Character
    if not char then return end
    local myTeam = getTeam(LocalPlayer)
    local cam = getCamera()
    if not cam then return end
    
    local myPos  = cam.CFrame.Position
    local look   = cam.CFrame.LookVector

    -- Scanning (players)
    for _, player in ipairs(Players:GetPlayers()) do
        if CAND_N >= CFG.MaxCandidates then break end
        if player ~= LocalPlayer then
            local c = player.Character
            if c then
                local part = getPart(c, CFG.Bone)
                if part then
                    local s = scoreFor(c, part, myPos, look, myTeam)
                    if s > 0 then
                        CAND_N = CAND_N + 1
                        local slot = Candidates[CAND_N] or {}
                        Candidates[CAND_N] = slot
                        slot.model, slot.part, slot.score = c, part, s
                    end
                end
            end
        end
    end

    -- Scanning (NPCs)
    if CFG.NPC then
        for _, obj in ipairs(Workspace:GetChildren()) do
            if CAND_N >= CFG.MaxCandidates then break end
            if obj:IsA("Model") and isNPCModel(obj) then
                local part = getPart(obj, CFG.Bone)
                if part then
                    local s = scoreFor(obj, part, myPos, look, myTeam)
                    if s > 0 then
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
    local visCount = 0

    for i = 1, CAND_N do
        local c = Candidates[i]
        local vis = true
        if CFG.WallCheck and canRay then
            vis = wallVisible(c.part, c.model)
        end
        c._vis = vis
        if vis then
            totalW = totalW + math.max(c.score, 0.001)
            visCount = visCount + 1
        end
    end

    if totalW <= 0 or visCount == 0 then return nil end

    -- Hysteresis
    local current = State.target
    if current and current.Parent then
        for i = 1, CAND_N do
            local c = Candidates[i]
            if c.model == current and c._vis then
                local thresh = State.targetScore * (1 + CFG.Hysteresis * CFG.Strength)
                local foundBetter = false
                for j = 1, CAND_N do
                    local d = Candidates[j]
                    if d._vis and d.model ~= current and d.score > thresh then
                        if d.score >= thresh then foundBetter = true end
                    end
                end
                if not foundBetter then
                    return current, c.part, c.score, c.part.Position, c.part.AssemblyLinearVelocity
                end
            end
        end
    end

    -- Weighted Random
    local pick = rand() * totalW
    local acc = 0
    for i = 1, CAND_N do
        local c = Candidates[i]
        if c._vis then
            acc = acc + math.max(c.score, 0.001)
            if acc >= pick then
                return c.model, c.part, c.score, c.part.Position,
                    c.part.AssemblyLinearVelocity
            end
        end
    end
end

--==============================================================
-- humanization
--==============================================================
local function sampleTri(minV, maxV, mode)
    if minV == maxV then return minV end
    local u = rand()
    local f = (mode - minV) / (maxV - minV)
    if u < f then 
        local diff = (maxV - minV) * (mode - minV)
        return minV + math.sqrt(math.abs(u * diff)) 
    else 
        local diff = (maxV - minV) * (maxV - mode)
        return maxV - math.sqrt(math.abs((1 - u) * diff)) 
    end
end

local function humanizePartPos(part, model)
    if not part or not part.Parent then return part and part.Position or V3(0,0,0) end
    
    if not CFG.Humanization or CFG.Strength <= 0 then return part.Position end
    local r = math.max(0, CFG.JitterRadius * CFG.Strength)
    if r <= 0.001 then return part.Position end
    
    local sz = part.Size
    local safety = math.min(sz.X, sz.Y, sz.Z)
    if safety <= 0.01 then return part.Position end
    
    local mem = State.memOffsets[model]
    local last = mem and mem.last
    local ox, oy, oz, tries = 0, 0, 0, 0
    
    repeat
        ox = sampleTri(-r, r, 0)
        oy = sampleTri(-r, r, 0)
        oz = sampleTri(-r, r, 0)
        tries = tries + 1
    until tries >= 5 or (last and (V3(ox,oy,oz) - last).Magnitude > r * 0.2)
    
    local maxOff = safety * CFG.AccuracyCap
    local off = V3(ox, oy, oz)
    if off.Magnitude > maxOff then
        off = off * (maxOff / off.Magnitude)
    end
    
    State.memOffsets[model] = { last = off, count = (mem and mem.count or 0) + 1 }
    
    if off.X ~= off.X or off.Y ~= off.Y or off.Z ~= off.Z then return part.Position end
    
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
-- predicting
--==============================================================
local function predictPos(part, basePos, timeAheadMs)
    if not CFG.Prediction or not part then return basePos end
    
    local cam = getCamera()
    if not cam then return basePos end
    
    local dist = (basePos - cam.CFrame.Position).Magnitude
    local speed = math.max(CFG.ProjectileSpeed, 1)
    local t = dist / speed
    if timeAheadMs and timeAheadMs > 0 then t = t + timeAheadMs / 1000 end
    
    if t < 0 then t = 0 end
    
    local vel = part.AssemblyLinearVelocity or V3(0,0,0)
    local p = basePos + (vel * t)
    p = p - V3(0, 0.5 * CFG.Gravity * t * t, 0)
    
    if p.X ~= p.X or p.Y ~= p.Y or p.Z ~= p.Z then return basePos end
    return p
end

--==============================================================
-- AIM methods
--==============================================================
local function aimCamera(targetPos, dt)
    local cam = getCamera()
    if not cam or not cam.Parent then return end
    
    local camPos = cam.CFrame.Position
    local cur = cam.CFrame
    local want = CFrame.lookAt(camPos, targetPos)
    
    local smoothing = CFG.Smoothing
    if smoothing.Enabled then
        local baseAlpha = smoothing.Speed
        if smoothing.Profile == "Exp" then
            baseAlpha = 1 - math.exp(-smoothing.Speed * 60 * (dt or 1/60))
        elseif smoothing.Profile == "Humanized" then
            local raw = 1 - math.exp(-smoothing.Speed * 60 * (dt or 1/60))
            baseAlpha = clamp(raw * (0.8 + rand() * 0.4), 0.05, 1)
        end
        
        local angle = angleTo(targetPos, camPos, cur.LookVector)
        local maxAlpha = math.min(1, (smoothing.MaxDegPerSec * (dt or 1/60)) / math.max(angle, 0.001))
        local alpha = math.min(baseAlpha, maxAlpha)
        
        cam.CFrame = cur:Lerp(want, alpha)
    else
        cam.CFrame = want
    end
end

local function aimMouse(targetPos, dt)
    local cam = getCamera()
    if not cam or not cam.Parent then return end
    
    local camPos = cam.CFrame.Position
    local cur = cam.CFrame
    local want = CFrame.lookAt(camPos, targetPos)
    
    local alpha = CFG.Smoothing.Enabled and CFG.Smoothing.Speed or 1
    local blended = cur:Lerp(want, alpha)
    
    if mousemoverel then
        local _, scrPos = cam:WorldToViewportPoint(targetPos)
        local center = V2(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5)
        local delta = scrPos - center
        mousemoverel(delta.X * alpha, delta.Y * alpha)
    end
    
    cam.CFrame = blended
end

local function aimInputDelta(targetPos, dt)
    local cam = getCamera()
    if not cam or not cam.Parent then return end
    
    if CFG.Smoothing.Enabled then
        local cur = cam.CFrame
        local want = CFrame.lookAt(cam.CFrame.Position, targetPos)
        cam.CFrame = cur:Lerp(want, CFG.Smoothing.Speed)
    else
        cam.CFrame = CFrame.lookAt(cam.CFrame.Position, targetPos)
    end
end

local METHOD_TABLE = {
    Camera     = aimCamera,
    Mouse      = aimMouse,
    InputDelta = aimInputDelta,
}

local function runAimLayer(targetPos, dt)
    local chosen = CFG.Mode
    if not METHOD_TABLE[chosen] then return end
    
    pcall(METHOD_TABLE[chosen], targetPos, dt)
end

--==============================================================
-- FOV Overlay
--==============================================================
local FOVOverlay = {}
local function initFOVOverlay()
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

    function FOVOverlay.update(dt)
        if not CFG.ShowFOV then
            if ring.Visible then ring.Visible = false end
            return
        end
        accum = accum + (dt or 0.01)
        if accum < overlayDt then return end
        accum = 0

        local cam = getCamera()
        if not cam then return end
        
        local vp = cam.ViewportSize
        local fovRad = math.rad(CFG.FOV * 0.5)
        local camFOV = math.rad(cam.FieldOfView * 0.5)
        
        local radius = math.tan(fovRad) * (vp.X * 0.5) / math.tan(camFOV)
        local size = math.max(radius * 2, 8)
        local cx = vp.X * 0.5 - size * 0.5
        local cy = vp.Y * 0.5 - size * 0.5
        
        if not ring.Visible then ring.Visible = true end
        
        local hash = size * 7 + vp.X * 3 + CFG.FOV * 13
        if hash ~= lastHash then
            ring.Size = UDim2.fromOffset(size, size)
            ring.Position = UDim2.fromOffset(cx, cy)
            lastHash = hash
        end
    end

    function FOVOverlay.destroy()
        if gui and gui.Parent then gui:Destroy() end
    end
end
initFOVOverlay()

--==============================================================
-- indicator
--==============================================================
local Indicator = {}
local live = setmetatable({}, { __mode = "k" })

function Indicator.set(model)
    if not model or not model.Parent then return end
    
    if not CFG.HighlightTarget then
        for m, h in pairs(live) do 
            if h.Parent then h:Destroy() end 
            live[m] = nil 
        end
        return
    end
    
    for m, h in pairs(live) do
        if m ~= model then
            if h.Parent then h:Destroy() end
            live[m] = nil
        end
    end
    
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

function Indicator.clear()
    for m, h in pairs(live) do 
        if h.Parent then h:Destroy() end 
        live[m] = nil 
    end
end

--==============================================================
-- main
--==============================================================
local accum = 0
local INPUT_DT = 1 / CFG.UpdateHz

local function step(dt)
    if State.disabled then return end
    local cam = getCamera()
    if not cam then return end
    
    FOVOverlay.update(dt)
    accum = accum + (dt or 0.01)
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
        if CFG.RecoilComp > 0 then
            aimPos = aimPos + V3(0, CFG.RecoilComp, 0)
        end
        runAimLayer(aimPos, dt)
    end
end

local conn = RunService.RenderStepped:Connect(function(dt)
    if not State.disabled then pcall(step, dt) end
end)
onUnload(function() if conn then conn:Disconnect() end end)

--==============================================================
-- Hotkeys
--==============================================================
local function getKeyCode(codeName)
    return Enum.KeyCode[codeName] or codeName
end

local kconn = UserInput.InputBegan:Connect(function(input, gp)
    if gp then return end
    local key = input.KeyCode
    
    if key == getKeyCode(CFG.KeyToggle) then
        CFG.Enabled = not CFG.Enabled
    elseif key == getKeyCode(CFG.KeyOverlay) then
        CFG.ShowFOV = not CFG.ShowFOV
        if not CFG.ShowFOV then FOVOverlay.update(1) end
    elseif key == getKeyCode(CFG.KeyPanic) then
        State.disabled = true
        Indicator.clear()
        print("[Aimbot] PANIC — aimbot disabled.")
    end
end)
onUnload(function() if kconn then kconn:Disconnect() end end)

--==============================================================
-- UI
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

-- Aim tab
local aimGB = Tabs.Aim:AddLeftGroupbox("Aim")
aimGB:AddToggle("Enable", {
    Text = "Aimbot Enabled",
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

local modeValues = { "Camera", "Mouse", "InputDelta" }
local modeIdx = 1
for i,v in ipairs(modeValues) do if v == CFG.Mode then modeIdx = i; break end end

aimGB:AddDropdown("Mode", {
    Text = "Aim method",
    Values = modeValues,
    Default = modeIdx,
    Callback = function(v) CFG.Mode = modeValues[v] end,
})

local boneIdx = 1
for i,v in ipairs(HIT_PARTS) do if v == CFG.Bone then boneIdx = i; break end end

aimGB:AddDropdown("Bone", {
    Text = "Target bone",
    Values = HIT_PARTS,
    Default = boneIdx,
    Callback = function(v) CFG.Bone = HIT_PARTS[v] end,
})

local smoothGB = Tabs.Aim:AddRightGroupbox("Smoothing")
smoothGB:AddToggle("SmoothEn", {
    Text = "Enable smoothing",
    Default = CFG.Smoothing.Enabled,
    Callback = function(v) CFG.Smoothing.Enabled = v end,
})

local profIdx = 1
local profs = { "Linear", "Exp", "Humanized" }
for i,v in ipairs(profs) do if v == CFG.Smoothing.Profile then profIdx = i; break end end

smoothGB:AddDropdown("Profile", {
    Text = "Profile",
    Values = profs,
    Default = profIdx,
    Callback = function(v) CFG.Smoothing.Profile = profs[v] end,
})

smoothGB:AddSlider("Speed", {
    Text = "Speed",
    Min = 0.05, Max = 1, Rounding = 2,
    Default = CFG.Smoothing.Speed,
    Callback = function(v) CFG.Smoothing.Speed = v end,
})

smoothGB:AddSlider("MaxDeg", {
    Text = "Max °/sec",
    Min = 60, Max = 1440, Rounding = 0,
    Default = CFG.Smoothing.MaxDegPerSec,
    Callback = function(v) CFG.Smoothing.MaxDegPerSec = v end,
})

local filterGB = Tabs.Aim:AddLeftGroupbox("Filters")
filterGB:AddToggle("TeamChk", { Text = "Team check", Default = CFG.TeamCheck, Callback = function(v) CFG.TeamCheck = v end })
filterGB:AddToggle("AliveChk", { Text = "Alive check", Default = CFG.AliveCheck, Callback = function(v) CFG.AliveCheck = v end })
filterGB:AddToggle("NPCChk", { Text = "Aim NPCs", Default = CFG.NPC, Callback = function(v) CFG.NPC = v end })
filterGB:AddToggle("WallChk", { Text = "Wall check", Default = CFG.WallCheck, Callback = function(v) CFG.WallCheck = v end })

local prioVal = { "Crosshair", "LowestHealth", "Exposed", "Weighted" }
local prioIdx = 1
for i,v in ipairs(prioVal) do if v == CFG.Priority then prioIdx = i; break end end

local prioGB = Tabs.Aim:AddRightGroupbox("Priority")
prioGB:AddDropdown("Priority", {
    Text = "Scoring",
    Values = prioVal,
    Default = prioIdx,
    Callback = function(v) CFG.Priority = prioVal[v] end,
})
prioGB:AddSlider("Hysteresis", {
    Text = "Switch margin", Min = 0, Max = 1, Rounding = 2,
    Default = CFG.Hysteresis,
    Callback = function(v) CFG.Hysteresis = v end,
})

-- Visual tab
local fovGB = Tabs.Visual:AddLeftGroupbox("FOV Overlay")
fovGB:AddToggle("ShowFOV", {
    Text = "Visible FOV Ring", Default = CFG.ShowFOV,
    Callback = function(v) CFG.ShowFOV = v end,
})
fovGB:AddSlider("OverlayHz", {
    Text = "Overlay Hz", Min = 5, Max = 60, Rounding = 0,
    Default = CFG.OverlayHz,
    Callback = function(v) CFG.OverlayHz = v end,
})

local indGB = Tabs.Visual:AddRightGroupbox("Target Indicator")
indGB:AddToggle("HiTgt", {
    Text = "Highlight Target", Default = CFG.HighlightTarget,
    Callback = function(v) CFG.HighlightTarget = v end,
})

-- Hum tab
local humGB = Tabs.Hum:AddLeftGroupbox("Humanization")
humGB:AddToggle("HumEn", { Text = "Enabled", Default = CFG.Humanization, Callback = function(v) CFG.Humanization = v end })
humGB:AddSlider("Str", { Text = "Strength", Min = 0, Max = 1, Rounding = 2, Default = CFG.Strength, Callback = function(v) CFG.Strength = v end })
humGB:AddSlider("Jitter", { Text = "Jitter radius", Min = 0, Max = 1, Rounding = 2, Default = CFG.JitterRadius, Callback = function(v) CFG.JitterRadius = v end })
humGB:AddSlider("DelayMs", { Text = "Timing jitter (ms)", Min = 0, Max = 30, Rounding = 1, Default = CFG.TimingJitterMs, Callback = function(v) CFG.TimingJitterMs = v end })

local predGB = Tabs.Hum:AddRightGroupbox("Prediction")
predGB:AddToggle("PredEn", { Text = "Velocity prediction", Default = CFG.Prediction, Callback = function(v) CFG.Prediction = v end })
predGB:AddSlider("ProjSpeed", { Text = "Projectile speed", Min = 100, Max = 5000, Rounding = 0, Default = CFG.ProjectileSpeed, Callback = function(v) CFG.ProjectileSpeed = v end })
predGB:AddSlider("Recoil", { Text = "Recoil Comp", Min = 0, Max = 5, Rounding = 2, Default = CFG.RecoilComp, Callback = function(v) CFG.RecoilComp = v end })

-- Perf tab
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
    Text = "Panic", Mode = "Toggle",
    Default = CFG.KeyPanic,
    ChangedCallback = function(keyCode) CFG.KeyPanic = keyCode and keyCode.Name or "F4" end,
})

-- Info tab
local infoGB = Tabs.Info:AddLeftGroupbox("State")
local statusLabel = infoGB:AddLabel("Target: —\nMethod: —")

infoGB:AddButton({
    Text = "Print Status",
    Func = function()
        print(string.format("[Aimbot] target=%s method=%s fov=%.0f str=%.2f",
            State.target and State.target.Name or "nil",
            State.method, CFG.FOV, CFG.Strength))
    end,
})

local unloadGB = Tabs.Info:AddRightGroupbox("Lifecycle")
unloadGB:AddButton({
    Text = "Unload",
    Func = function()
        State.disabled = true
        Indicator.clear()
        FOVOverlay.destroy()
        for i = 1, #unhookRefs do pcall(unhookRefs[i]) end
        unhookRefs = {}
        if Window and Window.Destroy then pcall(Window.Destroy, Window) end
        print("[Aimbot] Unloaded.")
    end,
})
unloadGB:AddButton({
    Text = "Re-enable",
    Func = function() State.disabled = false end,
})

-- Status Update
local lastInfo = 0
local function updateInfo()
    local t = now()
    if t - lastInfo < 0.5 then return end
    lastInfo = t
    if statusLabel and statusLabel.SetText then
        pcall(statusLabel.SetText, statusLabel, string.format(
            "Target: %s\nMethod: %s\nFOV: %d  Str: %.2f",
            State.target and State.target.Name or "—",
            State.method or "None", CFG.FOV, CFG.Strength))
    end
end
local infoConn = RunService.Heartbeat:Connect(function() pcall(updateInfo) end)
onUnload(function() if infoConn then infoConn:Disconnect() end end)

print("[Aimbot] is ready. FOV=" .. CFG.FOV .. " Hz=" .. CFG.UpdateHz)
