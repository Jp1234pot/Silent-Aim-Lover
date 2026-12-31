local ok, result = xpcall(function()
local Obsidian = {} do
    local TweenService     = game:GetService("TweenService")
    local RunService       = game:GetService("RunService")
    local UserInputService = game:GetService("UserInputService")
    local CoreGui          = (gethui and gethui()) or game:GetService("CoreGui")

    local Theme = {
        bg         = Color3.fromRGB(10, 11, 14),
        bgGlass    = Color3.fromRGB(16, 18, 24),
        panel      = Color3.fromRGB(22, 24, 31),
        sidebar    = Color3.fromRGB(13, 14, 18),
        border     = Color3.fromRGB(40, 44, 56),
        accent     = Color3.fromRGB(255, 118, 61),
        accentDim  = Color3.fromRGB(140, 68, 38),
        text       = Color3.fromRGB(235, 238, 245),
        textDim    = Color3.fromRGB(150, 155, 170),
        textMuted  = Color3.fromRGB(90, 95, 110),
        font       = Enum.Font.GothamMedium,
        fontBold   = Enum.Font.GothamBold,
        fontLight  = Enum.Font.Gotham,
    }
    Obsidian.Theme = Theme

    local function tween(inst, t, props)
        local tw = TweenService:Create(inst,
            TweenInfo.new(t or 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
        tw:Play(); return tw
    end
    local function make(cls, props, kids)
        local i = Instance.new(cls)
        for k, v in pairs(props or {}) do i[k] = v end
        for _, c in ipairs(kids or {}) do c.Parent = i end
        return i
    end
    local function corner(i, r) local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0, r or 10) c.Parent = i return c end
    local function stroke(i, col, th) local s = Instance.new("UIStroke")
        s.Color = col or Theme.border s.Thickness = th or 1
        s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border s.Parent = i return s end
    local function list(i, gap) local l = Instance.new("UIListLayout")
        l.Padding = UDim.new(0, gap or 6) l.SortOrder = Enum.SortOrder.LayoutOrder l.Parent = i return l end

    Obsidian.tween, Obsidian.make, Obsidian.corner, Obsidian.stroke, Obsidian.list =
        tween, make, corner, stroke, list

    local Window = {}; Window.__index = Window

    function Obsidian.new(opts)
        opts = opts or {}
        local self = setmetatable({}, Window)

        local title    = opts.Title or "Obsidian"
        local subtitle = opts.Subtitle or ""
        local W        = opts.Size and opts.Size.X or 560
        local H        = opts.Size and opts.Size.Y or 480
        local SIDE_W   = 132

        local gui = make("ScreenGui", {
            Name = "Obsidian_" .. title, ResetOnSpawn = false,
            ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999,
            Parent = CoreGui,
        })
        self.gui = gui

        local root = make("Frame", {
            Name = "Window", Size = UDim2.fromOffset(W, H),
            Position = UDim2.new(0, 140, 0, 90),
            BackgroundColor3 = Theme.bgGlass, BackgroundTransparency = 0.05,
            BorderSizePixel = 0, ClipsDescendants = false, Parent = gui,
        })
        corner(root, 14); stroke(root, Theme.border, 1)
        self.root = root

        local glow = make("Frame", {
            Size = UDim2.new(1, 10, 1, 10), Position = UDim2.new(0, -5, 0, -5),
            BackgroundColor3 = Theme.accent, BackgroundTransparency = 0.94,
            BorderSizePixel = 0, ZIndex = 0, Parent = root,
        }); corner(glow, 20)

        local bar = make("Frame", {
            Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1,
            Active = true, Parent = root, ZIndex = 4,
        })
        local dot = make("Frame", {
            Size = UDim2.fromOffset(9, 9), Position = UDim2.new(0, 16, 0, 18),
            BackgroundColor3 = Theme.accent, BorderSizePixel = 0, Parent = bar, ZIndex = 4,
        }); corner(dot, 5)
        make("TextLabel", {
            Size = UDim2.new(0, 260, 0, 20), Position = UDim2.new(0, 32, 0, 8),
            BackgroundTransparency = 1, Text = title, TextColor3 = Theme.text,
            Font = Theme.fontBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
            Parent = bar, ZIndex = 4,
        })
        make("TextLabel", {
            Size = UDim2.new(0, 320, 0, 14), Position = UDim2.new(0, 32, 0, 23),
            BackgroundTransparency = 1, Text = subtitle, TextColor3 = Theme.textMuted,
            Font = Theme.fontLight, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
            Parent = bar, ZIndex = 4,
        })

        local minBtn = make("TextButton", {
            Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, -36, 0, 8),
            BackgroundColor3 = Theme.panel, BackgroundTransparency = 0.4, Text = "",
            AutoButtonColor = false, Parent = bar, ZIndex = 5,
        }); corner(minBtn, 8); stroke(minBtn, Theme.border, 1)
        make("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
            Text = "–", TextColor3 = Theme.textDim, Font = Theme.fontBold,
            TextSize = 16, Parent = minBtn })

        local sidebar = make("Frame", {
            Size = UDim2.new(0, SIDE_W, 1, -44 - 12),
            Position = UDim2.new(0, 12, 0, 52),
            BackgroundColor3 = Theme.sidebar, BackgroundTransparency = 0.15,
            BorderSizePixel = 0, Parent = root, ZIndex = 3,
        })
        corner(sidebar, 10); stroke(sidebar, Theme.border, 1)
        list(sidebar, 4)
        local sp = Instance.new("UIPadding")
        sp.PaddingTop = UDim.new(0, 8); sp.PaddingBottom = UDim.new(0, 8)
        sp.PaddingLeft = UDim.new(0, 6); sp.PaddingRight = UDim.new(0, 6); sp.Parent = sidebar

        local contentRoot = make("Frame", {
            Size = UDim2.new(1, -SIDE_W - 36, 1, -44 - 12),
            Position = UDim2.new(0, SIDE_W + 24, 0, 52),
            BackgroundTransparency = 1, Parent = root, ZIndex = 3,
        })
        self.contentRoot = contentRoot

        -- drag with floaty inertia
        local dragging, dragStart, startPos = false, nil, nil
        local velocity = Vector2.new(0, 0)
        local lastPos, lastTime = nil, 0
        local inertiaConn
        local FRICTION = 4.5

        local function stopInertia()
            if inertiaConn then inertiaConn:Disconnect(); inertiaConn = nil end
        end

        local function startInertia()
            stopInertia()
            inertiaConn = RunService.Heartbeat:Connect(function(dt)
                if dragging then return end
                if velocity.Magnitude < 30 then
                    velocity = Vector2.new(0, 0); stopInertia(); return
                end
                local p = root.Position
                local x = p.X.Offset + velocity.X * dt
                local y = p.Y.Offset + velocity.Y * dt
                root.Position = UDim2.new(p.X.Scale, x, p.Y.Scale, y)
                velocity = velocity * math.exp(-FRICTION * dt)
            end)
        end

        bar.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1
                or i.UserInputType == Enum.UserInputType.Touch then
                stopInertia()
                dragging = true
                velocity = Vector2.new(0, 0)
                dragStart = i.Position
                startPos = root.Position
                lastPos = i.Position
                lastTime = os.clock()
            end
        end)
        UserInputService.InputChanged:Connect(function(i)
            if not dragging then return end
            if i.UserInputType ~= Enum.UserInputType.MouseMovement
                and i.UserInputType ~= Enum.UserInputType.Touch then return end
            local d = i.Position - dragStart
            root.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X,
                startPos.Y.Scale, startPos.Y.Offset + d.Y)
            local t = os.clock()
            local dt = t - lastTime
            if dt > 0.001 and lastPos then
                local inst = (i.Position - lastPos) / dt
                velocity = velocity * 0.4 + inst * 0.6
            end
            lastPos = i.Position
            lastTime = t
        end)
        UserInputService.InputEnded:Connect(function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1
                or i.UserInputType == Enum.UserInputType.Touch) then
                dragging = false
                startInertia()
            end
        end)

        -- minimize
        local minimized = false
        minBtn.MouseButton1Click:Connect(function()
            minimized = not minimized
            if minimized then
                self._savedH = root.Size.Y
                tween(root, 0.2, { Size = UDim2.new(root.Size.X.Scale, root.Size.X.Offset, 0, 44) })
                sidebar.Visible = false; contentRoot.Visible = false
            else
                tween(root, 0.25, { Size = self._savedH or UDim2.fromOffset(W, H) })
                sidebar.Visible = true; contentRoot.Visible = true
            end
        end)

        self._tabs, self._active, self._orderByTab = {}, nil, {}

        local function nextOrder(tab)
            local n = (self._orderByTab[tab] or 0) + 1
            self._orderByTab[tab] = n; return n
        end

        function self:Tab(name, icon)
            local btn = make("TextButton", {
                Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = Theme.panel,
                BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
                LayoutOrder = #self._tabs + 1, Parent = sidebar, ZIndex = 4,
            }); corner(btn, 8)
            local accentBar = make("Frame", {
                Size = UDim2.new(0, 3, 0, 0), Position = UDim2.new(0, 0, 0.5, 0),
                AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = Theme.accent,
                BorderSizePixel = 0, Parent = btn, ZIndex = 5,
            })
            local lbl = make("TextLabel", {
                Size = UDim2.new(1, -18, 1, 0), Position = UDim2.new(0, 16, 0, 0),
                BackgroundTransparency = 1, Text = (icon and (icon .. "  ") or "") .. name,
                TextColor3 = Theme.textDim, Font = Theme.font, TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left, Parent = btn, ZIndex = 5,
            })
            local scroll = make("ScrollingFrame", {
                Name = "Page_" .. name, Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1, BorderSizePixel = 0,
                ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.accentDim,
                CanvasSize = UDim2.new(), Parent = contentRoot, Visible = false, ZIndex = 3,
            })
            local ll = list(scroll, 8)
            local pad = Instance.new("UIPadding")
            pad.PaddingRight = UDim.new(0, 6); pad.Parent = scroll

            local tab = { name = name, btn = btn, scroll = scroll, lbl = lbl,
                accentBar = accentBar, layout = ll }
            table.insert(self._tabs, tab)
            ll:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
                scroll.CanvasSize = UDim2.new(0, 0, 0, ll.AbsoluteContentSize.Y + 12)
            end)

            btn.MouseEnter:Connect(function()
                if self._active ~= tab then
                    tween(btn, 0.12, { BackgroundTransparency = 0.5 })
                end
            end)
            btn.MouseLeave:Connect(function()
                if self._active ~= tab then tween(btn, 0.12, { BackgroundTransparency = 1 }) end
            end)
            btn.MouseButton1Click:Connect(function() self:SelectTab(tab) end)
            return tab
        end

        function self:SelectTab(tab)
            for _, t in ipairs(self._tabs) do
                local a = (t == tab)
                t.scroll.Visible = a
                tween(t.btn, 0.12, { BackgroundTransparency = a and 0.25 or 1 })
                tween(t.lbl, 0.12, { TextColor3 = a and Theme.text or Theme.textDim })
                tween(t.accentBar, 0.12, { Size = UDim2.new(0, 3, 1, a and -14 or 0),
                    BackgroundTransparency = a and 0 or 1 })
            end
            self._active = tab
        end

        -- idk what to name yo
        function self:Section(tab, name)
            local sec = make("Frame", {
                Size = UDim2.new(1, -4, 0, 26), BackgroundTransparency = 1,
                LayoutOrder = nextOrder(tab), Parent = tab.scroll,
            })
            make("TextLabel", {
                Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
                Text = string.upper(name), TextColor3 = Theme.accent,
                Font = Theme.fontBold, TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left, Parent = sec,
            })
            make("Frame", {
                Size = UDim2.new(1, -4, 0, 1), Position = UDim2.new(0, 0, 0, 25),
                BackgroundColor3 = Theme.accentDim, BackgroundTransparency = 0.4,
                BorderSizePixel = 0, Parent = sec,
            })
            return sec
        end

        local function row(tab, labelText, h)
            local r = make("Frame", {
                Size = UDim2.new(1, -4, 0, h or 28), BackgroundTransparency = 1,
                LayoutOrder = nextOrder(tab), Parent = tab.scroll,
            })
            if labelText then
                make("TextLabel", {
                    Size = UDim2.new(0.55, 0, 1, 0), BackgroundTransparency = 1,
                    Text = labelText, TextColor3 = Theme.text,
                    Font = Theme.fontLight, TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left, Parent = r,
                })
            end
            return r
        end

        function self:Toggle(tab, labelText, default, callback)
            local r = row(tab, labelText)
            local state = { value = default and true or false }
            local track = make("Frame", {
                Size = UDim2.fromOffset(38, 20), Position = UDim2.new(1, -40, 0.5, -10),
                BackgroundColor3 = state.value and Theme.accent or Theme.border,
                BorderSizePixel = 0, Parent = r,
            }); corner(track, 10)
            local thumb = make("Frame", {
                Size = UDim2.fromOffset(14, 14),
                Position = state.value and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7),
                BackgroundColor3 = Theme.text, BorderSizePixel = 0, Parent = track,
            }); corner(thumb, 7)
            local function apply(a)
                local tp = state.value and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7)
                local tc = state.value and Theme.accent or Theme.border
                if a then tween(thumb, 0.15, { Position = tp }); tween(track, 0.15, { BackgroundColor3 = tc })
                else thumb.Position = tp; track.BackgroundColor3 = tc end
            end
            local btn = make("TextButton", { Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1, Text = "", Parent = r })
            btn.MouseButton1Click:Connect(function()
                state.value = not state.value; apply(true)
                if callback then callback(state.value) end
            end)
            return {
                Set = function(_, v) state.value = v and true or false; apply(false)
                    if callback then callback(state.value) end end,
                Get = function() return state.value end,
            }
        end

        function self:Slider(tab, labelText, minV, maxV, default, callback)
            local r = make("Frame", {
                Size = UDim2.new(1, -4, 0, 46), BackgroundTransparency = 1,
                LayoutOrder = nextOrder(tab), Parent = tab.scroll,
            })
            make("TextLabel", {
                Size = UDim2.new(0.6, 0, 0, 16), BackgroundTransparency = 1,
                Text = labelText, TextColor3 = Theme.text,
                Font = Theme.fontLight, TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left, Parent = r,
            })
            local span = maxV - minV
            if span <= 0 then span = 1 end
            default = math.clamp(default, minV, maxV)
            local rel0 = math.clamp((default - minV) / span, 0, 1)
            local valLbl = make("TextLabel", {
                Size = UDim2.new(0.35, 0, 0, 16), Position = UDim2.new(0.65, 0, 0, 0),
                BackgroundTransparency = 1, Text = string.format("%.2f", default),
                TextColor3 = Theme.accent, Font = Enum.Font.Code, TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Right, Parent = r,
            })
            local track = make("Frame", {
                Size = UDim2.new(1, 0, 0, 6), Position = UDim2.new(0, 0, 0, 26),
                BackgroundColor3 = Theme.border, BorderSizePixel = 0, Parent = r,
            }); corner(track, 3)
            local fill = make("Frame", {
                Size = UDim2.new(rel0, 0, 1, 0),
                BackgroundColor3 = Theme.accent, BorderSizePixel = 0, Parent = track,
            }); corner(fill, 3)
            local knob = make("Frame", {
                Size = UDim2.fromOffset(12, 12),
                Position = UDim2.new(rel0, -6, 0.5, -6),
                BackgroundColor3 = Theme.text, BorderSizePixel = 0, Parent = track,
            }); corner(knob, 6)

            local value = default
            local function apply(rel)
                rel = math.clamp(rel, 0, 1)
                value = minV + span * rel
                fill.Size = UDim2.new(rel, 0, 1, 0)
                knob.Position = UDim2.new(rel, -6, 0.5, -6)
                valLbl.Text = string.format("%.2f", value)
            end
            local function setFromX(x)
                local w = track.AbsoluteSize.X
                local rel = w > 0 and (x - track.AbsolutePosition.X) / w or 0
                apply(rel)
                if callback then callback(value) end
            end
            local dragging
            track.InputBegan:Connect(function(i)
                if i.UserInputType == Enum.UserInputType.MouseButton1 then
                    dragging = true; setFromX(i.Position.X)
                end
            end)
            UserInputService.InputChanged:Connect(function(i)
                if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
                    setFromX(i.Position.X)
                end
            end)
            UserInputService.InputEnded:Connect(function(i)
                if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
            end)
            return {
                Set = function(_, v)
                    apply((math.clamp(v, minV, maxV) - minV) / span)
                    if callback then callback(value) end
                end,
                Get = function() return value end,
            }
        end

        function self:ColorPicker(tab, label, default, callback)
            local r = row(tab, label, 30)
            local preview = make("TextButton", {
                Size = UDim2.fromOffset(40, 22), Position = UDim2.new(1, -44, 0.5, -11),
                BackgroundColor3 = default, BorderSizePixel = 0, Text = "",
                AutoButtonColor = false, Parent = r,
            }); corner(preview, 6); stroke(preview, Theme.border, 1)
            preview.MouseButton1Click:Connect(function()
                local c = callback and callback(default) or default
                if typeof(c) == "Color3" then
                    default = c
                    preview.BackgroundColor3 = c
                end
            end)
            return {
                Set = function(_, c) preview.BackgroundColor3 = c; default = c end,
                Get = function() return default end,
            }
        end

        function self:Button(tab, label, cb)
            local r = row(tab, nil, 30)
            local b = make("TextButton", {
                Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.panel,
                BorderSizePixel = 0, Text = label, TextColor3 = Theme.text,
                Font = Theme.fontBold, TextSize = 12, AutoButtonColor = false, Parent = r,
            }); corner(b, 8); stroke(b, Theme.border, 1)
            local clickId = 0
            b.MouseEnter:Connect(function() tween(b, 0.12, { BackgroundColor3 = Theme.accentDim }) end)
            b.MouseLeave:Connect(function()
                clickId = clickId + 1
                tween(b, 0.12, { BackgroundColor3 = Theme.panel })
            end)
            b.MouseButton1Click:Connect(function()
                clickId = clickId + 1
                local my = clickId
                tween(b, 0.08, { BackgroundColor3 = Theme.accent })
                task.delay(0.1, function()
                    if my == clickId then tween(b, 0.2, { BackgroundColor3 = Theme.panel }) end
                end)
                if cb then cb() end
            end)
            return b
        end

        return self
    end

    -- Do not return here: library and main script share one file.
