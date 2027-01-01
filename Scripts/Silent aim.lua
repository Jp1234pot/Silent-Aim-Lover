local ok, result = xpcall(function()
local repo = "https://raw.githubusercontent.com/deividcomsono/Obsidian/main/"
local Library = loadstring(game:HttpGet(repo .. "Library.lua"))()
local ThemeManager = loadstring(game:HttpGet(repo .. "addons/ThemeManager.lua"))()
local SaveManager = loadstring(game:HttpGet(repo .. "addons/SaveManager.lua"))()

--==============================================================
-- CONFIG
--==============================================================
local CFG = {
    -- Combat
    Enabled            = true,
    UseMouseIndex      = true,
    IgnoreTeam         = true,
    RequireAlive       = true,
    RequireEquipped    = true,
    RequireVisibility  = true,
    AimNPCs            = true,
    FOV                = 180,
    MaxDistance        = 600,

    -- humanization
    Humanization       = true,
    Strength           = 0.65,
    JitterRadius       = 0.35,
    DelayMinMs         = 4,
    DelayMaxMs         = 14,
    HysteresisMargin   = 0.15,
    AccuracyCap        = 0.80,

    -- smooth
    UpdateHz           = 45,
    MaxCandidates      = 24,
    VisCheckMinMs      = 60,
    ScoreRefreshMs     = 90,

    -- chams
    ChamsEnabled       = true,
    ChamsEnemy         = true,
    ChamsTeammate      = true,
    ChamsNPC           = true,
    ChamsEnemyColor    = Color3.fromRGB(255, 90, 90),
    ChamsTeammateColor = Color3.fromRGB(90, 210, 255),
    ChamsNPCColor      = Color3.fromRGB(180, 255, 120),
    ChamsTransparency  = 0.35,
    ChamsWallCheck     = true,
    ChamsRefreshHz     = 20,
    ChamsMax           = 30,

    -- filter
    RemoteKeywords = {
        "fire", "shoot", "shot", "bullet", "raycast", "proj", "projectile",
        "hit", "hitreg", "register", "damage", "dmg", "hurt", "kill", "elim",
        "headshot", "bodyshot", "limb", "crit", "wallbang", "pen", "penetrate",
        "ricochet", "pierce", "impact", "hole", "bullethole", "decal", "spark",
        "blood", "splatter", "tag", "assist", "down", "revive", "execute", "finish",

        "gun", "weapon", "firearm", "tool", "equip", "unequip", "holster", "draw",
        "switch", "swap", "primary", "secondary", "sidearm", "melee", "knife",
        "reload", "ammo", "mag", "magazine", "clip", "round", "shell",
        "casing", "eject", "chamber", "bolt", "cock", "pump", "slide", "lever",
        "jam", "unjam", "clear", "inspect", "safety", "firemode",
        "auto", "semi", "burst", "single", "trigger", "dryfire", "empty",

        "aim", "ads", "scope", "zoom", "unscope", "sight", "optic", "reticle",
        "crosshair", "hipfire", "recoil", "kick", "spread", "bloom", "accuracy",
        "sway", "bob", "drop", "velocity", "speed", "range", "falloff", "muzzle",
        "flash", "tracer", "smoke", "suppressor", "silencer", "laser", "flashlight",
        "attachment", "mod", "skin", "camo", "viewmodel", "vm", "arms", "rig",

        "acs", "carbon", "fegun", "warbound", "blizzard", "suppress", "suppression",
        "whiz", "crack", "flyby", "replicate", "vfx", "sfx",
        "sound", "audio", "validate", "verify",
        "anticheat", "mouse", "click", "lmb", "rmb", "m1", "m2"
    },
}

--==============================================================
-- state
--==============================================================
local Players     = game:GetService("Players")
local Workspace   = game:GetService("Workspace")
local RunService  = game:GetService("RunService")
local Camera      = Workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

local getRawMetatable = getrawmetatable
local setReadOnly     = setreadonly
local isCaller        = checkcaller
local hookMM          = hookmetamethod
local hookFn          = hookfunction
local wrapC           = newcclosure or function(f) return f end
local unhookRefs      = {}

local function getCamera()
    local cam = Workspace.CurrentCamera
    if cam then Camera = cam end
    return cam
end

local now   = os.clock
local rand  = math.random
local sqrt  = math.sqrt
local V3    = Vector3.new
local V2    = Vector2.new
local CFnew = CFrame.new

local HIT_PARTS = {
    "Head","UpperTorso","Torso","LowerTorso","HumanoidRootPart",
    "RightUpperArm","LeftUpperArm","RightUpperLeg","LeftUpperLeg",
    "RightArm","LeftArm","RightLeg","LeftLeg"
}

local State = {
    target = nil, targetModel = nil, targetPos = V3(0,0,0),
    score = 0, lastUpdate = 0, lastVisMs = 0, lastScoreMs = 0,
    memOffsets = setmetatable({}, { __mode = "k" }),
    memDelays  = setmetatable({}, { __mode = "k" }),
    disabled   = false,
    shots      = 0,
}
local Candidates, CAND_N = {}, 0

local function registerUnhook(fn) table.insert(unhookRefs, fn) end

--==============================================================
-- some Helpers
--==============================================================
local function getHumanoid(m)
    if not m then return nil end
    return m:FindFirstChildOfClass("Humanoid") or m:FindFirstChild("Humanoid", true)
end
local function isAlive(m)
    local h = getHumanoid(m)
    return h ~= nil and h.Health > 0
end
local function getTeam(p)
    local ok, t = pcall(function() return p.Team end)
    return ok and t or nil
end
local function equippedTool(m)
    return m and m:FindFirstChildOfClass("Tool")
end
local function isPlayerModel(m)
    return Players:GetPlayerFromCharacter(m) ~= nil
end
local function isNPCModel(m)
    if not m then return false end
    if Players:GetPlayerFromCharacter(m) ~= nil then return false end
    if (m:FindFirstChildOfClass("Humanoid") or m:FindFirstChild("Humanoid", true)) == nil then
        return false
    end
    -- Skip inner rig Models that sit inside another humanoid Model.
    -- Otherwise one NPC gets two Highlights and two targets.
    local p = m.Parent
    while p do
        if p:IsA("Model") and p:FindFirstChild("Humanoid", true) then return false end
        p = p.Parent
    end
    return true
end

-- Shared NPC list, rescanned about 4 times per second instead of every tick.
local NPC_CACHE_INTERVAL = 0.4
local npcModelList, npcModelScanAt = {}, 0
local function getNPCModels()
    local t = now()
    if t - npcModelScanAt >= NPC_CACHE_INTERVAL then
        npcModelScanAt = t
        local n = 0
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("Model") and isNPCModel(obj) then
                n = n + 1
                npcModelList[n] = obj
            end
        end
        for i = n + 1, #npcModelList do npcModelList[i] = nil end
    end
    return npcModelList
end

local visParams = RaycastParams.new()
visParams.FilterType = Enum.RaycastFilterType.Exclude
local visFilterChar = nil
local function wallCheck(part)
    local cam = getCamera()
    if not part or not part.Parent or not cam then return false end
    local myChar = LocalPlayer.Character
    if visFilterChar ~= myChar then
        visFilterChar = myChar
        visParams.FilterDescendantsInstances = myChar and { myChar } or {}
    end
    local origin = cam.CFrame.Position
    local hit = Workspace:Raycast(origin, part.Position - origin, visParams)
    return hit == nil or hit.Instance == part or hit.Instance:IsDescendantOf(part.Parent)
end

local function getHitPart(model)
    if not model then return nil end
    for i = 1, #HIT_PARTS do
        local p = model:FindFirstChild(HIT_PARTS[i])
        if p and p:IsA("BasePart") then return p end
    end
    for _, c in ipairs(model:GetChildren()) do
        if c:IsA("BasePart") and c.Name ~= "Handle" then return c end
    end
    for _, d in ipairs(model:GetDescendants()) do
        if d:IsA("BasePart") and d.Name ~= "Handle" then return d end
    end
    return nil
end

local function angleBetween(a, b)
    local l1, l2 = a.Magnitude, b.Magnitude
    if l1 == 0 or l2 == 0 then return 180 end
    local d = (a.X*b.X + a.Y*b.Y + a.Z*b.Z) / (l1*l2)
    if d > 1 then d = 1 elseif d < -1 then d = -1 end
    return math.deg(math.acos(d))
end

--==============================================================
-- scans
--==============================================================
local function scoreTarget(model, part, myPos, lookVec, myTeam)
    local player = Players:GetPlayerFromCharacter(model)
    local dist = (part.Position - myPos).Magnitude
    if dist > CFG.MaxDistance then return -1 end
    local ang = angleBetween(part.Position - myPos, lookVec)
    if ang > CFG.FOV * 0.5 then return -1 end

    -- filter player teams
    if CFG.IgnoreTeam and player and myTeam and getTeam(player) == myTeam then
        return -1
    end

    local s = ((1 - dist / CFG.MaxDistance) * 0.45)
            + ((1 - ang / (CFG.FOV * 0.5 + 0.001)) * 0.45)
            + 0.10
    if CFG.Strength > 0 then
        s = s + (rand() - 0.5) * 0.15 * CFG.Strength
    end
    return s
end

local function addCandidate(model, part, myPos, look, myTeam)
    if CAND_N >= CFG.MaxCandidates then return end
    if CFG.RequireAlive and not isAlive(model) then return end
    local ok, s = pcall(scoreTarget, model, part, myPos, look, myTeam)
    if ok and s > 0 then
        CAND_N = CAND_N + 1
        local c = Candidates[CAND_N] or {}
        Candidates[CAND_N] = c
        c.model, c.part, c.score = model, part, s
    end
end

local function rebuildCandidates()
    CAND_N = 0
    local char = LocalPlayer.Character
    if not char then return end
    if CFG.RequireEquipped and not equippedTool(char) then return end
    local cam = getCamera()
    if not cam then return end
    local myTeam = getTeam(LocalPlayer)
    local myPos  = cam.CFrame.Position
    local look   = cam.CFrame.LookVector

    -- players
    for _, player in ipairs(Players:GetPlayers()) do
        if CAND_N >= CFG.MaxCandidates then break end
        if player ~= LocalPlayer then
            local pchar = player.Character
            if pchar then
                local part = getHitPart(pchar)
                if part then addCandidate(pchar, part, myPos, look, myTeam) end
            end
        end
    end

    -- models with humanoid that aren't player, yes npc.
    if CFG.AimNPCs then
        for _, obj in ipairs(getNPCModels()) do
            if CAND_N >= CFG.MaxCandidates then break end
            if obj.Parent then
                local part = getHitPart(obj)
                if part then addCandidate(obj, part, myPos, look, myTeam) end
            end
        end
    end
end

local function chooseWeighted()
    if CAND_N == 0 then return nil end
    local t = now() * 1000
    local canRay = (t - State.lastVisMs) >= CFG.VisCheckMinMs
    local totalW = 0

    for i = 1, CAND_N do
        local c = Candidates[i]
        local vis = true
        if not c.part or not c.part.Parent then
            vis = false
        elseif CFG.RequireVisibility and canRay then
            vis = wallCheck(c.part)
        end
        c._vis = vis
        if vis then totalW = totalW + math.max(c.score, 0.001) end
    end
    if canRay then State.lastVisMs = t end
    if totalW <= 0 then return nil end

    -- hysteresis
    local current = State.targetModel
    if current then
        local currentC
        for i = 1, CAND_N do
            local c = Candidates[i]
            if c.model == current and c._vis then currentC = c break end
        end
        if currentC then
            local threshold = State.score * (1 + CFG.HysteresisMargin * CFG.Strength)
            local challenger
            for j = 1, CAND_N do
                local d = Candidates[j]
                if d._vis and d.model ~= current and d.score > threshold then
                    if not challenger or d.score > challenger.score then challenger = d end
                end
            end
            if not challenger then
                return currentC.model, currentC.part.Position, currentC.part, currentC.score
            end
        end
    end

    local pick, acc = rand() * totalW, 0
    for i = 1, CAND_N do
        local c = Candidates[i]
        if c._vis then
            acc = acc + math.max(c.score, 0.001)
            if acc >= pick then return c.model, c.part.Position, c.part, c.score end
        end
    end
end

--==============================================================
-- samples
--==============================================================
local function sampleTriangular(minV, maxV, mode)
    if maxV <= minV then return minV end
    local u = rand()
    local f = (mode - minV) / (maxV - minV)
    if u < f then return minV + sqrt(u * (maxV - minV) * (mode - minV))
    else return maxV - sqrt((1 - u) * (maxV - minV) * (maxV - mode)) end
end
local function clamp(v, lo, hi)
    if v < lo then return lo elseif v > hi then return hi end
    return v
end

local function computeJitter(part, model)
    if not CFG.Humanization or CFG.Strength <= 0 then return part.Position end
    local radius = CFG.JitterRadius * CFG.Strength
    if radius <= 0 then return part.Position end
    local mem = State.memOffsets[model]
    local last = mem and mem.last
    local ox, oy, oz, tries = 0, 0, 0, 0
    repeat
        ox = sampleTriangular(-radius, radius, 0)
        oy = sampleTriangular(-radius, radius, 0)
        oz = sampleTriangular(-radius, radius, 0)
        tries = tries + 1
    until (not last) or tries >= 3 or (V3(ox,oy,oz) - last).Magnitude > radius * 0.05
    local s = part.Size
    local minDim = math.min(s.X, s.Y, s.Z)
    local maxAllowed = minDim * CFG.AccuracyCap
    if maxAllowed <= 0 then return part.Position end
    local off = V3(ox, oy, oz)
    if off.Magnitude > maxAllowed then off = off * (maxAllowed / off.Magnitude) end
    State.memOffsets[model] = { last = off, count = (mem and mem.count or 0) + 1 }
    return part.Position + off
end

local function computeTimingDelay(model)
    if not CFG.Humanization or CFG.Strength <= 0 then return 0 end
    local lo, hi = CFG.DelayMinMs, CFG.DelayMaxMs
    if hi < lo then lo, hi = hi, lo end
    if hi <= lo then return lo / 1000 end
    local mode = (lo + hi) * 0.45
    local d = clamp(sampleTriangular(lo, hi, mode) * CFG.Strength, 0, hi) / 1000
    State.memDelays[model] = { last = d }
    return d
end

local remoteKeywordMemo = {}
local function isWeaponRemote(name)
    if not name then return false end
    local cached = remoteKeywordMemo[name]
    if cached ~= nil then return cached end
    local lower = string.lower(name)
    for i = 1, #CFG.RemoteKeywords do
        if string.find(lower, CFG.RemoteKeywords[i], 1, true) then
            remoteKeywordMemo[name] = true
            return true
        end
    end
    remoteKeywordMemo[name] = false
    return false
end

local function getAimPos()
    if not CFG.Enabled or State.disabled then return nil end
    local m = State.targetModel
    if not m or not m.Parent then return nil end
    local p = getHitPart(m)
    if not p then return nil end
    return computeJitter(p, m), m
end

local function rewriteArg(arg, aimPos)
    local cam = getCamera()
    if not cam then return arg end
    local camPos = cam.CFrame.Position
    local t = typeof(arg)
    if t == "Vector3" then
        if arg.Magnitude < 0.01 then return arg end
        local guess = aimPos - camPos
        if guess.Magnitude > 0 and (arg.Unit - guess.Unit).Magnitude < 0.15 then
            return guess.Unit
        end
        return arg
    elseif t == "CFrame" then
        if (arg.Position - camPos).Magnitude < 5 then
            return CFrame.lookAt(arg.Position, aimPos)
        end
        return arg
    elseif t == "Vector2" then
        local sp, onScreen = cam:WorldToViewportPoint(aimPos)
        if onScreen then return V2(sp.X, sp.Y) end
        return arg
    end
    return arg
end

local function rewriteArgs(args, aimPos)
    for i = 1, #args do args[i] = rewriteArg(args[i], aimPos) end
end

--==============================================================
-- hooking
--==============================================================
local systemInstallers = {}
local hooked = false

local function addInstaller(fn) table.insert(systemInstallers, fn) end

local function mouseIndexHandler(oldIndex)
    return function(self, key)
        if not isCaller() and CFG.Enabled and CFG.UseMouseIndex and not State.disabled then
            local aimPos = getAimPos()
            if aimPos then
                if key == "Hit" then return CFnew(aimPos)
                elseif key == "Target" then
                    if State.targetModel then
                        return getHitPart(State.targetModel) or State.targetModel
                    end
                elseif key == "UnitRay" then
                    local ray = oldIndex(self, key)
                    if ray and (aimPos - ray.Origin).Magnitude > 0 then
                        return Ray.new(ray.Origin, (aimPos - ray.Origin).Unit)
                    end
                end
            end
        end
        return oldIndex(self, key)
    end
end

-- mouse __index
addInstaller(function()
    local ok, err = pcall(function()
        local mt = getRawMetatable and getRawMetatable(game)
        if mt and setReadOnly then
            local oldIndex = mt.__index
            local wasReadonly = true
            if isreadonly then wasReadonly = isreadonly(mt) end
            setReadOnly(mt, false)
            mt.__index = wrapC(mouseIndexHandler(oldIndex))
            setReadOnly(mt, wasReadonly)
            registerUnhook(function()
                setReadOnly(mt, false)
                mt.__index = oldIndex
                setReadOnly(mt, wasReadonly)
            end)
        elseif hookMM then
            local oldIndex
            oldIndex = hookMM(game, "__index", wrapC(mouseIndexHandler(
                function(s, k) return oldIndex(s, k) end)))
            registerUnhook(function()
                if oldIndex then
                    pcall(hookMM, game, "__index", oldIndex)
                end
            end)
        else
            error("no metatable hooking available")
        end
    end)
    if not ok then warn("[Obsidian] mouse __index hook failed: " .. tostring(err)) end
end)

--==============================================================
-- Workspace rays + camera rays + remotes
-- One shared __namecall hook; no direct Instance method assignment
--==============================================================
addInstaller(function()
    local oldNamecall

    local namecallHook = wrapC(function(self, ...)
        if isCaller() or not CFG.Enabled or State.disabled then
            return oldNamecall(self, ...)
        end

        local method = getnamecallmethod()
        local cam = getCamera()
        if not cam then return oldNamecall(self, ...) end

        -- Workspace ray methods
        if self == Workspace then
            if method == "Raycast" then
                local origin, direction, params = ...

                if typeof(origin) == "Vector3"
                    and typeof(direction) == "Vector3"
                    and direction.Magnitude > 0
                    and (origin - cam.CFrame.Position).Magnitude < 5
                then
                    local aimPos = getAimPos()

                    if aimPos then
                        local delta = aimPos - origin

                        if delta.Magnitude > 0.0001 then
                            return oldNamecall(
                                self,
                                origin,
                                delta.Unit * direction.Magnitude,
                                params
                            )
                        end
                    end
                end

            elseif method == "FindPartOnRay"
                or method == "FindPartOnRayWithIgnoreList"
                or method == "FindPartOnRayWithWhitelist"
            then
                local ray = ...

                if typeof(ray) == "Ray"
                    and ray.Direction.Magnitude > 0
                    and (ray.Origin - cam.CFrame.Position).Magnitude < 5
                then
                    local aimPos = getAimPos()

                    if aimPos then
                        local delta = aimPos - ray.Origin

                        if delta.Magnitude > 0.0001 then
                            local newRay = Ray.new(
                                ray.Origin,
                                delta.Unit * ray.Direction.Magnitude
                            )

                            return oldNamecall(
                                self,
                                newRay,
                                select(2, ...)
                            )
                        end
                    end
                end
            end

        -- Camera ray constructors
        elseif self == cam
            and (
                method == "ViewportPointToRay"
                or method == "ScreenPointToRay"
            )
        then
            local ray = oldNamecall(self, ...)
            local aimPos = getAimPos()

            if aimPos and typeof(ray) == "Ray" then
                local delta = aimPos - ray.Origin

                if delta.Magnitude > 0.0001 then
                    local length = ray.Direction.Magnitude

                    if length <= 0.0001 then
                        length = 1
                    end

                    return Ray.new(
                        ray.Origin,
                        delta.Unit * length
                    )
                end
            end

            return ray

        -- Weapon remotes
        elseif method == "FireServer" or method == "InvokeServer" then
            if typeof(self) == "Instance"
                and (
                    self:IsA("RemoteEvent")
                    or self:IsA("RemoteFunction")
                )
                and isWeaponRemote(self.Name)
            then
                local aimPos, model = getAimPos()

                if aimPos then
                    local args = table.pack(...)

                    for index = 1, args.n do
                        args[index] = rewriteArg(args[index], aimPos)
                    end

                    local delay = computeTimingDelay(model)

                    if delay > 0.001 then
                        pcall(task.wait, delay)
                    end

                    State.shots = State.shots + 1

                    return oldNamecall(
                        self,
                        table.unpack(args, 1, args.n)
                    )
                end
            end
        end

        return oldNamecall(self, ...)
    end)

    if hookmetamethod then
        oldNamecall = hookmetamethod(
            game,
            "__namecall",
            namecallHook
        )

        registerUnhook(function()
            if oldNamecall then
                pcall(
                    hookmetamethod,
                    game,
                    "__namecall",
                    oldNamecall
                )
            end
        end)
    else
        local mt = getRawMetatable(game)
        local wasReadonly = true
        if isreadonly then wasReadonly = isreadonly(mt) end

        oldNamecall = mt.__namecall

        setReadOnly(mt, false)
        mt.__namecall = namecallHook
        setReadOnly(mt, wasReadonly)

        registerUnhook(function()
            setReadOnly(mt, false)
            mt.__namecall = oldNamecall
            setReadOnly(mt, wasReadonly)
        end)
    end
end)
local function startAll()
    if hooked then return end
    hooked = true
    for i = 1, #systemInstallers do pcall(systemInstallers[i]) end
end

local function stopAll()
    hooked = false
    for i = 1, #unhookRefs do pcall(unhookRefs[i]) end
    unhookRefs = {}
end

--==============================================================
-- update loop
--==============================================================
local accum, UPDATE_DT = 0, 1 / CFG.UpdateHz
local function step(dt)
    accum = accum + dt
    if accum < UPDATE_DT then return end
    accum = 0
    for m in pairs(State.memOffsets) do if not m.Parent then State.memOffsets[m] = nil end end
    for m in pairs(State.memDelays) do if not m.Parent then State.memDelays[m] = nil end end
    local t = now() * 1000
    local scoreMs = CFG.ScoreRefreshMs
    if scoreMs < 30 then scoreMs = 30 end
    if t - State.lastScoreMs >= scoreMs then
        State.lastScoreMs = t
        rebuildCandidates()
    end
    local m, pos, part, sc = chooseWeighted()
    if m then
        local hp = part or getHitPart(m)
        if hp then
            State.targetModel = m
            State.target      = hp
            State.targetPos   = pos or hp.Position
            State.score       = sc or 0
            State.lastUpdate  = now()
        end
    else
        State.targetModel = nil
        State.target      = nil
        State.targetPos   = V3(0, 0, 0)
        State.score       = 0
    end
end
addInstaller(function()
    local conn = RunService.Heartbeat:Connect(step)
    registerUnhook(function() conn:Disconnect() end)
end)

--==============================================================
-- visibility
--==============================================================
local ChamsSystem = {}
local CHAM_DT = 1 / CFG.ChamsRefreshHz

do
    local highlightedByModel = setmetatable({}, { __mode = "k" })
    local chamAccum = 0
    local chamJobs = nil

    local function clearOne(model)
        local h = highlightedByModel[model]
        if h and h.Parent then h:Destroy() end
        highlightedByModel[model] = nil
    end

    local function clearAll()
        for m, h in pairs(highlightedByModel) do
            if h and h.Parent then h:Destroy() end
            highlightedByModel[m] = nil
        end
    end

    local function classify(model)
        local myTeam = getTeam(LocalPlayer)
        local player = Players:GetPlayerFromCharacter(model)
        if player then
            if myTeam and getTeam(player) == myTeam then return "teammate" end
            return "enemy"
        elseif isNPCModel(model) then
            return "npc"
        end
    end

    local function shouldCham(model, cls, alive, visible)
        if not CFG.ChamsEnabled or State.disabled then return false end
        if not alive then return false end
        if cls == "enemy"    and not CFG.ChamsEnemy    then return false end
        if cls == "teammate" and not CFG.ChamsTeammate then return false end
        if cls == "npc"      and not CFG.ChamsNPC      then return false end
        if CFG.ChamsWallCheck and not visible then return false end
        return true
    end

    local function colorFor(cls)
        if cls == "teammate" then return CFG.ChamsTeammateColor
        elseif cls == "npc"  then return CFG.ChamsNPCColor
        else return CFG.ChamsEnemyColor end
    end

    local function applyCham(model, cls)
        local h = highlightedByModel[model]
        if h and h.Parent ~= model then
            if h then h:Destroy() end
            highlightedByModel[model] = nil
            h = nil
        end
        if not h then
            h = Instance.new("Highlight")
            h.Name = "ObsidianCham"
            h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            h.FillTransparency = CFG.ChamsTransparency
            h.OutlineTransparency = 0
            h.Parent = model
            highlightedByModel[model] = h
        end
        h.FillTransparency = CFG.ChamsTransparency
        h.OutlineTransparency = 0
        h.FillColor = colorFor(cls)
        h.OutlineColor = colorFor(cls)
    end

    local function updateModel(model)
        local cls = classify(model)
        if not cls then clearOne(model) return end
        local alive = isAlive(model)
        local visible = true
        if shouldCham(model, cls, alive, true) and CFG.ChamsWallCheck then
            local part = getHitPart(model)
            visible = part and wallCheck(part) or false
        end
        if shouldCham(model, cls, alive, visible) then
            applyCham(model, cls)
        else
            clearOne(model)
        end
    end

    local function safeUpdate(model)
        if model and model.Parent then
            pcall(updateModel, model)
        else
            clearOne(model)
        end
    end

    function ChamsSystem.tick(dt)
        if not CFG.ChamsEnabled then
            if next(highlightedByModel) then clearAll() end
            return
        end
        chamAccum = chamAccum + dt
        if chamAccum < CHAM_DT then return end
        chamAccum = 0

        -- Budget: Roblox renders only ~31 Highlights per player, and each
        -- wall check is a raycast. Keep players first, then nearest NPCs.
        local cam = getCamera()
        local camPos = cam and cam.CFrame.Position or V3(0, 0, 0)
        local maxChams = math.clamp(CFG.ChamsMax or 30, 1, 30)
        -- Job tables are reused between ticks to cut garbage.
        local jobs, nj = chamJobs or {}, 0
        chamJobs = jobs
        local function pushJob(model, npc)
            local okPos, pivot = pcall(function() return model:GetPivot().Position end)
            if not okPos or not pivot then return end
            nj = nj + 1
            local j = jobs[nj]
            if not j then j = {}; jobs[nj] = j end
            j.model, j.npc, j.dist = model, npc, (pivot - camPos).Magnitude
        end
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer then
                local c = p.Character
                if c and c.Parent then pushJob(c, 0) end
            end
        end
        if CFG.ChamsNPC then
            for _, obj in ipairs(getNPCModels()) do
                if obj.Parent and not Players:GetPlayerFromCharacter(obj) then
                    pushJob(obj, 1)
                end
            end
        end
        for i = nj + 1, #jobs do jobs[i] = nil end
        table.sort(jobs, function(a, b)
            if a.npc ~= b.npc then return a.npc < b.npc end
            return a.dist < b.dist
        end)

        -- Separate budgets: players keep their own slots, NPCs can only
        -- use what is left, so NPCs never push a player out of Chams.
        local playerCount = 0
        for i = 1, nj do
            if jobs[i].npc == 0 then playerCount = playerCount + 1 end
        end
        local npcCap = maxChams - math.min(playerCount, maxChams)
        local npcUsed = 0
        local touched = {}
        for i = 1, nj do
            local j = jobs[i]
            local allow = false
            if j.npc == 0 then
                allow = i <= maxChams
            elseif npcUsed < npcCap then
                allow = true
                npcUsed = npcUsed + 1
            end
            if allow then
                local m = j.model
                if not touched[m] then
                    touched[m] = true
                    safeUpdate(m)
                end
            end
        end
        for m in pairs(highlightedByModel) do
            if not touched[m] or not m.Parent then clearOne(m) end
        end
        for m, h in pairs(highlightedByModel) do
            if not h or not h.Parent then highlightedByModel[m] = nil end
        end
    end

    function ChamsSystem.SetRefreshHz(hz)
        CFG.ChamsRefreshHz = hz
        CHAM_DT = 1 / math.clamp(hz, 1, 45)
    end

    function ChamsSystem.refresh()
        clearAll()
        chamAccum = 0
    end

    function ChamsSystem.destroy()
        clearAll()
    end

    ChamsSystem.highlighted = highlightedByModel
    ChamsSystem._classify = classify
end

addInstaller(function()
    local conn = RunService.Heartbeat:Connect(ChamsSystem.tick)
    registerUnhook(function() conn:Disconnect() end)
end)

startAll()

--==============================================================
-- Real Obsidian UI library (deividcomsono/Obsidian)
--==============================================================
local Window = Library:CreateWindow({
    Title = "Obsidian",
    Footer = "silent aim + chams + humanized",
    NotifySide = "Right",
    ShowCustomCursor = false,
})

local Options = Library.Options or getgenv().Options

-- combat tab
local CombatTab = Window:AddTab("Combat", "swords")
local AimBox = CombatTab:AddLeftGroupbox("Silent Aim", "crosshair")
local RulesBox = CombatTab:AddRightGroupbox("Target Rules", "shield")
local MethodsBox = CombatTab:AddRightGroupbox("Methods (best for most games)", "wrench")

AimBox:AddToggle("AimEnabled", {
    Text = "Enabled",
    Default = CFG.Enabled,
    Callback = function(v) CFG.Enabled = v end,
})
AimBox:AddSlider("AimFOV", {
    Text = "FOV (deg)",
    Default = CFG.FOV,
    Min = 15,
    Max = 360,
    Rounding = 0,
    Callback = function(v) CFG.FOV = v end,
})
AimBox:AddSlider("AimMaxDist", {
    Text = "Max Distance (studs)",
    Default = CFG.MaxDistance,
    Min = 50,
    Max = 1500,
    Rounding = 0,
    Callback = function(v) CFG.MaxDistance = v end,
})

RulesBox:AddToggle("IgnoreTeam", { Text = "Team Check", Default = CFG.IgnoreTeam, Callback = function(v) CFG.IgnoreTeam = v end })
RulesBox:AddToggle("RequireAlive", { Text = "Dead Check", Default = CFG.RequireAlive, Callback = function(v) CFG.RequireAlive = v end })
RulesBox:AddToggle("RequireVis", { Text = "Wall Check", Default = CFG.RequireVisibility, Callback = function(v) CFG.RequireVisibility = v end })
RulesBox:AddToggle("RequireTool", { Text = "Require Tool Equipped", Default = CFG.RequireEquipped, Callback = function(v) CFG.RequireEquipped = v end })
RulesBox:AddToggle("AimNPCs", { Text = "Can shoot NPCs", Default = CFG.AimNPCs, Callback = function(v) CFG.AimNPCs = v end })

MethodsBox:AddToggle("UseMouseIndex", { Text = "Mouse __index layer", Default = CFG.UseMouseIndex, Callback = function(v) CFG.UseMouseIndex = v end })
MethodsBox:AddButton({
    Text = "Clean Disable (unhook all)",
    Func = function()
        State.disabled = true
        stopAll()
        ChamsSystem.destroy()
        print("[Obsidian] Disabled.")
        Library:Notify("Obsidian disabled and unhooked.", 3)
    end,
})
MethodsBox:AddButton({
    Text = "Re-enable",
    Func = function()
        State.disabled = false
        startAll()
        print("[Obsidian] Enabled.")
        Library:Notify("Obsidian re-enabled.", 3)
    end,
})

-- visual tab
local VisualTab = Window:AddTab("Visual", "eye")
local ChamsBox = VisualTab:AddLeftGroupbox("Chams", "sparkles")
local ColorsBox = VisualTab:AddRightGroupbox("Colors", "palette")

ChamsBox:AddToggle("ChamsEnabled", {
    Text = "Chams is enabled",
    Default = CFG.ChamsEnabled,
    Callback = function(v)
        CFG.ChamsEnabled = v
        if not v then ChamsSystem.refresh() end
    end,
})
ChamsBox:AddToggle("ChamsEnemy", { Text = "Highlights enemies", Default = CFG.ChamsEnemy, Callback = function(v) CFG.ChamsEnemy = v end })
ChamsBox:AddToggle("ChamsTeam", { Text = "Highlights teammates", Default = CFG.ChamsTeammate, Callback = function(v) CFG.ChamsTeammate = v end })
ChamsBox:AddToggle("ChamsNPC", { Text = "highlights NPCs", Default = CFG.ChamsNPC, Callback = function(v) CFG.ChamsNPC = v end })
ChamsBox:AddToggle("ChamsWall", { Text = "Wall Check", Default = CFG.ChamsWallCheck, Callback = function(v) CFG.ChamsWallCheck = v end })
ChamsBox:AddSlider("ChamsTrans", { Text = "Fill Transparency", Default = CFG.ChamsTransparency, Min = 0, Max = 1, Rounding = 2, Callback = function(v) CFG.ChamsTransparency = v end })
ChamsBox:AddSlider("ChamsHz", { Text = "Refresh Hz", Default = CFG.ChamsRefreshHz, Min = 5, Max = 45, Rounding = 0, Callback = function(v) ChamsSystem.SetRefreshHz(v) end })
ChamsBox:AddSlider("ChamsMax", { Text = "Max Highlights", Default = CFG.ChamsMax, Min = 1, Max = 30, Rounding = 0, Callback = function(v) CFG.ChamsMax = v end })

ColorsBox:AddLabel("Enemy Color"):AddColorPicker("EnemyColorPicker", {
    Default = CFG.ChamsEnemyColor,
    Title = "Enemy Color",
    Callback = function(c)
        CFG.ChamsEnemyColor = c
        print("[Obsidian] Enemy color -> " .. tostring(c))
    end,
})
ColorsBox:AddLabel("Teammate Color"):AddColorPicker("TeammateColorPicker", {
    Default = CFG.ChamsTeammateColor,
    Title = "Teammate Color",
    Callback = function(c)
        CFG.ChamsTeammateColor = c
        print("[Obsidian] Teammate color -> " .. tostring(c))
    end,
})
ColorsBox:AddLabel("NPC Color"):AddColorPicker("NPCColorPicker", {
    Default = CFG.ChamsNPCColor,
    Title = "NPC Color",
    Callback = function(c)
        CFG.ChamsNPCColor = c
        print("[Obsidian] NPC color -> " .. tostring(c))
    end,
})
ColorsBox:AddButton({
    Text = "Refresh Chams Now",
    Func = function()
        ChamsSystem.refresh()
        print("[Obsidian] Chams refreshed.")
        Library:Notify("Chams refreshed.", 2)
    end,
})

-- humanizer tab
local HumTab = Window:AddTab("Humanized", "activity")
local HumBox = HumTab:AddLeftGroupbox("Humanization", "sliders")

HumBox:AddToggle("HumEnabled", { Text = "Humanization is enabled", Default = CFG.Humanization, Callback = function(v) CFG.Humanization = v end })
HumBox:AddSlider("HumStrength", { Text = "Strength (0-1)", Default = CFG.Strength, Min = 0, Max = 1, Rounding = 2, Callback = function(v) CFG.Strength = v end })
HumBox:AddSlider("HumJitter", { Text = "Jitter Radius (studs)", Default = CFG.JitterRadius, Min = 0, Max = 1.5, Rounding = 2, Callback = function(v) CFG.JitterRadius = v end })
HumBox:AddSlider("HumDelayMin", { Text = "Timing Min (ms)", Default = CFG.DelayMinMs, Min = 0, Max = 40, Rounding = 0, Callback = function(v) CFG.DelayMinMs = v end })
HumBox:AddSlider("HumDelayMax", { Text = "Timing Max (ms)", Default = CFG.DelayMaxMs, Min = 0, Max = 60, Rounding = 0, Callback = function(v) CFG.DelayMaxMs = v end })
HumBox:AddSlider("HumHyst", { Text = "Hysteresis margin", Default = CFG.HysteresisMargin, Min = 0, Max = 1, Rounding = 2, Callback = function(v) CFG.HysteresisMargin = v end })
HumBox:AddSlider("HumAccCap", { Text = "Accuracy Cap", Default = CFG.AccuracyCap, Min = 0.1, Max = 1, Rounding = 2, Callback = function(v) CFG.AccuracyCap = v end })
HumBox:AddButton({
    Text = "Reset to Default",
    Func = function()
        local opts = Options or Library.Options
        if opts then
            if opts.HumStrength then opts.HumStrength:SetValue(0.65) end
            if opts.HumJitter then opts.HumJitter:SetValue(0.35) end
            if opts.HumDelayMin then opts.HumDelayMin:SetValue(4) end
            if opts.HumDelayMax then opts.HumDelayMax:SetValue(14) end
            if opts.HumHyst then opts.HumHyst:SetValue(0.15) end
            if opts.HumAccCap then opts.HumAccCap:SetValue(0.80) end
        end
        print("[Obsidian] Humanization reset.")
        Library:Notify("Humanization reset.", 2)
    end,
})

-- performance
local PerfTab = Window:AddTab("Perf", "gauge")
local PerfBox = PerfTab:AddLeftGroupbox("Performance Budget", "cpu")
local InfoBox = PerfTab:AddRightGroupbox("Info", "info")

PerfBox:AddSlider("UpdateHz", {
    Text = "Update Hz",
    Default = CFG.UpdateHz,
    Min = 10,
    Max = 60,
    Rounding = 0,
    Callback = function(v)
        CFG.UpdateHz = v
        UPDATE_DT = 1 / v
    end,
})
PerfBox:AddSlider("MaxCandidates", { Text = "Max Candidates", Default = CFG.MaxCandidates, Min = 4, Max = 64, Rounding = 0, Callback = function(v) CFG.MaxCandidates = v end })
PerfBox:AddSlider("VisThrottle", { Text = "Visibility Throttle (ms)", Default = CFG.VisCheckMinMs, Min = 0, Max = 300, Rounding = 0, Callback = function(v) CFG.VisCheckMinMs = v end })
PerfBox:AddSlider("ScoreRefresh", { Text = "Score Refresh (ms)", Default = CFG.ScoreRefreshMs, Min = 30, Max = 300, Rounding = 0, Callback = function(v) CFG.ScoreRefreshMs = v end })

InfoBox:AddButton({
    Text = "Print live state to console",
    Func = function()
        print(string.format(
            "[Obsidian] target=%s score=%.2f shots=%d",
            State.targetModel and State.targetModel.Name or "nil",
            State.score, State.shots))
    end,
})

-- about
local AboutTab = Window:AddTab("About", "info")
local AboutBox = AboutTab:AddLeftGroupbox("Universal Silent Aim", "terminal")
AboutBox:AddButton({
    Text = "basically its: silent aim + chams + human",
    Func = function()
        print("[Obsidian] Universal Silent Aim (currently for delta)")
    end,
})

-- UI settings (ThemeManager / SaveManager)
local UISettingsTab = Window:AddTab("UI Settings", "settings")
ThemeManager:SetLibrary(Library)
SaveManager:SetLibrary(Library)
SaveManager:IgnoreThemeSettings()
SaveManager:SetIgnoreIndexes({ "MenuKeybind" })
ThemeManager:SetFolder("ObsidianScript")
SaveManager:SetFolder("ObsidianScript/config")
SaveManager:BuildConfigSection(UISettingsTab)
ThemeManager:ApplyToTab(UISettingsTab)
SaveManager:LoadAutoloadConfig()

print(string.format("[Obsidian] Ready. FOV=%d strength=%.2f chams=%s",
    CFG.FOV, CFG.Strength, tostring(CFG.ChamsEnabled)))

return { Window = Window, Config = CFG, State = State, Chams = ChamsSystem, Library = Library }
end, function(e)
    return tostring(e) .. "\n" .. debug.traceback()
end)

if not ok then
    warn("[Obsidian FATAL]\n" .. tostring(result))
    return nil
end

return result
