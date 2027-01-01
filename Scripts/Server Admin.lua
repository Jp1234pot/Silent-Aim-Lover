--[[ ==============================================================
     SHACKLUSTER "Server Admin"  —  converted by gObl00x 
     Modernized, Ported & performance-budgeted by Jp1234pot
     R6 + R15 aware
     ============================================================== ]]
print([[
/========================================\
||     A C C E S S    G R A N T E D     ||
\========================================/
]])
local Players     = game:GetService("Players")
local RunService  = game:GetService("RunService")
local StarterGui  = game:GetService("StarterGui")
local Workspace   = workspace
local Debris      = game:GetService("Debris")
local UserInput   = game:GetService("UserInputService")

local Player      = Players.LocalPlayer

local IT, CF, VT  = Instance.new, CFrame.new, Vector3.new
local RAD, C3, UD2 = math.rad, Color3.new, UDim2.new
local ANG, BRICK  = CFrame.Angles, BrickColor.new
local COS, SIN    = math.cos, math.sin
local RAND, FLOOR = math.random, math.floor

-- ════════════════════════
-- configuration
-- ════════════════════════
local CONFIG = {
    ForceR6OnRespawn = false,   -- true → force R6 for FUTURE respawns
    R15AxisFix       = true,    -- apply R15 axis correction table
    R15AxisTune      = {        -- ← skids (yes you) acan tune these if R15 poses look fucked up
        Root      = CFrame.new(),
        Neck      = CFrame.new(),
        RightSh   = ANG(0, RAD(-90), 0),
        LeftSh    = ANG(0, RAD( 90), 0),
        RightHip  = ANG(0, RAD( 90), 0),
        LeftHip   = ANG(0, RAD(-90), 0),
    },
}

if CONFIG.ForceR6OnRespawn then
    pcall(function()
        game:GetService("StarterPlayer").SkeletonType = Enum.HumanoidRigType.R6
    end)
end

-- ════════════════════════
-- notification
-- ════════════════════════
local function Notify(title, text, duration)
    local ok = pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = title, Text = text, Duration = duration or 10,
        })
    end)
    if ok then return end

    local pg = Player:WaitForChild("PlayerGui")
    local g = IT("ScreenGui")
    g.Name = "@Code_me | Notice"; g.ResetOnSpawn = false; g.Parent = pg

    local f = IT("Frame")
    f.Size = UD2(0, 340, 0, 56)
    f.Position = UD2(0.5, -170, 0, 16)
    f.BackgroundColor3 = C3(0.1, 0.1, 0.1)
    f.BackgroundTransparency = 0.1
    f.Parent = g

    local l = IT("TextLabel")
    l.Size = UD2(1, -12, 1, -12); l.Position = UD2(0, 6, 0, 6)
    l.BackgroundTransparency = 1; l.TextColor3 = C3(1, 1, 1)
    l.Font = Enum.Font.GothamBold; l.TextSize = 15; l.TextWrapped = true
    l.Text = title .. " — " .. text
    l.Parent = f

    task.delay(duration or 10, function()
        for i = 1, 10 do
            task.wait(0.05)
            f.BackgroundTransparency = i / 10
            l.TextTransparency = i / 10
        end
        g:Destroy()
    end)
end

local function IsR15(ch)
    local hum = ch:FindFirstChildOfClass("Humanoid")
    if hum and hum.RigType == Enum.HumanoidRigType.R15 then return true end
    return ch:FindFirstChild("UpperTorso") ~= nil
end

-- ════════════════════════
-- warm welcome
-- ════════════════════════
Notify("@Code_me", "Server Admin — modernized by Jp1234pot", 8)

-- ════════════════════════
-- SOUNDTRACK (degrades gracefully)
-- ════════════════════════
local SONG_URL  = "https://github.com/gObl00x/Soundtracks/raw/refs/heads/main/Server%20Admin%20Soundtrack.mp3"
local SONG_FILE = "Server Admin Soundtrack.mp3"
local SONGID
do
    if isfile and isfile(SONG_FILE) and getcustomasset then
        pcall(function() SONGID = getcustomasset(SONG_FILE) end)
    end
    if not SONGID and writefile and getcustomasset then
        local ok = pcall(function()
            writefile(SONG_FILE, game:HttpGet(SONG_URL))
            SONGID = getcustomasset(SONG_FILE)
        end)
        if not ok then SONGID = nil end
    end
    if not SONGID then SONGID = "rbxassetid://0" end
end

-- ════════════════════════
-- states
-- ════════════════════════
local STATE = {
    AnimSpeed = 3, Frame = 1/60, Speed = 16, DamageMult = 1,
    SINE = 0, ANIM = "Idle",
    ATTACK = false, ROOTED = false, INTRO = false, SC = false,
    LITTLEIDLE = false, MOVINGSCREENS = false, PLAYING = false,
    GUISTEXT = {}, SCREENS = {}, SCREENWELDS = {},
}
local CHANGE = 2 / STATE.AnimSpeed

local PlayerGui = Player:WaitForChild("PlayerGui")
local WeaponGui = IT("ScreenGui")
WeaponGui.Name = "@Code_me | ServerAdmin"
WeaponGui.ResetOnSpawn = false
WeaponGui.Parent = PlayerGui