end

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
            local wasReadonly = (isreadonly and isreadonly(mt)) or true
            setReadOnly(mt, false)
            mt.__index = wrapC(mouseIndexHandler(oldIndex))
            setReadOnly(mt, wasReadonly)
            registerUnhook(function()
                setReadOnly(mt, false); mt.__index = oldIndex; setReadOnly(mt, wasReadonly)
            end)
        elseif hookMM then
            local oldIndex
            oldIndex = hookMM(game, "__index", wrapC(mouseIndexHandler(
                function(s, k) return oldIndex(s, k) end)))
            registerUnhook(function() end)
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
do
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
            -- Call the native constructor first so its origin/depth behavior
            -- remains intact.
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
                        -- Avoid a long busy-wait blocking the render thread.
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
        -- Raw-metatable fallback
        local mt = getRawMetatable(game)
        local wasReadonly = (isreadonly and isreadonly(mt)) or true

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
end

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
            -- Destroy instead of hiding: dead or removed models must not
            -- keep a Highlight slot (Roblox renders only ~31 at once).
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
        -- Drop highlights for models that left, died or got replaced.
        for m in pairs(highlightedByModel) do
            if not touched[m] or not m.Parent then clearOne(m) end
        end
        -- Prune a destroyed highlight if something outside removed it.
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
-- Obsidian UI library
--==============================================================
local win = Obsidian.new({
    Title = "Obsidian",
    Subtitle = "silent aim + chams + humanized",
    Size = Vector2.new(560, 480),
})

