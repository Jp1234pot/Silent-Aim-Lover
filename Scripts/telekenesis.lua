--[[ =====================================================
     Telekinesis Swarm + Fly (Supported both Pc & Mobile)
     ===================================================== ]]

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInput  = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Workspace  = workspace
local PhysicsService = game:GetService("PhysicsService")
local RAND = math.random

local player    = Players.LocalPlayer
local TouchMode = UserInput.TouchEnabled and not UserInput.KeyboardEnabled
local GUI_INSET = GuiService:GetGuiInset()

-- ══════════════════════════════════════════════════════════════════
-- deividcomsono/Obsidian
-- ══════════════════════════════════════════════════════════════════
local repo = "https://raw.githubusercontent.com/deividcomsono/Obsidian/main/"
local Library, ThemeManager, SaveManager
do
    local ok
    ok, Library = pcall(function() return loadstring(game:HttpGet(repo .. "Library.lua"))() end)
    if not ok or type(Library) ~= "table" or type(Library.CreateWindow) ~= "function" then
        warn("[Telekinesis] Obsidian failed to load; aborting.")
        return
    end
    if ok then
        local okT, T = pcall(function() return loadstring(game:HttpGet(repo .. "addons/ThemeManager.lua"))() end)
        local okS, S = pcall(function() return loadstring(game:HttpGet(repo .. "addons/SaveManager.lua"))() end)
        if okT then ThemeManager = T end
        if okS then SaveManager  = S end
    end
end

-- ══════════════════════════════════════════════════════════════════
-- configuration
-- ══════════════════════════════════════════════════════════════════
local CFG = {
    PickDist       = 600,
    HoldDist       = 14,  MinHold = 5,  MaxHold = 150,
    GatherRadius   = 18,  MaxParts = 30,
    Radius         = 9,   LockRadius = 5,
    SpinSpeed      = 2.5,
    Responsiveness = 40,
    Power          = 1e5,
    ThrowPower     = 140,
    Density        = 90,
    FlySpeed       = 65,  FlyBoost = 2.2,
    OwnerPoll      = 0.4,
    PushRadius     = 60,  PushPower = 140,
    Jitter         = 0.35,   
    SpinJitter     = 0.45,   
    WalkFriction   = 0.9,
}

