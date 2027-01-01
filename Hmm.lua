--[=[ CHEAT SUITE ]=]

--===========================================================================
-- env
--===========================================================================
local newcclosure       = newcclosure or function(f) return f end
local hookmetamethod    = hookmetamethod
local getrawmetatable   = getrawmetatable
local setreadonly       = setreadonly
local checkcaller       = checkcaller or function() return false end
local typeof            = typeof
local getnamecallmethod = getnamecallmethod

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS        = game:GetService("UserInputService")
local RS         = game:GetService("ReplicatedStorage")
local Lighting   = game:GetService("Lighting")
local Workspace  = game:GetService("Workspace")
local LP         = Players.LocalPlayer
local V3, V2     = Vector3.new, Vector2.new
local CFnew      = CFrame.new
local CFlook     = CFrame.lookAt
local clamp      = math.clamp
local now        = os.clock
local rand       = math.random
local G          = (getgenv and getgenv()) or _G

local function getTeam(p)
    local ok, t = pcall(function() return p.Team end)
    return ok and t or nil
end

local function getHumanoid(m)
    return m and m:FindFirstChildOfClass("Humanoid")
end

local function alive(m)
    local h = getHumanoid(m)
    return h ~= nil and h.Health > 0
end

local function isPlayerModel(m)
    return Players:GetPlayerFromCharacter(m) ~= nil
end

local function isNPCModel(m)
    return m and getHumanoid(m) and not isPlayerModel(m)
end

local function myChar()
    return LP.Character
end

local function myRoot()
    local c = myChar()
    if not c then return nil end
    return c:FindFirstChild("HumanoidRootPart")
        or c:FindFirstChildWhichIsA("BasePart")
end

local function myHum()
    local c = myChar()
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function getCamera()
    return Workspace.CurrentCamera
end

local HIT_PARTS = {
    "Head", "UpperTorso", "Torso", "LowerTorso", "HumanoidRootPart",
    "RightUpperArm", "LeftUpperArm", "RightUpperLeg", "LeftUpperLeg",
    "RightArm", "LeftArm", "RightLeg", "LeftLeg",
}

local function partOf(model, pref)
    if pref then
        local p = model:FindFirstChild(pref)
        if p and p:IsA("BasePart") then return p end
    end

    for i = 1, #HIT_PARTS do
        local p = model:FindFirstChild(HIT_PARTS[i])
        if p and p:IsA("BasePart") then return p end
    end

    return model:FindFirstChildWhichIsA("BasePart")
end

local function wallVisible(part)
    if not part or not part.Parent then return false end

    local cam = getCamera()
    if not cam then return false end

    local filters = { part.Parent }
    local char = myChar()
    if char then
        table.insert(filters, char)
    end

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = filters

    local hit = Workspace:Raycast(
        cam.CFrame.Position,
        part.Position - cam.CFrame.Position,
        params
    )

    return hit == nil or hit.Instance:IsDescendantOf(part.Parent)
end

local function angleTo(pos, from, look)
    local d = pos - from
    if d.Magnitude < 0.001 or look.Magnitude < 0.001 then
        return 180
    end

    local dot = d.Unit:Dot(look.Unit)
    return math.deg(math.acos(clamp(dot, -1, 1)))
end

--===========================================================================
-- deividcomsono/Obsidian
--===========================================================================
local Library
do
    if G.Library
        and type(G.Library) == "table"
        and G.Library.CreateWindow
    then
        Library = G.Library
    else
        local URL = "https://raw.githubusercontent.com/deividcomsono/Obsidian/refs/heads/main/Library.lua"
        local ok, src = pcall(game.HttpGet, game, URL)

        if not ok or type(src) ~= "string" or #src < 64 then
            warn("[Suite] Obsidian fetch failed — aborting.")
            return
        end

        local loader = loadstring or load
        local fn, err = loader(src)

        if not fn then
            warn("[Suite] Obsidian compile: " .. tostring(err))
            return
        end

        local rok, lib = pcall(fn)
        if not rok or type(lib) ~= "table" then
            warn("[Suite] Obsidian invalid.")
            return
        end

        Library = lib
        pcall(function()
            G.Library = Library
        end)
    end
end

--===========================================================================
-- states
--===========================================================================
local Cheats = G.Cheats or {}
G.Cheats = Cheats
Cheats.__loader = Cheats.__loader or {
    modules = {},
    window = nil,
}

local Shared = G.Shared or {}
G.Shared = Shared

Shared.target     = Shared.target or nil
Shared.targetPart = Shared.targetPart or nil
Shared.paused     = false
Shared.traffic    = Shared.traffic or {
    remotes = {},
    log = {},
    logCount = 0,
}
Shared.subs       = Shared.subs or {}
Shared.getCamera  = getCamera

function Shared.on(ev, fn)
    Shared.subs[ev] = Shared.subs[ev] or {}
    table.insert(Shared.subs[ev], fn)
end

function Shared.emit(ev, ...)
    local subs = Shared.subs[ev]
    if not subs then return end

    local snapshot = table.clone and table.clone(subs) or {}
    if not table.clone then
        for i = 1, #subs do
            snapshot[i] = subs[i]
        end
    end

    for i = 1, #snapshot do
        pcall(snapshot[i], ...)
    end
end