-- comvat tab
local combatTab = win:Tab("Combat", "⚔")
win:Section(combatTab, "Silent Aim")
win:Toggle(combatTab, "Enabled", CFG.Enabled, function(v) CFG.Enabled = v end)
win:Slider(combatTab, "FOV (deg)", 15, 360, CFG.FOV, function(v) CFG.FOV = v end)
win:Slider(combatTab, "Max Distance (studs)", 50, 1500, CFG.MaxDistance, function(v) CFG.MaxDistance = v end)

win:Section(combatTab, "Target Rules")
win:Toggle(combatTab, "Team Check", CFG.IgnoreTeam, function(v) CFG.IgnoreTeam = v end)
win:Toggle(combatTab, "Dead Check", CFG.RequireAlive, function(v) CFG.RequireAlive = v end)
win:Toggle(combatTab, "Wall Check", CFG.RequireVisibility, function(v) CFG.RequireVisibility = v end)
win:Toggle(combatTab, "Require Tool Equipped", CFG.RequireEquipped, function(v) CFG.RequireEquipped = v end)
win:Toggle(combatTab, "Can shoot NPCs", CFG.AimNPCs, function(v) CFG.AimNPCs = v end)

win:Section(combatTab, "Methods (best for most games)")
win:Toggle(combatTab, "Mouse __index layer", CFG.UseMouseIndex, function(v) CFG.UseMouseIndex = v end)
win:Button(combatTab, "Clean Disable (unhook all)", function()
    State.disabled = true
    stopAll()
    ChamsSystem.destroy()
    print("[Obsidian] Disabled.")
end)
win:Button(combatTab, "Re-enable", function()
    State.disabled = false
    startAll()
    print("[Obsidian] Enabled.")
end)

