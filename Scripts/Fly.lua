-- =======================
-- Simplified Fly Script
-- =======================
local genv = (getgenv and getgenv()) or _G

local Library = (function()
  local cached = genv.Library or (shared and shared.Library)
  if type(cached) == "table" and cached.CreateWindow then return cached end
  local ok, src = pcall(game.HttpGet, game,
    "https://raw.githubusercontent.com/deividcomsono/Obsidian/refs/heads/main/Library.lua")
  if not ok or type(src) ~= "string" then warn("[Fly] Obsidian fetch failed") return end
  local fn, err = (loadstring or load)(src)
  if not fn then warn("[Fly] compile: " .. tostring(err)) return end
  local rok, lib = pcall(fn)
  if not rok or type(lib) ~= "table" then warn("[Fly] invalid library") return end
  genv.Library = lib
  return lib
end)()
if not Library then return end

local Players, RunService, UIS = game:GetService("Players"), game:GetService("RunService"), game:GetService("UserInputService")
local ws, lp = game:GetService("Workspace"), Players.LocalPlayer
local V3, Ang, Rad, Zero = Vector3.new, CFrame.Angles, math.rad, Vector3.zero

local CFG = {
  fly = false, speed = 80, vspeed = 60, key = "F",
  tilt = true, bob = true, bobAmp = 0.6, bobSpeed = 3,
  pose = "Auto", jets = true, jetSize = 0.8, jetColor = Color3.fromRGB(120, 200, 255),
}

local S = {
  active = false, rig = "R6", poses = {}, joints = nil, jets = {},
  bv = nil, bg = nil, savedPlatform = nil, bobPhase = 0,
}

local POSE = {
  R6 = {
    { "Left Shoulder", 20, -30, 35 }, { "Right Shoulder", 20, 30, -35 },
    { "Left Hip", -15, 0, -5 }, { "Right Hip", -15, 0, 5 }, { "Neck", -8, 0, 0 },
  },
  R15 = {
    { "LeftShoulder", 8, 12, 18 }, { "RightShoulder", 8, -12, -18 },
    { "LeftElbow", 55, 0, 0 }, { "RightElbow", 55, 0, 0 },
    { "LeftHip", -6, 0, -4 }, { "RightHip", -6, 0, 4 },
    { "LeftKnee", 12, 0, 0 }, { "RightKnee", 12, 0, 0 },
  },
}

local function hum()
  local c = lp.Character
  return c and c:FindFirstChildOfClass("Humanoid")
end

local function root()
  local c = lp.Character
  return c and c:FindFirstChild("HumanoidRootPart")
end

local function flat(v)
  local f = V3(v.X, 0, v.Z)
  return f.Magnitude > 1e-3 and f.Unit or Zero
end

local function kd(k) return UIS:IsKeyDown(k) end

local function saveJoints()
  local c = lp.Character
  S.rig = c:FindFirstChild("UpperTorso") and "R15" or "R6"
  S.poses, S.joints = {}, {}
  for _, d in ipairs(c:GetDescendants()) do
    if d:IsA("Motor6D") or d:IsA("Weld") then
      S.poses[d] = { d.C0, d.C1 }
      S.joints[d.Name] = d
    end
  end
end

local function c0(j)
  local p = S.poses[j]
  return p and p[1] or j.C0
end

local function style()
  if CFG.pose == "None" then return nil end
  if CFG.pose == "Auto" then return S.rig end
  local want = CFG.pose == "Retro" and "R6" or "R15"
  return want == S.rig and want or S.rig
end

local function applyPose(lean, roll)
  local st, joints = style(), S.joints
  if not joints then return end
  if not st then
    for j, p in pairs(S.poses) do j.C0 = p[1] end
    return
  end
  local list = POSE[st]
  for i = 1, #list do
    local e, j = list[i], joints[list[i][1]]
    if j then j.C0 = c0(j) * Ang(Rad(e[2]), Rad(e[3]), Rad(e[4])) end
  end
  local r = joints.RootJoint
  if r then r.C0 = c0(r) * Ang(lean, 0, roll) end
  if st == "R15" then
    local w = joints.Waist
    if w then w.C0 = c0(w) * Ang(lean * 0.5, 0, roll * 0.5) end
  end