--===========================================================================
-- window
--===========================================================================
local Window = Cheats.__loader.window
if not (Window and Window.AddTab) then
    Window = Library:CreateWindow({
        Title = "Cheat Suite",
        AutoShow = true,
        TabPadding = 8,
        MenuFadeTime = 0.2,
    })
    Cheats.__loader.window = Window
    Cheats.__loader.loaderTabBuilt = false
end

local function tabExists(name)
    for _, t in ipairs(Cheats.__loader.modules) do
        if t.name == name then return true end
    end
    return false
end

--===========================================================================
-- MODULE
--===========================================================================
local function loadCheat(name, build, force)
    if Cheats[name] and not force then
        print("[Suite] " .. name .. " already loaded — skipping.")
        return Cheats[name].api
    end

    local ctx = {
        Library = Library,
        Window = Window,
        Shared = Shared,
        emit = Shared.emit,
        on = Shared.on,
        name = name,
    }

    local ok, api = pcall(build, ctx)
    if not ok then
        warn("[Suite] " .. name .. " failed: " .. tostring(api))
        return nil
    end

    if type(api) ~= "table" then
        api = {}
    end

    Cheats[name] = {
        api = api,
        loadedAt = now(),
    }

    table.insert(Cheats.__loader.modules, {
        name = name,
        api = api,
    })

    print("[Suite] " .. name .. " loaded.")
    return api
end

--===========================================================================
-- hooking
--===========================================================================

local function hookNamecall(callback)
    local mt = getrawmetatable(game)
    if not mt then return function() end end

    local old = mt.__namecall
    local wasReadonly = true
    if isreadonly then
        wasReadonly = isreadonly(mt)
    end

    setreadonly(mt, false)
    mt.__namecall = newcclosure(function(self, ...)
        if not checkcaller() then
            local ok, result = pcall(function()
                return table.pack(
                    callback(self, getnamecallmethod(), old, ...)
                )
            end)

            if ok and result[1] then
                return table.unpack(result, 2, result.n)
            end
        end

        return old(self, ...)
    end)
    setreadonly(mt, wasReadonly)

    return function()
        pcall(function()
            setreadonly(mt, false)
            mt.__namecall = old
            setreadonly(mt, wasReadonly)
        end)
    end
end

-- __index hook
local function hookIndex(callback)
    local mt = getrawmetatable(game)
    if not mt then return function() end end

    local old = mt.__index
    local wasReadonly = true
    if isreadonly then
        wasReadonly = isreadonly(mt)
    end

    setreadonly(mt, false)
    mt.__index = newcclosure(function(self, key)
        if not checkcaller() then
            local ok, handled, result = pcall(callback, self, key, old)
            if ok and handled then
                return result
            end
        end

        return old(self, key)
    end)
    setreadonly(mt, wasReadonly)

    return function()
        pcall(function()
            setreadonly(mt, false)
            mt.__index = old
            setreadonly(mt, wasReadonly)
        end)
    end
end

local ScanCache = {
    list = {},
    count = 0,
    lastT = 0,
}

local function scanTargets(cfg, myTeam)
    ScanCache.count = 0

    local cam     = getCamera()
    local myPos   = cam and cam.CFrame.Position or V3(0, 0, 0)
    local look    = cam and cam.CFrame.LookVector or V3(0, 0, 1)
    local maxDist = cfg.MaxDistance or 600
    local maxN    = cfg.MaxCandidates or 24
    local fov     = (cfg.FOV or 180) * 0.5

    for _, p in ipairs(Players:GetPlayers()) do
        if ScanCache.count >= maxN then break end

        if p ~= LP and p.Character then
            local isTeam = myTeam and getTeam(p) == myTeam
            local ok = true

            if cfg.TeamCheck ~= false and isTeam then
                ok = false
            end

            if ok
                and cfg.AliveCheck ~= false
                and not alive(p.Character)
            then
                ok = false
            end

            if ok then
                local part = partOf(p.Character, cfg.Bone)
                if part then
                    local d = (part.Position - myPos).Magnitude
                    if d <= maxDist then
                        local ang = angleTo(part.Position, myPos, look)
                        if ang <= fov then
                            local score =
                                (1 - ang / (fov + 0.001)) * 0.6
                                + (1 - d / maxDist) * 0.4

                            ScanCache.count = ScanCache.count + 1
                            local slot =
                                ScanCache.list[ScanCache.count] or {}
                            ScanCache.list[ScanCache.count] = slot

                            slot.model = p.Character
                            slot.part = part
                            slot.score = score
                        end
                    end
                end
            end
        end
    end

    if cfg.AimNPCs then
        for _, obj in ipairs(Workspace:GetChildren()) do
            if ScanCache.count >= maxN then break end

            if obj:IsA("Model")
                and isNPCModel(obj)
                and (cfg.AliveCheck == false or alive(obj))
            then
                local part = partOf(obj, cfg.Bone)
                if part then
                    local d = (part.Position - myPos).Magnitude
                    if d <= maxDist then
                        local ang = angleTo(part.Position, myPos, look)
                        if ang <= fov then
                            local score =
                                (1 - ang / (fov + 0.001)) * 0.6
                                + (1 - d / maxDist) * 0.4

                            ScanCache.count = ScanCache.count + 1
                            local slot =
                                ScanCache.list[ScanCache.count] or {}
                            ScanCache.list[ScanCache.count] = slot

                            slot.model = obj
                            slot.part = part
                            slot.score = score
                        end
                    end
                end
            end
        end
    end

    local best, bestScore = nil, -1
    for i = 1, ScanCache.count do
        local c = ScanCache.list[i]
        if c.score > bestScore then
            best, bestScore = c, c.score
        end
    end

    return best