-- visual tab
local visualTab = win:Tab("Visual", "👀")
win:Section(visualTab, "Chams")
win:Toggle(visualTab, "Chams is enabled", CFG.ChamsEnabled, function(v)
    CFG.ChamsEnabled = v
    if not v then ChamsSystem.refresh() end
end)
win:Toggle(visualTab, "Highlights enemies", CFG.ChamsEnemy, function(v) CFG.ChamsEnemy = v end)
win:Toggle(visualTab, "Highlights teammates", CFG.ChamsTeammate, function(v) CFG.ChamsTeammate = v end)
win:Toggle(visualTab, "highlights NPCs", CFG.ChamsNPC, function(v) CFG.ChamsNPC = v end)
win:Toggle(visualTab, "Wall Check", CFG.ChamsWallCheck, function(v)
    CFG.ChamsWallCheck = v
end)
win:Slider(visualTab, "Fill Transparency", 0, 1, CFG.ChamsTransparency, function(v)
    CFG.ChamsTransparency = v
end)
win:Slider(visualTab, "Refresh Hz", 5, 45, CFG.ChamsRefreshHz, function(v)
    ChamsSystem.SetRefreshHz(v)
end)
win:Slider(visualTab, "Max Highlights", 1, 30, CFG.ChamsMax, function(v)
    CFG.ChamsMax = v
end)