local Toggles = { grabAnchored = false, antiFling = true, noclip = false, solid = false }
local formation   = "Ring"
local formationT  = 0
local spin        = 0
local spinLheld, spinRheld = false, false
local dist        = CFG.HoldDist
local holding     = {}
local connections = {}
local touchGui    = nil
local unloaded    = false
local function track(conn)
    connections[#connections + 1] = conn
    return conn
end
local lockTarget  = nil
local flying      = false
local flyAtt, flyVel
local flyUpUntil  = 0
local flyDown     = false
local pollAcc     = 0
local touchAim    = nil
local pinnedCenter = nil

local SWARM_GROUP = "@Code_me_swarm"
local groupOK = false
do
    local ok = pcall(function()
        if PhysicsService:FindFirstChild(SWARM_GROUP) then return true end
        PhysicsService:CreateCollisionGroup(SWARM_GROUP)
        PhysicsService:CollisionGroupSetCollidable(SWARM_GROUP, SWARM_GROUP, false)
        return true
    end)
    groupOK = ok
end

-- ══════════════════════════════════════════════════════════════════
-- helps
-- ══════════════════════════════════════════════════════════════════
local function notify(text, dur)
    if Library and Library.Notify then pcall(function() Library:Notify(text, dur or 4) end) end
end

local function excludeMe()
    local c = player.Character
    if c and c:IsA("Model") then return { c } end
    return {}
end

local function aimRay()
    local cam = Workspace.CurrentCamera
    if not cam then return nil end
    local x, y
    if TouchMode and touchAim then
        x, y = touchAim.X, touchAim.Y
    else
        local p = UserInput:GetMouseLocation()
        x, y = p.X, p.Y
    end
    return cam:ViewportPointToRay(x - GUI_INSET.X, y - GUI_INSET.Y)
end

local function ownerOf(part)
    if not part or not part.Parent then return nil end
    local ok, o = pcall(function() return part:GetNetworkOwner() end)
    return ok and o or nil
end

local function claimOwner(part)
    if not part or not part.Parent then return false end
    if ownerOf(part) == player then return true end
    pcall(function()
        if part.CanSetNetworkOwnership and part:CanSetNetworkOwnership() then
            part:SetNetworkOwner(player)
        end
    end)
    return ownerOf(part) == player
end

local function pickSeed()
    local ray = aimRay()
    if not ray then return nil end
    local filters = excludeMe()
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    rp.FilterDescendantsInstances = filters
    local hit = Workspace:Raycast(ray.Origin, ray.Direction * CFG.PickDist, rp)
    if hit and hit.Instance and hit.Instance:IsA("BasePart") then return hit.Instance end
    return nil
end

-- ══════════════════════════════════════════════════════════════════
-- FORMATIONS
-- ══════════════════════════════════════════════════════════════════
local TWO_PI = math.pi * 2

local function offRing(i, n, r, t)
    local a = (i / n) * TWO_PI + t * 0.35
    return Vector3.new(math.cos(a) * r, math.sin(a) * r, 0)
end

local function offHeart(i, n, r, t)
    local a = (i / n) * TWO_PI
    local x = 16 * math.sin(a) ^ 3
    local y = 13 * math.cos(a) - 5 * math.cos(2*a) - 2 * math.cos(3*a) - math.cos(4*a)
    local nx = (x / 16) * r
    local ny = ((y + 2.5) / 14) * r
    local rr = t * 0.35                        
    local c, s = math.cos(rr), math.sin(rr)
    return Vector3.new(nx * c - ny * s, nx * s + ny * c, 0)
end

local function offGalaxy(i, n, r, t)
    local arms = 3
    local arm  = i % arms
    local per  = math.max(1, math.ceil(n / arms))
    local k    = (math.floor(i / arms) + 1) / per
    local a    = arm * (TWO_PI / arms) + k * 4.2 + t * 0.6
    local rr   = r * (0.18 + k) * 1.15
    local y    = (k - 0.5) * r * 0.35 + math.sin(t * 0.9 + i) * r * 0.05
    return Vector3.new(math.cos(a) * rr, y, math.sin(a) * rr)
end

local function offHelix(i, n, r, t)
    local a = (i / n) * TWO_PI * 3 + t * 0.8
    local y = ((i / n) - 0.5) * r * 2.4
    return Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
end

local PHI = math.pi * (3 - math.sqrt(5))
local function offSphere(i, n, r, t)
    local y   = 1 - (i / n) * 2
    local rad = math.sqrt(math.max(0, 1 - y * y))
    local th  = PHI * i + t * 0.5
    return Vector3.new(math.cos(th) * rad * r, y * r, math.sin(th) * rad * r)
end

local function offWall(i, n, r, t)
    local cols = math.max(1, math.ceil(math.sqrt(n)))
    local rows = math.max(1, math.ceil(n / cols))
    local c = (i - 1) % cols
    local w = math.floor((i - 1) / cols)
    local x = (c / math.max(1, cols - 1) - 0.5) * r * 2
    local y = (w / math.max(1, rows - 1) - 0.5) * r * 2
    return Vector3.new(x, y, 0)
end

local function offPlatform(i, n, r, t)
    local a  = i * 2.399963 + t * 0.15      
    local k  = math.sqrt((i - 0.5) / n)
    local rr = k * r
    return Vector3.new(math.cos(a) * rr, 0, math.sin(a) * rr)
end

local FORM = {
    Ring     = { fn = offRing,     world = false },
    Heart    = { fn = offHeart,    world = false },
    Galaxy   = { fn = offGalaxy,   world = true  },
    Helix    = { fn = offHelix,    world = true  },
    Sphere   = { fn = offSphere,   world = true  },
    Wall     = { fn = offWall,     world = false },
    Platform = { fn = offPlatform, world = true  },
}

-- ══════════════════════════════════════════════════════════════════
-- GRAB / RELEASE
-- ══════════════════════════════════════════════════════════════════
local function releaseAll(throw)
    local list = holding
    holding = {}
    local ray = throw and aimRay() or nil      
    for i = 1, #list do
        local e = list[i]
        local p = e.part
        if e.ap then pcall(function() e.ap:Destroy() end) end
        if e.ao then pcall(function() e.ao:Destroy() end) end
        if e.box then pcall(function() e.box:Destroy() end) end
        if e.att then pcall(function() e.att:Destroy() end) end
        
        if p and p.Parent then
            if ray and not (e.original and e.original.Anchored) then
                pcall(function()
                    p.AssemblyLinearVelocity = ray.Direction * CFG.ThrowPower
                end)
            end
            if e.original then
                pcall(function()
                    p.CanCollide = e.original.CanCollide
                    p.CustomPhysicalProperties = e.original.CustomPhysicalProperties
                    if e.original.CollisionGroup then p.CollisionGroup = e.original.CollisionGroup end
                    p.Anchored = e.original.Anchored
                end)
            end
        end
    end
end

local function grabSwarm()
    local seed = pickSeed()
    if not seed or not seed.Parent then notify("Nothing to grab") return end

    if seed.Anchored and not Toggles.grabAnchored then
        notify("Anchored — enable 'Grab anchored' to take it", 3)
        return
    end

    local parts = { seed }
    local filters = excludeMe()
    local op = OverlapParams.new()
    op.FilterType = Enum.RaycastFilterType.Exclude
    op.FilterDescendantsInstances = filters
    op.MaxParts = CFG.MaxParts * 3

    local ok, hits = pcall(function()
        return Workspace:GetPartBoundsInRadius(seed.Position, CFG.GatherRadius, op)
    end)

    if ok and hits then
        for _, p in ipairs(hits) do
            if #parts >= CFG.MaxParts then break end
            if p ~= seed and p:IsA("BasePart")
            and (not p.Anchored or Toggles.grabAnchored) then
                parts[#parts + 1] = p
            end
        end
    end

    for i = 1, #parts do
        local p = parts[i]
        local original = {
            Anchored = p.Anchored,
            CanCollide = p.CanCollide,
            CollisionGroup = p.CollisionGroup,
            CustomPhysicalProperties = p.CustomPhysicalProperties,
        }
        if p.Anchored then p.Anchored = false end
        claimOwner(p)

        if Toggles.antiFling then
            pcall(function()
                p.CustomPhysicalProperties = PhysicalProperties.new(CFG.Density, 0.3, 0.5, 3, 1)
            end)
        end

        local att = Instance.new("Attachment")
        att.Name = "@Code_me_tk"
        att.Parent = p

        local f    = math.clamp(p:GetMass() * CFG.Power, 1e4, 1e9)
        local fVec = Vector3.new(f, f, f)

        local ap = Instance.new("AlignPosition")
        ap.Mode = Enum.PositionAlignmentMode.OneAttachment
        ap.Attachment0 = att
        ap.Position = p.Position
        ap.MaxForce = fVec
        ap.Responsiveness = CFG.Responsiveness
        ap.Parent = p

        local ao = Instance.new("AlignOrientation")
        ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
        ao.Attachment0 = att
        ao.CFrame = p.CFrame
        ao.MaxTorque = fVec
        ao.Responsiveness = CFG.Responsiveness
        ao.Parent = p

        local box = Instance.new("SelectionBox")
        box.Adornee = p
        box.LineThickness = 0.06
        box.Color3 = Color3.fromRGB(120, 200, 255)
        box.Parent = p

        holding[i] = {
            part = p, att = att, ap = ap, ao = ao, box = box, original = original,
            off = Vector3.new(0, 0, 0), ori = p.CFrame,
            phase = i * 2.1 + (i * i) % 7,
            sx = RAND(-50, 50) / 100,
            sy = RAND(-50, 50) / 100,
            sz = RAND(-50, 50) / 100,
        }

        if groupOK and p then pcall(function() p.CollisionGroup = SWARM_GROUP end) end
    end
    notify(("Grabbed %d parts — [%s]"):format(#holding, formation))
end

local function toggleGrab()
    if #holding > 0 then releaseAll(true); lockTarget = nil
    else grabSwarm() end
end

local function setFormation(name)
    formation = name
    notify("Formation: " .. name, 2)
end

-- ══════════════════════════════════════════════════════════════════
-- lock-on
-- ══════════════════════════════════════════════════════════════════
local function lockOnAim()
    local ray = aimRay()
    if not ray then return end
    local filters = excludeMe()
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    rp.FilterDescendantsInstances = filters
    local hit = Workspace:Raycast(ray.Origin, ray.Direction * CFG.PickDist, rp)
    local model = hit and hit.Instance and hit.Instance:FindFirstAncestorOfClass("Model")
    local hum   = model and model:FindFirstChildOfClass("Humanoid")
    if not model or not hum then notify("No humanoid under aim") return end

    lockTarget = model
    local root = model:FindFirstChild("HumanoidRootPart") or hit.Instance
    if root then claimOwner(root) end
    notify("Locked onto " .. model.Name, 3)
end

local function clearLock() 
    lockTarget = nil 
    notify("Lock cleared", 2) 
end

-- ══════════════════════════════════════════════════════════════════
-- Fly Logic
-- ══════════════════════════════════════════════════════════════════
local function setFly(on)
    local char = player.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    
    if not root then 
        setFly(false) 
        return 
    end

    if not on then
        flying = false
        if flyVel then pcall(function() flyVel:Destroy() end) flyVel = nil end
        if flyAtt then pcall(function() flyAtt:Destroy() end) flyAtt = nil end
        flyDown = false
        return
    end

    flying = true
    if not flyAtt then 
        flyAtt = Instance.new("Attachment") 
        flyAtt.Name = "@Code_me_fly"
    end
    flyAtt.Parent = root

    if not flyVel then 
        flyVel = Instance.new("LinearVelocity")
    end
    flyVel.Attachment0 = flyAtt
    flyVel.RelativeTo = Enum.ActuatorRelativeTo.World
    flyVel.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
    flyVel.VectorVelocity = Vector3.zero
    flyVel.MaxForce = 1e6
    flyVel.Parent = root

    notify(TouchMode and "Fly ON — thumbstick + jump (▲), ▼ to sink"
                  or  "Fly ON — WASD / Space / Ctrl / Shift", 3)
end

track(UserInput.JumpRequest:Connect(function()
    if flying then flyUpUntil = os.clock() + 0.12 end
end))

local noclipOriginal = {}

local function restoreNoclip()
    for part, canCollide in pairs(noclipOriginal) do
        if part and part.Parent then
            pcall(function() part.CanCollide = canCollide end)
        end
    end
    table.clear(noclipOriginal)
end

local function setNoclip(on)
    Toggles.noclip = on
    if not on then
        restoreNoclip()
        return
    end
    local char = player.Character
    if not char then return end
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") then
            if noclipOriginal[d] == nil then noclipOriginal[d] = d.CanCollide end
            d.CanCollide = false
        end
    end
end

local function reapplyNoclip()
    if Toggles.noclip then
        restoreNoclip()
        task.defer(function()
            if Toggles.noclip then setNoclip(true) end
        end)
    end
end

local function setSolid(on)
    Toggles.solid = on
    local newRes = on and 60 or 40 -- Higher responsiveness = rigid
    for i = 1, #holding do
        local e = holding[i]
        local p = e.part
        if p and p.Parent then
            p.CanCollide = on
            if on then
                e.ap.Responsiveness = newRes
                e.ap.MaxForce = e.ap.MaxForce * Vector3.new(3, 3, 3)
            else
                e.ap.Responsiveness = CFG.Responsiveness
            end
            
            if groupOK and on then
                pcall(function() p.CollisionGroup = SWARM_GROUP end)
            end
            pcall(function()
                p.CustomPhysicalProperties = PhysicalProperties.new(CFG.Density, on and CFG.WalkFriction or 0.3, 0.5, 3, 1)
            end)
        end
    end
    notify(on and "SOLID — can walk on them"
              or  "SOLID off — back to swarm", 3)
end

local function pinCenter()
    if pinnedCenter then
        pinnedCenter = nil
        notify("Center unpinned", 2)
        return
    end
    local ray = aimRay()
    if not ray then return end
    pinnedCenter = ray.Origin + ray.Direction * dist
    notify("Center pinned — the swarm stays put; step on it", 3)
end

local function forcePush()
    local cam = Workspace.CurrentCamera
    if not cam then return end
    local origin = cam.CFrame.Position

    local filters = excludeMe()
    local op = OverlapParams.new()
    op.FilterType = Enum.RaycastFilterType.Exclude
    op.FilterDescendantsInstances = filters
    op.MaxParts = 400

    local ok, hits = pcall(function()
        return Workspace:GetPartBoundsInRadius(origin, CFG.PushRadius, op)
    end)
    if not ok or not hits then return end

    local moved = 0
    for _, p in ipairs(hits) do
        if not p.Anchored and p:IsA("BasePart") then
            local dir = p.Position - origin
            if dir.Magnitude > 0.01 then
                pcall(function() p.AssemblyLinearVelocity = dir.Unit * CFG.PushPower end)
                moved = moved + 1
            end
        end
    end
    notify(("Pushed %d parts"):format(moved), 2)
end

-- ══════════════════════════════════════════════════════════════════
-- MAIN LOOP
-- ══════════════════════════════════════════════════════════════════
track(RunService.RenderStepped:Connect(function(dt)
    local cam = Workspace.CurrentCamera
    if not cam then return end
    local camCF = cam.CFrame

    if TouchMode then
        local loc = UserInput:GetMouseLocation()
        if loc.X > 0 or loc.Y > 0 then touchAim = { X = loc.X, Y = loc.Y } end
    end

    -- ── swarm ──────────────────────────────────────────────────
    local n = #holding
    if n > 0 then
        local center
        if lockTarget and lockTarget.Parent then
            local root = lockTarget:FindFirstChild("HumanoidRootPart")
                      or lockTarget:FindFirstChild("Torso")
                      or lockTarget:FindFirstChild("UpperTorso")
            if root then center = root.Position end
        end
        if not center then
            local ray = aimRay()
            if ray then center = ray.Origin + ray.Direction * dist end
        end

        -- Spin inputs
        if not TouchMode then
            if UserInput:IsKeyDown(Enum.KeyCode.Q) then spin = spin + dt * CFG.SpinSpeed end
            if UserInput:IsKeyDown(Enum.KeyCode.E) then spin = spin - dt * CFG.SpinSpeed end
        end
        if spinLheld then spin = spin - dt * CFG.SpinSpeed end
        if spinRheld then spin = spin + dt * CFG.SpinSpeed end

        formationT = formationT + dt
        local F = FORM[formation] or FORM.Ring
        local r = (lockTarget and CFG.LockRadius or CFG.Radius)
        local t = formationT + spin
        local lerp = math.min(1, dt * 8)

        if pinnedCenter then center = pinnedCenter end
               
        if center then
            local alive = 0
            local currentList = {}
            for i = 1, n do
                local e = holding[i]
                if not e then continue end
                local p = e.part
                if not p or not p.Parent then
                    pcall(function() 
                        if e.ap then e.ap:Destroy() end 
                        if e.ao then e.ao:Destroy() end 
                        if e.box then e.box:Destroy() end 
                        if e.att then e.att:Destroy() end 
                    end)
                else
                    alive = alive + 1
                    table.insert(currentList, e)
                    
                    local target = F.fn(alive, n, r, t)

                    if CFG.Jitter > 0 then
                        local j, ph = CFG.Jitter, e.phase
                        target = target + Vector3.new(
                            math.sin(t * 2.3 + ph)       * j,
                            math.sin(t * 3.1 + ph * 1.7) * j,
                            math.sin(t * 1.7 + ph * 0.6) * j)
                    end

                    e.off = e.off:Lerp(target, lerp)
                    local offWorld = F.world and e.off or (camCF * e.off)
                    e.ap.Position = center + offWorld

                    if Toggles.solid then
                        e.ao.CFrame = e.ori
                    else
                        local k = CFG.SpinJitter
                        e.ao.CFrame = e.ori * CFrame.Angles(
                            t * e.sx * k, t * e.sy, t * e.sz * k)
                    end

                    e.box.Color3 = (ownerOf(p) == player)
                                    and Color3.fromRGB(120, 200, 255)
                                    or  Color3.fromRGB(255, 100, 100)
                end
            end
            holding = currentList
        end

        if lockTarget then
            pollAcc = pollAcc + dt
            if pollAcc >= CFG.OwnerPoll then
                pollAcc = 0
                local root = lockTarget:FindFirstChild("HumanoidRootPart")
                if root then claimOwner(root) end
            end
        end
    end

    -- ── fly ────────────────────────────────────────────────────
    if flying and flyVel and flyVel.Parent then
        local dir = Vector3.zero

        if TouchMode then
            local char = player.Character
            local hum  = char and char:FindFirstChildOfClass("Humanoid")
            if hum then dir = hum.MoveDirection end
            if os.clock() < flyUpUntil then dir = dir + Vector3.new(0, 1, 0) end
            if flyDown then dir = dir - Vector3.new(0, 1, 0) end
        else
            if UserInput:IsKeyDown(Enum.KeyCode.W) then dir = dir + camCF.LookVector end
            if UserInput:IsKeyDown(Enum.KeyCode.S) then dir = dir - camCF.LookVector end
            if UserInput:IsKeyDown(Enum.KeyCode.A) then dir = dir - camCF.RightVector end
            if UserInput:IsKeyDown(Enum.KeyCode.D) then dir = dir + camCF.RightVector end
            if UserInput:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.new(0, 1, 0) end
            if UserInput:IsKeyDown(Enum.KeyCode.LeftControl) then dir = dir - Vector3.new(0, 1, 0) end
        end

        local speed = CFG.FlySpeed
        if UserInput:IsKeyDown(Enum.KeyCode.LeftShift) then speed = speed * CFG.FlyBoost end

        if dir.Magnitude > 0.01 then
            flyVel.VectorVelocity = dir.Unit * speed
        else
            flyVel.VectorVelocity = Vector3.zero
        end
    end
end))

-- Touch aim refresher
track(UserInput.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch then
        local loc = UserInput:GetMouseLocation()
        touchAim = { X = loc.X, Y = loc.Y }
    end
end))

-- mouse wheel distance (PC)
track(UserInput.InputChanged:Connect(function(input, gp)
    if gp then return end
    if #holding == 0 then return end
    if input.UserInputType == Enum.UserInputType.MouseWheel then
        dist = math.clamp(dist + input.Position.Z * 2, CFG.MinHold, CFG.MaxHold)
    end
end))

-- respawn cleanup
track(player.CharacterAdded:Connect(function()
    releaseAll(false)
    setFly(false)
    lockTarget = nil
    flyAtt, flyVel = nil, nil
    flyDown = false
    reapplyNoclip()
end))

-- ══════════════════════════════════════════════════════════════════
-- GUI
-- ══════════════════════════════════════════════════════════════════
local Window = Library:CreateWindow({
    Title = "@Code_me | Telekinesis",
    Footer = "swarm · fly · formations",
    NotifySide = "Right",
    ShowCustomCursor = false,
})

local Tabs = {
    Main     = Window:AddTab("Main", "user"),
    Settings = Window:AddTab("UI Settings", "settings"),
}

local function addToggle(gb, id, spec) pcall(function() gb:AddToggle(id, spec) end) end
local function addSlider(gb, id, spec) pcall(function() gb:AddSlider(id, spec) end) end
local function addButton(gb, id, spec) pcall(function() gb:AddButton(id, spec) end) end

local pickerOwns = {}
local function addKey(gb, id, spec, keyCode)
    local ok = pcall(function() gb:AddKeyPicker(id, spec) end)
    if ok and keyCode then pickerOwns[keyCode] = true end
    return ok
end

local GB = Tabs.Main:AddLeftGroupbox("Telekinesis")
local FB = Tabs.Main:AddRightGroupbox("Formation")
local MB = Tabs.Main:AddLeftGroupbox("Movement")

addKey(GB, "TkGrab",  { Text = "Grab / Release", Default = "F", Callback = toggleGrab },           Enum.KeyCode.F)
addKey(GB, "TkBurst", { Text = "Burst (throw)",   Default = "C", Callback = function() releaseAll(true) end }, Enum.KeyCode.C)
addKey(GB, "TkPush",  { Text = "Force Push",      Default = "G", Callback = forcePush },           Enum.KeyCode.G)
addKey(GB, "TkLock",  { Text = "Lock target",     Default = "T", Callback = lockOnAim },           Enum.KeyCode.T)
addKey(GB, "TkClear", { Text = "Clear lock",      Default = "Y", Callback = clearLock },           Enum.KeyCode.Y)

addSlider(GB, "TkGather", { Text = "Gather radius", Default = CFG.GatherRadius, Min = 4, Max = 60, Rounding = 0, Callback = function(v) CFG.GatherRadius = v end })
addSlider(GB, "TkParts",  { Text = "Max parts",     Default = CFG.MaxParts,    Min = 1, Max = 80, Rounding = 0, Callback = function(v) CFG.MaxParts = v end })
addSlider(GB, "TkDist",   { Text = "Hold distance", Default = CFG.HoldDist,    Min = CFG.MinHold, Max = CFG.MaxHold, Rounding = 0, Callback = function(v) dist = v end })
addToggle(GB, "TkAnchored",  { Text = "Grab anchored (local only)", Default = false, Callback = function(v) Toggles.grabAnchored = v end })
addToggle(GB, "TkAntiFling", { Text = "Anti-fling ballast",         Default = true,  Callback = function(v) Toggles.antiFling = v end })
addToggle(GB, "TkSolid", { Text = "SOLID (walk on it)", Default = false, Callback = setSolid })
addKey(GB, "TkPin", { Text = "Pin / unpin center", Default = "B", Callback = pinCenter }, Enum.KeyCode.B)

addButton(FB, "FormRing",   { Text = "Ring",   Func = function() setFormation("Ring")   end, Callback = function() setFormation("Ring")   end })
addButton(FB, "FormHeart",  { Text = "Heart",  Func = function() setFormation("Heart")  end, Callback = function() setFormation("Heart")  end })
addButton(FB, "FormGalaxy", { Text = "Galaxy", Func = function() setFormation("Galaxy") end, Callback = function() setFormation("Galaxy") end })
addSlider(FB, "FormRadius",     { Text = "Formation radius",    Default = CFG.Radius,     Min = 3, Max = 40,  Rounding = 0, Callback = function(v) CFG.Radius = v end })
addSlider(FB, "FormLockRadius", { Text = "Lock radius (crowd)", Default = CFG.LockRadius, Min = 2, Max = 20,  Rounding = 0, Callback = function(v) CFG.LockRadius = v end })
addSlider(FB, "FormSpin",       { Text = "Spin speed (Q/E)",    Default = CFG.SpinSpeed,  Min = 0, Max = 10,  Rounding = 1, Callback = function(v) CFG.SpinSpeed = v end })
addSlider(FB, "FormThrow",      { Text = "Burst power",         Default = CFG.ThrowPower, Min = 20, Max = 400, Rounding = 0, Callback = function(v) CFG.ThrowPower = v end })
addButton(FB, "FormHelix",    { Text = "Helix",    Func = function() setFormation("Helix")    end, Callback = function() setFormation("Helix")    end })
addButton(FB, "FormSphere",   { Text = "Sphere",   Func = function() setFormation("Sphere")   end, Callback = function() setFormation("Sphere")   end })
addButton(FB, "FormWall",     { Text = "Wall",     Func = function() setFormation("Wall")     end, Callback = function() setFormation("Wall")     end })
addButton(FB, "FormPlatform", { Text = "Platform", Func = function() setFormation("Platform") end, Callback = function() setFormation("Platform") end })
addSlider(FB, "FormJitter", { Text = "Swarm jitter", Default = CFG.Jitter, Min = 0, Max = 3, Rounding = 2, Callback = function(v) CFG.Jitter = v end })

addKey(MB, "MvFly",    { Text = "Fly toggle", Default = "V", Callback = function() setFly(not flying) end },        Enum.KeyCode.V)
addKey(MB, "MvNoclip", { Text = "Noclip",     Default = "X", Callback = function() setNoclip(not Toggles.noclip) end }, Enum.KeyCode.X)
addSlider(MB, "MvSpeed", { Text = "Fly speed",      Default = CFG.FlySpeed, Min = 16, Max = 300, Rounding = 0, Callback = function(v) CFG.FlySpeed = v end })
addSlider(MB, "MvBoost", { Text = "Boost (Shift)",  Default = CFG.FlyBoost, Min = 1,  Max = 5,   Rounding = 1, Callback = function(v) CFG.FlyBoost = v end })

if ThemeManager then
    pcall(function()
        ThemeManager:SetLibrary(Library)
        ThemeManager:SetFolder("@Code_me")
        ThemeManager:ApplyToTab(Tabs.Settings)
    end)
end
if SaveManager then
    pcall(function()
        SaveManager:SetLibrary(Library)
        SaveManager:IgnoreThemeSettings()
        SaveManager:SetIgnoreIndexes({})
        SaveManager:SetFolder("@Code_me/configs")
        SaveManager:BuildConfigSection(Tabs.Settings)
        SaveManager:LoadAutoloadConfig()
    end)
end

-- ══════════════════════════════════════════════════════════════════
-- PC KEYBINDS  
-- ══════════════════════════════════════════════════════════════════
if not TouchMode then
    local fallback = {
        { Enum.KeyCode.F, toggleGrab },
        { Enum.KeyCode.C, function() releaseAll(true) end },
        { Enum.KeyCode.G, forcePush },
        { Enum.KeyCode.T, lockOnAim },
        { Enum.KeyCode.Y, clearLock },
        { Enum.KeyCode.V, function() setFly(not flying) end },
        { Enum.KeyCode.X, function() setNoclip(not Toggles.noclip) end },
    }
    local byKey = {}
    for _, e in ipairs(fallback) do
        if not pickerOwns[e[1]] then byKey[e[1]] = e[2] end
    end

    track(UserInput.InputBegan:Connect(function(input, gp)
        if gp then return end
        local k = input.KeyCode
        if k == Enum.KeyCode.One   then setFormation("Ring")
        elseif k == Enum.KeyCode.Two   then setFormation("Heart")
        elseif k == Enum.KeyCode.Three then setFormation("Galaxy")
        elseif k == Enum.KeyCode.Four  then setFormation("Helix")
        elseif k == Enum.KeyCode.Five  then setFormation("Sphere")
        elseif k == Enum.KeyCode.Six   then setFormation("Wall")
        elseif k == Enum.KeyCode.Seven then setFormation("Platform")

        else
            local fn = byKey[k]
            if fn then fn() end
        end
    end))
end

-- ══════════════════════════════════════════════════════════════════
-- MOBILE
-- ══════════════════════════════════════════════════════════════════
local function buildTouchPad()
    -- Avoid double creation if reloaded without unload
    if touchGui and touchGui.Parent then return end

    local gui = Instance.new("ScreenGui")
    gui.Name = "@Code_me | TKPad"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.Parent = player:WaitForChild("PlayerGui")
    touchGui = gui

    local function button(text, pos, size, fn, holdFn)
        local b = Instance.new("TextButton")
        b.Size = size
        b.Position = pos
        b.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
        b.BackgroundTransparency = 0.25
        b.BorderSizePixel = 1
        b.BorderColor3 = Color3.fromRGB(120, 200, 255)
        b.TextColor3 = Color3.new(1, 1, 1)
        b.Text = text
        b.TextSize = (size.Y.Offset >= 44) and 14 or 12
        b.Font = Enum.Font.GothamBold
        b.AutoButtonColor = true
        b.Parent = gui

        track(b.Activated:Connect(function() if fn then fn() end end))
        if holdFn then
            track(b.MouseButton1Down:Connect(function() holdFn(true) end))
            track(b.MouseButton1Up:Connect(function() holdFn(false) end))
            track(b.MouseLeave:Connect(function() holdFn(false) end))
        end
        return b
    end

    local rowH   = 52
    local colTop = -20 - 9 * rowH
    local actions = {
        { "GRAB",   toggleGrab },
        { "BURST",  function() releaseAll(true) end },
        { "PUSH",   forcePush },
        { "LOCK",   lockOnAim },
        { "CLEAR",  clearLock },
        { "FLY",    function() setFly(not flying) end },
        { "NOCLIP", function() setNoclip(not Toggles.noclip) end },
    }
    for i, a in ipairs(actions) do
        button(a[1], UDim2.new(1, -110, 1, colTop + (i - 1) * rowH), UDim2.new(0, 96, 0, 44), a[2])
    end
    button("SOLID", UDim2.new(1, -110, 1, colTop + 7 * rowH), UDim2.new(0, 96, 0, 44),
      function() setSolid(not Toggles.solid) end)
    button("PIN",   UDim2.new(1, -110, 1, colTop + 8 * rowH), UDim2.new(0, 96, 0, 44),
     pinCenter)
     
local forms = {
        { "1 RING", "Ring" }, { "2 HEART", "Heart" }, { "3 GALAXY", "Galaxy" },
        { "4 HELIX", "Helix" }, { "5 SPHERE", "Sphere" },
        { "6 WALL", "Wall" },   { "7 PLATFORM", "Platform" },
    }
    for i, f in ipairs(forms) do
        local cx = (i - 1) % 4
        local ry = math.floor((i - 1) / 4)
        button(f[1],
          UDim2.new(0.5, -210 + cx * 104, 1, -112 + ry * 44),
          UDim2.new(0, 96, 0, 40),
          function() setFormation(f[2]) end)
    end   
     
    button("◀ SPIN", UDim2.new(0, 12, 1, -180), UDim2.new(0, 88, 0, 44),
        nil, function(down) spinLheld = down end)
    button("SPIN ▶", UDim2.new(0, 12, 1, -132), UDim2.new(0, 88, 0, 44),
        nil, function(down) spinRheld = down end)

    button("−", UDim2.new(0, 12, 1, -84), UDim2.new(0, 42, 0, 36),
        function() dist = math.clamp(dist - 2, CFG.MinHold, CFG.MaxHold) end)
    button("+", UDim2.new(0, 58, 1, -84), UDim2.new(0, 42, 0, 36),
        function() dist = math.clamp(dist + 2, CFG.MinHold, CFG.MaxHold) end)

    button("▼", UDim2.new(0, 12, 1, -228), UDim2.new(0, 42, 0, 36),
        nil, function(down) flyDown = down end)
    button("▲", UDim2.new(0, 58, 1, -228), UDim2.new(0, 42, 0, 36),
        nil, function(down) if down then flyUpUntil = os.clock() + 0.25 end end)
end

if TouchMode then
    buildTouchPad()
end

local genv = (getgenv and getgenv()) or _G
local function unload()
    if unloaded then return end
    unloaded = true
    releaseAll(false)
    setFly(false)
    if Toggles.noclip then setNoclip(false) end
    for i = #connections, 1, -1 do
        pcall(function() connections[i]:Disconnect() end)
        connections[i] = nil
    end
    if touchGui then pcall(function() touchGui:Destroy() end) touchGui = nil end
    if Window and Window.Destroy then pcall(Window.Destroy, Window) end
    if genv.Telekinesis and genv.Telekinesis.unload == unload then
        genv.Telekinesis = nil
    end
    print("[Telekinesis] Unloaded.")
end

local lifecycle = Tabs.Settings:AddLeftGroupbox("Lifecycle")
lifecycle:AddButton({ Text = "Unload", Func = unload })
genv.Telekinesis = { unload = unload, state = Toggles, holding = holding }

notify(TouchMode and "Mobile loaded" or "Loaded", 6)