-- ════════════════════════
-- heartbeat
-- ════════════════════════
local LIFETIME_CONNS = {}
local function trackLifetime(conn)
    LIFETIME_CONNS[#LIFETIME_CONNS + 1] = conn
    return conn
end

local heartbeat = IT("BindableEvent")
heartbeat.Parent = script
local tfAcc = 0
trackLifetime(RunService.Heartbeat:Connect(function(dt)
    tfAcc = tfAcc + dt
    if tfAcc >= STATE.Frame then
        local n = FLOOR(tfAcc / STATE.Frame)
        for _ = 1, n do heartbeat:Fire() end
        tfAcc = tfAcc - STATE.Frame * n
    end
end))
local function Swait(n)
    if not n then heartbeat.Event:Wait(); return end
    for _ = 1, n do heartbeat.Event:Wait() end
end

-- ════════════════════════
-- characters
-- ════════════════════════
local Character, Humanoid, RootPart, Torso, Head
local RightArm, LeftArm, RightLeg, LeftLeg
local RootJoint, Neck, RShoulder, LShoulder, Rhip, Lhip
local Effects, Soundtrack
local Mouse = Player:GetMouse()
local IS_R15 = false
local CONNS = {}

local function track(c) CONNS[#CONNS + 1] = c; return c end
local function clearConns()
    for i = 1, #CONNS do pcall(function() CONNS[i]:Disconnect() end) end
    CONNS = {}
end

-- ════════════════════════
-- factories
-- ════════════════════════
local function CreatePart(parent, material, transparency, color, name, size, anchor)
    local p = IT("Part")
    p.Anchored = anchor ~= false
    p.CanCollide = false
    local resolvedMaterial = material
    if type(resolvedMaterial) == "string" then
        resolvedMaterial = Enum.Material[resolvedMaterial]
    end
    p.Material = resolvedMaterial or Enum.Material.Neon
    p.Transparency = transparency or 0
    p.Color = color or C3(1,1,1)
    p.Name = name or "Part"
    p.Size = size or VT(1,1,1)
    p.Position = Torso.Position
    p.Parent = parent
    return p
end

local function CreateMesh(meshType, parent, subType, meshId, textureId, scale, offset)
    local m = IT(meshType)
    if meshType == "SpecialMesh" then
        local meshEnum = type(subType) == "string" and Enum.MeshType[subType] or subType
        m.MeshType = meshEnum or Enum.MeshType.Sphere
        if meshId and meshId ~= "" then m.MeshId = "rbxassetid://" .. meshId end
        if textureId and textureId ~= "" then m.TextureId = "rbxassetid://" .. textureId end
    end
    m.Scale = scale or VT(1,1,1)
    if offset then m.Offset = offset end
    m.Parent = parent
    return m
end

local function Weld(parent, p0, p1, c0, c1)
    local w = IT("Weld")
    w.Part0, w.Part1 = p0, p1
    w.C0, w.C1 = c0 or CF(), c1 or CF()
    w.Parent = parent
    return w
end

local function CreateFrame(parent, name)
    local f = IT("Frame")
    f.BackgroundColor3 = C3(0,0,0)
    f.BackgroundTransparency = 0.8
    f.BorderSizePixel = 2
    f.BorderColor3 = C3(1,1,1)
    f.Name = name or "Frame"
    f.Parent = parent
    return f
end

local function CreateLabel(parent, text, size, name)
    local l = IT("TextLabel")
    l.BackgroundTransparency = 1
    l.Size = UD2(1,0,1,0)
    l.TextColor3 = C3(1,1,1)
    l.TextXAlignment = Enum.TextXAlignment.Right
    l.Font = Enum.Font.Legacy
    l.FontSize = size or Enum.FontSize.Size24
    l.Text = text or ""
    l.Name = name or "Label"
    l.Parent = parent
    return l
end

-- ════════════════════════
-- CFrame helpers
-- ════════════════════════
local ROOTC0 = CF(0,0,0) * ANG(RAD(-90), 0, RAD(180))
local NECKC0 = CF(0,1,0) * ANG(RAD(-90), 0, RAD(180))
local RS0    = CF(-0.5,0,0) * ANG(0, RAD(90), 0)
local LS0    = CF( 0.5,0,0) * ANG(0, RAD(-90), 0)

-- R6 resting C0 / C1 for each joint
local R6REST = {
    Root  = { ROOTC0, ROOTC0 },
    Neck  = { NECKC0, CF(0,-0.5,0) * ANG(RAD(-90),0,RAD(180)) },
    RSh   = { RS0, CF() },
    LSh   = { LS0, CF() },
    RHip  = { CF(1,-1,0) * ANG(0,RAD(90),0),  CF(0.5,1,0)  * ANG(0,RAD(90),0) },
    LHip  = { CF(-1,-1,0) * ANG(0,RAD(-90),0), CF(-0.5,1,0) * ANG(0,RAD(-90),0) },
}

local function QFromCF(cf)
    local _,_,_,m00,m01,m02,m10,m11,m12,m20,m21,m22 = cf:GetComponents()
    local tr = m00 + m11 + m22
    if tr > 0 then
        local s = math.sqrt(1 + tr); local r = 0.5 / s
        return (m21-m12)*r,(m02-m20)*r,(m10-m01)*r, s*0.5
    elseif m00 > m11 and m00 > m22 then
        local s = math.sqrt(1+m00-m11-m22)*2
        return 0.25*s,(m01+m10)/s,(m02+m20)/s,(m21-m12)/s
    elseif m11 > m22 then
        local s = math.sqrt(1+m11-m00-m22)*2
        return (m01+m10)/s,0.25*s,(m12+m21)/s,(m02-m20)/s
    else
        local s = math.sqrt(1+m22-m00-m11)*2
        return (m02+m20)/s,(m12+m21)/s,0.25*s,(m10-m01)/s
    end
end

local function QToCF(px,py,pz,x,y,z,w)
    local xs,ys,zs = x+x,y+y,z+z
    local wx,wy,wz = w*xs,w*ys,w*zs
    local xx,xy,xz = x*xs,x*ys,x*zs
    local yy,yz,zz = y*ys,y*zs,z*zs
    return CF(px,py,pz,
        1-(yy+zz), xy-wz, xz+wy,
        xy+wz, 1-(xx+zz), yz-wx,
        xz-wy, yz+wx, 1-(xx+yy))
end

local function QSlerp(a,b,t)
    local cosT = a[1]*b[1]+a[2]*b[2]+a[3]*b[3]+a[4]*b[4]
    local si, fi
    if cosT >= 1e-4 then
        if 1 - cosT > 1e-4 then
            local th = math.acos(cosT); local s = 1 / math.sin(th)
            si, fi = math.sin((1-t)*th)*s, math.sin(t*th)*s
        else si, fi = 1 - t, t end
    else
        if 1 + cosT > 1e-4 then
            local th = math.acos(-cosT); local s = 1 / math.sin(th)
            si, fi = math.sin((t-1)*th)*s, math.sin(t*th)*s
        else si, fi = t - 1, t end
    end
    return a[1]*si+b[1]*fi,a[2]*si+b[2]*fi,a[3]*si+b[3]*fi,a[4]*si+b[4]*fi
end

local function Clerp(a,b,t)
    local qa, qb = {QFromCF(a)}, {QFromCF(b)}
    local _t = 1 - t
    return QToCF(_t*a.X+t*b.X, _t*a.Y+t*b.Y, _t*a.Z+t*b.Z, QSlerp(qa,qb,t))
end

-- ════════════════════════════════════════════════════
--  R15 — smth that can speak R6 while writing real R15 C0/C1 (idk the terms they used)
-- ════════════════════════════════════════════════════
-- R6 script writes values like  C0 = ROOTC0 * delta
-- R15 joint is fed:  r15.C0 = r15rest * ax * (r6rest^-1 * value)
local function WrapJoint(joint, r6c0, r6c1, axis)
    local r15c0, r15c1 = joint.C0, joint.C1
    local ax    = axis or CF()
    local axInv = ax:Inverse()
    local i60,  i61  = r6c0:Inverse(), r6c1:Inverse()
    local i15_0, i15_1 = r15c0:Inverse(), r15c1:Inverse()

    return setmetatable({ _j = joint }, {
        __index = function(t, k)
            if k == "C0" then return r6c0 * axInv * i15_0 * joint.C0 end
            if k == "C1" then return r6c1 * i15_1 * joint.C1 end
            return joint[k]
        end,
        __newindex = function(t, k, v)
            if k == "C0" then joint.C0 = r15c0 * ax * (i60 * v)
            elseif k == "C1" then joint.C1 = r15c1 * (i61 * v)
            else joint[k] = v end
        end,
    })
end

-- ══════════════════════════
-- RAYCASTS
-- ══════════════════════════
local DOWN = VT(0,-1,0)
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude

local function FloorHit(dist)
    if not Character then return nil, nil end
    floorParams.FilterDescendantsInstances = {Character}
    local r = Workspace:Raycast(RootPart.Position, DOWN * (dist or 4), floorParams)
    return r and r.Instance, r and r.Position
end

local function RaycastPos(origin, dir, dist, ignore)
    local p = RaycastParams.new()
    p.FilterType = Enum.RaycastFilterType.Exclude
    p.FilterDescendantsInstances = ignore or {}
    local r = Workspace:Raycast(origin, dir.Unit * dist, p)
    return r and r.Instance, r and r.Position
end

-- ══════════════════════════
-- visual stuff
-- ══════════════════════════
local function WackyEffect(t)
    local etype  = t.EffectType or "Sphere"
    local size   = t.Size or VT(1,1,1)
    local size2  = t.Size2 or VT(0,0,0)
    local color  = t.Color or C3(1,1,1)
    local start  = t.CFrame or Torso.CFrame
    local life   = t.Time or 45
    local transp = t.Transparency or 0
    local dest   = t.MoveToPos
    local rx, ry, rz = t.RotationX or 0, t.RotationY or 0, t.RotationZ or 0
    local boom   = t.UseBoomerangMath and true or false
    local sb     = t.SizeBoomerang or 0

    task.spawn(function()
        local part = CreatePart(Effects, t.Material or "Neon", transp, color, "Effect", VT(1,1,1), true)
        part.CFrame = start
        local mesh
        if etype == "Sphere" then mesh = CreateMesh("SpecialMesh", part, "Sphere", "", "", size)
        elseif etype == "Wave" then mesh = CreateMesh("SpecialMesh", part, "FileMesh", "20329976", "", size, VT(0,0,-size.X/8))
        elseif etype == "Ring" then mesh = CreateMesh("SpecialMesh", part, "FileMesh", "559831844", "", VT(size.X,size.X,0.1))
        elseif etype == "Slash" then mesh = CreateMesh("SpecialMesh", part, "FileMesh", "662586858", "", VT(size.X/10,0,size.X/10))
        elseif etype == "Round Slash" then mesh = CreateMesh("SpecialMesh", part, "FileMesh", "662585058", "", VT(size.X/10,0,size.X/10))
        elseif etype == "Swirl" then mesh = CreateMesh("SpecialMesh", part, "FileMesh", "168892432", "", size)
        elseif etype == "Skull" then mesh = CreateMesh("SpecialMesh", part, "FileMesh", "4770583", "", size)
        elseif etype == "Crystal" then mesh = CreateMesh("SpecialMesh", part, "FileMesh", "9756362", "", size)
        else mesh = IT("BlockMesh", part); mesh.Scale = size end

        local growth = (size - size2) * (boom and (1 + sb/50) * 2 or 1)
        local moveSpeed = 0
        if dest then moveSpeed = (start.Position - dest).Magnitude / life end
        local deltaTransp = (transp - (t.Transparency2 or 1)) / life

        for i = 1, life do
            Swait()
            mesh.Scale = mesh.Scale - (boom and growth*(1 - i/life) or growth) / life
            part.Transparency = part.Transparency - deltaTransp
            if etype == "Wave" then mesh.Offset = VT(0,0,-mesh.Scale.Z/8) end
            if dest and moveSpeed ~= 0 then
                local o = part.Orientation
                part.CFrame = CF(part.Position, dest) * CF(0,0,-moveSpeed)
                part.CFrame = CF(part.Position) * ANG(RAD(o.X),RAD(o.Y),RAD(o.Z))
            else
                part.CFrame = part.CFrame * ANG(RAD(rx),RAD(ry),RAD(rz))
            end
        end
        part:Destroy()
    end)
end

local function Debree(t)
    local location = t.Location or Torso.Position
    local count    = t.Amount or 1
    local size     = t.Size or 1
    local range    = t.Distance or 1
    local color    = t.Color or C3(1,1,1)
    task.spawn(function()
        local boulders = {}
        local posCF = CF(location)
        for i = 1, count do
            local ang = RAD(360 / count * i)
            local loc = posCF * ANG(0, ang, 0) * CF(0, RAND(-math.ceil(size/4), math.ceil(size/4)), range)
            local b = CreatePart(Workspace, t.Material or "Slate", 0, color, "Debree", VT(size,size,size), false)
            b.CanCollide = true
            b.CFrame = loc * ANG(RAD(RAND(0,360)), RAD(RAND(0,360)), RAD(RAND(0,360)))
            b.Color = color
            boulders[i] = b
        end
        task.wait(t.Delay or 1.5)
        for _ = 1, 45 do
            Swait()
            for i = 1, #boulders do
                boulders[i].Transparency = boulders[i].Transparency + 1/45
            end
        end
        for i = 1, #boulders do boulders[i]:Destroy() end
    end)
end

-- ══════════════════════════
-- COMBAT!!!
-- ══════════════════════════
local function ApplyDamage(hum, dmg)
    if dmg <= 0 then return end
    dmg = dmg * STATE.DamageMult
    if hum.Health < 2000 then
        if hum.Health - dmg > 0 then hum.Health = hum.Health - dmg
        else hum.Parent:BreakJoints() end
    else hum.Parent:BreakJoints() end
end

local function ApplyAoE(position, range, minD, maxD, fling, instakill)
    for _, model in ipairs(Workspace:GetDescendants()) do
        if model:IsA("Model") and model ~= Character then
            local hum = model:FindFirstChildOfClass("Humanoid")
            if hum then
                local tor = model:FindFirstChild("Torso") or model:FindFirstChild("UpperTorso")
                if tor and (tor.Position - position).Magnitude <= range then
                    if instakill then model:BreakJoints()
                    else ApplyDamage(hum, RAND(minD, maxD)) end
                    if fling > 0 then
                        local dir = tor.Position - position
                        if dir.Magnitude < 0.001 then dir = VT(0,1,0) end
                        for _, c in ipairs(model:GetChildren()) do
                            if c:IsA("BasePart") then
                                local bv = IT("BodyVelocity")
                                bv.MaxForce = VT(1e9,1e9,1e9)
                                bv.Velocity = dir.Unit * fling
                                bv.Parent = c
                                Debris:AddItem(bv, 0.05)
                            end
                        end
                    end
                end
            end
        end
    end
end

-- ══════════════════════════
-- VISUALS / INTRO / ABILITIES
-- ══════════════════════════
local GLASSES, GLASSES_WELD

local function BuildGlasses()
    if GLASSES then return end
    GLASSES = CreatePart(Character, "Fabric", 0, C3(1,1,1), "Glasses", VT(0,0,0), true)
    CreateMesh("SpecialMesh", GLASSES, "FileMesh", "1577360", "1577349", VT(1,1.3,1))
    GLASSES_WELD = Weld(Head, Head, GLASSES, CF(0,0.1,-0.15), CF())
end

local function BuildScreens()
    for i = 1, 4 do
        local s = CreatePart(Effects, "Neon", 1, BRICK("Cyan").Color, "SCREEN", VT(5,1.6,0), true)
        local w = Weld(RootPart, RootPart, s,
            CF(0,0,0) * ANG(0, RAD(360/6*i), 0) * CF(0,0,3 + i/1.5), CF())
        STATE.SCREENS[i] = s
        STATE.SCREENWELDS[i] = w
        local gui = IT("SurfaceGui"); gui.Parent = s
        local f = CreateFrame(gui, "Boot.exe")
        f.Size = UD2(1,0,1,0); f.Position = UD2(0,0,0,0); f.BackgroundTransparency = 1
        for k = 1, 5 do
            local sub = CreateFrame(f, "Row"..k)
            sub.Size = UD2(1,0,1/5,0); sub.Position = UD2(0,0,1/5*(k-1),0)
            sub.BackgroundTransparency = 1
            local tx = CreateLabel(sub, "[BOOTING UP...]", Enum.FontSize.Size48, "txt")
            tx.TextXAlignment = Enum.TextXAlignment.Left
            STATE.GUISTEXT[#STATE.GUISTEXT + 1] = tx
        end
    end
end

local function Intro()
    STATE.ATTACK = true; STATE.ROOTED = true
    RootJoint.C0 = ROOTC0
    BuildGlasses(); BuildScreens()
    local conn, touchConn
    local finished = false
    local function finishIntro()
        if finished then return end
        local hit, pos = FloorHit(4)
        if not hit then return end
        finished = true
        if conn then conn:Disconnect() end
        if touchConn then touchConn:Disconnect() end
        STATE.ATTACK = false; STATE.ROOTED = false; STATE.PLAYING = true
        local snd = IT("Sound"); snd.SoundId = "rbxassetid://606241996"
        snd.Volume = 5; snd.Parent = Effects; snd:Play()
        Debris:AddItem(snd, 5)
        Debree({ Delay=4, Location=pos, Color=hit.Color, Size=3, Distance=15,
                 Material=hit.Material, Scatter=1, Amount=30 })
        WackyEffect({ EffectType="Wave", Size=VT(0,5,0), Size2=VT(30,5,30),
                      Time=35, CFrame=CF(pos), Color=C3(1,1,1) })
    end
    conn = track(Mouse.KeyDown:Connect(finishIntro))
    if UserInput.TouchEnabled then
        touchConn = track(UserInput.TouchTapInWorld:Connect(function(_, processedByUI)
            if not processedByUI then finishIntro() end
        end))
    end
end

local function Screening(text, finishMove, waitTillFinished)
    local screen = CreatePart(Effects, "Neon", 1, BRICK("Cyan").Color, "SCREEN", VT(3.75,1.2,0), true)
    local w = Weld(RootPart, RootPart, screen,
        CF(0,0,0) * ANG(RAD(-12), RAD(180), 0) * CF(0,0,1.5), CF())
    local gui = IT("SurfaceGui"); gui.Parent = screen
    local f = CreateFrame(gui, "TESTING.exe")
    f.Size = UD2(1,0,1,0); f.Position = UD2(0,0,0,0); f.BackgroundTransparency = 1
    local tx = CreateLabel(f, text, Enum.FontSize.Size48, "txt"); tx.TextScaled = true

    task.spawn(function()
        for _ = 1, 5 do Swait(); screen.Transparency = screen.Transparency - 0.02 end
        local function pose()
            RootJoint.C0 = Clerp(RootJoint.C0, ROOTC0 * CF(-0.04*COS(STATE.SINE/24), 0, 0.05*COS(STATE.SINE/12)) * ANG(0, RAD(-2.5*COS(STATE.SINE/24)), 0), 1/STATE.AnimSpeed)
            Neck.C0 = Clerp(Neck.C0, NECKC0 * ANG(RAD(15 - 7*COS(STATE.SINE/12)),0,0), 1/STATE.AnimSpeed)
            RShoulder.C0 = Clerp(RShoulder.C0, CF(1.3, 0.45 + 0.1*COS(STATE.SINE/12), -0.2) * ANG(RAD(45),0,RAD(-15)) * ANG(0,RAD(15),0) * RS0, 1/STATE.AnimSpeed)
            LShoulder.C0 = Clerp(LShoulder.C0, CF(-1.1, 0.35 + 0.1*COS(STATE.SINE/12), 0.2) * ANG(RAD(-44 - 1.5*COS(STATE.SINE/12)),0,RAD(45)) * ANG(0,RAD(-25),0) * LS0, 1/STATE.AnimSpeed)
            Rhip.C0 = Clerp(Rhip.C0, CF(1, -1 + 0.035*COS(STATE.SINE/24) - 0.05*COS(STATE.SINE/12), 0) * ANG(0,RAD(85),0) * ANG(RAD(-2 - 2.5*COS(STATE.SINE/24)),0,0), 1/STATE.AnimSpeed)
            Lhip.C0 = Clerp(Lhip.C0, CF(-1, -1 - 0.035*COS(STATE.SINE/24) - 0.05*COS(STATE.SINE/12), 0) * ANG(0,RAD(-85),0) * ANG(RAD(-2 + 2.5*COS(STATE.SINE/24)),0,0), 1/STATE.AnimSpeed)
        end
        if waitTillFinished then
            repeat pose(); Swait() until STATE.ATTACK == false
        else
            for _ = 0, 1.7, 0.1/STATE.AnimSpeed do pose(); Swait() end
        end
        w:Destroy(); screen.Anchored = true
        for _ = 1, 5 do Swait(); screen.Transparency = screen.Transparency + 0.02 end
        screen:Destroy()
        if finishMove then STATE.ATTACK = false; STATE.ROOTED = false end
    end)
    return screen, tx
end

local function Fling()
    STATE.ATTACK = true; STATE.ROOTED = false
    Screening(";Fling", true, false)
    task.wait(0.25)
    RShoulder.C0 = RShoulder.C0 * CF(0,-0.12,0)
    local hit, pos = FloorHit(4)
    if hit then
        Debree({ Delay=4, Location=pos, Color=hit.Color, Size=4, Distance=75,
                 Material=hit.Material, Scatter=1, Amount=RAND(75,85) })
    end
    ApplyAoE(RootPart.Position - VT(0,4,0), 75, 5, 12, 550, false)
    WackyEffect({ Time=35, EffectType="Sphere", Size=VT(0,0,0), Size2=VT(150,150,150),
                  Transparency=0.75, CFrame=CF(RootPart.Position),
                  Material="Neon", Color=C3(1,1,1),
                  UseBoomerangMath=true, SizeBoomerang=5 })
end

local MOBILE_ACTION_PENDING = nil

local function TpTo(targetPosition)
    if UserInput.TouchEnabled and not targetPosition then
        MOBILE_ACTION_PENDING = "TpTo"
        Notify("@Code_me", "Tap a surface in the world to teleport.", 5)
        return
    end

    MOBILE_ACTION_PENDING = nil
    local destination = targetPosition or Mouse.Hit.Position
    STATE.ATTACK = true; STATE.ROOTED = true
    local _, txt = Screening("", false, true)
    for _ = 1, 35 do
        Swait()
        txt.Text = string.format("TPTO: [%d.%d.%d]",
            math.ceil(destination.X), math.ceil(destination.Y + 3.15), math.ceil(destination.Z))
    end
    RootPart.CFrame = CF(destination + VT(0,3.15,0)) * ANG(0, RAD(RootPart.Orientation.Y), 0)
    task.wait(0.1)
    STATE.ATTACK = false; STATE.ROOTED = false
end

local function Hurl(targetPosition)
    if UserInput.TouchEnabled and not targetPosition then
        MOBILE_ACTION_PENDING = "Hurl"
        Notify("@Code_me", "Tap a target location for Hurl.", 5)
        return
    end

    MOBILE_ACTION_PENDING = nil
    local aimPosition = targetPosition or Mouse.Hit.Position
    STATE.ATTACK = true; STATE.ROOTED = false
    local screen = CreatePart(Effects, "Neon", 1, BRICK("Cyan").Color, "SCREEN", VT(3.75,1.2,0), true)
    local w = Weld(RootPart, RootPart, screen, CF(0,0,0) * ANG(RAD(-12), RAD(180), 0) * CF(0,0,1.5), CF())
    local gui = IT("SurfaceGui"); gui.Parent = screen
    local f = CreateFrame(gui, "TESTING.exe"); f.Size = UD2(1,0,1,0); f.BackgroundTransparency = 1
    local tx = CreateLabel(f, "[COLLECTING DEBREE]", Enum.FontSize.Size48, "txt")

    local rocks = {}
    local hitFloor, hitPos = FloorHit(4)
    if hitFloor then
        for _ = 1, 12 do
            local spot = CF(RootPart.Position) * ANG(0, RAD(RAND(0,360)), 0) * CF(0,0,RAND(4,15))
            task.spawn(function()
                local b = CreatePart(Effects, hitFloor.Material, 0, hitFloor.Color, "Debree", VT(1,1,1)*(RAND(5,25)/10), true)
                b.CFrame = CF(hitPos - VT(0,5,0)) * ANG(0, RAD(RAND(0,360)), 0)
                local dest = spot * CF(0, RAND(7,12), 0)
                rocks[#rocks + 1] = b
                for _ = 1, 35 do Swait(); b.CFrame = Clerp(b.CFrame, dest, 0.1) end
            end)
        end
    end

    for _ = 0, 1.7, 0.1/STATE.AnimSpeed do
        Swait()
        RShoulder.C0 = Clerp(RShoulder.C0, CF(1.3, 0.75, -0.1) * ANG(RAD(145),0,0) * RS0, 1/STATE.AnimSpeed)
        Neck.C0 = Clerp(Neck.C0, NECKC0 * ANG(RAD(15 - 7*COS(STATE.SINE/12)),0,0), 1/STATE.AnimSpeed)
    end

    if #rocks > 0 then
        tx.Text = "[HURLING DEBREE]"
        local gyro = IT("BodyGyro"); gyro.P = 20000; gyro.D = 200
        gyro.MaxTorque = VT(0,4e6,0); gyro.CFrame = CF(RootPart.Position, aimPosition)
        gyro.Parent = RootPart
        task.spawn(function()
            while STATE.ATTACK do
                gyro.CFrame = CF(RootPart.Position, aimPosition)
                Swait()
            end
            gyro:Destroy()
        end)
        for _, rock in ipairs(rocks) do
            task.wait(0.05)
            task.spawn(function()
                rock.CFrame = CF(rock.Position, aimPosition)
                local kill = false
                for _ = 1, 70 do
                    if kill then break end
                    for _ = 1, 4 do
                        rock.CFrame = rock.CFrame * CF(0,0,-rock.Size.Z/2)
                        local h = RaycastPos(rock.Position, rock.CFrame.LookVector, rock.Size.Z/1.5, {Character})
                        if h then
                            kill = true
                            ApplyAoE(rock.Position, 6*rock.Size.Z, 25, 35, 12, false)
                            local final = CF(rock.Position)
                            for e = 1, 2 do
                                for _ = 1, 4 do
                                    WackyEffect({ Time=50, EffectType="Round Slash", Size=VT(0,0,0),
                                        Size2=(VT(e,0,e)/15)*rock.Size.Z,
                                        Transparency=0.8, CFrame=final,
                                        Material="Neon", Color=C3(1,1,1) })
                                end
                            end
                            Debree({ Delay=0.8, Location=rock.Position, Color=rock.Color,
                                     Size=rock.Size.Z/3, Distance=75,
                                     Material=rock.Material, Scatter=35, Amount=RAND(50,75) })
                            rock.Transparency = 1; Debris:AddItem(rock, 5)
                            break
                        end
                    end
                end
            end)
            task.wait(0.05)
        end
    end

    w:Destroy(); screen.Anchored = true
    for _ = 1, 5 do Swait(); screen.Transparency = screen.Transparency + 0.02 end
    screen:Destroy()
    STATE.ATTACK = false; STATE.ROOTED = false
end

local function Kill(targetPart)
    if UserInput.TouchEnabled and not targetPart then
        MOBILE_ACTION_PENDING = "Kill"
        Notify("@Code_me", "Tap a character to target Kill.", 5)
        return
    end

    MOBILE_ACTION_PENDING = nil
    local target = targetPart or Mouse.Target
    local model = target and (target:FindFirstAncestorOfClass("Model") or (target:IsA("Model") and target))
    if model then
        local hum = model:FindFirstChildOfClass("Humanoid")
        if hum then
            local root = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso")
            if root and hum.Health > 0 then
                local foe = model
                STATE.ATTACK = true; STATE.ROOTED = false
                Screening(";Kill", true, false)
                task.wait(0.25)
                for _, p in ipairs(foe:GetChildren()) do
                    if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
                        WackyEffect({ Time=RAND(10,30), EffectType="Box", Size=p.Size, Size2=p.Size*2,
                            Transparency=1, CFrame=p.CFrame, Color=C3(1,0,0), UseBoomerangMath=true })
                    end
                end
                foe:BreakJoints()
            end
        end
    end
    STATE.ATTACK = false; STATE.ROOTED = false
end

local function UniqueIdle()
    task.spawn(function()
        for _ = 0, 0.4, 0.1/STATE.AnimSpeed do
            Swait()
            if STATE.ATTACK or STATE.ANIM ~= "Idle" then break end
            if GLASSES_WELD then
                GLASSES_WELD.C1 = Clerp(GLASSES_WELD.C1, CF(), 0.25)
            end
            Neck.C0 = Clerp(Neck.C0, NECKC0, 1/STATE.AnimSpeed)
        end
        STATE.LITTLEIDLE = false
    end)
end

-- ══════════════════════════
--  GUI
-- ══════════════════════════
local ATTACKS = {
    { "Switch ScreenBehaviour", "m" },
    { ";Fling", "z", Fling },
    { ";TpTo",  "x", TpTo  },
    { ";Hurl",  "c", Hurl  },
    { ";Kill",  "v", Kill  },
}

local function BuildGUI()
    local touch = UserInput.TouchEnabled
    for i, a in ipairs(ATTACKS) do
        local fr = IT("TextButton")
        fr.Text = ""
        fr.AutoButtonColor = true
        fr.BackgroundColor3 = C3(0,0,0); fr.BackgroundTransparency = 0.8
        fr.BorderSizePixel = 2
        fr.Position = UD2(1-(touch and 0.04 or 0.03), 0, 1-(touch and 0.085 or 0.06)*i, 0)
        fr.Size = UD2(touch and 0.42 or 0.3, 0, touch and 0.075 or 0.05, 0)
        fr.Parent = WeaponGui
        fr.Activated:Connect(function()
            if STATE.ATTACK then return end
            if a[3] then
                a[3]()
            elseif a[2] == "m" then
                STATE.SC = not STATE.SC
            end
        end)
        local lbl = CreateLabel(fr, "["..a[1].."]", Enum.FontSize.Size18, "Skill")
        lbl.TextXAlignment = Enum.TextXAlignment.Right
        local keyText = touch and "[TAP]" or "["..string.upper(a[2]).."]"
        local key = CreateLabel(fr, keyText, Enum.FontSize.Size14, "Key")
        key.TextXAlignment = Enum.TextXAlignment.Left
    end
    local wm = IT("TextLabel")
    wm.BackgroundTransparency = 1
    wm.Text = "@Code_me"
    wm.TextColor3 = C3(1,1,1)
    wm.TextTransparency = 0.3
    wm.FontSize = Enum.FontSize.Size18
    wm.Position = UD2(1-0.15, 0, 0, 4)
    wm.Size = UD2(0.15, 0, 0.03, 0)
    wm.Parent = WeaponGui
end
BuildGUI()

-- ══════════════════════════
-- RIG BINDERS
-- ══════════════════════════
local function BindR6(ch)
    Torso      = ch:WaitForChild("Torso")
    Head       = ch:WaitForChild("Head")
    RightArm   = ch:WaitForChild("Right Arm")
    LeftArm    = ch:WaitForChild("Left Arm")
    RightLeg   = ch:WaitForChild("Right Leg")
    LeftLeg    = ch:WaitForChild("Left Leg")

    RootJoint  = RootPart:WaitForChild("RootJoint")
    Neck       = Torso:WaitForChild("Neck")
    RShoulder  = Torso:WaitForChild("Right Shoulder")
    LShoulder  = Torso:WaitForChild("Left Shoulder")
    Rhip       = Torso:WaitForChild("Right Hip")
    Lhip       = Torso:WaitForChild("Left Hip")
end

local function BindR15(ch)
    local Upper = ch:WaitForChild("UpperTorso")
    local Lower = ch:WaitForChild("LowerTorso")

    Torso      = Upper
    Head       = ch:WaitForChild("Head")
    RightArm   = ch:WaitForChild("RightUpperArm")
    LeftArm    = ch:WaitForChild("LeftUpperArm")
    RightLeg   = ch:WaitForChild("RightUpperLeg")
    LeftLeg    = ch:WaitForChild("LeftUpperLeg")

    local T = CONFIG.R15AxisFix and CONFIG.R15AxisTune or {
        Root = CF(), Neck = CF(), RightSh = CF(), LeftSh = CF(),
        RightHip = CF(), LeftHip = CF(),
    }

    RootJoint  = WrapJoint(Lower:WaitForChild("Root"),          R6REST.Root[1], R6REST.Root[2], T.Root)
    Neck       = WrapJoint(Upper:WaitForChild("Neck"),          R6REST.Neck[1], R6REST.Neck[2], T.Neck)
    RShoulder  = WrapJoint(Upper:WaitForChild("RightShoulder"), R6REST.RSh[1],  R6REST.RSh[2],  T.RightSh)
    LShoulder  = WrapJoint(Upper:WaitForChild("LeftShoulder"),  R6REST.LSh[1],  R6REST.LSh[2],  T.LeftSh)
    Rhip       = WrapJoint(Lower:WaitForChild("RightHip"),      R6REST.RHip[1], R6REST.RHip[2], T.RightHip)
    Lhip       = WrapJoint(Lower:WaitForChild("LeftHip"),       R6REST.LHip[1], R6REST.LHip[2], T.LeftHip)
end

-- ══════════════════════════
--  MAIN CHARACTER BINDER
-- ══════════════════════════
local mainConn, lastHealth, lastFace
local floorPoll = 0
local currentFloorHit = nil
local lastScreenMove = 0
local R15_WARNED = false

local function SetupCharacter(ch)
    clearConns()
    if mainConn then mainConn:Disconnect(); mainConn = nil end
    MOBILE_ACTION_PENDING = nil

    Character = ch
    Humanoid  = ch:WaitForChild("Humanoid")
    RootPart  = ch:WaitForChild("HumanoidRootPart")
    if Player.Character ~= ch or not ch.Parent then return end
    IS_R15    = IsR15(ch)

    if IS_R15 then
        BindR15(ch)
        if not R15_WARNED then
            R15_WARNED = true
            Notify("@Code_me | R6 Notice",
                "R15 detected — running via the R15 shim. Poses are approximate; switch to R6 for 100% fidelity.",
                12)
        end
    else
        BindR6(ch)
    end
    if Player.Character ~= ch or not ch.Parent then return end

    Effects = IT("Folder"); Effects.Name = "Effects"; Effects.Parent = ch

    -- reset per-character state
    STATE.GUISTEXT, STATE.SCREENS, STATE.SCREENWELDS = {}, {}, {}
    STATE.SINE = 0; STATE.ANIM = "Idle"
    STATE.ATTACK = false; STATE.ROOTED = false; STATE.INTRO = false
    STATE.LITTLEIDLE = false; STATE.MOVINGSCREENS = false
    GLASSES, GLASSES_WELD = nil, nil

    -- soundtrack on the fresh root
    if Soundtrack then Soundtrack:Destroy() end
    Soundtrack = IT("Sound"); Soundtrack.Name = "Soundtrack"
    Soundtrack.SoundId = SONGID
    Soundtrack.Volume = 2
    Soundtrack.Looped = true
    Soundtrack.Parent = RootPart

    -- keybinds
    track(Mouse.KeyDown:Connect(function(k)
        local key = k:lower()
        if key == "m" then STATE.SC = not STATE.SC; return end
        if STATE.ATTACK then return end
        for _, a in ipairs(ATTACKS) do
            if a[2] == key and a[3] then a[3](); return end
        end
    end))

    if UserInput.TouchEnabled then
        track(UserInput.TouchTapInWorld:Connect(function(position, processedByUI)
            if processedByUI or not MOBILE_ACTION_PENDING or not Character then return end
            local camera = Workspace.CurrentCamera
            if not camera then return end
            local ray = camera:ViewportPointToRay(position.X, position.Y)
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances = { Character }
            local result = Workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
            if not result then
                Notify("@Code_me", "No target surface found. Tap another location.", 3)
                return
            end

            local action = MOBILE_ACTION_PENDING
            MOBILE_ACTION_PENDING = nil
            if action == "TpTo" then
                TpTo(result.Position)
            elseif action == "Hurl" then
                Hurl(result.Position)
            elseif action == "Kill" then
                Kill(result.Instance)
            end
        end))
    end

    track(UserInput.InputBegan:Connect(function(input, gp)
        if gp then return end
        if input.KeyCode == Enum.KeyCode.Space then
            task.delay(1.5, function()
                if Soundtrack and Soundtrack.Parent then Soundtrack:Play() end
            end)
        end
    end))

    -- prime first-frame state
    currentFloorHit = FloorHit(4)
    floorPoll   = 0
    lastHealth  = nil
    lastFace    = nil
    local frameAcc = 0

    if mainConn then mainConn:Disconnect() end
    mainConn = RunService.Heartbeat:Connect(function(dt)
        if not ch.Parent then return end
        frameAcc = frameAcc + dt
        if frameAcc < STATE.Frame then return end
        frameAcc = frameAcc % STATE.Frame

        STATE.SINE = STATE.SINE + CHANGE
        local v = RootPart.Velocity
        local torsoVel = (v * VT(1,0,1)).Magnitude
        local vertVel  = v.Y

        floorPoll = (floorPoll + 1) % 4
        if floorPoll == 0 then currentFloorHit = FloorHit(4) end

        local wsv = 8 / (Humanoid.WalkSpeed / 16)

        -- C1
        if STATE.ANIM == "Walk" and torsoVel > 1 then
            RootJoint.C1 = Clerp(RootJoint.C1, ROOTC0 * CF(0,0,0.1*COS(STATE.SINE/(wsv/2))), 2*(Humanoid.WalkSpeed/16)/STATE.AnimSpeed)
            Neck.C1      = Clerp(Neck.C1, CF(0,-0.5,0) * ANG(RAD(-90),0,RAD(180)) * ANG(0,0,-Head.RotVelocity.Y/30), 0.2*(Humanoid.WalkSpeed/16)/STATE.AnimSpeed)
            Rhip.C1      = Clerp(Rhip.C1, CF(0.5, 0.875 - 0.125*SIN(STATE.SINE/wsv) - 0.15*COS(STATE.SINE/wsv*2), 0.25*SIN(STATE.SINE/wsv)) * ANG(0,RAD(90),0) * ANG(0,0,RAD(10+50*COS(STATE.SINE/wsv))), 0.6/STATE.AnimSpeed)
            Lhip.C1      = Clerp(Lhip.C1, CF(-0.5, 0.875 + 0.125*SIN(STATE.SINE/wsv) - 0.15*COS(STATE.SINE/wsv*2), -0.25*SIN(STATE.SINE/wsv)) * ANG(0,RAD(-90),0) * ANG(0,0,RAD(-10+50*COS(STATE.SINE/wsv))), 0.6/STATE.AnimSpeed)
        else
            RootJoint.C1 = Clerp(RootJoint.C1, ROOTC0, 0.2/STATE.AnimSpeed)
            Neck.C1      = Clerp(Neck.C1, CF(0,-0.5,0) * ANG(RAD(-90),0,RAD(180)), 0.2/STATE.AnimSpeed)
            Rhip.C1      = Clerp(Rhip.C1, CF(0.5,1,0) * ANG(0,RAD(90),0), 0.7/STATE.AnimSpeed)
            Lhip.C1      = Clerp(Lhip.C1, CF(-0.5,1,0) * ANG(0,RAD(-90),0), 0.7/STATE.AnimSpeed)
        end

        -- state machine 
        if vertVel > 1 and currentFloorHit == nil then
            STATE.ANIM = "Jump"
            if not STATE.ATTACK then
                RootJoint.C0 = Clerp(RootJoint.C0, ROOTC0 * ANG(RAD(-5),0,0), 1/STATE.AnimSpeed)
                Neck.C0      = Clerp(Neck.C0, NECKC0 * ANG(RAD(-25),0,0), 1/STATE.AnimSpeed)
            end
        elseif vertVel < -1 and currentFloorHit == nil then
            STATE.ANIM = "Fall"
            if not STATE.ATTACK then
                RootJoint.C0 = Clerp(RootJoint.C0, ROOTC0 * ANG(RAD(15),0,0), 1/STATE.AnimSpeed)
                Neck.C0      = Clerp(Neck.C0, NECKC0 * ANG(RAD(15),0,0), 1/STATE.AnimSpeed)
            end
        elseif torsoVel < 1 and currentFloorHit ~= nil then
            STATE.ANIM = "Idle"
            if not STATE.ATTACK then
                if RAND(1,650) == 1 and not STATE.LITTLEIDLE then
                    STATE.LITTLEIDLE = true
                    UniqueIdle()
                elseif not STATE.LITTLEIDLE then
                    RootJoint.C0 = Clerp(RootJoint.C0, ROOTC0 * CF(-0.04*COS(STATE.SINE/24), 0, 0.05*COS(STATE.SINE/12)) * ANG(0, RAD(-2.5*COS(STATE.SINE/24)), 0), 1/STATE.AnimSpeed)
                    Neck.C0      = Clerp(Neck.C0, NECKC0 * ANG(RAD(3 - 7*COS(STATE.SINE/12)),0,0), 1/STATE.AnimSpeed)
                    RShoulder.C0 = Clerp(RShoulder.C0, CF(1.1, 0.35 + 0.1*COS(STATE.SINE/12), 0.2) * ANG(RAD(-45 - 1.5*COS(STATE.SINE/12)),0,RAD(-45)) * ANG(0,RAD(25),0) * RS0, 1/STATE.AnimSpeed)
                    LShoulder.C0 = Clerp(LShoulder.C0, CF(-1.1, 0.35 + 0.1*COS(STATE.SINE/12), 0.2) * ANG(RAD(-44 - 1.5*COS(STATE.SINE/12)),0,RAD(45)) * ANG(0,RAD(-25),0) * LS0, 1/STATE.AnimSpeed)
                    Rhip.C0      = Clerp(Rhip.C0, CF(1, -1 + 0.035*COS(STATE.SINE/24) - 0.05*COS(STATE.SINE/12), 0) * ANG(0,RAD(85),0) * ANG(RAD(-2 - 2.5*COS(STATE.SINE/24)),0,0), 1/STATE.AnimSpeed)
                    Lhip.C0      = Clerp(Lhip.C0, CF(-1, -1 - 0.035*COS(STATE.SINE/24) - 0.05*COS(STATE.SINE/12), 0) * ANG(0,RAD(-85),0) * ANG(RAD(-2 + 2.5*COS(STATE.SINE/24)),0,0), 1/STATE.AnimSpeed)
                end
            end
        elseif torsoVel > 1 and currentFloorHit ~= nil then
            STATE.ANIM = "Walk"
            if not STATE.ATTACK then
                RootJoint.C0 = Clerp(RootJoint.C0, ROOTC0 * CF(0,0,-0.05) * ANG(RAD(5),0,RAD(-7*COS(STATE.SINE/wsv))), 1/STATE.AnimSpeed)
                Neck.C0      = Clerp(Neck.C0, NECKC0 * ANG(RAD(5 - 1*SIN(STATE.SINE/(wsv/2))),0,RAD(7*COS(STATE.SINE/wsv))), 1/STATE.AnimSpeed)
            end
        end

        -- change-detected properties
        local wantSpeed = STATE.ROOTED and 0 or STATE.Speed
        if Humanoid.WalkSpeed ~= wantSpeed then Humanoid.WalkSpeed = wantSpeed end

        if STATE.ROOTED and Humanoid.JumpPower ~= 0 then
            Humanoid.JumpPower = 0
            Humanoid.Jump = false
        elseif not STATE.ROOTED and Humanoid.JumpPower ~= 50 then
            Humanoid.JumpPower = 50
        end

        if lastHealth ~= 1000 then
            Humanoid.MaxHealth = 1000
            Humanoid.Health    = 1000
            Humanoid.Name      = "ADMIN"
            lastHealth = 1000
        end
        if Head:FindFirstChild("face") and lastFace ~= "rbxassetid://62682458" then
            Head.face.Texture = "rbxassetid://62682458"
            lastFace = "rbxassetid://62682458"
        end

        -- one-time intro
        if not STATE.INTRO and not STATE.ATTACK then
            STATE.INTRO = true
            task.spawn(Intro)
        end

        -- screens: flicker + behaviour
        for i = 1, #STATE.SCREENS do
            STATE.SCREENS[i].Transparency = RAND(90,99)/100
        end
        if #STATE.SCREENWELDS > 0 and not STATE.SC then
            for i, w in ipairs(STATE.SCREENWELDS) do
                local x = (i == 1 and -1) or (i == 2 and -1) or (i == 3 and 1) or 1
                local ang = ((i == 1 and -40) or (i == 2 and 40) or (i == 3 and -38) or 38) + 180
                w.C0 = Clerp(w.C0, CF(0, x + 0.05*COS(STATE.SINE/12), 0) * ANG(0, RAD(ang), 0) * CF(0,0,3.4), 0.1)
            end
        elseif #STATE.SCREENWELDS > 0 and STATE.SC and (tick() - lastScreenMove) >= 3 then
            lastScreenMove = tick()
            for i, w in ipairs(STATE.SCREENWELDS) do
                task.spawn(function()
                    local m1 = RAND(-25,25)/10 + 1
                    local m2 = RAND(-45,45)
                    for _ = 1, 55 do
                        Swait()
                        w.C0 = Clerp(w.C0, CF(0, m1, 0) * ANG(0, RAD(m2+180), 0) * CF(0,0,3 + i/1.5), 0.1)
                    end
                end)
            end
        end

        -- HUD text
        for i = 1, #STATE.GUISTEXT do
            local tx = STATE.GUISTEXT[i]
            if i == 1 then tx.Text = "SERVER STATS;"
            elseif i == 2 then
                local s = FLOOR(Workspace.DistributedGameTime)
                tx.Text = string.format("SERVER TIME [%d:%02d:%02d]", FLOOR(s/3600), FLOOR(s/60)%60, s%60)
            elseif i == 3 then tx.Text = "WORKSPACE GRAVITY ["..Workspace.Gravity.."]"
            elseif i == 4 then tx.Text = "SERVER JOBID ["..game.JobId.."]"
            elseif i == 5 then
                tx.Text = "SERVER VERSION ["..game.PlaceVersion.."]"
            elseif i <= 15 then
                if RAND(1,125) == 1 then
                    local objects = Workspace:GetChildren()
                    objects[#objects + 1] = game:GetService("Lighting")
                    local observed = objects[RAND(1,#objects)]
                    local found
                    local monitored = {"BlurEffect","BloomEffect","Fire","ParticleEmitter","Smoke"}
                    for _, className in ipairs(monitored) do
                        found = observed:FindFirstChildOfClass(className)
                        if found then break end
                    end
                    if found then
                        tx.Text = "!FOUND CONTENT IN ["..observed.Name.."]; TYPE ["..found.ClassName.."]"
                        tx.TextColor3 = C3(1,0,0)
                    else
                        tx.Text = ">>MONITORING; ["..observed.Name.."]..."
                        tx.TextColor3 = C3(1,1,1)
                    end
                end
            else
                local monitoredPlayer = Players:GetPlayers()[i - 15]
                tx.Text = monitoredPlayer and ">>MONITORING USER; ["..monitoredPlayer.Name.."]..." or ""
                tx.TextColor3 = C3(1,1,1)
            end
        end
    end)

    track(ch.AncestryChanged:Connect(function(_, p)
        if not p then
            clearConns()
            if mainConn then mainConn:Disconnect(); mainConn = nil end
        end
    end))
end

-- ═════════════════════════════
-- drivers
-- ═════════════════════════════
local function bind(ch)
    task.spawn(function()
        if Player.Character == ch and ch.Parent then SetupCharacter(ch) end
    end)
end

if Player.Character then bind(Player.Character) end
trackLifetime(Player.CharacterAdded:Connect(bind))

trackLifetime(Player.AncestryChanged:Connect(function(_, p)
    if not p then
        clearConns()
        for i = #LIFETIME_CONNS, 1, -1 do
            pcall(function() LIFETIME_CONNS[i]:Disconnect() end)
            LIFETIME_CONNS[i] = nil
        end
    end
end))

--/========================================\--
--||        S E R V E R   A D M I N       ||--
--\========================================/--