end

--===========================================================================
-- SILENT AIM
--===========================================================================
local SilentAim = loadCheat("SilentAim", function(ctx)
    local CFG = {
        Enabled = true,
        FOV = 180,
        MaxDistance = 600,
        TeamCheck = true,
        AliveCheck = true,
        Bone = "Head",
        AimNPCs = true,
        MaxCandidates = 24,
        JitterRadius = 0.2,
    }

    local Mouse = LP:GetMouse()
    local unhooks = {}

    local function addUnhook(fn)
        table.insert(unhooks, fn)
    end

    local function isWeaponName(name)
        if type(name) ~= "string" then return false end

        local l = string.lower(name)
        return l:find("fire")
            or l:find("shoot")
            or l:find("shot")
            or l:find("attack")
            or l:find("hit")
            or l:find("damage")
            or l:find("bullet")
            or l:find("swing")
            or l:find("stab")
            or l:find("slash")
            or l:find("punch")
            or l:find("cast")
    end

    local function jitter(part)
        local pos = part.Position
        local r = math.min(
            part.Size.X,
            part.Size.Y,
            part.Size.Z
        ) * CFG.JitterRadius

        if r <= 0 then return pos end

        return pos + V3(
            (rand() - 0.5) * r,
            (rand() - 0.5) * r,
            (rand() - 0.5) * r
        )
    end

    local function rewriteArg(a, aimPos)
        local t = typeof(a)

        if t == "Vector3" then
            if a.Magnitude > 0.01 then
                local cam = getCamera()
                if cam then
                    local delta = aimPos - cam.CFrame.Position
                    if delta.Magnitude > 0.001 then
                        return delta.Unit
                    end
                end
            end
        elseif t == "CFrame" then
            if (aimPos - a.Position).Magnitude > 0.001 then
                return CFlook(a.Position, aimPos)
            end
        elseif t == "Vector2" then
            local cam = getCamera()
            if cam then
                local sp = cam:WorldToViewportPoint(aimPos)
                return V2(sp.X, sp.Y)
            end
        end

        return a
    end

    -- Mouse Hit / Target / UnitRay
    local function indexHook(self, key, old)
        if not CFG.Enabled or self ~= Mouse then
            return false
        end

        local target = Shared.targetPart
        if not target or not target.Parent then
            return false
        end

        if key == "Hit" then
            return true, CFnew(jitter(target))
        elseif key == "Target" then
            return true, target
        elseif key == "UnitRay" then
            local ray = old(self, key)
            if typeof(ray) == "Ray" then
                local delta = jitter(target) - ray.Origin
                if delta.Magnitude > 0.001 then
                    return true, Ray.new(ray.Origin, delta.Unit)
                end
                return true, ray
            end
        end

        return false
    end

    -- FireServer / InvokeServer / camera / Workspace.Raycast
    local function namecallHook(self, method, original, ...)
        if not CFG.Enabled then
            return false
        end

        local target = Shared.targetPart
        if not target or not target.Parent then
            return false
        end

        local camera = getCamera()

        if self == Workspace and method == "Raycast" then
            local origin, direction, params = ...

            if camera
                and typeof(origin) == "Vector3"
                and typeof(direction) == "Vector3"
                and (origin - camera.CFrame.Position).Magnitude < 5
            then
                local aimDelta = jitter(target) - origin

                if aimDelta.Magnitude > 0.001
                    and direction.Magnitude > 0.001
                then
                    -- preserve the game's original ray 
                    local newDirection =
                        aimDelta.Unit * direction.Magnitude

                    return true, original(
                        self,
                        origin,
                        newDirection,
                        params
                    )
                end
            end
        elseif camera
            and self == camera
            and (
                method == "ViewportPointToRay"
                or method == "ScreenPointToRay"
            )
        then
            local ray = original(self, ...)

            if typeof(ray) == "Ray" then
                local delta = jitter(target) - ray.Origin
                if delta.Magnitude > 0.001 then
                    return true, Ray.new(ray.Origin, delta.Unit)
                end
            end

            return true, ray
        elseif (
            method == "FireServer"
            or method == "InvokeServer"
        ) and (
            self:IsA("RemoteEvent")
            or self:IsA("RemoteFunction")
            or self:IsA("UnreliableRemoteEvent")
        ) then
            if isWeaponName(self.Name) then
                local args = table.pack(...)
                local aimPos = jitter(target)

                for i = 1, args.n do
                    args[i] = rewriteArg(args[i], aimPos)
                end

                return true, original(
                    self,
                    table.unpack(args, 1, args.n)
                )
            end
        end

        return false
    end

    addUnhook(hookIndex(indexHook))
    addUnhook(hookNamecall(namecallHook))

    -- UI
    local tab = ctx.Window:AddTab("Silent Aim")
    local gb = tab:AddLeftGroupbox("Aim")

    gb:AddToggle("SA_En", {
        Text = "Enabled",
        Default = CFG.Enabled,
        Callback = function(v) CFG.Enabled = v end,
    })

    gb:AddSlider("SA_FOV", {
        Text = "FOV (deg)",
        Min = 15,
        Max = 360,
        Rounding = 0,
        Default = CFG.FOV,
        Callback = function(v) CFG.FOV = v end,
    })

    gb:AddSlider("SA_Dist", {
        Text = "Max Distance",
        Min = 50,
        Max = 1500,
        Rounding = 0,
        Default = CFG.MaxDistance,
        Callback = function(v) CFG.MaxDistance = v end,
    })

    local boneDefault = 1
    for i, bone in ipairs(HIT_PARTS) do
        if bone == CFG.Bone then
            boneDefault = i
            break
        end
    end

    gb:AddDropdown("SA_Bone", {
        Text = "Target Bone",
        Values = HIT_PARTS,
        Default = boneDefault,
        Callback = function(v) CFG.Bone = v end,
    })

    local gb2 = tab:AddRightGroupbox("Rules")

    gb2:AddToggle("SA_Team", {
        Text = "Team Check",
        Default = true,
        Callback = function(v) CFG.TeamCheck = v end,
    })

    gb2:AddToggle("SA_Alive", {
        Text = "Alive Check",
        Default = true,
        Callback = function(v) CFG.AliveCheck = v end,
    })

    gb2:AddToggle("SA_NPC", {
        Text = "Aim at NPCs",
        Default = true,
        Callback = function(v) CFG.AimNPCs = v end,
    })

    gb2:AddSlider("SA_Jit", {
        Text = "Jitter Radius",
        Min = 0,
        Max = 1,
        Rounding = 2,
        Default = CFG.JitterRadius,
        Callback = function(v) CFG.JitterRadius = v end,
    })

    return {
        cfg = CFG,

        enable = function()
            CFG.Enabled = true
        end,

        disable = function()
            CFG.Enabled = false
        end,

        unload = function()
            for i = #unhooks, 1, -1 do
                pcall(unhooks[i])
            end
            unhooks = {}
        end,
    }
end)