end

local function clearJets()
  for i = 1, #S.jets do S.jets[i]:Destroy() end
  S.jets = {}
end

local function spawnJets()
  clearJets()
  local c = lp.Character
  if not c then return end
  local names = S.rig == "R15"
    and { "LeftFoot", "RightFoot", "LeftHand", "RightHand" }
    or { "Left Leg", "Right Leg", "Left Arm", "Right Arm" }
  for i = 1, #names do
    local p = c:FindFirstChild(names[i])
    if p then
      local att = Instance.new("Attachment")
      att.Name, att.Position, att.Parent = "FlyJet" .. i, V3(0, -1.1, 0), p
      local pe = Instance.new("ParticleEmitter")
      pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
      pe.Rate, pe.Lifetime = 45, NumberRange.new(0.2, 0.45)
      pe.Speed, pe.SpreadAngle = NumberRange.new(6, 10), Vector2.new(18, 18)
      pe.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, CFG.jetSize * 0.5),
        NumberSequenceKeypoint.new(0.3, CFG.jetSize),
        NumberSequenceKeypoint.new(1, 0),
      })
      pe.Color = ColorSequence.new(CFG.jetColor, Color3.new(1, 1, 1))
      pe.Transparency = NumberSequence.new(0.2, 1)
      pe.LightEmission, pe.RotSpeed = 0.65, NumberRange.new(-90, 90)
      pe.Parent = att
      S.jets[i] = att
    end
  end
end

local function start()
  local r, h = root(), hum()
  if not (r and h) then return end
  saveJoints()
  S.savedPlatform = h.PlatformStand
  h.PlatformStand = true
  local bv = Instance.new("BodyVelocity")
  bv.MaxForce, bv.Velocity = V3(1e9, 1e9, 1e9), Zero
  bv.Parent = r
  local bg = Instance.new("BodyGyro")
  bg.MaxTorque, bg.P, bg.D = V3(1e9, 1e9, 1e9), 1e6, 400
  bg.CFrame = r.CFrame
  bg.Parent = r
  S.bv, S.bg, S.active, S.bobPhase = bv, bg, true, 0
  if CFG.jets then spawnJets() end
end

local function stop()
  if not S.active then return end
  S.active = false
  if S.bv then S.bv:Destroy() S.bv = nil end
  if S.bg then S.bg:Destroy() S.bg = nil end
  clearJets()
  local h = hum()
  if h and S.savedPlatform ~= nil then h.PlatformStand = S.savedPlatform end
  for j, p in pairs(S.poses) do
    if j.Parent then j.C0, j.C1 = p[1], p[2] end
  end
  S.poses, S.joints = {}, nil
end

local conn = RunService.RenderStepped:Connect(function(dt)
  if not CFG.fly then if S.active then stop() end return end
  if not S.active then if root() and hum() then start() end return end
  local r, cam = root(), ws.CurrentCamera
  if not (r and cam) then stop() return end

  local fwd, right = flat(cam.CFrame.LookVector), flat(cam.CFrame.RightVector)
  local h = (kd(Enum.KeyCode.W) and fwd or Zero) + (kd(Enum.KeyCode.S) and -fwd or Zero)
    + (kd(Enum.KeyCode.D) and right or Zero) + (kd(Enum.KeyCode.A) and -right or Zero)
  if h.Magnitude > 0 then h = h.Unit end
  local v = (kd(Enum.KeyCode.Space) and 1 or 0) - (kd(Enum.KeyCode.LeftControl) and 1 or 0)
    + (kd(Enum.KeyCode.LeftShift) and 0.6 or 0)

  S.bobPhase += dt * CFG.bobSpeed
  local bob = CFG.bob and math.sin(S.bobPhase) * CFG.bobAmp or 0
  S.bv.Velocity = h * CFG.speed + V3(0, v * CFG.vspeed + bob, 0)

  local pos = r.Position
  S.bg.CFrame = CFrame.lookAt(pos, pos + (fwd.Magnitude > 0 and fwd or cam.CFrame.LookVector))

  if CFG.tilt then
    applyPose(-h:Dot(fwd) * Rad(18) - v * Rad(10), -h:Dot(right) * Rad(14))
  else
    applyPose(0, 0)
  end
end)