win:Section(visualTab, "Colors (click to cycle presets)")
local enemyPresets = {
    Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 140, 60),
    Color3.fromRGB(230, 60, 90), Color3.fromRGB(255, 200, 80),
}
local teammatePresets = {
    Color3.fromRGB(90, 210, 255), Color3.fromRGB(120, 255, 200),
    Color3.fromRGB(160, 190, 255), Color3.fromRGB(100, 240, 255),
}
local npcPresets = {
    Color3.fromRGB(180, 255, 120), Color3.fromRGB(220, 220, 120),
    Color3.fromRGB(160, 255, 180), Color3.fromRGB(200, 240, 90),
}
local ei, ti, ni = 1, 1, 1
win:ColorPicker(visualTab, "Enemy Color", CFG.ChamsEnemyColor, function()
    ei = ei % #enemyPresets + 1
    CFG.ChamsEnemyColor = enemyPresets[ei]
    print("[Obsidian] Enemy color → " .. tostring(CFG.ChamsEnemyColor))
    return CFG.ChamsEnemyColor
end)
win:ColorPicker(visualTab, "Teammate Color", CFG.ChamsTeammateColor, function()
    ti = ti % #teammatePresets + 1
    CFG.ChamsTeammateColor = teammatePresets[ti]
    print("[Obsidian] Teammate color → " .. tostring(CFG.ChamsTeammateColor))
    return CFG.ChamsTeammateColor
end)
win:ColorPicker(visualTab, "NPC Color", CFG.ChamsNPCColor, function()
    ni = ni % #npcPresets + 1
    CFG.ChamsNPCColor = npcPresets[ni]
    print("[Obsidian] NPC color → " .. tostring(CFG.ChamsNPCColor))
    return CFG.ChamsNPCColor
end)
win:Button(visualTab, "Refresh Chams Now", function()
    ChamsSystem.refresh()
    print("[Obsidian] Chams refreshed.")
end)