--===========================================================================
-- AIMBOT
--===========================================================================
loadCheat("Aimbot", function(ctx)
    local CFG = {
        Enabled = true,
        FOV = 70,
        Smooth = 1,
        Bone = "Head",
        TeamCheck = true,
        AliveCheck = true,
        AimNPCs = true,
        MaxDistance = 800,
    }

    local conn = RunService.RenderStepped:Connect(function()
        if not CFG.Enabled then return end

        local cam = getCamera()
        if not cam then return end

        local best = scanTargets(CFG, getTeam(LP))
        if best and best.part and best.part.Parent then
            local delta = best.part.Position - cam.CFrame.Position
            if delta.Magnitude > 0.001 then
                local want = CFlook(
                    cam.CFrame.Position,
                    best.part.Position
                )
                local alpha = clamp(CFG.Smooth, 0.05, 1)
                cam.CFrame = cam.CFrame:Lerp(want, alpha)
            end
        end
    end)

    local tab = ctx.Window:AddTab("Aimbot")
    local gb = tab:AddLeftGroupbox("Camera Aimbot")

    gb:AddToggle("AB_En", {
        Text = "Enabled",
        Default = CFG.Enabled,
        Callback = function(v) CFG.Enabled = v end,
    })

    gb:AddSlider("AB_FOV", {
        Text = "FOV (deg)",
        Min = 10,
        Max = 360,
        Rounding = 0,
        Default = CFG.FOV,
        Callback = function(v) CFG.FOV = v end,
    })

    gb:AddSlider("AB_Smooth", {
        Text = "Smoothing (1=snap)",
        Min = 0.05,
        Max = 1,
        Rounding = 2,
        Default = CFG.Smooth,
        Callback = function(v) CFG.Smooth = v end,
    })

    gb:AddSlider("AB_Dist", {
        Text = "Max Distance",
        Min = 50,
        Max = 1500,
        Rounding = 0,
        Default = CFG.MaxDistance,
        Callback = function(v) CFG.MaxDistance = v end,
    })

    gb:AddToggle("AB_Team", {
        Text = "Team Check",
        Default = true,
        Callback = function(v) CFG.TeamCheck = v end,
    })

    return {
        cfg = CFG,

        enable = function()
            CFG.Enabled = true
        end,

        disable = function()
            CFG.Enabled = false
        end,

        unload = function()
            conn:Disconnect()
        end,
    }
end)

--===========================================================================
-- TARGET
--===========================================================================
do
    local CFG = (
        Cheats.SilentAim
        and Cheats.SilentAim.api
        and Cheats.SilentAim.api.cfg
    ) or {
        FOV = 180,
        MaxDistance = 600,
        TeamCheck = true,
        AliveCheck = true,
        Bone = "Head",
        AimNPCs = true,
        MaxCandidates = 24,
    }

    local oldConn = Cheats.__loader.targetConn
    if oldConn then
        pcall(function()
            oldConn:Disconnect()
        end)
    end

    local accum = 0
    local dt = 1 / 45

    local conn = RunService.RenderStepped:Connect(function(d)
        accum = accum + d
        if accum < dt then return end
        accum = 0

        local best = scanTargets(CFG, getTeam(LP))
        local newPart = best and best.part or nil

        if newPart ~= Shared.targetPart then
            Shared.targetPart = newPart
            Shared.target = best and best.model or nil
            Shared.emit(
                "targetChanged",
                Shared.targetPart,
                Shared.target
            )
        end
    end)

    Cheats.__loader.targetConn = conn

    Shared.on("__unloadAll", function()
        pcall(function()
            conn:Disconnect()
        end)

        if Cheats.__loader.targetConn == conn then
            Cheats.__loader.targetConn = nil
        end
    end)