local charConn = lp.CharacterAdded:Connect(stop)
local removingConn = lp.CharacterRemoving:Connect(stop)

print([[
/====================================\
||    C H E A T S // L O A D E D    ||
\====================================/
]])

local Window = Library:CreateWindow({ Title = "Fly", AutoShow = true, TabPadding = 8, MenuFadeTime = 0.2 })
local tab = Window:AddTab("Fly")

local g1 = tab:AddLeftGroupbox("Flight")
g1:AddToggle("F_On", { Text = "Fly (toggle key)", Default = CFG.fly,
  Callback = function(v) CFG.fly = v end })
g1:AddSlider("F_Spd", { Text = "Speed", Min = 20, Max = 400, Rounding = 0, Default = CFG.speed,
  Callback = function(v) CFG.speed = v end })
g1:AddSlider("F_VSpd", { Text = "Vertical Speed", Min = 10, Max = 300, Rounding = 0, Default = CFG.vspeed,
  Callback = function(v) CFG.vspeed = v end })
g1:AddKeyPicker("F_Key", { Text = "Toggle Key", Mode = "Toggle", Default = CFG.key,
  ChangedCallback = function(keyCode) CFG.key = keyCode and keyCode.Name or "F" end })

local g2 = tab:AddRightGroupbox("Pose")
g2:AddDropdown("F_Pose", { Text = "Style", Values = { "Auto", "Retro", "Armor", "None" },
  Default = CFG.pose, Callback = function(v) CFG.pose = v end })
g2:AddToggle("F_Tilt", { Text = "Lean / Bank", Default = CFG.tilt,
  Callback = function(v) CFG.tilt = v end })
g2:AddToggle("F_Bob", { Text = "Hover Bob", Default = CFG.bob,
  Callback = function(v) CFG.bob = v end })
g2:AddSlider("F_BobAmp", { Text = "Bob Amp", Min = 0, Max = 5, Rounding = 2, Default = CFG.bobAmp,
  Callback = function(v) CFG.bobAmp = v end })
g2:AddSlider("F_BobSpd", { Text = "Bob Speed", Min = 0.5, Max = 10, Rounding = 2, Default = CFG.bobSpeed,
  Callback = function(v) CFG.bobSpeed = v end })

local g3 = tab:AddLeftGroupbox("Jets")
g3:AddToggle("F_Jets", { Text = "Jet Particles", Default = CFG.jets,
  Callback = function(v) CFG.jets = v if S.active then if v then spawnJets() else clearJets() end end end })
g3:AddSlider("F_JetSize", { Text = "Jet Size", Min = 0.2, Max = 3, Rounding = 2, Default = CFG.jetSize,
  Callback = function(v) CFG.jetSize = v if S.active and CFG.jets then spawnJets() end end })

local g4 = tab:AddRightGroupbox("Status")
g4:AddButton({ Text = "Force Stop", Func = function() CFG.fly = false stop() end })
g4:AddLabel("R6 = Retro jet · R15 = Armor hover")

local hk = UIS.InputBegan:Connect(function(i, gp)
  if gp then return end
  if i.KeyCode == Enum.KeyCode[CFG.key] then
    CFG.fly = not CFG.fly
    print("[Fly]", CFG.fly and "ON" or "OFF")
  end
end)

genv.Fly = {
  cfg = CFG, state = S,
  unload = function()
    CFG.fly = false
    stop()
    conn:Disconnect()
    hk:Disconnect()
    charConn:Disconnect()
    removingConn:Disconnect()
    pcall(Window.Destroy, Window)
  end,
}