-- humanizer tab
local humTab = win:Tab("Humanized", "❖")
win:Section(humTab, "Humanization")
win:Toggle(humTab, "Humanization is enabled", CFG.Humanization, function(v) CFG.Humanization = v end)
local humStrength = win:Slider(humTab, "Strength (0–1)", 0, 1, CFG.Strength, function(v) CFG.Strength = v end)
local humJitter = win:Slider(humTab, "Jitter Radius (studs)", 0, 1.5, CFG.JitterRadius, function(v) CFG.JitterRadius = v end)
local humDelayMin = win:Slider(humTab, "Timing Min (ms)", 0, 40, CFG.DelayMinMs, function(v) CFG.DelayMinMs = v end)
local humDelayMax = win:Slider(humTab, "Timing Max (ms)", 0, 60, CFG.DelayMaxMs, function(v) CFG.DelayMaxMs = v end)
local humHysteresis = win:Slider(humTab, "Hysteresis margin", 0, 1, CFG.HysteresisMargin, function(v) CFG.HysteresisMargin = v end)
local humAccCap = win:Slider(humTab, "Accuracy Cap", 0.1, 1, CFG.AccuracyCap, function(v) CFG.AccuracyCap = v end)
win:Button(humTab, "Reset to Default", function()
    humStrength:Set(0.65)
    humJitter:Set(0.35)
    humDelayMin:Set(4)
    humDelayMax:Set(14)
    humHysteresis:Set(0.15)
    humAccCap:Set(0.80)
    print("[Obsidian] Humanization reset.")
end)