end

--===========================================================================
-- TRAFFIC MONITOR MODULE
--===========================================================================
loadCheat("TrafficMonitor", function(ctx)
    local CFG = {
        Enabled = true,
        MaxLog = 200,
        Paused = false,
    }

    local unhook

    local function ensureStat(name)
        local r = Shared.traffic.remotes[name]
        if not r then
            r = {
                name = name,
                count = 0,
                bytes = 0,
                lastT = 0,
                hitsGenerative = 0,
            }
            Shared.traffic.remotes[name] = r
        end
        return r
    end

    local function preview(args)
        local parts = {}

        for i = 1, args.n do
            local a = args[i]
            local t = typeof(a)

            if t == "string" then
                parts[i] = string.format('"%s"', a:sub(1, 24))
            elseif t == "number" or t == "boolean" then
                parts[i] = tostring(a)
            elseif t == "Instance" then
                parts[i] = "<" .. a.Name .. ">"
            else
                parts[i] = t
            end
        end

        return table.concat(parts, ", ")
    end

    local function sizeOf(args)
        local n = 0

        for i = 1, args.n do
            local a = args[i]
            local t = typeof(a)

            if t == "string" then
                n = n + #a
            elseif t == "number" or t == "boolean" then
                n = n + 8
            else
                n = n + 32
            end
        end

        return n
    end

    unhook = hookNamecall(function(self, method, original, ...)
        if method ~= "FireServer" and method ~= "InvokeServer" then
            return false
        end

        local ok, isRemote = pcall(function()
            return self:IsA("RemoteEvent")
                or self:IsA("RemoteFunction")
                or self:IsA("UnreliableRemoteEvent")
        end)

        if ok and isRemote and CFG.Enabled and not CFG.Paused then
            local args = table.pack(...)
            local s = ensureStat(self.Name)

            s.count = s.count + 1
            s.bytes = s.bytes + sizeOf(args)
            s.lastT = now()

            local log = Shared.traffic.log
            table.insert(log, {
                t = now(),
                name = self.Name,
                path = self:GetFullName(),
                method = method,
                preview = preview(args),
            })

            while #log > CFG.MaxLog do
                table.remove(log, 1)
            end

            Shared.traffic.logCount = #log
        end

        return false
    end)

    local tab = ctx.Window:AddTab("Traffic")
    local gb = tab:AddLeftGroupbox("Traffic Monitor")

    gb:AddToggle("TR_En", {
        Text = "Enabled",
        Default = true,
        Callback = function(v) CFG.Enabled = v end,
    })

    gb:AddToggle("TR_Pause", {
        Text = "Pause capture",
        Default = false,
        Callback = function(v) CFG.Paused = v end,
    })

    gb:AddButton({
        Text = "Dump last 40 to console",
        Func = function()
            local log = Shared.traffic.log
            local n = math.min(#log, 40)

            for i = #log - n + 1, #log do
                local e = log[i]
                if e then
                    print(string.format(
                        "[Traffic %.2fs] %s [%s] %s",
                        e.t,
                        e.path,
                        e.method,
                        e.preview
                    ))
                end
            end
        end,
    })

    gb:AddButton({
        Text = "Print remote stats",
        Func = function()
            local list = {}

            for _, s in pairs(Shared.traffic.remotes) do
                table.insert(list, s)
            end

            table.sort(list, function(a, b)
                return a.count > b.count
            end)

            for i = 1, math.min(#list, 30) do
                local s = list[i]
                print(string.format(
                    "  %-30s count=%d  bytes=%d",
                    s.name,
                    s.count,
                    s.bytes
                ))
            end
        end,
    })

    return {
        cfg = CFG,

        enable = function()
            CFG.Enabled = true
        end,

        disable = function()
            CFG.Enabled = false
        end,

        unload = function()
            if unhook then
                pcall(unhook)
            end
        end,

        getLog = function()
            return Shared.traffic.log
        end,

        getStats = function()
            return Shared.traffic.remotes
        end,
    }
end)

--===========================================================================
-- FLINGING
--===========================================================================
loadCheat("Fling", function(ctx)
    local CFG = {
        Enabled = false,
        Power = 1500,
        Vertical = 0.15,
        HoldMs = 400,
        Pulses = 3,
        Radius = 20,
        TeamCheck = true,
        IncludeNPC = true,
        UseImpulse = true,
        UseLV = true,
        UsePlatform = true,
    }

    local State = {
        active = false,
        pulsesLeft = 0,
        holdEnd = 0,
        nextPulse = 0,
        pulseInterval = 0,
        dir = V3(0, 0, 0),
        mag = 0,
        attached = nil,
        savedPlatform = nil,
    }

    local function findTarget()
        local root = myRoot()
        if not root then return nil end

        local myTeam = getTeam(LP)
        local best, bestDist = nil, CFG.Radius

        local function consider(model)
            if not model or not alive(model) then return end

            local r = model:FindFirstChild("HumanoidRootPart")
            if not r then return end

            local d = (r.Position - root.Position).Magnitude
            if d < bestDist then
                best, bestDist = r, d
            end
        end

        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and p.Character then
                local isTeam = myTeam and getTeam(p) == myTeam

                if not CFG.TeamCheck or not isTeam then
                    consider(p.Character)
                end
            end
        end

        if CFG.IncludeNPC then
            for _, obj in ipairs(Workspace:GetChildren()) do
                if obj:IsA("Model") and isNPCModel(obj) then
                    consider(obj)
                end
            end
        end

        return best
    end

    local function lvAttach(root, dir, mag)
        local lv = Instance.new("LinearVelocity")
        lv.Name = "_LV" .. tostring(rand(1000, 9999))

        local att = root:FindFirstChildWhichIsA("Attachment")
        local createdAtt = nil

        if not att then
            att = Instance.new("Attachment")
            att.Name = "_A" .. tostring(rand(1000, 9999))
            att.Parent = root
            createdAtt = att
        end

        lv.Attachment0 = att
        lv.RelativeTo = Enum.ActuatorRelativeTo.World
        lv.MaxForce = 1e9
        lv.MaxAxesForce = V3(1e9, 1e9, 1e9)
        lv.VectorVelocity =
            dir * mag + V3(0, mag * CFG.Vertical, 0)
        lv.Parent = root

        -- Only return createdAtt
        return lv, createdAtt
    end

    local function lvDetach(lv, att)
        if lv then
            pcall(function()
                lv:Destroy()
            end)
        end

        if att then
            pcall(function()
                att:Destroy()
            end)
        end
    end

    local stopFling

    local function doFling()
        if State.active then
            stopFling()
        end

        local root = myRoot()
        local target = findTarget()
        if not root or not target then return end

        local dir = target.Position - root.Position
        if dir.Magnitude < 0.01 then
            local cam = getCamera()
            dir = cam and cam.CFrame.LookVector or V3(0, 0, 1)
        else
            dir = dir.Unit
        end

        local start = now()
        local holdSeconds = CFG.HoldMs / 1000
        local pulses = math.max(1, math.floor(CFG.Pulses or 1))

        State.dir = dir
        State.mag = CFG.Power
        State.active = true
        State.pulsesLeft = pulses
        State.holdEnd = start + holdSeconds
        State.nextPulse = start
        State.pulseInterval = holdSeconds / pulses

        if CFG.UseLV then
            local ok, lv, att = pcall(
                lvAttach,
                root,
                dir,
                CFG.Power * 0.9
            )

            if ok then
                State.attached = {
                    lv = lv,
                    att = att,
                }
            end
        end

        if CFG.UsePlatform then
            local h = myHum()
            if h then
                State.savedPlatform = h.PlatformStand
                h.PlatformStand = true
            end
        end
    end

    stopFling = function()
        if not State.active then return end

        State.active = false
        State.pulsesLeft = 0

        if State.attached then
            lvDetach(
                State.attached.lv,
                State.attached.att
            )
            State.attached = nil
        end

        if State.savedPlatform ~= nil then
            local h = myHum()
            if h then
                h.PlatformStand = State.savedPlatform
            end
            State.savedPlatform = nil
        end
    end

    local conn = RunService.RenderStepped:Connect(function()
        if not State.active then return end

        local root = myRoot()
        if not root then
            stopFling()
            return
        end

        local t = now()

        while State.pulsesLeft > 0
            and t >= State.nextPulse
        do
            if CFG.UseImpulse then
                pcall(function()
                    root:ApplyImpulse(
                        State.dir * State.mag
                        + V3(
                            0,
                            State.mag * CFG.Vertical,
                            0
                        )
                    )
                end)
            end

            State.pulsesLeft = State.pulsesLeft - 1
            State.nextPulse =
                State.nextPulse + State.pulseInterval
        end

        if t >= State.holdEnd then
            stopFling()
        end
    end)

    local hk = UIS.InputBegan:Connect(function(i, gp)
        if gp then return end

        if CFG.Enabled and i.KeyCode == Enum.KeyCode.R then
            doFling()
        end
    end)

    local tab = ctx.Window:AddTab("Fling")
    local gb = tab:AddLeftGroupbox("Fling")

    gb:AddToggle("FL_En", {
        Text = "Enabled",
        Default = CFG.Enabled,
        Callback = function(v) CFG.Enabled = v end,
    })

    gb:AddSlider("FL_Power", {
        Text = "Power",
        Min = 200,
        Max = 5000,
        Rounding = 0,
        Default = CFG.Power,
        Callback = function(v) CFG.Power = v end,
    })

    gb:AddSlider("FL_Vert", {
        Text = "Vertical Bias",
        Min = 0,
        Max = 1,
        Rounding = 2,
        Default = CFG.Vertical,
        Callback = function(v) CFG.Vertical = v end,
    })

    gb:AddSlider("FL_Hold", {
        Text = "Hold (ms)",
        Min = 100,
        Max = 1500,
        Rounding = 0,
        Default = CFG.HoldMs,
        Callback = function(v) CFG.HoldMs = v end,
    })

    gb:AddSlider("FL_Rad", {
        Text = "Radius",
        Min = 5,
        Max = 60,
        Rounding = 0,
        Default = CFG.Radius,
        Callback = function(v) CFG.Radius = v end,
    })

    gb:AddButton({
        Text = "FLING (or press R)",
        Func = doFling,
    })

    return {
        cfg = CFG,

        enable = function()
            CFG.Enabled = true
        end,

        disable = function()
            CFG.Enabled = false
            stopFling()
        end,

        unload = function()
            stopFling()
            conn:Disconnect()
            hk:Disconnect()
        end,
    }
end)

--===========================================================================
-- ESP
--===========================================================================
loadCheat("ESP", function(ctx)
    local CFG = {
        Enabled = true,
        EchoRange = 800,
        Box = true,
        Name = true,
        Chams = true,
        TeamVisible = false,
        ChamsTransparency = 0.35,
    }

    local gui = Instance.new("ScreenGui")
    gui.Name = "SuiteESP"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 60
    gui.Parent = (gethui and gethui())
        or game:GetService("CoreGui")

    local rows = {}
    local chams = setmetatable({}, { __mode = "k" })
    local conn
    local accum = 0

    local function colorFor(p)
        local myTeam = getTeam(LP)
        local isTeam = myTeam and getTeam(p) == myTeam

        return isTeam
            and Color3.fromRGB(90, 210, 255)
            or Color3.fromRGB(255, 90, 90)
    end

    local function apply(p, seenChams)
        local char = p.Character
        if not char then return end

        local hum = char:FindFirstChildOfClass("Humanoid")
        local root = char:FindFirstChild("HumanoidRootPart")
        if not hum or not root then return end
        if hum.Health <= 0 then return end

        local cam = getCamera()
        if not cam then return end

        local dist = (
            root.Position - cam.CFrame.Position
        ).Magnitude

        if dist > CFG.EchoRange then return end

        local sp, on = cam:WorldToViewportPoint(
            root.Position + V3(0, 2.5, 0)
        )
        local spB = cam:WorldToViewportPoint(
            root.Position - V3(0, 2.5, 0)
        )

        if not on then return end

        local row = rows[p]
        if not row then
            local box = Instance.new("Frame")
            box.BackgroundTransparency = 1
            box.BorderSizePixel = 0

            local bs = Instance.new("UIStroke")
            bs.Color = colorFor(p)
            bs.Thickness = 1.5
            bs.Parent = box
            box.Parent = gui

            local tag = Instance.new("TextLabel")
            tag.BackgroundTransparency = 1
            tag.Font = Enum.Font.GothamBold
            tag.TextSize = 12
            tag.TextColor3 = colorFor(p)
            tag.TextStrokeTransparency = 0.4
            tag.Parent = gui

            row = {
                box = box,
                bs = bs,
                tag = tag,
            }
            rows[p] = row
        end

        local h = math.max(
            math.abs(sp.Y - spB.Y) * 1.3,
            20
        )
        local w = h * 0.55
        local color = colorFor(p)

        row.box.Size = UDim2.fromOffset(w, h)
        row.box.Position = UDim2.fromOffset(
            sp.X - w / 2,
            sp.Y - h / 2 - 4
        )
        row.box.Visible = CFG.Box
        row.bs.Color = color

        row.tag.Visible = CFG.Name
        row.tag.Position = UDim2.fromOffset(
            sp.X - 60,
            sp.Y - h / 2 - 22
        )
        row.tag.Size = UDim2.fromOffset(120, 16)
        row.tag.Text = string.format(
            "%s [%d]",
            p.Name,
            math.floor(dist)
        )
        row.tag.TextColor3 = color

        if CFG.Chams then
            seenChams[char] = true

            local hl = chams[char]
            if not hl or not hl.Parent then
                hl = Instance.new("Highlight")
                hl.Name = "SuiteChams"
                hl.DepthMode =
                    Enum.HighlightDepthMode.AlwaysOnTop
                hl.Parent = char
                chams[char] = hl
            end

            hl.FillColor = color
            hl.OutlineColor = color
            hl.FillTransparency = CFG.ChamsTransparency
            hl.OutlineTransparency = 0
        else
            local hl = chams[char]
            if hl then
                pcall(function()
                    hl:Destroy()
                end)
                chams[char] = nil
            end
        end
    end

    local function clearAll()
        for p, row in pairs(rows) do
            pcall(function()
                row.box:Destroy()
                row.tag:Destroy()
            end)
            rows[p] = nil
        end

        for m, hl in pairs(chams) do
            pcall(function()
                hl:Destroy()
            end)
            chams[m] = nil
        end
    end

    conn = RunService.RenderStepped:Connect(function(d)
        accum = accum + d
        if accum < 1 / 20 then return end
        accum = 0

        if not CFG.Enabled then
            if next(rows) ~= nil or next(chams) ~= nil then
                clearAll()
            end
            return
        end

        for p, row in pairs(rows) do
            if p.Parent then
                row.box.Visible = false
                row.tag.Visible = false
            else
                pcall(function()
                    row.box:Destroy()
                    row.tag:Destroy()
                end)
                rows[p] = nil
            end
        end

        local seenChams = {}
        local myTeam = getTeam(LP)

        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and p.Character then
                local isTeam =
                    myTeam and getTeam(p) == myTeam

                if not isTeam or CFG.TeamVisible then
                    pcall(apply, p, seenChams)
                end
            end
        end

        for model, hl in pairs(chams) do
            if not seenChams[model] then
                pcall(function()
                    hl:Destroy()
                end)
                chams[model] = nil
            end
        end
    end)

    local tab = ctx.Window:AddTab("ESP")
    local gb = tab:AddLeftGroupbox("ESP")

    gb:AddToggle("ESP_En", {
        Text = "Enabled",
        Default = CFG.Enabled,
        Callback = function(v)
            CFG.Enabled = v
            if not v then
                clearAll()
            end
        end,
    })

    gb:AddToggle("ESP_Box", {
        Text = "Box",
        Default = true,
        Callback = function(v) CFG.Box = v end,
    })

    gb:AddToggle("ESP_Name", {
        Text = "Name + Distance",
        Default = true,
        Callback = function(v) CFG.Name = v end,
    })

    gb:AddToggle("ESP_Chams", {
        Text = "Chams",
        Default = true,
        Callback = function(v) CFG.Chams = v end,
    })

    gb:AddToggle("ESP_Team", {
        Text = "Show Teammates",
        Default = false,
        Callback = function(v) CFG.TeamVisible = v end,
    })

    gb:AddSlider("ESP_Range", {
        Text = "Range",
        Min = 100,
        Max = 2000,
        Rounding = 0,
        Default = CFG.EchoRange,
        Callback = function(v) CFG.EchoRange = v end,
    })

    return {
        cfg = CFG,

        enable = function()
            CFG.Enabled = true
        end,

        disable = function()
            CFG.Enabled = false
            clearAll()
        end,

        unload = function()
            clearAll()
            conn:Disconnect()
            gui:Destroy()
        end,
    }
end)

--===========================================================================
-- LOADER 
--===========================================================================
do
    if not Cheats.__loader.loaderTabBuilt then
        local tab = Window:AddTab("Loader")
        local gb = tab:AddLeftGroupbox("Suite")

        gb:AddButton({
            Text = "List loaded modules",
            Func = function()
                for _, e in ipairs(Cheats.__loader.modules) do
                    print(string.format(
                        "[Suite] %s (%.1fs ago)",
                        e.name,
                        now() - (
                            Cheats[e.name]
                            and Cheats[e.name].loadedAt
                            or now()
                        )
                    ))
                end
            end,
        })

        gb:AddButton({
            Text = "Unload ALL (restore hooks)",
            Func = function()
                for i = #Cheats.__loader.modules, 1, -1 do
                    local e = Cheats.__loader.modules[i]
                    local inst = Cheats[e.name]

                    if inst
                        and inst.api
                        and inst.api.unload
                    then
                        pcall(inst.api.unload)
                    end

                    Cheats[e.name] = nil
                end

                Cheats.__loader.modules = {}

                Shared.emit("__unloadAll")
                Shared.subs = {}

                Shared.target = nil
                Shared.targetPart = nil
                Shared.paused = false

                Cheats.__loader.targetConn = nil
                Cheats.__loader.hotkeyConn = nil

                if Window and Window.Destroy then
                    pcall(Window.Destroy, Window)
                end

                Cheats.__loader.window = nil
                Cheats.__loader.loaderTabBuilt = false

                print(
                    "[Suite] All modules unloaded, window destroyed."
                )
            end,
        })

        local gb2 = tab:AddRightGroupbox("Hotkeys")
        gb2:AddLabel(
            "F2 = SilentAim · F3 = Aimbot · R = Fling · F4 = Panic"
        )

        Cheats.__loader.loaderTabBuilt = true
    end
end

--===========================================================================
-- HOTKEYS
--===========================================================================
do
    -- Prevent duplication
    local oldConn = Cheats.__loader.hotkeyConn
    if oldConn then
        pcall(function()
            oldConn:Disconnect()
        end)
    end

    local hk = UIS.InputBegan:Connect(function(i, gp)
        if gp then return end

        if i.KeyCode == Enum.KeyCode.F2
            and Cheats.SilentAim
        then
            local c = Cheats.SilentAim.api.cfg
            if c then
                c.Enabled = not c.Enabled
                print("[Suite] SilentAim", c.Enabled)
            end
        elseif i.KeyCode == Enum.KeyCode.F3
            and Cheats.Aimbot
        then
            local c = Cheats.Aimbot.api.cfg
            if c then
                c.Enabled = not c.Enabled
                print("[Suite] Aimbot", c.Enabled)
            end
        elseif i.KeyCode == Enum.KeyCode.F4 then
            Shared.paused = true

            for name, inst in pairs(Cheats) do
                if name ~= "__loader"
                    and inst.api
                    and inst.api.disable
                then
                    pcall(inst.api.disable)
                end
            end

            print(
                "[Suite] PANIC — all cheats disabled "
                .. "(unload for full restore)."
            )
        end
    end)

    Cheats.__loader.hotkeyConn = hk

    Shared.on("__unloadAll", function()
        pcall(function()
            hk:Disconnect()
        end)

        if Cheats.__loader.hotkeyConn == hk then
            Cheats.__loader.hotkeyConn = nil
        end
    end)
end

---/==========================\---
--| READY OR NOT, HERE I COME |--
---\==========================/---

local moduleCount = 0
for name in pairs(Cheats) do
    if name ~= "__loader" then
        moduleCount = moduleCount + 1
    end
end

print(string.format(
    "[Suite] Ready — %d modules loaded. "
    .. "F2 SilentAim · F3 Aimbot · R Fling · F4 Panic",
    moduleCount
))
