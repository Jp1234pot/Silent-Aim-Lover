--[[ GOD MODE — state-machine freeze 
     Requires R15, unsure if patched ]] --
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local lp = Players.LocalPlayer

local GOD = true            -- toggle
local ALIGN_UP = 0          -- how high to hover above map
local connections = {}

local function track(conn)
    connections[#connections + 1] = conn
    return conn
end 

-- ────────────────────────────────────────────────
-- lock hp
-- ────────────────────────────────────────────────
local function lockHealth(char)
    local hum = char:WaitForChild("Humanoid", 5)
    if not hum then return end

    hum.MaxHealth = 1e9
    hum.Health    = 1e9

    track(hum.HealthChanged:Connect(function()
        if GOD and hum.Health < 1e9 then
            hum.Health = 1e9
        end
    end))
    track(hum.Died:Connect(function()
        local current = lp.Character
        if GOD and char.Parent and current then
            -- force-respawn so you're never out
            current:PivotTo(current:GetPivot() + Vector3.new(0, 50, 0))
        end
    end))
end

-- ────────────────────────────────────────────────
-- emote
-- ────────────────────────────────────────────────
local function freezeAnimations(char)
    local hum = char:WaitForChild("Humanoid", 5)
    if not hum then return end

    -- R15 check
    local upperArm = char:FindFirstChild("RightUpperArm")
    if not upperArm then
        warn("[GodMode] Not R15 — glitch needs R15 rig!")
    end

    local animator = hum:FindFirstChildOfClass("Animator")
    if not animator then return end

    -- play emote
    local emote = Instance.new("Animation")
    emote.AnimationId = "rbxassetid://507770239"  -- default "Wave" emote; swap any emote id
    local track = animator:LoadAnimation(emote)
    track.Priority = Enum.AnimationPriority.Action4
    track.Looped = true
    track:Play()

    -- "disable animations"
    for _, t in animator:GetPlayingAnimationTracks() do
        if t ~= track then
            t:Stop()
        end
    end
    animator.Parent = nil
end

-- ────────────────────────────────────────────────
-- lock CFrame
-- ────────────────────────────────────────────────
local function pinCharacter(char)
    local hrp = char:WaitForChild("HumanoidRootPart", 5)
    if not hrp then return end
    local lockPos = hrp.Position

    local conn
    conn = track(RunService.RenderStepped:Connect(function()
        if not GOD or not hrp.Parent then
            conn:Disconnect()
            return
        end
        if ALIGN_UP > 0 then
            hrp.CFrame = CFrame.new(lockPos + Vector3.new(0, ALIGN_UP, 0))
        else
            hrp.CFrame = CFrame.new(lockPos)
        end
    end))
end

-- ────────────────────────────────────────────────
-- boot
-- ────────────────────────────────────────────────
local function apply(char)
    lockHealth(char)
    freezeAnimations(char)
    pinCharacter(char)
end

if lp.Character then apply(lp.Character) end
track(lp.CharacterAdded:Connect(apply))

-- optional hotkey toggle
_G.NDS_GOD_TOGGLE = function()
    GOD = not GOD
    print("[GodMode]", GOD and "ON" or "OFF")
end

_G.NDS_GOD_UNLOAD = function()
    GOD = false
    for i = #connections, 1, -1 do
        pcall(function() connections[i]:Disconnect() end)
        connections[i] = nil
    end
    if _G.NDS_GOD_TOGGLE then _G.NDS_GOD_TOGGLE = nil end
    _G.NDS_GOD_UNLOAD = nil
end