-- performance
local perfTab = win:Tab("Perf", "⏱")
win:Section(perfTab, "Performance Budget")
win:Slider(perfTab, "Update Hz", 10, 60, CFG.UpdateHz, function(v)
    CFG.UpdateHz = v; UPDATE_DT = 1 / v
end)
win:Slider(perfTab, "Max Candidates", 4, 64, CFG.MaxCandidates, function(v) CFG.MaxCandidates = v end)
win:Slider(perfTab, "Visibility Throttle (ms)", 0, 300, CFG.VisCheckMinMs, function(v) CFG.VisCheckMinMs = v end)
win:Slider(perfTab, "Score Refresh (ms)", 30, 300, CFG.ScoreRefreshMs, function(v) CFG.ScoreRefreshMs = v end)

win:Section(perfTab, "Info")
win:Button(perfTab, "Print live state to console", function()
    print(string.format(
        "[Obsidian] target=%s score=%.2f shots=%d",
        State.targetModel and State.targetModel.Name or "nil",
        State.score, State.shots))
end)

-- about
local aboutTab = win:Tab("About", "◉")
win:Section(aboutTab, "Universal Silent Aim")
win:Button(aboutTab, "basically its: silent aim + chams + human", function()
    print("[Obsidian] Universal Silent Aim (currently for delta)")
end)

win:SelectTab(combatTab)

print(string.format("[Obsidian] Ready. FOV=%d strength=%.2f chams=%s",
    CFG.FOV, CFG.Strength, tostring(CFG.ChamsEnabled)))

return { Window = win, Config = CFG, State = State, Chams = ChamsSystem }
end, function(e)
    return tostring(e) .. "\n" .. debug.traceback()
end)

if not ok then
    warn("[Obsidian FATAL]\n" .. tostring(result))
    return nil
end

return result
