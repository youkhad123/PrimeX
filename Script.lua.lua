--[[
    PRIMEX v5 | Universal Hub
    Toggle UI: RightShift (rebindable in Settings)
    Features:
      - Aimbot (CFrame / Mouse / Hybrid, Adaptive/Exponential/Spring/Snap, Prediction, Multi-Part, Sticky Lock)
      - Silent Aim (Safe Shot-Cast Filtered __namecall + Mouse.__index, Raycast / CameraRay / Mouse.Hit, STW)
      - Triggerbot (Crosshair / FOV, Hold / Tap) + Recoil Control + Hitbox Expander
      - Bounding-Box ESP (Full / Corners / Fill, Gradient Health, Skeleton, Tracers, Offscreen Arrows, Chams, Radar)
      - Movement (Fly, WalkSpeed, CFrame Speed, JumpPower, Noclip, InfJump, Bhop, ClickTP, Player TP)
      - World & Utility (Fullbright, NoFog, Time, FOV, Zoom Unlock, Perf Boost, Anti-AFK, Server Hop, Config Profiles)
]]

if not game:IsLoaded() then
    pcall(function() game.Loaded:Wait() end)
end

-- ============================================================
-- Services & Environment
-- ============================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local CoreGui = game:GetService("CoreGui")
local HttpService = game:GetService("HttpService")
local TextService = game:GetService("TextService")
local VirtualUser = game:GetService("VirtualUser")
local TeleportService = game:GetService("TeleportService")

local LP = Players.LocalPlayer
while not LP do
    task.wait(0.05)
    LP = Players.LocalPlayer
end
local Camera = Workspace.CurrentCamera

local GENV = _G
pcall(function()
    if type(getgenv) == "function" then
        local g = getgenv()
        if type(g) == "table" then GENV = g end
    end
end)

local safeTypeof = typeof
pcall(function()
    if getfenv then
        local env = getfenv(1)
        if env and type(rawget(env, "__typeof")) == "function" then
            safeTypeof = rawget(env, "__typeof")
        end
    end
end)

local mouseMoveRel = mousemoverel or (Input and Input.MouseMove)
local HAS_DRAWING = false
pcall(function()
    if Drawing and type(Drawing.new) == "function" then
        local probe = Drawing.new("Square")
        probe.Visible = false
        probe:Remove()
        HAS_DRAWING = true
    end
end)

-- Clean up any previous PrimeX instance
pcall(function()
    for _, k in ipairs({ "__PrimeXHub", "__WyvernHub" }) do
        local old = rawget(GENV, k)
        if old and old.Destroy then
            old:Destroy(true)
        end
    end
end)

-- ============================================================
-- UI Library (PrimeX v5 Obsidian + Cyan)
-- ============================================================
local Library = {}
Library.__index = Library

local function hex(h, fallback)
    if safeTypeof(h) == "Color3" then return h end
    local ok, c = pcall(function() return Color3.fromHex(h) end)
    return (ok and c) and c or (fallback or Color3.new(1, 1, 1))
end

local function tween(obj, t, props, style, dir)
    local tw = TweenService:Create(
        obj,
        TweenInfo.new(t or 0.22, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out),
        props
    )
    tw:Play()
    return tw
end

local function make(class, props, children)
    local o = Instance.new(class)
    if props then
        for k, v in pairs(props) do
            if k ~= "Parent" then o[k] = v end
        end
    end
    if children then
        for _, c in ipairs(children) do c.Parent = o end
    end
    if props and props.Parent then o.Parent = props.Parent end
    return o
end

local function corner(r) return make("UICorner", { CornerRadius = UDim.new(0, r) }) end
local function pad(l, r, t, b)
    return make("UIPadding", {
        PaddingLeft = UDim.new(0, l),
        PaddingRight = UDim.new(0, r or l),
        PaddingTop = UDim.new(0, t or l),
        PaddingBottom = UDim.new(0, b or t or l),
    })
end

local function guiParent()
    if type(gethui) == "function" then
        local ok, h = pcall(gethui)
        if ok and h then return h end
    end
    local ok, cg = pcall(function() return CoreGui end)
    if ok and cg then
        local test = pcall(function()
            local f = Instance.new("Folder")
            f.Parent = cg
            f:Destroy()
        end)
        if test then return cg end
    end
    return LP:WaitForChild("PlayerGui")
end

local function textHeight(text, size, fnt, width)
    local h
    pcall(function()
        h = tonumber(TextService:GetTextSize(text, size, fnt, Vector2.new(width, 10000)).Y)
    end)
    if not h or h <= 0 then
        local per = math.max(1, math.floor(width / (size * 0.55)))
        h = math.ceil(math.max(#text, 1) / per) * math.ceil(size * 1.2)
    end
    return math.ceil(h)
end

function Library.new(cfg)
    local self = setmetatable({}, Library)
    cfg = cfg or {}
    self.Config = cfg
    self.Flags = {}
    self.Alive = true
    self.Visible = true
    self.Conns = {}
    self.Pages = {}
    self.TabButtons = {}
    self.Elements = {}
    self.AccentObjs = {}
    self.Setters = {}
    self.Restores = {}
    self.Cards = {}
    self.G = GENV

    local u = tonumber(rawget(GENV, "__PrimeXMenuSize"))
    if not u then
        pcall(function()
            if isfile and readfile and isfile("PrimeX/menu_size.txt") then
                u = tonumber(readfile("PrimeX/menu_size.txt"))
            end
        end)
    end
    self.UserScale = math.clamp(u or 1, 0.55, 1.55)

    local th = cfg.Theme or {}
    self.T = {
        Accent = hex(th.Accent, Color3.fromRGB(56, 189, 248)),
        Accent2 = hex(th.Accent2, Color3.fromRGB(99, 102, 241)),
        Background = hex(th.Background, Color3.fromRGB(9, 9, 12)),
        Surface = hex(th.Surface, Color3.fromRGB(16, 16, 21)),
        Surface2 = hex(th.Surface2, Color3.fromRGB(24, 24, 31)),
        Text = hex(th.Text, Color3.fromRGB(244, 244, 245)),
        SubText = hex(th.SubText, Color3.fromRGB(152, 152, 166)),
        Stroke = hex(th.Stroke, Color3.fromRGB(38, 38, 48)),
    }
    self.R = tonumber(cfg.Corner) or 10
    self.F = Enum.Font.Gotham
    self.FB = Enum.Font.GothamBold
    self.TF = Enum.Font.GothamBlack
    rawset(GENV, "__PrimeXHub", self)
    self:_build()
    return self
end

function Library:_conn(sig, fn)
    local c = sig:Connect(fn)
    table.insert(self.Conns, c)
    return c
end

function Library:_accent(obj, prop)
    table.insert(self.AccentObjs, { obj, prop })
    obj[prop] = self.T.Accent
    return obj
end

function Library:_safe(name, fn, ...)
    if type(fn) ~= "function" then return end
    local args = table.pack(...)
    task.spawn(function()
        local ok, err = pcall(fn, table.unpack(args, 1, args.n))
        if not ok then
            warn("[PrimeX] " .. name .. ": " .. tostring(err))
            if self.Alive then self:Notify("Error: " .. name, tostring(err), 4) end
        end
    end)
end

function Library:_loadSaved(profileName)
    self.Saved = {}
    local name = string.gsub(tostring(profileName or "default"), "[^%w%-_ ]", "")
    if name == "" then name = "default" end
    self.SaveFile = "PrimeX/configs/" .. name .. ".json"
    pcall(function()
        if isfile and readfile and isfile(self.SaveFile) then
            local d = HttpService:JSONDecode(readfile(self.SaveFile))
            if type(d) == "table" then self.Saved = d end
        end
    end)
end

function Library:_save()
    if not self.Alive or self.Config.SaveSettings == false or not self.SaveFile or self.SavePending then return end
    self.SavePending = true
    task.delay(0.75, function()
        self.SavePending = false
        if not self.Alive then return end
        pcall(function()
            if not writefile then return end
            if makefolder and isfolder then
                if not isfolder("PrimeX") then makefolder("PrimeX") end
                if not isfolder("PrimeX/configs") then makefolder("PrimeX/configs") end
            end
            local out = {}
            for k, v in pairs(self.Flags) do
                local ty = type(v)
                if ty == "boolean" or ty == "number" or ty == "string" then
                    out[k] = v
                end
            end
            writefile(self.SaveFile, HttpService:JSONEncode(out))
        end)
    end)
end

function Library:_build()
    local cfg, T, R = self.Config, self.T, self.R
    local gui = make("ScreenGui", {
        Name = "PrimeX_v5_" .. tostring(math.random(1000, 9999)),
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        IgnoreGuiInset = true,
        DisplayOrder = 999,
    })
    pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
    gui.Parent = guiParent()
    self.Gui = gui

    local inset = 0
    pcall(function() inset = tonumber(GuiService:GetGuiInset().Y) or 0 end)
    self.Inset = inset

    local sx = (cfg.Size and tonumber(cfg.Size.X)) or 680
    local sy = (cfg.Size and tonumber(cfg.Size.Y)) or 480
    local main = make("Frame", {
        Name = "Main",
        Parent = gui,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, math.floor(inset / 2)),
        Size = UDim2.fromOffset(sx, sy),
        BackgroundColor3 = T.Background,
        BorderSizePixel = 0,
        ClipsDescendants = false,
    }, { corner(R) })
    self.Main = main

    local scale = make("UIScale", { Parent = main })
    self.Scale = scale
    self.DesignW, self.DesignH = sx, sy
    self.BaseScale = 1
    if Workspace.CurrentCamera then
        self:_conn(Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), function() self:_layout() end)
    end

    local stroke = make("UIStroke", { Parent = main, Thickness = 1.2, Transparency = 0.25, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
    self:_accent(stroke, "Color")
    self.MainStroke = stroke

    -- Subtle outer glow
    for i = 1, 2 do
        local g = make("Frame", {
            Parent = main,
            Size = UDim2.new(1, i * 8, 1, i * 8),
            Position = UDim2.fromOffset(-i * 4, -i * 4),
            BackgroundTransparency = 1,
            ZIndex = 0,
        }, { corner(R + i * 4) })
        self:_accent(make("UIStroke", { Parent = g, Thickness = 2, Transparency = 0.72 + i * 0.1 }), "Color")
    end

    -- Header
    local header = make("Frame", {
        Parent = main,
        Size = UDim2.new(1, 0, 0, 50),
        BackgroundColor3 = T.Surface,
        BorderSizePixel = 0,
        ZIndex = 2,
    }, { corner(R) })
    make("Frame", {
        Parent = header,
        Size = UDim2.new(1, 0, 0, R),
        Position = UDim2.new(0, 0, 1, -R),
        BackgroundColor3 = T.Surface,
        BorderSizePixel = 0,
        ZIndex = 2,
    })
    local accentLine = make("Frame", {
        Parent = header,
        Size = UDim2.new(1, 0, 0, 2),
        Position = UDim2.new(0, 0, 1, 0),
        BorderSizePixel = 0,
        ZIndex = 3,
        BackgroundColor3 = Color3.new(1, 1, 1),
    })
    make("UIGradient", {
        Parent = accentLine,
        Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, T.Accent), ColorSequenceKeypoint.new(1, T.Accent2) }),
    })

    -- Brand badge
    local brandBox = make("Frame", {
        Parent = header,
        Position = UDim2.fromOffset(12, 9),
        Size = UDim2.fromOffset(32, 32),
        BackgroundColor3 = T.Surface2,
        BorderSizePixel = 0,
        ZIndex = 3,
    }, { corner(8) })
    self:_accent(make("UIStroke", { Parent = brandBox, Thickness = 1.2, Transparency = 0.2 }), "Color")
    local brandLbl = make("TextLabel", {
        Parent = brandBox,
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Font = self.TF,
        Text = "PX",
        TextSize = 14,
        TextColor3 = Color3.new(1, 1, 1),
        ZIndex = 4,
    })
    make("UIGradient", { Parent = brandLbl, Rotation = 90, Color = ColorSequence.new(T.Text, T.Accent) })

    local title = make("TextLabel", {
        Parent = header,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(54, 7),
        Size = UDim2.new(1, -140, 0, 21),
        Font = self.TF,
        Text = cfg.Title or "PRIMEX v5",
        TextSize = 17,
        TextColor3 = Color3.new(1, 1, 1),
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 3,
    })
    make("UIGradient", { Parent = title, Color = ColorSequence.new(T.Text, T.Accent) })

    make("TextLabel", {
        Parent = header,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(54, 27),
        Size = UDim2.new(1, -140, 0, 15),
        Font = self.F,
        Text = cfg.Subtitle or "universal combat & visual suite",
        TextSize = 11,
        TextColor3 = T.SubText,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 3,
    })

    local function hbtn(txt, x)
        local b = make("TextButton", {
            Parent = header,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, x, 0.5, 0),
            Size = UDim2.fromOffset(28, 28),
            BackgroundColor3 = T.Surface2,
            Text = txt,
            Font = self.FB,
            TextSize = 15,
            TextColor3 = T.Text,
            AutoButtonColor = false,
            ZIndex = 4,
        }, { corner(7) })
        b.MouseEnter:Connect(function() tween(b, 0.14, { BackgroundColor3 = T.Accent }) end)
        b.MouseLeave:Connect(function() tween(b, 0.14, { BackgroundColor3 = T.Surface2 }) end)
        return b
    end
    local closeB = hbtn("×", -10)
    local minB = hbtn("–", -44)
    closeB.MouseButton1Click:Connect(function() self:Destroy() end)
    minB.MouseButton1Click:Connect(function() self:SetVisible(false) end)

    -- Smooth dragging
    do
        local dragging, start, startPos
        self:_conn(header.InputBegan, function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                dragging, start, startPos = true, i.Position, main.Position
                i.Changed:Connect(function()
                    if i.UserInputState == Enum.UserInputState.End then dragging = false end
                end)
            end
        end)
        self:_conn(UIS.InputChanged, function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
                local d = (i.Position - start)
                main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
            end
        end)
    end

    -- Sidebar + Content
    local side = make("Frame", {
        Parent = main,
        Position = UDim2.fromOffset(10, 60),
        Size = UDim2.new(0, 152, 1, -70),
        BackgroundColor3 = T.Surface,
        BorderSizePixel = 0,
    }, { corner(R) })
    self.Side = side
    self.SideW = 152

    local searchFrame = make("Frame", {
        Parent = side,
        Position = UDim2.fromOffset(8, 8),
        Size = UDim2.new(1, -16, 0, 30),
        BackgroundColor3 = T.Surface2,
        BorderSizePixel = 0,
    }, { corner(7) })
    make("UIStroke", { Parent = searchFrame, Color = T.Stroke, Thickness = 1 })
    local sb = make("TextBox", {
        Parent = searchFrame,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(10, 0),
        Size = UDim2.new(1, -16, 1, 0),
        Font = self.F,
        Text = "",
        PlaceholderText = "Search features...",
        PlaceholderColor3 = T.SubText,
        TextColor3 = T.Text,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false,
    })
    self.SearchBox = sb
    sb:GetPropertyChangedSignal("Text"):Connect(function() self:_filter() end)

    local tabBar = make("ScrollingFrame", {
        Parent = side,
        Position = UDim2.fromOffset(0, 44),
        Size = UDim2.new(1, 0, 1, -50),
        BackgroundTransparency = 1,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = T.Accent,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        BorderSizePixel = 0,
    }, {
        make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }),
        pad(8, 8, 2, 4),
    })

    local content = make("Frame", {
        Parent = main,
        Position = UDim2.fromOffset(172, 60),
        Size = UDim2.new(1, -182, 1, -70),
        BackgroundTransparency = 1,
    })
    self.TabBar, self.Content = tabBar, content

    -- Resize grip
    do
        local grip = make("TextButton", {
            Parent = main,
            AnchorPoint = Vector2.new(1, 1),
            Position = UDim2.new(1, -3, 1, -3),
            Size = UDim2.fromOffset(20, 20),
            BackgroundTransparency = 1,
            Text = "◢",
            Font = self.FB,
            TextSize = 12,
            TextColor3 = T.SubText,
            TextTransparency = 0.45,
            AutoButtonColor = false,
            ZIndex = 20,
        })
        local dragging, start, startU, startPhys
        self:_conn(grip.InputBegan, function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                dragging, start, startU = true, i.Position, self.UserScale
                startPhys = (main.Size.X.Offset + main.Size.Y.Offset) / 2 * self.BaseScale
            end
        end)
        self:_conn(UIS.InputChanged, function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
                local d = i.Position - start
                self:SetMenuSize(startU * math.max(startPhys + d.X + d.Y, 60) / math.max(startPhys, 1), true)
            end
        end)
        self:_conn(UIS.InputEnded, function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
                dragging = false
                self:SetMenuSize(self.UserScale, false)
            end
        end)
    end
    self:_layout()

    -- Notifications
    self.NotifHolder = make("Frame", {
        Parent = gui,
        AnchorPoint = Vector2.new(1, 1),
        Position = UDim2.new(1, -16, 1, -16),
        Size = UDim2.fromOffset(296, 480),
        BackgroundTransparency = 1,
    }, {
        make("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
    })

    self.ToggleKey = cfg.ToggleKey or "RightShift"
    self:_conn(UIS.InputBegan, function(i, gp)
        if gp then return end
        if i.KeyCode.Name == self.ToggleKey then self:SetVisible(not self.Visible) end
    end)

    if UIS.TouchEnabled then
        local mb = make("TextButton", {
            Parent = gui,
            Position = UDim2.new(0, 18, 0.35, 0),
            Size = UDim2.fromOffset(48, 48),
            BackgroundColor3 = T.Background,
            Text = "PX",
            Font = self.TF,
            TextSize = 16,
            TextColor3 = T.Accent,
            AutoButtonColor = false,
            ZIndex = 50,
        }, { corner(12) })
        self:_accent(make("UIStroke", { Parent = mb, Thickness = 1.8 }), "Color")
        mb.MouseButton1Click:Connect(function() self:SetVisible(not self.Visible) end)
    end
end

function Library:_layout()
    if not self.Main then return end
    local vx, vy = 1280, 720
    pcall(function()
        local vp = Workspace.CurrentCamera.ViewportSize
        if vp.X > 0 and vp.Y > 0 then vx, vy = vp.X, vp.Y end
    end)
    local ax, ay = math.max(vx - 24, 240), math.max(vy - (self.Inset or 0) - 24, 180)
    local W, H = self.DesignW or 680, self.DesignH or 480
    local fit = math.min(ax / W, ay / H)
    local e = math.max((self.UserScale or 1) * math.min(fit, 1), 0.6)
    local w = math.floor(math.min(W, math.max(380, ax / e)))
    local h = math.floor(math.min(H, math.max(260, ay / e)))
    e = math.min(e, ax / w, ay / h)
    self.Main.Size = UDim2.fromOffset(w, h)
    self.W, self.H = w, h
    local sw = w < 520 and 126 or 152
    self.SideW = sw
    self.Side.Size = UDim2.new(0, sw, 1, -70)
    self.Content.Position = UDim2.fromOffset(sw + 20, 60)
    self.Content.Size = UDim2.new(1, -(sw + 30), 1, -70)
    self.BaseScale = e
    if self.Visible and self.Scale then self.Scale.Scale = e end
    for _, c in ipairs(self.Cards) do self:_fitCard(c) end
end

function Library:SetMenuSize(u, live)
    u = math.clamp(tonumber(u) or 1, 0.55, 1.55)
    self.UserScale = u
    self:_layout()
    local s = self.Setters and self.Setters["Menu Size"]
    if s then s(math.floor(u * 100 + 0.5), false) end
    pcall(function() rawset(GENV, "__PrimeXMenuSize", u) end)
    if not live then
        task.delay(0.5, function()
            pcall(function()
                if writefile then
                    if makefolder and isfolder and not isfolder("PrimeX") then makefolder("PrimeX") end
                    writefile("PrimeX/menu_size.txt", tostring(self.UserScale))
                end
            end)
        end)
    end
end

function Library:SetVisible(v)
    if not self.Alive then return end
    self.Visible = v
    if v then
        self.Main.Visible = true
        self.Scale.Scale = self.BaseScale * 0.9
        tween(self.Scale, 0.24, { Scale = self.BaseScale }, Enum.EasingStyle.Back)
    else
        local tw = tween(self.Scale, 0.16, { Scale = self.BaseScale * 0.9 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
        tw.Completed:Connect(function()
            if not self.Visible and self.Main then self.Main.Visible = false end
        end)
    end
end

function Library:Notify(title, text, dur)
    if not self.Alive then return end
    dur = dur or 3.5
    local T, R = self.T, math.min(self.R, 10)
    local card = make("Frame", { Parent = self.NotifHolder, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 })
    local inner = make("Frame", {
        Parent = card,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        Position = UDim2.fromOffset(320, 0),
        BackgroundColor3 = T.Surface,
        BorderSizePixel = 0,
    }, { corner(R), pad(14, 12, 10, 12) })
    self:_accent(make("UIStroke", { Parent = inner, Thickness = 1, Transparency = 0.25 }), "Color")
    make("UIListLayout", { Parent = inner, Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder })
    make("TextLabel", { Parent = inner, LayoutOrder = 1, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Font = self.FB, Text = tostring(title or "PrimeX"), TextSize = 13, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left })
    make("TextLabel", { Parent = inner, LayoutOrder = 2, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Font = self.F, Text = tostring(text or ""), TextSize = 12, TextWrapped = true, TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Left })
    local bar = make("Frame", { Parent = card, Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, -2), BorderSizePixel = 0 })
    self:_accent(bar, "BackgroundColor3")
    tween(inner, 0.32, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Back)
    tween(bar, dur, { Size = UDim2.new(0, 0, 0, 2) }, Enum.EasingStyle.Linear)
    task.delay(dur, function()
        if not card.Parent then return end
        local tw = tween(inner, 0.24, { Position = UDim2.fromOffset(320, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
        tw.Completed:Connect(function() card:Destroy() end)
    end)
end

function Library:_tab(name)
    if self.Pages[name] then return self.Pages[name] end
    local T, R = self.T, self.R
    local order = 0
    for _ in pairs(self.Pages) do order += 1 end

    local page = make("ScrollingFrame", {
        Parent = self.Content,
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = T.Accent,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false,
    }, {
        make("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }),
        pad(2, 8, 2, 8),
    })

    local btn = make("TextButton", {
        Parent = self.TabBar,
        LayoutOrder = order,
        Size = UDim2.new(1, 0, 0, 34),
        BackgroundColor3 = T.Surface2,
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
    }, { corner(math.min(R, 8)) })
    make("TextLabel", {
        Name = "L",
        Parent = btn,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(14, 0),
        Size = UDim2.new(1, -20, 1, 0),
        Text = name,
        Font = self.FB,
        TextSize = 13,
        TextColor3 = T.SubText,
        TextXAlignment = Enum.TextXAlignment.Left,
    })
    local ind = make("Frame", {
        Name = "I",
        Parent = btn,
        Position = UDim2.new(0, 4, 0.5, -8),
        Size = UDim2.fromOffset(3, 16),
        BorderSizePixel = 0,
        BackgroundTransparency = 1,
    }, { corner(2) })
    self:_accent(ind, "BackgroundColor3")

    local entry = { Page = page, Button = btn, Order = order }
    self.Pages[name] = entry
    btn.MouseButton1Click:Connect(function() self:SelectTab(name) end)
    if not self.Current then self:SelectTab(name) end
    return entry
end

function Library:SelectTab(name)
    local T = self.T
    for n, e in pairs(self.Pages) do
        local on = (n == name)
        e.Page.Visible = on
        tween(e.Button, 0.18, { BackgroundTransparency = on and 0 or 1 })
        tween(e.Button.L, 0.18, { TextColor3 = on and T.Text or T.SubText, Position = UDim2.fromOffset(on and 18 or 14, 0) })
        tween(e.Button.I, 0.18, { BackgroundTransparency = on and 0 or 1 })
    end
    if self.Pages[name] then
        local p = self.Pages[name].Page
        p.Position = UDim2.fromOffset(0, 8)
        tween(p, 0.22, { Position = UDim2.fromOffset(0, 0) })
    end
    self.Current = name
    self:_filter()
end

function Library:_filter()
    local q = self.SearchBox and string.lower(self.SearchBox.Text) or ""
    for _, el in ipairs(self.Elements) do
        if el.Tab == self.Current then
            el.Frame.Visible = (q == "") or (string.find(string.lower(el.Name), q, 1, true) ~= nil)
        end
    end
end

function Library:_card(page, name, desc, opts)
    opts = opts or {}
    local T, R = self.T, self.R
    local hasDesc = desc and desc ~= ""
    local f = make("Frame", {
        Parent = page,
        Size = UDim2.new(1, 0, 0, hasDesc and 52 or 40),
        BackgroundColor3 = T.Surface,
        BorderSizePixel = 0,
        ClipsDescendants = true,
    }, { corner(math.min(R, 9)) })
    local st = make("UIStroke", { Parent = f, Color = T.Stroke, Thickness = 1, Transparency = 0.25 })
    f.MouseEnter:Connect(function() tween(st, 0.16, { Color = T.Accent, Transparency = 0.35 }) end)
    f.MouseLeave:Connect(function() tween(st, 0.16, { Color = T.Stroke, Transparency = 0.25 }) end)

    local title = make("TextLabel", {
        Parent = f,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(14, 10),
        Size = UDim2.new(1, -(14 + (opts.reserve or 70)), 0, 18),
        Font = self.FB,
        Text = name,
        TextSize = 13,
        TextWrapped = true,
        TextColor3 = T.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
    })
    local d
    if hasDesc then
        d = make("TextLabel", {
            Parent = f,
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(14, 30),
            Size = UDim2.new(1, -(14 + (opts.descReserve or opts.reserve or 70)), 0, 14),
            Font = self.F,
            Text = desc,
            TextSize = 11,
            TextWrapped = true,
            TextColor3 = T.SubText,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top,
        })
    end
    local c = {
        Frame = f, Title = title, Desc = d, Name = name, DescText = desc,
        Reserve = opts.reserve or 70, DescReserve = opts.descReserve or opts.reserve or 70,
        Bottom = opts.bottom or 0, OnFit = opts.onFit, Stack = opts.stack, OnStack = opts.onStack,
    }
    table.insert(self.Cards, c)
    self:_fitCard(c)
    return f, c
end

function Library:_fitCard(c)
    local cw = (self.W or 680) - (self.SideW or 152) - 42
    local stacked = c.Stack ~= nil and (cw - 14 - c.Reserve) < 150
    local reserve = stacked and 14 or c.Reserve
    local descReserve = stacked and 14 or c.DescReserve
    local tw = math.max(cw - 14 - reserve, 60)
    local th = textHeight(c.Name, 13, self.FB, tw)
    c.Title.Size = UDim2.new(1, -(14 + reserve), 0, th)
    local y = 10 + th
    if c.Desc then
        local dw = math.max(cw - 14 - descReserve, 60)
        local dh = textHeight(c.DescText, 11, self.F, dw)
        c.Desc.Position = UDim2.fromOffset(14, y + 3)
        c.Desc.Size = UDim2.new(1, -(14 + descReserve), 0, dh)
        y = y + 3 + dh
    end
    local sy
    if stacked then
        sy = y + 8
        y = sy + c.Stack
    end
    local h = math.max(y + 10 + c.Bottom, c.Desc and 52 or 40)
    if th <= 18 and not c.Desc and not stacked then
        c.Title.Position = UDim2.fromOffset(14, 0)
        c.Title.Size = UDim2.new(1, -(14 + reserve), 0, h - c.Bottom)
    else
        c.Title.Position = UDim2.fromOffset(14, 10)
    end
    c.Height = h
    if c.OnStack then c.OnStack(stacked, sy) end
    if c.OnFit then c.OnFit(h, c) else c.Frame.Size = UDim2.new(1, 0, 0, h) end
end

function Library:_element(e)
    local T, R = self.T, self.R
    local tabName = e.Tab or "Main"
    local page = self:_tab(tabName).Page
    local name = e.Name or e.Type
    local f

    if e.Type == "Section" then
        f = make("Frame", { Parent = page, Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1 })
        local l = make("TextLabel", {
            Parent = f, BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 6), Size = UDim2.new(1, -8, 0, 18),
            Font = self.FB, Text = string.upper(name), TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
        })
        self:_accent(l, "TextColor3")
    elseif e.Type == "Label" then
        f = make("Frame", {
            Parent = page, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = T.Surface, BackgroundTransparency = 0.25, BorderSizePixel = 0,
        }, { corner(math.min(R, 9)), pad(12, 12, 9, 9) })
        make("TextLabel", {
            Parent = f, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            Font = self.F, Text = name, TextSize = 12, TextWrapped = true, TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Left,
        })
    elseif e.Type == "Button" then
        f = self:_card(page, name, e.Desc, { reserve = 44 })
        local icon = make("TextLabel", { Parent = f, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, Text = "›", Font = self.FB, TextSize = 20 })
        self:_accent(icon, "TextColor3")
        local b = make("TextButton", { Parent = f, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 3 })
        b.MouseButton1Click:Connect(function()
            tween(icon, 0.1, { Position = UDim2.new(1, -8, 0.5, 0) }).Completed:Connect(function()
                tween(icon, 0.16, { Position = UDim2.new(1, -14, 0.5, 0) })
            end)
            self:_safe(name, e.Callback)
        end)
    elseif e.Type == "Toggle" then
        f = self:_card(page, name, e.Desc, { reserve = 70 })
        local sw = make("Frame", { Parent = f, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(42, 22), BackgroundColor3 = T.Surface2, BorderSizePixel = 0 }, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
        local swStroke = make("UIStroke", { Parent = sw, Color = T.Stroke, Thickness = 1 })
        local knob = make("Frame", { Parent = sw, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = T.SubText, BorderSizePixel = 0 }, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
        local state = false
        local function set(v, silent)
            state = (v == true)
            self.Flags[name] = state
            self:_save()
            tween(sw, 0.2, { BackgroundColor3 = state and T.Accent or T.Surface2 })
            tween(swStroke, 0.2, { Color = state and T.Accent or T.Stroke })
            tween(knob, 0.22, {
                Position = state and UDim2.new(1, -19, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
                BackgroundColor3 = state and Color3.new(1, 1, 1) or T.SubText,
            }, Enum.EasingStyle.Back)
            if silent then return end
            if state then self:_safe(name, e.On) else self:_safe(name, e.Off) end
        end
        self.Setters[name] = set
        local b = make("TextButton", { Parent = f, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 3 })
        b.MouseButton1Click:Connect(function() set(not state) end)
        self.Flags[name] = false
        local sv = self.Saved and self.Saved[name]
        if sv == nil then sv = e.Default end
        if sv then task.defer(set, true) end
    elseif e.Type == "Slider" then
        f = self:_card(page, name, e.Desc, { reserve = 84, descReserve = 14, bottom = 20 })
        local mn, mx = tonumber(e.Min) or 0, tonumber(e.Max) or 100
        if mx <= mn then mx = mn + 1 end
        local dec = tonumber(e.Decimals) or 0
        local valL = make("TextLabel", { Parent = f, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 8), Size = UDim2.fromOffset(70, 20), BackgroundTransparency = 1, Font = self.FB, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right })
        self:_accent(valL, "TextColor3")
        local track = make("Frame", { Parent = f, Position = UDim2.new(0, 14, 1, -16), Size = UDim2.new(1, -28, 0, 6), BackgroundColor3 = T.Surface2, BorderSizePixel = 0 }, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
        local fill = make("Frame", { Parent = track, Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 }, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
        self:_accent(fill, "BackgroundColor3")
        local dot = make("Frame", { Parent = fill, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(13, 13), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
        local value
        local function set(v, fire)
            local m = 10 ^ dec
            v = math.clamp(math.floor(v * m + 0.5) / m, mn, mx)
            if v == value then return end
            value = v
            self.Flags[name] = v
            valL.Text = tostring(v)
            if fire ~= false then self:_save() end
            tween(fill, 0.08, { Size = UDim2.fromScale((v - mn) / (mx - mn), 1) }, Enum.EasingStyle.Linear)
            if fire ~= false then self:_safe(name, e.Callback, v) end
        end
        self.Setters[name] = set
        local startV = tonumber(e.Default) or mn
        local saved = not e.Internal and self.Saved and tonumber(self.Saved[name])
        set(startV, false)
        if saved and saved ~= startV then task.defer(set, saved) end
        if not e.Internal then
            table.insert(self.Restores, function() if value ~= startV then self:_safe(name, e.Callback, startV) end end)
        end
        local dragging = false
        local function upd(x)
            local rel = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
            set(mn + (mx - mn) * rel)
        end
        local hit = make("TextButton", { Parent = f, Position = UDim2.new(0, 8, 1, -28), Size = UDim2.new(1, -16, 0, 28), BackgroundTransparency = 1, Text = "", ZIndex = 3 })
        hit.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                tween(dot, 0.12, { Size = UDim2.fromOffset(17, 17) })
                upd(i.Position.X)
            end
        end)
        self:_conn(UIS.InputChanged, function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then upd(i.Position.X) end
        end)
        self:_conn(UIS.InputEnded, function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
                dragging = false
                tween(dot, 0.12, { Size = UDim2.fromOffset(13, 13) })
            end
        end)
    elseif e.Type == "Keybind" then
        local kb, card
        f, card = self:_card(page, name, e.Desc, {
            reserve = 100, stack = 26,
            onStack = function(st, y)
                if not kb then return end
                if st then kb.AnchorPoint = Vector2.new(0, 0); kb.Position = UDim2.fromOffset(14, y)
                else kb.AnchorPoint = Vector2.new(1, 0.5); kb.Position = UDim2.new(1, -12, 0.5, 0) end
            end,
        })
        local key = (self.Saved and type(self.Saved[name]) == "string" and self.Saved[name]) or e.Key or "None"
        if key ~= e.Key and e.OnChange and key ~= "None" then e.OnChange(key) end
        kb = make("TextButton", {
            Parent = f, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
            Size = UDim2.fromOffset(0, 25), AutomaticSize = Enum.AutomaticSize.X,
            BackgroundColor3 = T.Surface2, Font = self.FB, TextSize = 11, TextColor3 = T.Text, Text = key, AutoButtonColor = false, ZIndex = 3,
        }, { corner(6), pad(10, 10, 0, 0) })
        self:_accent(make("UIStroke", { Parent = kb, Thickness = 1, Transparency = 0.4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }), "Color")
        self:_fitCard(card)
        local waiting = false
        self.Flags[name] = key
        kb.MouseButton1Click:Connect(function() waiting = true; kb.Text = "..." end)
        self:_conn(UIS.InputBegan, function(i, gp)
            if waiting then
                if i.UserInputType == Enum.UserInputType.Keyboard then
                    waiting = false
                    key = (i.KeyCode == Enum.KeyCode.Escape or i.KeyCode == Enum.KeyCode.Backspace) and "None" or i.KeyCode.Name
                    kb.Text = key
                    self.Flags[name] = key
                    self:_save()
                    if e.OnChange then e.OnChange(key) end
                end
                return
            end
            if gp or key == "None" then return end
            if i.KeyCode.Name == key then
                tween(kb, 0.1, { BackgroundColor3 = T.Accent }).Completed:Connect(function() tween(kb, 0.25, { BackgroundColor3 = T.Surface2 }) end)
                self:_safe(name, e.Callback)
            end
        end)
    elseif e.Type == "Textbox" then
        local tb, card
        f, card = self:_card(page, name, e.Desc, {
            reserve = 186, stack = 28,
            onStack = function(st, y)
                if not tb then return end
                if st then tb.AnchorPoint = Vector2.new(0, 0); tb.Position = UDim2.fromOffset(14, y); tb.Size = UDim2.new(1, -28, 0, 26)
                else tb.AnchorPoint = Vector2.new(1, 0.5); tb.Position = UDim2.new(1, -12, 0.5, 0); tb.Size = UDim2.fromOffset(160, 25) end
            end,
        })
        tb = make("TextBox", {
            Parent = f, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(160, 25),
            BackgroundColor3 = T.Surface2, Font = self.F, TextSize = 12, TextColor3 = T.Text,
            PlaceholderText = e.Placeholder or "Type...", PlaceholderColor3 = T.SubText, Text = "", ClearTextOnFocus = false, ZIndex = 3,
        }, { corner(6), pad(8, 8, 0, 0) })
        local st = make("UIStroke", { Parent = tb, Color = T.Stroke, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
        self:_fitCard(card)
        if self.Saved and type(self.Saved[name]) == "string" then tb.Text = self.Saved[name]; self.Flags[name] = tb.Text end
        tb.Focused:Connect(function() tween(st, 0.16, { Color = T.Accent }) end)
        tb.FocusLost:Connect(function(enter)
            tween(st, 0.16, { Color = T.Stroke })
            self.Flags[name] = tb.Text
            self:_save()
            if enter or e.FireOnLeave then self:_safe(name, e.Callback, tb.Text) end
        end)
    elseif e.Type == "Dropdown" then
        local opts = e.Options or {}
        local baseH, cur, arrow, list, hb = 40, nil, nil, nil, nil
        local open = false
        local sY
        local function apply(h, c)
            baseH = h
            if cur then
                if sY then
                    cur.AnchorPoint = Vector2.new(0, 0); cur.Position = UDim2.fromOffset(14, sY); cur.Size = UDim2.new(1, -50, 0, 24); cur.TextXAlignment = Enum.TextXAlignment.Left
                    arrow.Position = UDim2.new(1, -12, 0, sY); arrow.Size = UDim2.fromOffset(18, 24)
                else
                    cur.AnchorPoint = Vector2.new(1, 0); cur.Position = UDim2.new(1, -34, 0, 0); cur.Size = UDim2.fromOffset(145, h); cur.TextXAlignment = Enum.TextXAlignment.Right
                    arrow.Position = UDim2.new(1, -12, 0, 0); arrow.Size = UDim2.fromOffset(18, h)
                end
                list.Position = UDim2.fromOffset(8, h)
                hb.Size = UDim2.new(1, 0, 0, h)
            end
            local fr = (c and c.Frame) or f
            if fr then fr.Size = UDim2.new(1, 0, 0, h + (open and (#opts * 29 + 8) or 0)) end
        end
        local card
        f, card = self:_card(page, name, e.Desc, { reserve = 175, onFit = apply, stack = 26, onStack = function(st, y) sY = st and y or nil end })
        cur = make("TextLabel", { Parent = f, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -34, 0, 0), Size = UDim2.fromOffset(145, baseH), BackgroundTransparency = 1, Font = self.F, TextSize = 12, TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd, Text = "" })
        arrow = make("TextLabel", { Parent = f, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.fromOffset(18, baseH), BackgroundTransparency = 1, Font = self.FB, TextSize = 13, Text = "▾" })
        self:_accent(arrow, "TextColor3")
        list = make("Frame", { Parent = f, Position = UDim2.fromOffset(8, baseH), Size = UDim2.new(1, -16, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, {
            make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
            pad(0, 0, 0, 8),
        })
        local btns = {}
        local function set(o, fire)
            cur.Text = tostring(o)
            self.Flags[name] = o
            if fire ~= false then self:_save() end
            for k, b in pairs(btns) do tween(b, 0.14, { BackgroundColor3 = (k == o) and T.Accent or T.Surface2 }) end
            if fire ~= false then self:_safe(name, e.Callback, o) end
        end
        self.Setters[name] = set
        local function toggle()
            open = not open
            local h = baseH + (open and (#opts * 29 + 8) or 0)
            tween(f, 0.24, { Size = UDim2.new(1, 0, 0, h) })
            tween(arrow, 0.24, { Rotation = open and 180 or 0 })
        end
        for idx, o in ipairs(opts) do
            local b = make("TextButton", { Parent = list, LayoutOrder = idx, Size = UDim2.new(1, 0, 0, 25), BackgroundColor3 = T.Surface2, Font = self.F, TextSize = 12, TextColor3 = T.Text, Text = tostring(o), AutoButtonColor = false }, { corner(6) })
            btns[o] = b
            b.MouseButton1Click:Connect(function() set(o); toggle() end)
        end
        hb = make("TextButton", { Parent = f, Size = UDim2.new(1, 0, 0, baseH), BackgroundTransparency = 1, Text = "", ZIndex = 3 })
        hb.MouseButton1Click:Connect(toggle)
        self:_fitCard(card)
        local sv = self.Saved and self.Saved[name]
        if sv ~= nil and table.find(opts, sv) then task.defer(set, sv)
        elseif e.Default and e.Default ~= "" then set(e.Default, false) else cur.Text = "Select..." end
    else
        return
    end

    table.insert(self.Elements, { Name = name, Tab = tabName, Frame = f })
    f.LayoutOrder = #self.Elements
end

function Library:Build(elements, tabsOrder)
    self:_loadSaved("default")
    for _, t in ipairs(tabsOrder or {}) do self:_tab(t) end
    for _, e in ipairs(elements or {}) do
        local ok, err = pcall(function() self:_element(e) end)
        if not ok then warn("[PrimeX UI] element " .. tostring(e.Name) .. ": " .. tostring(err)) end
    end

    -- Built-in Settings Tab
    local st = "Settings"
    self:_element({ Type = "Section", Name = "Hub & Interface", Tab = st })
    self:_element({ Type = "Slider", Name = "Menu Size", Desc = "Scale the hub window", Tab = st, Min = 55, Max = 155, Default = math.floor(self.UserScale * 100 + 0.5), Internal = true, Callback = function(v) self:SetMenuSize(v / 100, false) end })
    self:_element({ Type = "Keybind", Name = "Toggle Key", Tab = st, Key = self.ToggleKey, Callback = function() end, OnChange = function(k) if k ~= "None" then self.ToggleKey = k end end })
    self:_element({ Type = "Button", Name = "Reset Saved Config", Desc = "Clears saved toggles and sliders for next load", Tab = st, Callback = function()
        pcall(function() if delfile and self.SaveFile and isfile and isfile(self.SaveFile) then delfile(self.SaveFile) end end)
        self:Notify("PrimeX", "Saved config cleared", 3)
    end })
    self:_element({ Type = "Button", Name = "Unload PrimeX", Desc = "Disables all features, restores state, and removes the hub", Tab = st, Callback = function() self:Destroy() end })

    if tabsOrder and tabsOrder[1] and self.Pages[tabsOrder[1]] then
        self:SelectTab(tabsOrder[1])
    end

    self.Visible = false
    self:SetVisible(true)
    self:Notify("PrimeX v5", "Loaded! Toggle key: " .. self.ToggleKey, 3.5)
end

function Library:Set(name, value)
    local s = self.Setters[name]
    if s then s(value) end
end

function Library:Destroy(instant)
    if not self.Alive then return end
    self.Alive = false
    for n, v in pairs(self.Flags) do
        if v == true and self.Setters[n] then pcall(self.Setters[n], false) end
    end
    for _, r in ipairs(self.Restores) do pcall(r) end
    for _, c in ipairs(self.Conns) do pcall(function() c:Disconnect() end) end
    table.clear(self.Conns)
    pcall(function() if rawget(GENV, "__PrimeXHub") == self then rawset(GENV, "__PrimeXHub", nil) end end)
    if self.Gui then
        if instant then
            self.Gui:Destroy()
        else
            local tw = tween(self.Scale, 0.18, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
            tw.Completed:Connect(function() if self.Gui then self.Gui:Destroy() end end)
        end
    end
    if self.OnDestroy then pcall(self.OnDestroy) end
end

-- ============================================================
-- Game Detection (Non-Blocking, Zero Startup Lag)
-- ============================================================
local gameName = "Universal"
task.spawn(function()
    pcall(function()
        local info = game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId)
        if type(info) == "table" and info.Name then gameName = tostring(info.Name) end
    end)
end)

local Hub = Library.new({
    Title = "PRIMEX v5",
    Subtitle = "pro combat, silent aim, bounding-box esp & movement",
    Corner = 10,
    Size = { X = 680, Y = 480 },
    ToggleKey = "RightShift",
})

-- ============================================================
-- Janitor
-- ============================================================
local Janitor = { list = {} }
function Janitor:Add(x)
    table.insert(self.list, x)
    return x
end
function Janitor:Clean()
    local list = self.list
    self.list = {}
    for i = #list, 1, -1 do
        local x = list[i]
        pcall(function()
            local t = safeTypeof(x)
            if t == "function" then x()
            elseif t == "RBXScriptConnection" then x:Disconnect()
            elseif t == "Instance" then x:Destroy()
            elseif t == "thread" then task.cancel(x)
            elseif x.Remove then x:Remove()
            elseif x.Destroy then x:Destroy() end
        end)
    end
end

-- ============================================================
-- Live Settings & State
-- ============================================================
local D = {
    -- Aimbot
    aimbot = false, aimMode = "CFrame", aimActivation = "Hold RMB", aimPart = "Auto",
    aimPriority = "Closest to crosshair", stickyTarget = true, targetNPCs = false,
    aimFOV = 160, aimRange = 1200, showFOV = true, fovAnchor = "Auto",
    aimSmoothMode = "Adaptive", aimSmooth = 4, aimTrack = 0.92, aimFilter = 30,
    aimMaxSpeed = 0, aimDeadzone = 0.08, aimHuman = 0, autoCal = true, aimSens = 1.0,
    teamCheck = true, wallCheck = true, ignoreFF = true,
    prediction = true, predLatency = 0.04, projSpeed = 0,
    -- Silent Aim
    silentAim = false, silentPart = "Head", silentFOV = 180, silentHitChance = 100,
    silentVisible = true, silentRay = true, silentCam = true, silentMouse = true, stw = false,
    -- Trigger & RCS & Hitbox
    triggerbot = false, triggerMode = "Crosshair", triggerHold = false, triggerDist = 500, triggerDelay = 0.06,
    rcs = false, rcsStrength = 70,
    hitbox = false, hitboxPart = "HumanoidRootPart", hitboxSize = 7,
    -- Movement
    fly = false, flySpeed = 65,
    speedHack = false, speedValue = 36, speedMode = "WalkSpeed",
    jumpHack = false, jumpValue = 75,
    noclip = false, infJump = false, bhop = false, clickTP = false, tpType = "Instant",
    -- Character
    invulnerable = false, invisible = false, ghost = false, antiRagdoll = false,
    antiAfk = true, autoReconnect = false,
    -- Visuals
    espBox = false, espBoxStyle = "Corners", espBoxFill = false,
    espName = false, espTool = false, espDist = false, espHealth = false,
    espTracer = false, espTracerOrigin = "Bottom",
    espSkeleton = false, espHeadDot = false, espOffscreen = false,
    espChams = false, espTeamColor = false, espVisCheck = false, espHideTeam = false,
    espHideUnderMenu = true, espMaxDist = 2500,
    espRadar = false, radarSize = 130, radarRange = 180,
    crosshair = false, statsHud = true, watermark = true,
    fullbright = false, noFog = false, perfBoost = false,
    fovChanger = false, fovValue = 90, unlockZoom = false,
    timeChanger = false, timeValue = 14, joinNotify = false,
}

local S = {}
for k, v in pairs(D) do S[k] = v end
S.alive = true
S.skipHook = false
S.aimKey = "None"
S.calX, S.calY = nil, nil
S.fps, S.ping = 60, 0

local Inp = { lmb = false, rmb = false, focused = true, mdy = 0 }
local Cache = { silentPart = nil, silentPos = nil, aimPart = nil, enemyChars = {}, enemyCharsAt = 0, hitRoll = true }
local Sticky = {}
local errAt = {}

local function guarded(name, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        local now = os.clock()
        if (errAt[name] or 0) + 5 < now then
            errAt[name] = now
            warn("[PrimeX] " .. name .. ": " .. tostring(err))
        end
    end
end

-- ============================================================
-- Entity, Health, Team & Geometry Helpers
-- ============================================================
local HEALTH_NAMES = { "Health", "health", "HP", "hp" }
local function readHealth(char)
    for _, n in ipairs(HEALTH_NAMES) do
        local a = char:GetAttribute(n)
        if type(a) == "number" then
            local m = char:GetAttribute("MaxHealth")
            return a, type(m) == "number" and m or math.max(a, 100)
        end
        local v = char:FindFirstChild(n)
        if v and (v:IsA("NumberValue") or v:IsA("IntValue")) then
            local mv = char:FindFirstChild("MaxHealth")
            return v.Value, (mv and (mv:IsA("NumberValue") or mv:IsA("IntValue"))) and mv.Value or math.max(v.Value, 100)
        end
    end
    return 100, 100
end

local function bestRoot(char)
    return char:FindFirstChild("HumanoidRootPart")
        or char.PrimaryPart
        or char:FindFirstChild("UpperTorso")
        or char:FindFirstChild("Torso")
        or char:FindFirstChild("Head")
end

local function getRig(plr)
    local char = plr.Character
    if not char or not char.Parent then return nil end
    local root = bestRoot(char)
    if not root or not root:IsA("BasePart") then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then
        if hum.Health <= 0 then return nil end
        return char, hum, root
    end
    local hp, maxhp = readHealth(char)
    if hp <= 0 then return nil end
    return char, { Health = hp, MaxHealth = maxhp, fake = true }, root
end

local function localHumanoid()
    local c = LP.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function localRoot()
    local c = LP.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function insideWindow(x, y)
    if not Hub or not Hub.Main or not Hub.Visible or not Hub.Main.Visible then return false end
    local ap, as = Hub.Main.AbsolutePosition, Hub.Main.AbsoluteSize
    return x >= ap.X and x <= ap.X + as.X and y >= ap.Y and y <= ap.Y + as.Y
end

local function getCursorViewport()
    local loc = UIS:GetMouseLocation()
    local ok, inset = pcall(function() return GuiService:GetGuiInset() end)
    if ok and safeTypeof(inset) == "Vector2" then
        return Vector2.new(loc.X - inset.X, loc.Y - inset.Y)
    end
    return loc
end

local function canAct()
    if not Inp.focused then return false end
    if UIS:GetFocusedTextBox() then return false end
    local m = UIS:GetMouseLocation()
    if insideWindow(m.X, m.Y) then return false end
    return true
end

local function project(world)
    local v = Camera:WorldToViewportPoint(world)
    if v.Z <= 0.05 then return nil end
    return Vector2.new(v.X, v.Y), v.Z
end

local function aimCenter()
    local vs = Camera.ViewportSize
    if S.fovAnchor == "Center" or (S.fovAnchor == "Auto" and UIS.MouseBehavior == Enum.MouseBehavior.LockCenter) then
        return Vector2.new(vs.X * 0.5, vs.Y * 0.5)
    end
    return getCursorViewport()
end

-- NPC Tracking
local npcSet = {}
local npcConn = nil
local frameId = 0
local function makeProxy(model)
    return {
        IsNPC = true, Name = model.Name, DisplayName = model.Name, Character = model,
        Team = nil, Neutral = true, TeamColor = { Name = "npc" }, Parent = Players,
        GetAttribute = function() return nil end,
    }
end
local function npcAdd(d)
    if d:IsA("Humanoid") then
        local m = d.Parent
        if m and m:IsA("Model") and m ~= LP.Character and not npcSet[m] then
            npcSet[m] = makeProxy(m)
        end
    end
end
local function setNPCTracking(on)
    if on then
        if npcConn then return end
        npcConn = Workspace.DescendantAdded:Connect(npcAdd)
        task.spawn(function()
            local n = 0
            for _, d in ipairs(Workspace:GetDescendants()) do
                if not S.alive or not S.targetNPCs then return end
                npcAdd(d)
                n += 1
                if n % 400 == 0 then task.wait() end
            end
        end)
    else
        if npcConn then npcConn:Disconnect(); npcConn = nil end
        table.clear(npcSet)
    end
end
Janitor:Add(function() setNPCTracking(false) end)

local entList, entFrame = {}, -1
local function entities()
    if entFrame == frameId then return entList end
    entFrame = frameId
    local list, pc = {}, {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character then pc[p.Character] = true end
        if p ~= LP then list[#list + 1] = p end
    end
    if S.targetNPCs then
        for model, proxy in pairs(npcSet) do
            if not model.Parent then npcSet[model] = nil
            elseif not pc[model] then list[#list + 1] = proxy end
        end
    end
    entList = list
    return list
end

-- Team check (FFA aware)
local teamCache = { time = 0, ffa = true }
local TEAM_ATTRS = { "Team", "TeamId", "TeamName", "team", "teamId" }
local function getTeamKey(plr)
    if plr.Team then return "team:" .. plr.Team.Name end
    for _, a in ipairs(TEAM_ATTRS) do
        local ok, v = pcall(function() return plr:GetAttribute(a) end)
        if ok and v ~= nil then return "attr:" .. a .. ":" .. tostring(v) end
    end
    if not plr.Neutral then return "color:" .. plr.TeamColor.Name end
    return nil
end
local function updateTeamCache()
    local now = os.clock()
    if now - teamCache.time < 0.5 then return end
    teamCache.time = now
    local seen, count = {}, 0
    for _, p in ipairs(Players:GetPlayers()) do
        local k = getTeamKey(p)
        if k and not seen[k] then seen[k] = true; count += 1 end
    end
    teamCache.ffa = count < 2
end
local function isTeammate(plr)
    updateTeamCache()
    if teamCache.ffa then return false end
    local my, other = getTeamKey(LP), getTeamKey(plr)
    return my ~= nil and my == other
end

-- Targeting & Raw Raycast LOS
local rawRaycast = Workspace.Raycast
local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude
losParams.IgnoreWater = true
local losCache = setmetatable({}, { __mode = "k" })

local function isVisible(part)
    local now = os.clock()
    local c = losCache[part]
    if c and now - c.t < 0.05 then return c.v end
    local origin = Camera.CFrame.Position
    local ignore = { part.Parent }
    if LP.Character then ignore[2] = LP.Character end
    local ok, result = pcall(function()
        losParams.FilterDescendantsInstances = ignore
        for _ = 1, 4 do
            local hit = rawRaycast(Workspace, origin, part.Position - origin, losParams)
            if not hit then return true end
            local inst = hit.Instance
            if inst.CanCollide == false or inst.Transparency >= 0.85 then
                ignore[#ignore + 1] = inst
                losParams.FilterDescendantsInstances = ignore
            else
                return false
            end
        end
        return false
    end)
    result = ok and result or false
    if not c then c = {}; losCache[part] = c end
    c.t, c.v = now, result
    return result
end

local function getPart(char, name)
    local part
    if name == "Torso" then
        part = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char:FindFirstChild("LowerTorso")
    else
        part = char:FindFirstChild(name)
    end
    return part or char:FindFirstChild("Head") or bestRoot(char)
end

local NEAREST_SET = { "Head", "UpperTorso", "Torso", "HumanoidRootPart" }
local function resolvePart(char, name, center)
    if name == "Auto" then
        local head = char:FindFirstChild("Head")
        if head and isVisible(head) then return head end
        return getPart(char, "Torso")
    elseif name == "Nearest" then
        local bestP, bestD
        for _, n in ipairs(NEAREST_SET) do
            local p = char:FindFirstChild(n)
            if p and p:IsA("BasePart") then
                local sp = project(p.Position)
                if sp then
                    local d = (sp - center).Magnitude
                    if not bestD or d < bestD then bestP, bestD = p, d end
                end
            end
        end
        return bestP or getPart(char, "Head")
    end
    return getPart(char, name)
end

local function predict(part, dist)
    if not S.prediction then return part.Position end
    local vel = part.AssemblyLinearVelocity
    if vel.Magnitude > 350 then vel = Vector3.zero end
    local t = S.predLatency
    if S.projSpeed > 0 then t += dist / S.projSpeed end
    return part.Position + vel * t
end

local function candidate(plr, partName, fov, maxDist, center, camPos, needLOS)
    if plr == LP then return nil end
    if S.teamCheck and isTeammate(plr) then return nil end
    local char, hum = getRig(plr)
    if not char then return nil end
    if S.ignoreFF and char:FindFirstChildOfClass("ForceField") then return nil end
    local part = resolvePart(char, partName, center)
    if not part then return nil end
    local dist = (part.Position - camPos).Magnitude
    if dist > maxDist then return nil end
    local predPos = predict(part, dist)
    local sp = project(predPos)
    if not sp then return nil end
    local sd = (sp - center).Magnitude
    if sd > fov then return nil end
    if needLOS and not isVisible(part) then return nil end
    return part, sd, dist, hum, predPos
end

local function pickTarget(partName, fov, maxDist, needLOS, stickyKey)
    local center, camPos = aimCenter(), Camera.CFrame.Position
    if stickyKey and S.stickyTarget then
        local sp = Sticky[stickyKey]
        if sp and (sp.Parent == Players or sp.IsNPC) then
            local part, _, _, _, predPos = candidate(sp, partName, fov * 1.35, maxDist, center, camPos, needLOS)
            if part then return part, sp, predPos end
        end
        Sticky[stickyKey] = nil
    end
    local best, bestPlr, bestScore, bestPos
    for _, plr in ipairs(entities()) do
        local part, sd, dist, hum, predPos = candidate(plr, partName, fov, maxDist, center, camPos, needLOS)
        if part then
            local score = sd
            if S.aimPriority == "Closest by distance" then score = dist
            elseif S.aimPriority == "Lowest health" then score = hum.Health end
            if not bestScore or score < bestScore then
                best, bestPlr, bestScore, bestPos = part, plr, score, predPos
            end
        end
    end
    if stickyKey and bestPlr then Sticky[stickyKey] = bestPlr end
    return best, bestPlr, bestPos
end

-- ============================================================
-- Input Tracking
-- ============================================================
local clickTeleport, releaseHold
local aimKeyCode, aimToggled = nil, false

local function setAimKey(name)
    S.aimKey = name
    aimKeyCode = nil
    if name and name ~= "None" then
        local ok, kc = pcall(function() return Enum.KeyCode[name] end)
        if ok then aimKeyCode = kc end
    end
end

Janitor:Add(UIS.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        Inp.lmb = true
        Cache.hitRoll = (S.silentHitChance >= 100) or (math.random(100) <= S.silentHitChance)
        if S.clickTP and UIS:IsKeyDown(Enum.KeyCode.LeftControl) then pcall(clickTeleport) end
    elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
        Inp.rmb = true
    elseif input.UserInputType == Enum.UserInputType.Keyboard then
        if S.aimActivation == "Toggle Key" and aimKeyCode and input.KeyCode == aimKeyCode then
            aimToggled = not aimToggled
        end
    end
end))

Janitor:Add(UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then Inp.lmb = false
    elseif input.UserInputType == Enum.UserInputType.MouseButton2 then Inp.rmb = false end
end))

Janitor:Add(UIS.WindowFocused:Connect(function() Inp.focused = true end))
Janitor:Add(UIS.WindowFocusReleased:Connect(function()
    Inp.focused, Inp.lmb, Inp.rmb = false, false, false
    if releaseHold then releaseHold() end
end))
Janitor:Add(UIS.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement then Inp.mdy += input.Delta.Y end
end))
Janitor:Add(Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    if Workspace.CurrentCamera then Camera = Workspace.CurrentCamera end
end))

local function aimActive()
    local m = S.aimActivation
    if m == "Always" then return true end
    if not canAct() then return false end
    if m == "Hold RMB" then return Inp.rmb or UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) end
    if m == "Hold LMB" then return Inp.lmb or UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) end
    if m == "Hold Key" then return aimKeyCode ~= nil and UIS:IsKeyDown(aimKeyCode) end
    if m == "Toggle Key" then return aimToggled end
    return false
end

-- ============================================================
-- Silent Aim Hooks (Shot-Cast Filtered, Single Session Bridge)
-- ============================================================
local HOOK_CAPABLE, ensureHooks
do
    local Bridge = rawget(GENV, "__PrimeXBridge")
    if type(Bridge) ~= "table" then
        Bridge = { installed = false, orig = nil, handler = nil, idxInstalled = false, idxOrig = nil, idxHandler = nil }
        rawset(GENV, "__PrimeXBridge", Bridge)
    end
    HOOK_CAPABLE = (getnamecallmethod ~= nil) and (hookmetamethod ~= nil or (getrawmetatable ~= nil and setreadonly ~= nil))
    local mouseObj = nil
    pcall(function() mouseObj = LP:GetMouse() end)

    local function callOrig(method, self, ...)
        if setnamecallmethod then pcall(setnamecallmethod, method) end
        return Bridge.orig(self, ...)
    end

    local function installBridge()
        if Bridge.installed then return true end
        if not HOOK_CAPABLE then return false end
        local wrap = newcclosure or function(f) return f end
        local function entry(self, ...)
            local method = getnamecallmethod()
            local h = Bridge.handler
            if h then return h(method, self, ...) end
            return Bridge.orig(self, ...)
        end
        if hookmetamethod then
            local ok, old = pcall(hookmetamethod, game, "__namecall", wrap(entry))
            if ok and old then Bridge.orig, Bridge.installed = old, true; return true end
            return false
        end
        local ok, mt = pcall(getrawmetatable, game)
        if ok and mt and mt.__namecall then
            Bridge.orig = mt.__namecall
            pcall(setreadonly, mt, false)
            mt.__namecall = wrap(entry)
            pcall(setreadonly, mt, true)
            Bridge.installed = true
            return true
        end
        return false
    end

    local function installIndexBridge()
        if Bridge.idxInstalled then return true end
        if not hookmetamethod then return false end
        local wrap = newcclosure or function(f) return f end
        local function entry(self, key)
            local h = Bridge.idxHandler
            if h then return h(self, key) end
            return Bridge.idxOrig(self, key)
        end
        local ok, old = pcall(hookmetamethod, game, "__index", wrap(entry))
        if ok and old then Bridge.idxOrig, Bridge.idxInstalled = old, true; return true end
        return false
    end

    -- Filter out viewmodel wall-push, footstep, and short utility rays so games never glitch
    local function isShotCast(origin, direction, params)
        local cam = Workspace.CurrentCamera
        if not cam then return false end
        local camCF = cam.CFrame
        if (origin - camCF.Position).Magnitude > 10 then return false end
        local mag = direction.Magnitude
        if mag < 30 then return false end
        if safeTypeof(params) ~= "RaycastParams" then return true end
        local look = camCF.LookVector
        local dot = (direction.X * look.X + direction.Y * look.Y + direction.Z * look.Z) / mag
        return dot >= 0.35
    end

    local function aimPointFor(part, from)
        return predict(part, (part.Position - from).Magnitude)
    end

    local function onNamecall(method, self, ...)
        if not S.alive or S.skipHook then return callOrig(method, self, ...) end
        if checkcaller and checkcaller() then return callOrig(method, self, ...) end

        if (method == "ViewportPointToRay" or method == "ScreenPointToRay") and self == Camera
            and S.silentAim and S.silentCam and Inp.lmb and Cache.hitRoll and Cache.silentPart then
            local ray = callOrig(method, self, ...)
            local part = Cache.silentPart
            if safeTypeof(ray) == "Ray" and part.Parent then
                local to = aimPointFor(part, ray.Origin) - ray.Origin
                if to.Magnitude > 0.01 then return Ray.new(ray.Origin, to.Unit * ray.Direction.Magnitude) end
            end
            return ray
        end

        if self ~= Workspace or not Inp.lmb or not (S.silentAim or S.stw) then
            return callOrig(method, self, ...)
        end

        local isRay = (method == "Raycast")
        local isLegacy = (method == "FindPartOnRay" or method == "FindPartOnRayWithIgnoreList" or method == "FindPartOnRayWithWhitelist")
        if not (isRay or isLegacy) then return callOrig(method, self, ...) end

        local args = table.pack(...)
        local changed = false
        local part = Cache.silentPart

        if S.silentAim and S.silentRay and part and part.Parent and Cache.hitRoll then
            if isRay then
                local o, d, prms = args[1], args[2], args[3]
                if safeTypeof(o) == "Vector3" and safeTypeof(d) == "Vector3" and isShotCast(o, d, prms) then
                    local to = aimPointFor(part, o) - o
                    if to.Magnitude > 0.01 then
                        args[2] = to.Unit * math.max(d.Magnitude, to.Magnitude + 2)
                        changed = true
                    end
                end
            else
                local ray = args[1]
                if safeTypeof(ray) == "Ray" and (ray.Origin - Camera.CFrame.Position).Magnitude <= 10 then
                    local to = aimPointFor(part, ray.Origin) - ray.Origin
                    if to.Magnitude > 0.01 then
                        args[1] = Ray.new(ray.Origin, to.Unit * math.max(ray.Direction.Magnitude, to.Magnitude + 2))
                        changed = true
                    end
                end
            end
        end

        if S.stw and isRay and safeTypeof(args[1]) == "Vector3" and safeTypeof(args[2]) == "Vector3"
            and #Cache.enemyChars > 0 and isShotCast(args[1], args[2], args[3]) then
            local p = RaycastParams.new()
            p.FilterType = Enum.RaycastFilterType.Include
            p.FilterDescendantsInstances = Cache.enemyChars
            p.IgnoreWater = true
            args[3] = p
            args.n = math.max(args.n, 3)
            changed = true
        end

        if changed then return callOrig(method, self, table.unpack(args, 1, args.n)) end
        return callOrig(method, self, ...)
    end

    local function onIndex(self, key)
        if self == mouseObj and (key == "Hit" or key == "Target" or key == "UnitRay")
            and S.alive and S.silentAim and S.silentMouse and Inp.lmb and Cache.hitRoll then
            local part = Cache.silentPart
            if part and part.Parent and not (checkcaller and checkcaller()) then
                local from = Camera.CFrame.Position
                local aim = aimPointFor(part, from)
                if key == "Hit" then return CFrame.new(aim) end
                if key == "Target" then return part end
                return Ray.new(from, (aim - from).Unit)
            end
        end
        return Bridge.idxOrig(self, key)
    end

    function ensureHooks()
        local ok = installBridge()
        if ok then
            Bridge.handler = onNamecall
            if S.silentMouse and installIndexBridge() then Bridge.idxHandler = onIndex end
        end
        return ok
    end

    Janitor:Add(function()
        if Bridge.handler == onNamecall then Bridge.handler = nil end
        if Bridge.idxHandler == onIndex then Bridge.idxHandler = nil end
    end)
end

-- ============================================================
-- Clicking & Aimbot Engine
-- ============================================================
local lastShot = -1e9
local function fire()
    if mouse1click and pcall(mouse1click) then return end
    if mouse1press and mouse1release then
        pcall(mouse1press)
        task.wait(0.008)
        pcall(mouse1release)
        return
    end
    local ok, VIM = pcall(game.GetService, game, "VirtualInputManager")
    if ok and VIM then
        local pos = UIS:GetMouseLocation()
        pcall(function()
            VIM:SendMouseButtonEvent(pos.X, pos.Y, 0, true, game, 0)
            task.wait(0.008)
            VIM:SendMouseButtonEvent(pos.X, pos.Y, 0, false, game, 0)
        end)
    end
end

local aim = { vel = Vector2.zero, filt = nil, lastPart = nil, residual = Vector2.zero, ffYaw = 0, ffPitch = 0, prevYaw = nil, prevPitch = nil }
local function wrapPi(a) return (a + math.pi) % (2 * math.pi) - math.pi end
local function anglesOf(v) return math.atan2(v.X, v.Z), math.asin(math.clamp(v.Y, -1, 1)) end

local function smoothStep(eYaw, ePitch, dt, errMag)
    local mode = S.aimSmoothMode
    if mode == "Snap" or S.aimSmooth <= 1 then
        return eYaw, ePitch
    end
    local rate = 48 / math.max(S.aimSmooth, 1)
    if mode == "Spring" then
        local h = dt * 0.5
        local vy, vp = aim.vel.X, aim.vel.Y
        local ay, ap = 0, 0
        for _ = 1, 2 do
            vy += (rate * rate * (eYaw - ay) - 2 * rate * vy) * h
            vp += (rate * rate * (ePitch - ap) - 2 * rate * vp) * h
            ay += vy * h
            ap += vp * h
        end
        aim.vel = Vector2.new(vy, vp)
        return ay, ap
    elseif mode == "Linear" then
        local mag = math.sqrt(eYaw * eYaw + ePitch * ePitch)
        if mag < 1e-6 then return 0, 0 end
        local step = math.min(mag, math.rad(30 + 1100 / math.max(S.aimSmooth, 1)) * dt)
        return eYaw / mag * step, ePitch / mag * step
    elseif mode == "Adaptive" then
        local k = 0.55 + 0.45 * math.clamp(errMag / math.rad(10), 0, 1)
        local a = 1 - math.exp(-rate * k * dt)
        return eYaw * a, ePitch * a
    end
    local a = 1 - math.exp(-rate * dt)
    return eYaw * a, ePitch * a
end

local function updateTargetVelocity(tYaw, tPitch, dt, sameTarget)
    if sameTarget and aim.prevYaw then
        local vy = wrapPi(tYaw - aim.prevYaw) / dt
        local vp = (tPitch - aim.prevPitch) / dt
        local lim = math.rad(720)
        vy, vp = math.clamp(vy, -lim, lim), math.clamp(vp, -lim, lim)
        local a = 1 - math.exp(-dt * 12)
        aim.ffYaw += (vy - aim.ffYaw) * a
        aim.ffPitch += (vp - aim.ffPitch) * a
    else
        aim.ffYaw, aim.ffPitch = 0, 0
    end
    aim.prevYaw, aim.prevPitch = tYaw, tPitch
end

local function aimAt(pos, dt)
    dt = math.clamp(dt, 1 / 240, 0.05)
    local cam = Camera.CFrame
    local camPos = cam.Position
    local to = pos - camPos
    if to.Magnitude < 0.01 then return end

    local tYaw, tPitch = anglesOf(to.Unit)
    local cYaw, cPitch = anglesOf(cam.LookVector)
    local eYaw, ePitch = wrapPi(tYaw - cYaw), tPitch - cPitch

    if S.aimHuman > 0 then
        local t, n = os.clock(), S.aimHuman / 100
        eYaw += math.noise(t * 1.7, 0.31) * math.rad(1.1) * n
        ePitch += math.noise(t * 1.3, 7.13) * math.rad(0.9) * n
    end

    local errMag = math.sqrt(eYaw * eYaw + ePitch * ePitch)
    local sy, sp = 0, 0
    if errMag < math.rad(S.aimDeadzone) then
        aim.vel = Vector2.zero
    else
        sy, sp = smoothStep(eYaw, ePitch, dt, errMag)
    end

    sy += aim.ffYaw * dt * S.aimTrack
    sp += aim.ffPitch * dt * S.aimTrack

    if S.aimMaxSpeed > 0 then
        local cap = math.rad(S.aimMaxSpeed) * dt
        local m = math.sqrt(sy * sy + sp * sp)
        if m > cap then sy, sp = sy / m * cap, sp / m * cap end
    end

    local locked = (UIS.MouseBehavior == Enum.MouseBehavior.LockCenter)
    local useMouse = (S.aimMode == "Mouse" or (S.aimMode == "Hybrid" and locked)) and mouseMoveRel
    if useMouse then
        local ux, uy
        if locked and S.calX and S.calY then
            ux, uy = sy / S.calX, sp / S.calY
        else
            local spx = project(pos)
            if not spx then return end
            local frac = math.sqrt(sy * sy + sp * sp) / math.max(errMag, 1e-6)
            local d = (spx - aimCenter()) * math.min(frac, 1) * S.aimSens
            ux, uy = d.X, d.Y
        end
        local d = Vector2.new(ux, uy) + aim.residual
        local ix = d.X >= 0 and math.floor(d.X) or math.ceil(d.X)
        local iy = d.Y >= 0 and math.floor(d.Y) or math.ceil(d.Y)
        aim.residual = d - Vector2.new(ix, iy)
        if ix ~= 0 or iy ~= 0 then pcall(mouseMoveRel, ix, iy) end
    else
        local yaw = cYaw + sy
        local pitch = math.clamp(cPitch + sp, -1.52, 1.52)
        local cp = math.cos(pitch)
        local look = Vector3.new(math.sin(yaw) * cp, math.sin(pitch), math.cos(yaw) * cp)
        Camera.CFrame = CFrame.lookAt(camPos, camPos + look)
    end
end

local function resetAim()
    aim.vel, aim.filt, aim.lastPart, aim.residual = Vector2.zero, nil, nil, Vector2.zero
    aim.ffYaw, aim.ffPitch, aim.prevYaw, aim.prevPitch = 0, 0, nil, nil
end

local cal = { busy = false, tries = 0, lastTry = -1e9 }
local function calibrateMouse()
    if not mouseMoveRel then return false, "No mousemoverel API in this executor" end
    if UIS.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
        return false, "Lock mouse first (first-person / shift-lock / hold RMB)"
    end
    local y0, p0 = anglesOf(Camera.CFrame.LookVector)
    pcall(mouseMoveRel, 80, 80)
    task.wait(0.22)
    local y1, p1 = anglesOf(Camera.CFrame.LookVector)
    pcall(mouseMoveRel, -80, -80)
    local cx, cy = wrapPi(y1 - y0) / 80, (p1 - p0) / 80
    if math.abs(cx) < 1e-5 or math.abs(cy) < 1e-5 then
        return false, "Camera did not respond to mouse movement"
    end
    S.calX, S.calY = cx, cy
    return true, string.format("Calibrated: %.5f / %.5f rad/unit", cx, cy)
end

local function maybeAutoCalibrate(now)
    if cal.busy or not S.autoCal or S.calX or not mouseMoveRel then return end
    if S.aimMode ~= "Mouse" and S.aimMode ~= "Hybrid" then return end
    if UIS.MouseBehavior ~= Enum.MouseBehavior.LockCenter then return end
    if cal.tries >= 3 or now - cal.lastTry < 5 then return end
    cal.busy, cal.tries, cal.lastTry = true, cal.tries + 1, now
    task.spawn(function()
        local ok, msg = calibrateMouse()
        cal.busy = false
        if S.alive and ok then Hub:Notify("Mouse Calibrated", msg, 3) end
    end)
end

local function aimStep(dt)
    if not S.aimbot or not aimActive() then
        Cache.aimPart = nil
        Sticky.aim = nil
        resetAim()
        return
    end
    if cal.busy then return end
    maybeAutoCalibrate(os.clock())
    local part = pickTarget(S.aimPart, S.aimFOV, S.aimRange, S.wallCheck, "aim")
    Cache.aimPart = part
    if not part then resetAim(); return end

    local cdt = math.clamp(dt, 1 / 240, 0.05)
    local camPos = Camera.CFrame.Position
    local raw = predict(part, (part.Position - camPos).Magnitude)
    local same = (aim.lastPart == part)
    if S.aimFilter > 0 and aim.filt and same then
        aim.filt = aim.filt:Lerp(raw, 1 - math.exp(-S.aimFilter * cdt))
    else
        aim.filt = raw
        aim.vel = Vector2.zero
    end
    aim.lastPart = part
    local to = aim.filt - camPos
    if to.Magnitude > 0.01 then
        local ty, tp = anglesOf(to.Unit)
        updateTargetVelocity(ty, tp, cdt, same)
    end
    aimAt(aim.filt, dt)
end

local function updateTargets(now)
    if S.silentAim then
        local part, _, pos = pickTarget(S.silentPart, S.silentFOV, S.aimRange, S.silentVisible, "silent")
        Cache.silentPart, Cache.silentPos = part, pos
    else
        Cache.silentPart, Cache.silentPos = nil, nil
        Sticky.silent = nil
    end

    if S.stw and Inp.lmb then
        if now - Cache.enemyCharsAt > 0.2 then
            Cache.enemyCharsAt = now
            local list = {}
            for _, pl in ipairs(entities()) do
                if pl.Character and not (S.teamCheck and isTeammate(pl)) then
                    list[#list + 1] = pl.Character
                end
            end
            Cache.enemyChars = list
        end
    elseif #Cache.enemyChars > 0 then
        Cache.enemyChars = {}
    end
end

-- Triggerbot
local trigParams = RaycastParams.new()
trigParams.FilterType = Enum.RaycastFilterType.Exclude
trigParams.IgnoreWater = true

local function triggerHasTarget()
    if S.triggerMode == "FOV" then
        return pickTarget(S.aimPart, S.aimFOV, S.triggerDist, S.wallCheck, nil) ~= nil
    end
    local c = aimCenter()
    local ray = Camera:ViewportPointToRay(c.X, c.Y)
    trigParams.FilterDescendantsInstances = { LP.Character or Workspace }
    local ok, hit = pcall(rawRaycast, Workspace, ray.Origin, ray.Direction * S.triggerDist, trigParams)
    if not ok or not hit then return false end
    local model = hit.Instance:FindFirstAncestorOfClass("Model")
    local plr = model and (Players:GetPlayerFromCharacter(model) or npcSet[model])
    if not plr or plr == LP then return false end
    if plr.IsNPC and not S.targetNPCs then return false end
    if S.teamCheck and isTeammate(plr) then return false end
    if not getRig(plr) then return false end
    if S.ignoreFF and model:FindFirstChildOfClass("ForceField") then return false end
    return true
end

local trig = { holding = false }
releaseHold = function()
    if trig.holding then
        trig.holding = false
        if mouse1release then pcall(mouse1release) end
    end
end
Janitor:Add(releaseHold)

local function triggerStep(now)
    if not S.triggerbot or not canAct() then
        releaseHold()
        return
    end
    local has = triggerHasTarget()
    if S.triggerHold and mouse1press and mouse1release then
        if has and not trig.holding then
            trig.holding = true
            pcall(mouse1press)
        elseif not has then
            releaseHold()
        end
        return
    end
    releaseHold()
    if has and now - lastShot >= S.triggerDelay then
        lastShot = now
        task.spawn(fire)
    end
end

-- Recoil Control
local rcs = { pitch = nil, total = 0 }
local function rcsStep()
    if not S.rcs or not Inp.lmb or Cache.aimPart or not canAct() then
        rcs.pitch, rcs.total = nil, 0
        return
    end
    local cam = Camera.CFrame
    local yaw, pitch = anglesOf(cam.LookVector)
    if rcs.pitch then
        local d = pitch - rcs.pitch
        if d > 1e-4 and d < 0.06 and math.abs(Inp.mdy) < 0.5 and rcs.total < 0.4 then
            local fix = d * (S.rcsStrength / 100)
            rcs.total += fix
            pitch -= fix
            local cp = math.cos(pitch)
            Camera.CFrame = CFrame.lookAt(cam.Position, cam.Position + Vector3.new(math.sin(yaw) * cp, math.sin(pitch), math.cos(yaw) * cp))
        end
    end
    rcs.pitch = pitch
end

-- ============================================================
-- Character Visuals, Collision, Movement & Hitbox Expander
-- ============================================================
local rebuildCharItems, restoreKeys, INVIS_KEYS, NOCLIP_KEYS, visualStep, collisionStep
do
    local charItems, charConn = {}, nil
    local function isItem(i) return i:IsA("BasePart") or i:IsA("Decal") end
    function rebuildCharItems(char)
        charItems = {}
        if charConn then charConn:Disconnect(); charConn = nil end
        if not char then return end
        for _, d in ipairs(char:GetDescendants()) do
            if isItem(d) then charItems[#charItems + 1] = d end
        end
        charConn = char.DescendantAdded:Connect(function(d)
            if isItem(d) then charItems[#charItems + 1] = d end
        end)
    end
    Janitor:Add(function() if charConn then charConn:Disconnect(); charConn = nil end end)

    local itemOrig = setmetatable({}, { __mode = "k" })
    local function mod(item, props)
        local o = itemOrig[item]
        if not o then o = {}; itemOrig[item] = o end
        for k, v in pairs(props) do
            if o[k] == nil then o[k] = item[k] end
            if item[k] ~= v then item[k] = v end
        end
    end
    function restoreKeys(keys)
        for _, item in ipairs(charItems) do
            local o = itemOrig[item]
            if o and item.Parent then
                for _, k in ipairs(keys) do
                    if o[k] ~= nil then pcall(function() item[k] = o[k] end); o[k] = nil end
                end
            end
        end
    end

    local INVIS_PART = { Transparency = 1, LocalTransparencyModifier = 1, CanQuery = false, CanTouch = false }
    local INVIS_DECAL = { Transparency = 1 }
    INVIS_KEYS = { "Transparency", "LocalTransparencyModifier", "CanQuery", "CanTouch" }
    local NOCLIP_PART = { CanCollide = false }
    NOCLIP_KEYS = { "CanCollide" }
    local applied = { invis = false, collide = false }

    function visualStep()
        if S.invisible or S.ghost then
            applied.invis = true
            for _, item in ipairs(charItems) do
                if item.Parent then mod(item, item:IsA("BasePart") and INVIS_PART or INVIS_DECAL) end
            end
        elseif applied.invis then
            applied.invis = false
            restoreKeys(INVIS_KEYS)
        end
    end

    function collisionStep()
        if S.noclip or S.ghost then
            applied.collide = true
            for _, item in ipairs(charItems) do
                if item.Parent and item:IsA("BasePart") then mod(item, NOCLIP_PART) end
            end
        elseif applied.collide then
            applied.collide = false
            restoreKeys(NOCLIP_KEYS)
        end
    end
end

local origWS = setmetatable({}, { __mode = "k" })
local origJump = setmetatable({}, { __mode = "k" })

local function speedStep(dt)
    local hum = localHumanoid()
    local root = localRoot()
    if not hum then return end

    if S.speedHack then
        if S.speedMode == "CFrame" and root and hum.MoveDirection.Magnitude > 0.05 then
            if origWS[hum] ~= nil then hum.WalkSpeed = origWS[hum]; origWS[hum] = nil end
            local extra = math.max(0, S.speedValue - hum.WalkSpeed)
            root.CFrame = root.CFrame + hum.MoveDirection.Unit * (extra * dt)
        else
            if origWS[hum] == nil then origWS[hum] = hum.WalkSpeed end
            if hum.WalkSpeed ~= S.speedValue then hum.WalkSpeed = S.speedValue end
        end
    elseif origWS[hum] ~= nil then
        hum.WalkSpeed = origWS[hum]
        origWS[hum] = nil
    end

    if S.jumpHack then
        if origJump[hum] == nil then origJump[hum] = { hum.UseJumpPower, hum.JumpPower } end
        if not hum.UseJumpPower then hum.UseJumpPower = true end
        if hum.JumpPower ~= S.jumpValue then hum.JumpPower = S.jumpValue end
    elseif origJump[hum] ~= nil then
        hum.UseJumpPower = origJump[hum][1]
        hum.JumpPower = origJump[hum][2]
        origJump[hum] = nil
    end
end

local fly = { bv = nil, bg = nil, vel = Vector3.zero, wasActive = false }
local function destroyFlyObjects()
    if fly.bv then fly.bv:Destroy(); fly.bv = nil end
    if fly.bg then fly.bg:Destroy(); fly.bg = nil end
    fly.vel = Vector3.zero
end

local function flyStep(dt)
    if not S.fly then
        if fly.wasActive then
            fly.wasActive = false
            destroyFlyObjects()
            local hum = localHumanoid()
            if hum then hum.PlatformStand = false end
        end
        return
    end
    local root, hum = localRoot(), localHumanoid()
    if not root or not hum then return end
    fly.wasActive = true
    if not fly.bv or fly.bv.Parent ~= root then
        destroyFlyObjects()
        local bv = Instance.new("BodyVelocity")
        bv.Name = "PrimeXFly"
        bv.MaxForce = Vector3.new(1e6, 1e6, 1e6)
        bv.P = 1e4
        bv.Velocity = Vector3.zero
        bv.Parent = root
        fly.bv = bv
        local bg = Instance.new("BodyGyro")
        bg.Name = "PrimeXFlyGyro"
        bg.MaxTorque = Vector3.new(4e5, 4e5, 4e5)
        bg.P = 2e4
        bg.D = 1e3
        bg.CFrame = root.CFrame
        bg.Parent = root
        fly.bg = bg
    end
    hum.PlatformStand = true
    local dir = Vector3.zero
    local cf = Camera.CFrame
    if not UIS:GetFocusedTextBox() then
        if UIS:IsKeyDown(Enum.KeyCode.W) then dir += cf.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.S) then dir -= cf.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.A) then dir -= cf.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.D) then dir += cf.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
        if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.yAxis end
    end
    local goal = dir.Magnitude > 0 and dir.Unit * S.flySpeed or Vector3.zero
    fly.vel = fly.vel:Lerp(goal, math.clamp(dt * 10, 0, 1))
    fly.bv.Velocity = fly.vel
    local flat = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
    if flat.Magnitude > 1e-3 then fly.bg.CFrame = CFrame.lookAt(root.Position, root.Position + flat) end
end

Janitor:Add(UIS.JumpRequest:Connect(function()
    if not S.infJump or not S.alive then return end
    local hum = localHumanoid()
    if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
end))

local invulnFF = nil
local function invulnStep()
    if S.invulnerable or S.ghost then
        local c = LP.Character
        if not c then return end
        if not c:FindFirstChildOfClass("ForceField") then
            invulnFF = Instance.new("ForceField")
            invulnFF.Visible = false
            invulnFF.Parent = c
        end
        local hum = c:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health > 0 and hum.Health < hum.MaxHealth then
            pcall(function() hum.Health = hum.MaxHealth end)
        end
    elseif invulnFF then
        invulnFF:Destroy()
        invulnFF = nil
    end
end

local ragdoll = { was = false, scanAt = 0 }
local function ragdollStep(now)
    local hum = localHumanoid()
    if not hum then return end
    if S.antiRagdoll then
        ragdoll.was = true
        hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
        hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
        local st = hum:GetState()
        if st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.FallingDown then
            hum:ChangeState(Enum.HumanoidStateType.GettingUp)
        end
        if now - ragdoll.scanAt > 0.25 then
            ragdoll.scanAt = now
            for _, d in ipairs(hum.Parent:GetDescendants()) do
                if d:IsA("Motor6D") and not d.Enabled then d.Enabled = true
                elseif d:IsA("BallSocketConstraint") and d.Enabled then d.Enabled = false end
            end
        end
    elseif ragdoll.was then
        ragdoll.was = false
        hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
        hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
    end
end

local hbOrig = {}
local function restoreHitboxes(onlyUnseen)
    for part, o in pairs(hbOrig) do
        if not onlyUnseen or not onlyUnseen[part] then
            if part.Parent then
                pcall(function() part.Size, part.Transparency, part.CanCollide, part.Massless = o[1], o[2], o[3], o[4] end)
            end
            hbOrig[part] = nil
        end
    end
end
local function hitboxStep()
    if not S.hitbox then
        if next(hbOrig) then restoreHitboxes() end
        return
    end
    local seen = {}
    local sz = Vector3.new(S.hitboxSize, S.hitboxSize, S.hitboxSize)
    for _, plr in ipairs(entities()) do
        if not (S.teamCheck and isTeammate(plr)) then
            local char = getRig(plr)
            local part = char and getPart(char, S.hitboxPart)
            if part then
                seen[part] = true
                if not hbOrig[part] then hbOrig[part] = { part.Size, part.Transparency, part.CanCollide, part.Massless } end
                if part.Size ~= sz then part.Size = sz end
                part.Transparency = 0.72
                part.CanCollide = false
                part.Massless = true
            end
        end
    end
    restoreHitboxes(seen)
end
Janitor:Add(function() restoreHitboxes() end)

local function bhopStep()
    if not S.bhop or UIS:GetFocusedTextBox() then return end
    local hum = localHumanoid()
    if hum and UIS:IsKeyDown(Enum.KeyCode.Space) and hum.FloorMaterial ~= Enum.Material.Air then
        hum.Jump = true
    end
end

local clickParams = RaycastParams.new()
clickParams.FilterType = Enum.RaycastFilterType.Exclude
clickTeleport = function()
    local r = localRoot()
    if not r then return end
    local m = getCursorViewport()
    local ray = Camera:ViewportPointToRay(m.X, m.Y)
    clickParams.FilterDescendantsInstances = { LP.Character or Workspace }
    local ok, hit = pcall(rawRaycast, Workspace, ray.Origin, ray.Direction * 2500, clickParams)
    if ok and hit then
        r.CFrame = CFrame.new(hit.Position + Vector3.new(0, 3, 0))
        r.AssemblyLinearVelocity = Vector3.zero
    end
end

-- ============================================================
-- World: Lighting, Camera, Performance
-- ============================================================
local lightingStep, cameraStep, setUnlockZoom, perfToggle
do
    local lightGroups = {}
    local function lightGroup(name, active, capture, apply, restore)
        local g = lightGroups[name]
        if active then
            if not g then g = { state = capture(), restore = restore }; lightGroups[name] = g end
            apply()
        elseif g then
            g.restore(g.state)
            lightGroups[name] = nil
        end
    end

    function lightingStep()
        lightGroup("bright", S.fullbright,
            function() return { Lighting.Brightness, Lighting.Ambient, Lighting.OutdoorAmbient } end,
            function()
                Lighting.Brightness = 2
                Lighting.Ambient = Color3.fromRGB(178, 178, 178)
                Lighting.OutdoorAmbient = Color3.fromRGB(178, 178, 178)
            end,
            function(s) Lighting.Brightness = s[1]; Lighting.Ambient, Lighting.OutdoorAmbient = s[2], s[3] end)
        lightGroup("time", S.timeChanger,
            function() return { Lighting.ClockTime } end,
            function() if Lighting.ClockTime ~= S.timeValue then Lighting.ClockTime = S.timeValue end end,
            function(s) Lighting.ClockTime = s[1] end)
        lightGroup("shadow", S.fullbright or S.perfBoost,
            function() return { Lighting.GlobalShadows } end,
            function() Lighting.GlobalShadows = false end,
            function(s) Lighting.GlobalShadows = s[1] end)
        lightGroup("fog", S.noFog or S.perfBoost,
            function()
                local s = { Lighting.FogEnd, atm = {} }
                for _, a in ipairs(Lighting:GetChildren()) do
                    if a:IsA("Atmosphere") then s.atm[a] = { a.Density, a.Haze } end
                end
                return s
            end,
            function()
                Lighting.FogEnd = 9e9
                for _, a in ipairs(Lighting:GetChildren()) do
                    if a:IsA("Atmosphere") then a.Density = 0; a.Haze = 0 end
                end
            end,
            function(s)
                Lighting.FogEnd = s[1]
                for a, v in pairs(s.atm) do if a.Parent then a.Density, a.Haze = v[1], v[2] end end
            end)
    end
    Janitor:Add(function()
        for name, g in pairs(lightGroups) do pcall(g.restore, g.state); lightGroups[name] = nil end
    end)

    local camState = { fov = nil }
    function cameraStep()
        if S.fovChanger then
            if camState.fov == nil then camState.fov = Camera.FieldOfView end
            if Camera.FieldOfView ~= S.fovValue then Camera.FieldOfView = S.fovValue end
        elseif camState.fov ~= nil then
            Camera.FieldOfView = camState.fov
            camState.fov = nil
        end
    end
    Janitor:Add(function() if camState.fov ~= nil and Camera then Camera.FieldOfView = camState.fov end end)

    local zoomState = { max = nil }
    function setUnlockZoom(on)
        if on then
            if zoomState.max == nil then zoomState.max = LP.CameraMaxZoomDistance end
            LP.CameraMaxZoomDistance = 1e4
        elseif zoomState.max ~= nil then
            LP.CameraMaxZoomDistance = zoomState.max
            zoomState.max = nil
        end
    end
    Janitor:Add(function() setUnlockZoom(false) end)

    local perf = { orig = setmetatable({}, { __mode = "k" }), fx = {}, water = nil, quality = nil, conn = nil, token = 0 }
    local function perfApply(d)
        if d:IsA("Terrain") then return end
        if d:IsA("BasePart") then
            if not perf.orig[d] then perf.orig[d] = { d.Material, d.Reflectance, d.CastShadow } end
            d.Material = Enum.Material.SmoothPlastic
            d.Reflectance = 0
            d.CastShadow = false
        elseif d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Smoke") or d:IsA("Fire") or d:IsA("Sparkles") then
            if not perf.orig[d] then perf.orig[d] = { d.Enabled } end
            d.Enabled = false
        end
    end

    function perfToggle(on)
        perf.token += 1
        local myToken = perf.token
        local terrain = Workspace:FindFirstChildOfClass("Terrain")
        if on then
            for _, e in ipairs(Lighting:GetChildren()) do
                if e:IsA("PostEffect") and e.Enabled then perf.fx[e] = true; e.Enabled = false end
            end
            if terrain and not perf.water then
                perf.water = { terrain.WaterWaveSize, terrain.WaterWaveSpeed, terrain.WaterReflectance }
                terrain.WaterWaveSize, terrain.WaterWaveSpeed, terrain.WaterReflectance = 0, 0, 0
            end
            pcall(function()
                if not perf.quality then perf.quality = settings().Rendering.QualityLevel end
                settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
            end)
            if perf.conn then perf.conn:Disconnect() end
            perf.conn = Workspace.DescendantAdded:Connect(function(d) task.defer(function() pcall(perfApply, d) end) end)
            task.spawn(function()
                local n = 0
                for _, d in ipairs(Workspace:GetDescendants()) do
                    if perf.token ~= myToken or not S.alive then return end
                    pcall(perfApply, d)
                    n += 1
                    if n % 300 == 0 then task.wait() end
                end
            end)
        else
            if perf.conn then perf.conn:Disconnect(); perf.conn = nil end
            for e in pairs(perf.fx) do if e.Parent then e.Enabled = true end; perf.fx[e] = nil end
            if terrain and perf.water then
                terrain.WaterWaveSize, terrain.WaterWaveSpeed, terrain.WaterReflectance = perf.water[1], perf.water[2], perf.water[3]
                perf.water = nil
            end
            if perf.quality then pcall(function() settings().Rendering.QualityLevel = perf.quality end); perf.quality = nil end
            for d, v in pairs(perf.orig) do
                if d.Parent then
                    pcall(function()
                        if d:IsA("BasePart") then d.Material, d.Reflectance, d.CastShadow = v[1], v[2], v[3]
                        else d.Enabled = v[1] end
                    end)
                end
                perf.orig[d] = nil
            end
        end
    end
    Janitor:Add(function() if perf.conn or next(perf.orig) or next(perf.fx) then pcall(perfToggle, false) end end)
end

-- ============================================================
-- Drawing Pool & Bounding-Box ESP
-- ============================================================
local drawings = {}
Janitor:Add(function()
    for d in pairs(drawings) do pcall(function() d:Remove() end) end
    table.clear(drawings)
end)

local function newDraw(class, props)
    if not HAS_DRAWING then return nil end
    local ok, d = pcall(Drawing.new, class)
    if not ok or not d then return nil end
    drawings[d] = true
    for k, v in pairs(props) do pcall(function() d[k] = v end) end
    return d
end

local function newObj() return { d = {}, t = {} } end
local function use(obj, key, class, props)
    local d = obj.d[key]
    if d == nil then d = newDraw(class, props) or false; obj.d[key] = d end
    if not d then return nil end
    obj.t[key] = true
    d.Visible = true
    return d
end
local function finish(obj)
    for key, d in pairs(obj.d) do
        if d and not obj.t[key] and d.Visible then d.Visible = false end
    end
    table.clear(obj.t)
end
local function freeObj(obj)
    for key, d in pairs(obj.d) do
        if d then drawings[d] = nil; pcall(function() d:Remove() end) end
        obj.d[key] = nil
    end
end

local COL_BLACK = Color3.new(0, 0, 0)
local COL_WHITE = Color3.new(1, 1, 1)
local COL_ENEMY = Color3.fromRGB(255, 75, 75)
local COL_VISIBLE = Color3.fromRGB(52, 211, 153)
local COL_ACCENT = Color3.fromRGB(56, 189, 248)

local espStep, hideChams, espColor
do
    local R15_BONES = {
        { "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
        { "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" }, { "LeftLowerArm", "LeftHand" },
        { "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" }, { "RightLowerArm", "RightHand" },
        { "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" }, { "LeftLowerLeg", "LeftFoot" },
        { "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" }, { "RightLowerLeg", "RightFoot" },
    }
    local R6_BONES = {
        { "Head", "Torso" }, { "Torso", "Left Arm" }, { "Torso", "Right Arm" },
        { "Torso", "Left Leg" }, { "Torso", "Right Leg" },
    }
    local espObjs, guiObjs, chams = {}, {}, {}

    local function freePlayer(plr)
        local o = espObjs[plr]
        if o then freeObj(o); espObjs[plr] = nil end
        local g = guiObjs[plr]
        if g then
            if g.label then g.label:Destroy() end
            if g.line then g.line:Destroy() end
            guiObjs[plr] = nil
        end
        local h = chams[plr]
        if h then h:Destroy(); chams[plr] = nil end
    end
    Janitor:Add(Players.PlayerRemoving:Connect(freePlayer))
    Janitor:Add(Players.PlayerAdded:Connect(function(p)
        if S.joinNotify and S.alive then Hub:Notify("Player Joined", p.DisplayName .. " (@" .. p.Name .. ")", 3) end
    end))
    Janitor:Add(Players.PlayerRemoving:Connect(function(p)
        if S.joinNotify and S.alive then Hub:Notify("Player Left", p.DisplayName .. " (@" .. p.Name .. ")", 3) end
    end))
    Janitor:Add(function()
        for plr in pairs(espObjs) do freePlayer(plr) end
        for plr in pairs(guiObjs) do freePlayer(plr) end
        for plr in pairs(chams) do freePlayer(plr) end
    end)

    function espColor(plr, char)
        if Cache.aimPart and Cache.aimPart:IsDescendantOf(char) then return COL_ACCENT end
        if S.espVisCheck then
            local head = char:FindFirstChild("Head")
            if head and isVisible(head) then return COL_VISIBLE end
        end
        if S.espTeamColor and plr.Team then return plr.TeamColor.Color end
        return COL_ENEMY
    end

    -- Tight 8-corner character bounding box projection (handles crouching, jumping, emotes)
    local function screenBox(char, root, vp)
        local cf, size
        local ok, c, s = pcall(function() return char:GetBoundingBox() end)
        if ok and safeTypeof(c) == "CFrame" and safeTypeof(s) == "Vector3"
            and s.X == s.X and s.X > 0.2 and s.X <= 20 and s.Y <= 20 and s.Z <= 20 then
            cf, size = c, s
        else
            cf, size = root.CFrame * CFrame.new(0, 0.35, 0), Vector3.new(3, 5.2, 3)
        end

        local minX, minY, maxX, maxY
        local any = false
        for ix = -0.5, 0.5, 1 do
            for iy = -0.5, 0.5, 1 do
                for iz = -0.5, 0.5, 1 do
                    local sp = Camera:WorldToViewportPoint(cf:PointToWorldSpace(Vector3.new(ix * size.X, iy * size.Y, iz * size.Z)))
                    if sp.Z > 0.05 then
                        any = true
                        minX = minX and math.min(minX, sp.X) or sp.X
                        maxX = maxX and math.max(maxX, sp.X) or sp.X
                        minY = minY and math.min(minY, sp.Y) or sp.Y
                        maxY = maxY and math.max(maxY, sp.Y) or sp.Y
                    end
                end
            end
        end
        if not any then return nil end
        local margin = 120
        minX = math.clamp(minX, -margin, vp.X + margin)
        maxX = math.clamp(maxX, -margin, vp.X + margin)
        minY = math.clamp(minY, -margin, vp.Y + margin)
        maxY = math.clamp(maxY, -margin, vp.Y + margin)
        local w, h = maxX - minX, maxY - minY
        if w < 2 or h < 2 then return nil end
        return minX, minY, w, h
    end

    local function drawBox(o, x, y, w, h, col)
        if S.espBoxFill then
            local fill = use(o, "boxF", "Square", { Thickness = 1, Filled = true, Transparency = 0.14, ZIndex = 0 })
            if fill then fill.Color = col; fill.Position = Vector2.new(x, y); fill.Size = Vector2.new(w, h) end
        end
        local outline = use(o, "boxO", "Square", { Thickness = 3, Filled = false, Color = COL_BLACK, ZIndex = 1 })
        if S.espBoxStyle == "Corners" then
            if outline then outline.Visible = false end
            local len = math.min(w, h) * 0.28
            local corners = { { x, y, 1, 1 }, { x + w, y, -1, 1 }, { x, y + h, 1, -1 }, { x + w, y + h, -1, -1 } }
            for i, c in ipairs(corners) do
                local a = use(o, "ch" .. i, "Line", { Thickness = 1.5, ZIndex = 2 })
                local b = use(o, "cv" .. i, "Line", { Thickness = 1.5, ZIndex = 2 })
                if a then a.Color = col; a.From = Vector2.new(c[1], c[2]); a.To = Vector2.new(c[1] + len * c[3], c[2]) end
                if b then b.Color = col; b.From = Vector2.new(c[1], c[2]); b.To = Vector2.new(c[1], c[2] + len * c[4]) end
            end
        else
            if outline then outline.Position = Vector2.new(x, y); outline.Size = Vector2.new(w, h) end
            local box = use(o, "box", "Square", { Thickness = 1, Filled = false, ZIndex = 2 })
            if box then box.Color = col; box.Position = Vector2.new(x, y); box.Size = Vector2.new(w, h) end
        end
    end

    local function drawHealth(o, x, y, h, hum)
        local pct = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
        local bg = use(o, "hpBg", "Square", { Thickness = 1, Filled = true, Color = Color3.fromRGB(16, 16, 18), Transparency = 0.75, ZIndex = 1 })
        local fg = use(o, "hp", "Square", { Thickness = 1, Filled = true, ZIndex = 2 })
        if bg then bg.Position = Vector2.new(x - 7, y - 1); bg.Size = Vector2.new(4, h + 2) end
        if fg then
            fg.Color = Color3.new(1 - pct, pct, 0.15)
            fg.Position = Vector2.new(x - 6, y + h * (1 - pct))
            fg.Size = Vector2.new(2, h * pct)
        end
    end

    local function drawSkeleton(o, char, col)
        local bones = char:FindFirstChild("UpperTorso") and R15_BONES or R6_BONES
        for i, pair in ipairs(bones) do
            local a, b = char:FindFirstChild(pair[1]), char:FindFirstChild(pair[2])
            if a and b then
                local va, vb = Camera:WorldToViewportPoint(a.Position), Camera:WorldToViewportPoint(b.Position)
                if va.Z > 0 and vb.Z > 0 then
                    local ln = use(o, "sk" .. i, "Line", { Thickness = 1, ZIndex = 2 })
                    if ln then ln.Color = col; ln.From = Vector2.new(va.X, va.Y); ln.To = Vector2.new(vb.X, vb.Y) end
                end
            end
        end
    end

    local function guiFallback(plr, text, bottomX, bottomY, topX, topY, show)
        local g = guiObjs[plr]
        if not show then
            if g then
                if g.label then g.label.Visible = false end
                if g.line then g.line.Visible = false end
            end
            return
        end
        if not g then g = {}; guiObjs[plr] = g end
        if text then
            if not g.label then
                g.label = make("TextLabel", {
                    Parent = Hub.Gui, Size = UDim2.fromOffset(220, 16), AnchorPoint = Vector2.new(0.5, 1),
                    BackgroundTransparency = 1, TextColor3 = COL_WHITE, TextStrokeTransparency = 0.45,
                    Font = Enum.Font.GothamBold, TextSize = 12, ZIndex = 0,
                })
            end
            g.label.Text = text
            g.label.Position = UDim2.fromOffset(topX, topY)
            g.label.Visible = true
        elseif g.label then
            g.label.Visible = false
        end
        if S.espTracer then
            if not g.line then
                g.line = make("Frame", { Parent = Hub.Gui, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = COL_WHITE, BorderSizePixel = 0, ZIndex = 0 })
            end
            local vs = Camera.ViewportSize
            local origin = S.espTracerOrigin == "Center" and Vector2.new(vs.X * 0.5, vs.Y * 0.5)
                or S.espTracerOrigin == "Mouse" and aimCenter()
                or Vector2.new(vs.X * 0.5, vs.Y)
            local d = Vector2.new(bottomX, bottomY) - origin
            g.line.Size = UDim2.fromOffset(d.Magnitude, 1.5)
            g.line.Position = UDim2.fromOffset((origin.X + bottomX) * 0.5, (origin.Y + bottomY) * 0.5)
            g.line.Rotation = math.deg(math.atan2(d.Y, d.X))
            g.line.Visible = true
        elseif g.line then
            g.line.Visible = false
        end
    end

    function hideChams()
        for plr, h in pairs(chams) do h:Destroy(); chams[plr] = nil end
    end

    function espStep()
        local anyText = S.espName or S.espDist
        local anyDraw = S.espBox or anyText or S.espHealth or S.espTracer or S.espSkeleton or S.espHeadDot or S.espTool
        local camPos = Camera.CFrame.Position
        local vs = Camera.ViewportSize
        local entries = {}

        for _, plr in ipairs(entities()) do
            local char, hum, root = getRig(plr)
            local o = espObjs[plr]
            local shown = false
            if char and not (S.espHideTeam and isTeammate(plr)) then
                local dist = (root.Position - camPos).Magnitude
                if dist <= S.espMaxDist then
                    entries[#entries + 1] = { plr = plr, char = char, dist = dist }
                    if S.espOffscreen and HAS_DRAWING then
                        if not o then o = newObj(); espObjs[plr] = o end
                        local sp = project(root.Position)
                        if not sp or sp.X < 0 or sp.Y < 0 or sp.X > vs.X or sp.Y > vs.Y then
                            local rel = Camera.CFrame:VectorToObjectSpace(root.Position - camPos)
                            local dir = Vector2.new(rel.X, -rel.Z)
                            if dir.Magnitude > 1e-4 then
                                dir = dir.Unit
                                local sd = Vector2.new(dir.X, -dir.Y)
                                local p = Vector2.new(vs.X * 0.5, vs.Y * 0.5) + sd * (math.min(vs.X, vs.Y) * 0.4)
                                local perp = Vector2.new(-sd.Y, sd.X)
                                local tri = use(o, "arrow", "Triangle", { Filled = true, Thickness = 1, ZIndex = 2 })
                                if tri then
                                    tri.Color = espColor(plr, char)
                                    tri.PointA = p + sd * 13
                                    tri.PointB = p - sd * 6 + perp * 7
                                    tri.PointC = p - sd * 6 - perp * 7
                                end
                            end
                        end
                    end
                    if anyDraw then
                        local x, y, w, h = screenBox(char, root, vs)
                        if x and not (S.espHideUnderMenu and insideWindow(x + w * 0.5, y + h * 0.5)) then
                            shown = true
                            local col = espColor(plr, char)
                            if HAS_DRAWING then
                                if not o then o = newObj(); espObjs[plr] = o end
                                if S.espBox then drawBox(o, x, y, w, h, col) end
                                if S.espHealth then drawHealth(o, x, y, h, hum) end
                                if S.espName then
                                    local t = use(o, "name", "Text", { Size = 13, Center = true, Outline = true, OutlineColor = COL_BLACK, ZIndex = 3 })
                                    if t then t.Text = plr.DisplayName; t.Color = col; t.Position = Vector2.new(x + w * 0.5, y - 16) end
                                end
                                if S.espDist then
                                    local t = use(o, "dist", "Text", { Size = 12, Center = true, Outline = true, OutlineColor = COL_BLACK, ZIndex = 3 })
                                    if t then t.Text = string.format("[%dm]", math.floor(dist)); t.Color = COL_WHITE; t.Position = Vector2.new(x + w * 0.5, y + h + 2) end
                                end
                                if S.espTool then
                                    local tool = char:FindFirstChildOfClass("Tool")
                                    if tool then
                                        local t = use(o, "tool", "Text", { Size = 12, Center = true, Outline = true, OutlineColor = COL_BLACK, ZIndex = 3 })
                                        if t then t.Text = tool.Name; t.Color = Color3.fromRGB(251, 191, 36); t.Position = Vector2.new(x + w * 0.5, y + h + (S.espDist and 15 or 2)) end
                                    end
                                end
                                if S.espTracer then
                                    local ln = use(o, "tracer", "Line", { Thickness = 1, ZIndex = 1 })
                                    if ln then
                                        local origin = S.espTracerOrigin == "Center" and Vector2.new(vs.X * 0.5, vs.Y * 0.5)
                                            or S.espTracerOrigin == "Mouse" and aimCenter()
                                            or Vector2.new(vs.X * 0.5, vs.Y)
                                        ln.Color = col; ln.From = origin; ln.To = Vector2.new(x + w * 0.5, y + h)
                                    end
                                end
                                if S.espSkeleton then drawSkeleton(o, char, col) end
                                if S.espHeadDot then
                                    local head = char:FindFirstChild("Head")
                                    if head then
                                        local hv = Camera:WorldToViewportPoint(head.Position)
                                        if hv.Z > 0 then
                                            local c = use(o, "head", "Circle", { Thickness = 1, NumSides = 16, Filled = false, ZIndex = 2 })
                                            if c then c.Color = col; c.Position = Vector2.new(hv.X, hv.Y); c.Radius = math.max(2, h * 0.07) end
                                        end
                                    end
                                end
                            else
                                local text = nil
                                if anyText or S.espHealth then
                                    text = (S.espName and plr.DisplayName or plr.Name)
                                    if S.espDist then text ..= " [" .. math.floor(dist) .. "m]" end
                                    if S.espHealth then text ..= " " .. math.floor(hum.Health) .. "hp" end
                                end
                                guiFallback(plr, text, x + w * 0.5, y + h, x + w * 0.5, y - 2, true)
                            end
                        end
                    end
                end
            end
            if not shown then
                local g = guiObjs[plr]
                if g then guiFallback(plr, nil, 0, 0, 0, 0, false) end
            end
            if o then finish(o) end
        end

        for plr in pairs(espObjs) do
            if plr.IsNPC and not npcSet[plr.Character] then freePlayer(plr) end
        end
        for plr in pairs(chams) do
            if plr.IsNPC and not npcSet[plr.Character] then freePlayer(plr) end
        end

        if S.espChams then
            table.sort(entries, function(a, b) return a.dist < b.dist end)
            local keep = {}
            for i = 1, math.min(#entries, 30) do
                local e = entries[i]
                keep[e.plr] = true
                local h = chams[e.plr]
                if not h then
                    h = Instance.new("Highlight")
                    h.FillTransparency = 0.65
                    h.OutlineTransparency = 0
                    h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    h.Parent = Hub.Gui
                    chams[e.plr] = h
                end
                local col = espColor(e.plr, e.char)
                h.FillColor = col; h.OutlineColor = col; h.Adornee = e.char
            end
            for plr, h in pairs(chams) do if not keep[plr] then h:Destroy(); chams[plr] = nil end end
        elseif next(chams) then
            hideChams()
        end
    end
end

-- ============================================================
-- HUD: FOV Circles, Target Snapline, Crosshair, Watermark, Radar
-- ============================================================
local hud = newObj()
local radarDots = {}

local function hudStep()
    local center = aimCenter()
    if S.showFOV and S.aimbot then
        local c = use(hud, "fovAim", "Circle", { NumSides = 64, Thickness = 1.2, Filled = false, Color = COL_ACCENT, Transparency = 0.75 })
        if c then c.Position = center; c.Radius = S.aimFOV end
        if Cache.aimPart and Cache.aimPart.Parent then
            local sp = project(Cache.aimPart.Position)
            if sp then
                local snap = use(hud, "snapAim", "Line", { Thickness = 1, Color = COL_ACCENT, Transparency = 0.65 })
                if snap then snap.From = center; snap.To = sp end
            end
        end
    end
    if S.showFOV and S.silentAim then
        local c = use(hud, "fovSilent", "Circle", { NumSides = 64, Thickness = 1, Filled = false, Color = Color3.fromRGB(251, 146, 60), Transparency = 0.65 })
        if c then c.Position = center; c.Radius = S.silentFOV end
    end

    if S.crosshair then
        local vs0 = Camera.ViewportSize
        local c0 = Vector2.new(vs0.X * 0.5, vs0.Y * 0.5)
        local gap, len = 4, 8
        for i, sg in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
            local ln = use(hud, "xh" .. i, "Line", { Thickness = 1.5, Color = COL_ACCENT, ZIndex = 4 })
            if ln then ln.From = c0 + Vector2.new(sg[1], sg[2]) * gap; ln.To = c0 + Vector2.new(sg[1], sg[2]) * (gap + len) end
        end
    end

    if S.statsHud or S.watermark then
        local t = use(hud, "stats", "Text", { Size = 13, Outline = true, OutlineColor = COL_BLACK, Color = COL_WHITE, ZIndex = 4 })
        if t then
            local prefix = S.watermark and ("PRIMEX v5  |  " .. gameName .. "  |  ") or ""
            t.Text = prefix .. string.format("FPS %d  |  Ping %d ms", math.floor(S.fps + 0.5), math.floor(S.ping + 0.5))
            t.Position = Vector2.new(12, 10)
        end
    end

    if S.espRadar then
        local vs = Camera.ViewportSize
        local r = S.radarSize * 0.5
        local rc = Vector2.new(vs.X - r - 20, r + 20)
        local bg = use(hud, "radarBg", "Circle", { NumSides = 48, Filled = true, Color = Color3.fromRGB(9, 9, 12), Transparency = 0.55, ZIndex = 1 })
        local ring = use(hud, "radarRing", "Circle", { NumSides = 48, Filled = false, Thickness = 1.5, Color = COL_ACCENT, ZIndex = 2 })
        local me = use(hud, "radarMe", "Circle", { NumSides = 12, Filled = true, Color = COL_WHITE, ZIndex = 3 })
        if bg then bg.Position = rc; bg.Radius = r end
        if ring then ring.Position = rc; ring.Radius = r end
        if me then me.Position = rc; me.Radius = 3 end

        local mine = localRoot()
        local look = Camera.CFrame.LookVector
        local flat = Vector3.new(look.X, 0, look.Z)
        if mine and flat.Magnitude > 1e-3 then
            local yawCF = CFrame.lookAt(Vector3.zero, flat)
            local scale = r / math.max(S.radarRange, 1)
            for _, plr in ipairs(entities()) do
                local char, _, root = getRig(plr)
                local dot = radarDots[plr]
                if char and not (S.espHideTeam and isTeammate(plr)) then
                    if not dot then dot = newObj(); radarDots[plr] = dot end
                    local rel = root.Position - mine.Position
                    local lv = yawCF:VectorToObjectSpace(Vector3.new(rel.X, 0, rel.Z))
                    local p = Vector2.new(lv.X, lv.Z) * scale
                    if p.Magnitude > r - 3 then p = p.Unit * (r - 3) end
                    local d = use(dot, "dot", "Circle", { NumSides = 10, Filled = true, ZIndex = 3 })
                    if d then d.Position = rc + p; d.Radius = 3; d.Color = espColor(plr, char) end
                end
                if dot then finish(dot) end
            end
        end
    else
        for _, dot in pairs(radarDots) do
            for _, d in pairs(dot.d) do if d and d.Visible then d.Visible = false end end
        end
    end
    finish(hud)
end

Janitor:Add(Players.PlayerRemoving:Connect(function(plr)
    local dot = radarDots[plr]
    if dot then freeObj(dot); radarDots[plr] = nil end
end))
Janitor:Add(function()
    for plr, dot in pairs(radarDots) do freeObj(dot); radarDots[plr] = nil end
    freeObj(hud)
end)

-- ============================================================
-- Teleport, Server Hop, Stats & Anti-AFK
-- ============================================================
local tpTween = nil
local function findPlayer(query)
    if not query or query == "" then return nil end
    local lq = string.lower(query)
    local prefix, sub
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then
            local n, dn = string.lower(p.Name), string.lower(p.DisplayName)
            if n == lq or dn == lq then return p end
            if not prefix and (string.sub(n, 1, #lq) == lq or string.sub(dn, 1, #lq) == lq) then prefix = p end
            if not sub and (string.find(n, lq, 1, true) or string.find(dn, lq, 1, true)) then sub = p end
        end
    end
    return prefix or sub
end

local function teleportToPlayer(plr)
    if not plr then return false, "Select a player first" end
    local _, _, tr = getRig(plr)
    local r = localRoot()
    if not tr then return false, plr.Name .. " has no live character" end
    if not r then return false, "Your character is not ready" end
    local goal = tr.CFrame * CFrame.new(0, 0, 3)
    if S.tpType == "Tween" then
        if tpTween then tpTween:Cancel() end
        local t = math.clamp((r.Position - goal.Position).Magnitude / 120, 0.25, 4)
        local tw = TweenService:Create(r, TweenInfo.new(t, Enum.EasingStyle.Linear), { CFrame = goal })
        tpTween = tw
        r.Anchored = true
        tw.Completed:Connect(function()
            if tpTween == tw then
                tpTween = nil
                if r.Parent then r.Anchored = false; r.AssemblyLinearVelocity = Vector3.zero end
            end
        end)
        tw:Play()
        return true, "Tweening to " .. plr.Name
    end
    r.CFrame = goal
    r.AssemblyLinearVelocity = Vector3.zero
    return true, "Teleported to " .. plr.Name
end
Janitor:Add(function()
    if tpTween then
        tpTween:Cancel(); tpTween = nil
        local r = localRoot()
        if r then r.Anchored = false end
    end
end)

local function nearestEnemy()
    local r = localRoot()
    if not r then return nil end
    local best, bestD
    for _, p in ipairs(entities()) do
        if not (S.teamCheck and isTeammate(p)) then
            local _, _, root = getRig(p)
            if root then
                local d = (root.Position - r.Position).Magnitude
                if not bestD or d < bestD then best, bestD = p, d end
            end
        end
    end
    return best
end

local function stopSpectate()
    local hum = localHumanoid()
    if hum then Camera.CameraSubject = hum end
end
local function spectatePlayer(plr)
    if not plr then return false, "Select a player first" end
    local char, hum = getRig(plr)
    if not char or hum.fake then return false, plr.Name .. " has no live humanoid" end
    Camera.CameraSubject = hum
    return true, "Spectating " .. plr.Name
end

local function rejoin()
    pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP) end)
    task.delay(6, function()
        if S.alive then pcall(function() TeleportService:Teleport(game.PlaceId, LP) end) end
    end)
end

local function httpGet(url)
    local ok, body = pcall(function() return game:HttpGet(url) end)
    if ok and type(body) == "string" and body ~= "" then return body end
    local req = (syn and syn.request) or request or http_request
    if req then
        local ok2, res = pcall(req, { Url = url, Method = "GET" })
        if ok2 and res and res.Body then return res.Body end
    end
    return nil
end

local function serverHop()
    local url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100", game.PlaceId)
    local body = httpGet(url)
    if not body then return false, "No HTTP access in this executor" end
    local ok, data = pcall(HttpService.JSONDecode, HttpService, body)
    if not ok or type(data) ~= "table" or type(data.data) ~= "table" then return false, "Unexpected server list" end
    local pool = {}
    for _, sv in ipairs(data.data) do
        if sv.id ~= game.JobId and sv.playing and sv.maxPlayers and sv.playing < sv.maxPlayers - 1 then
            pool[#pool + 1] = sv.id
        end
    end
    if #pool == 0 then return false, "No joinable server found" end
    local tok = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, pool[math.random(#pool)], LP) end)
    return tok, tok and "Joining another server..." or "Teleport failed"
end

local statsService = nil
pcall(function() statsService = game:GetService("Stats") end)
local lastPingAt = 0
local function updatePing(now)
    if now - lastPingAt < 0.5 then return end
    lastPingAt = now
    pcall(function() S.ping = statsService.Network.ServerStatsItem["Data Ping"]:GetValue() end)
end

Janitor:Add(LP.Idled:Connect(function()
    if not S.antiAfk then return end
    pcall(function() VirtualUser:CaptureController(); VirtualUser:ClickButton2(Vector2.new()) end)
end))

task.spawn(function()
    pcall(function()
        local gui = CoreGui:WaitForChild("RobloxPromptGui", 15)
        local overlay = gui and gui:WaitForChild("promptOverlay", 15)
        if not overlay or not S.alive then return end
        Janitor:Add(overlay.ChildAdded:Connect(function(c)
            if c.Name == "ErrorPrompt" and S.autoReconnect and S.alive then task.wait(2); rejoin() end
        end))
    end)
end)

-- ============================================================
-- Frame Loops
-- ============================================================
local lastFrame = os.clock()
local function onFrame()
    local now = os.clock()
    local dt = now - lastFrame
    lastFrame = now
    if not S.alive then return end
    Camera = Workspace.CurrentCamera or Camera
    if not Camera then return end
    frameId += 1
    if dt > 0 then S.fps = S.fps + (1 / dt - S.fps) * math.min(1, dt * 2.5) end
    if S.statsHud or S.watermark then updatePing(now) end
    guarded("targets", updateTargets, now)
    guarded("aim", aimStep, dt)
    guarded("rcs", rcsStep)
    guarded("trigger", triggerStep, now)
    guarded("camera", cameraStep)
    guarded("visual", visualStep)
    guarded("esp", espStep)
    guarded("hud", hudStep)
    Inp.mdy = 0
end

local lastBeat = os.clock()
local function onHeartbeat()
    local now = os.clock()
    local dt = math.clamp(now - lastBeat, 1 / 240, 0.05)
    lastBeat = now
    if not S.alive then return end
    guarded("speed", speedStep, dt)
    guarded("fly", flyStep, dt)
    guarded("invuln", invulnStep)
    guarded("ragdoll", ragdollStep, now)
    guarded("lighting", lightingStep)
    guarded("hitbox", hitboxStep)
    guarded("bhop", bhopStep)
end

local okBind = pcall(function() RunService:BindToRenderStep("PrimeXFrame", 1000, onFrame) end)
if okBind then
    Janitor:Add(function() pcall(function() RunService:UnbindFromRenderStep("PrimeXFrame") end) end)
else
    Janitor:Add(RunService.RenderStepped:Connect(onFrame))
end
Janitor:Add(RunService.Heartbeat:Connect(onHeartbeat))
Janitor:Add(RunService.Stepped:Connect(function() if S.alive then guarded("collision", collisionStep) end end))

-- ============================================================
-- UI Definition
-- ============================================================
local Elements = {}
local function add(e) table.insert(Elements, e) end
local function section(tab, name) add({ Type = "Section", Name = name, Tab = tab }) end
local function label(tab, text) add({ Type = "Label", Name = text, Tab = tab }) end
local function button(tab, name, desc, cb) add({ Type = "Button", Name = name, Tab = tab, Desc = desc, Callback = cb }) end
local function toggle(tab, name, key, desc, onFn, offFn)
    add({ Type = "Toggle", Name = name, Tab = tab, Desc = desc, Default = D[key],
        On = function() S[key] = true; if onFn then onFn() end end,
        Off = function() S[key] = false; if offFn then offFn() end end })
end
local function slider(tab, name, key, min, max, decimals, desc, after)
    add({ Type = "Slider", Name = name, Tab = tab, Desc = desc, Min = min, Max = max, Decimals = decimals, Default = D[key],
        Callback = function(v) S[key] = v; if after then after(v) end end })
end
local function dropdown(tab, name, key, options, desc, after)
    add({ Type = "Dropdown", Name = name, Tab = tab, Desc = desc, Options = options, Default = D[key],
        Callback = function(v) S[key] = v; if after then after(v) end end })
end
local function keybind(tab, name, key, desc, cb, onChange)
    add({ Type = "Keybind", Name = name, Tab = tab, Desc = desc, Key = key, Callback = cb, OnChange = onChange })
end
local function flip(name) Hub:Set(name, not Hub.Flags[name]) end
local function panic()
    local names = {}
    for n, v in pairs(Hub.Flags) do if v == true and Hub.Setters[n] then names[#names + 1] = n end end
    for _, n in ipairs(names) do pcall(Hub.Setters[n], false) end
    Hub:Notify("PrimeX v5", "All features switched off", 2.5)
end

-- Main
section("Main", "PrimeX v5 — Universal Suite")
label("Main", "PlaceId: " .. tostring(game.PlaceId) .. "  |  GameId: " .. tostring(game.GameId)
    .. "\nHooks: " .. (HOOK_CAPABLE and "READY" or "UNAVAILABLE")
    .. "  |  Drawing: " .. (HAS_DRAWING and "READY" or "GUI FALLBACK")
    .. "  |  MouseRel: " .. (mouseMoveRel and "READY" or "UNAVAILABLE"))
button("Main", "Panic (All Off)", "Instantly disables every active feature", panic)
button("Main", "Rejoin Server", "Reconnects to the current server", rejoin)
button("Main", "Server Hop", "Joins a different public server", function()
    task.spawn(function() local _, msg = serverHop(); Hub:Notify("Server Hop", msg, 3.5) end)
end)

-- Combat
D.preset = "Competitive"
S.preset = "Competitive"
local PRESETS = {
    ["Competitive (Strong)"] = { ["Aim Mode"] = "CFrame", ["Aim FOV"] = 180, ["Aim Smoothness"] = 3, ["Smoothing Style"] = "Adaptive", ["Aim Tracking"] = 0.95, ["Prediction"] = true, ["Aim Part"] = "Head", ["Wall Check"] = true, ["Sticky Target"] = true },
    ["Rage / Instant"] = { ["Aim Mode"] = "CFrame", ["Aim FOV"] = 360, ["Aim Smoothness"] = 1, ["Smoothing Style"] = "Snap", ["Aim Tracking"] = 1.0, ["Prediction"] = true, ["Aim Part"] = "Head", ["Wall Check"] = false, ["Sticky Target"] = true },
    ["Legit (Humanized)"] = { ["Aim Mode"] = "Hybrid", ["Aim FOV"] = 90, ["Aim Smoothness"] = 14, ["Smoothing Style"] = "Spring", ["Humanization"] = 25, ["Max Aim Speed"] = 240, ["Aim Part"] = "Auto", ["Wall Check"] = true },
    ["PvE (NPCs)"] = { ["Target NPCs"] = true, ["Team Check"] = false, ["Aim FOV"] = 200, ["Aim Smoothness"] = 4, ["Aim Part"] = "Torso", ["Wall Check"] = true },
}
local function applyPreset(name)
    local p = PRESETS[name]
    if not p then return end
    for n, v in pairs(p) do Hub:Set(n, v) end
    Hub:Notify("Preset", name .. " applied", 2.5)
end

section("Combat", "Profiles")
dropdown("Combat", "Combat Preset", "preset", { "Competitive (Strong)", "Rage / Instant", "Legit (Humanized)", "PvE (NPCs)" }, "Instant combat tuning presets", applyPreset)
section("Combat", "Aimbot")
toggle("Combat", "Aimbot", "aimbot", "Locks onto the best valid target")
dropdown("Combat", "Aim Activation", "aimActivation", { "Hold RMB", "Hold LMB", "Hold Key", "Toggle Key", "Always" })
dropdown("Combat", "Aim Mode", "aimMode", { "CFrame", "Hybrid", "Mouse" }, "CFrame = direct angle lock, Hybrid = Mouse when locked else CFrame")
dropdown("Combat", "Aim Part", "aimPart", { "Auto", "Head", "Torso", "HumanoidRootPart", "Nearest" })
dropdown("Combat", "Target Priority", "aimPriority", { "Closest to crosshair", "Closest by distance", "Lowest health" })
dropdown("Combat", "FOV Anchor", "fovAnchor", { "Auto", "Center", "Cursor" })
toggle("Combat", "Sticky Target", "stickyTarget", "Keeps lock until target leaves widened FOV")
toggle("Combat", "Target NPCs", "targetNPCs", "Include non-player humanoids", function() setNPCTracking(true) end, function() setNPCTracking(false) end)
slider("Combat", "Aim FOV", "aimFOV", 20, 720, 0)
slider("Combat", "Aim Range", "aimRange", 100, 3000, 0)
toggle("Combat", "Show FOV & Snapline", "showFOV")

section("Combat", "Smoothing & Prediction")
dropdown("Combat", "Smoothing Style", "aimSmoothMode", { "Adaptive", "Snap", "Exponential", "Spring", "Linear" })
slider("Combat", "Aim Smoothness", "aimSmooth", 1, 40, 0, "1 = instant lock, higher = smoother")
slider("Combat", "Aim Tracking", "aimTrack", 0, 1, 2, "Feed-forward velocity lead")
slider("Combat", "Target Smoothing", "aimFilter", 0, 60, 0)
slider("Combat", "Max Aim Speed", "aimMaxSpeed", 0, 1440, 0, "0 = uncapped")
slider("Combat", "Aim Deadzone", "aimDeadzone", 0, 2, 2)
slider("Combat", "Humanization", "aimHuman", 0, 100, 0)
toggle("Combat", "Team Check", "teamCheck")
toggle("Combat", "Wall Check", "wallCheck")
toggle("Combat", "Ignore ForceField", "ignoreFF")
toggle("Combat", "Prediction", "prediction")
slider("Combat", "Prediction Latency", "predLatency", 0, 0.3, 2)
slider("Combat", "Projectile Speed", "projSpeed", 0, 2000, 0, "0 = hitscan")
button("Combat", "Calibrate Mouse", "Measures sensitivity for Mouse mode (lock cursor first)", function()
    task.spawn(function() local ok, msg = calibrateMouse(); Hub:Notify(ok and "Calibrated" or "Calibration Failed", msg, 3.5) end)
end)

section("Combat", "Silent Aim & Shot Redirect")
toggle("Combat", "Silent Aim", "silentAim", "Redirects weapon raycasts, camera rays, and Mouse.Hit toward target", ensureHooks)
toggle("Combat", "Silent: Visible Only", "silentVisible")
toggle("Combat", "Silent: Raycast", "silentRay")
toggle("Combat", "Silent: Camera Rays", "silentCam")
toggle("Combat", "Silent: Mouse.Hit", "silentMouse", nil, ensureHooks)
dropdown("Combat", "Silent Part", "silentPart", { "Head", "Torso", "HumanoidRootPart", "Auto", "Nearest" })
slider("Combat", "Silent FOV", "silentFOV", 40, 720, 0)
slider("Combat", "Silent Hit Chance", "silentHitChance", 1, 100, 0)
toggle("Combat", "Shoot Through Walls", "stw", "Filters weapon shot casts to enemy characters while LMB is held", ensureHooks)

section("Combat", "Triggerbot, Recoil & Hitbox")
toggle("Combat", "Triggerbot", "triggerbot")
dropdown("Combat", "Trigger Mode", "triggerMode", { "Crosshair", "FOV" })
toggle("Combat", "Trigger Hold Fire", "triggerHold")
slider("Combat", "Trigger Distance", "triggerDist", 10, 1500, 0)
slider("Combat", "Trigger Delay", "triggerDelay", 0.01, 0.4, 2)
toggle("Combat", "Recoil Control", "rcs")
slider("Combat", "Recoil Strength", "rcsStrength", 10, 100, 0)
toggle("Combat", "Hitbox Expander", "hitbox")
dropdown("Combat", "Hitbox Part", "hitboxPart", { "HumanoidRootPart", "Head" })
slider("Combat", "Hitbox Size", "hitboxSize", 2, 25, 0)

-- Visuals
section("Visuals", "Bounding-Box ESP")
toggle("Visuals", "ESP Box", "espBox")
dropdown("Visuals", "ESP Box Style", "espBoxStyle", { "Corners", "Full" })
toggle("Visuals", "ESP Box Fill", "espBoxFill")
toggle("Visuals", "ESP Name", "espName")
toggle("Visuals", "ESP Held Tool", "espTool")
toggle("Visuals", "ESP Distance", "espDist")
toggle("Visuals", "ESP Health Bar", "espHealth")
toggle("Visuals", "ESP Tracer", "espTracer")
dropdown("Visuals", "Tracer Origin", "espTracerOrigin", { "Bottom", "Center", "Mouse" })
toggle("Visuals", "ESP Skeleton", "espSkeleton")
toggle("Visuals", "ESP Head Dot", "espHeadDot")
toggle("Visuals", "Offscreen Arrows", "espOffscreen")
toggle("Visuals", "ESP Chams", "espChams", "Wallhack Highlight (nearest 30)", nil, hideChams)
toggle("Visuals", "ESP Team Colors", "espTeamColor")
toggle("Visuals", "ESP Visibility Color", "espVisCheck")
toggle("Visuals", "ESP Hide Teammates", "espHideTeam")
toggle("Visuals", "Hide ESP Under Menu", "espHideUnderMenu")
slider("Visuals", "ESP Max Distance", "espMaxDist", 100, 5000, 0)

section("Visuals", "HUD & World")
toggle("Visuals", "Radar", "espRadar")
slider("Visuals", "Radar Size", "radarSize", 80, 240, 0)
slider("Visuals", "Radar Range", "radarRange", 50, 600, 0)
toggle("Visuals", "Custom Crosshair", "crosshair")
toggle("Visuals", "Watermark & Stats", "watermark")
toggle("Visuals", "Fullbright", "fullbright")
toggle("Visuals", "No Fog", "noFog")
toggle("Visuals", "Time Changer", "timeChanger")
slider("Visuals", "Time Of Day", "timeValue", 0, 24, 1)
toggle("Visuals", "FOV Changer", "fovChanger")
slider("Visuals", "Field Of View", "fovValue", 40, 120, 0)
toggle("Visuals", "Unlock Camera Zoom", "unlockZoom", nil, function() setUnlockZoom(true) end, function() setUnlockZoom(false) end)
toggle("Visuals", "Performance Boost", "perfBoost", nil, function() pcall(perfToggle, true) end, function() pcall(perfToggle, false) end)

-- Movement
section("Movement", "Movement")
toggle("Movement", "Fly", "fly", "WASD + Space / LeftCtrl")
slider("Movement", "Fly Speed", "flySpeed", 10, 300, 0)
toggle("Movement", "Speed Hack", "speedHack")
dropdown("Movement", "Speed Mode", "speedMode", { "WalkSpeed", "CFrame" }, "Use CFrame if the game resets WalkSpeed")
slider("Movement", "Speed Value", "speedValue", 16, 220, 0)
toggle("Movement", "Jump Power Hack", "jumpHack")
slider("Movement", "Jump Power", "jumpValue", 50, 300, 0)
toggle("Movement", "Noclip", "noclip")
toggle("Movement", "Infinite Jump", "infJump")
toggle("Movement", "Bunny Hop", "bhop")
toggle("Movement", "Click Teleport", "clickTP", "Ctrl + Left Click")

section("Movement", "Player Teleport")
dropdown("Movement", "Teleport Type", "tpType", { "Instant", "Tween" })
local tpQuery = ""
add({ Type = "Textbox", Name = "Target Player", Tab = "Movement", Placeholder = "name or display name", Callback = function(v) tpQuery = v end, FireOnLeave = true })
button("Movement", "Teleport to Player", nil, function()
    local _, msg = teleportToPlayer(findPlayer(tpQuery))
    Hub:Notify("Teleport", msg, 3)
end)
button("Movement", "Teleport to Nearest Enemy", nil, function()
    local _, msg = teleportToPlayer(nearestEnemy())
    Hub:Notify("Teleport", msg, 3)
end)

-- Character & Misc
section("Misc", "Character & Protection")
toggle("Misc", "Invulnerability (Client)", "invulnerable")
toggle("Misc", "Invisible (Client)", "invisible")
toggle("Misc", "Ghost Mode (Client)", "ghost")
toggle("Misc", "Anti Ragdoll", "antiRagdoll")
toggle("Misc", "Anti AFK", "antiAfk")
toggle("Misc", "Auto Reconnect", "autoReconnect")
toggle("Misc", "Join / Leave Alerts", "joinNotify")

section("Misc", "Spectate")
local specQuery = ""
add({ Type = "Textbox", Name = "Spectate Target", Tab = "Misc", Placeholder = "name or display name", Callback = function(v) specQuery = v end, FireOnLeave = true })
button("Misc", "Spectate Player", nil, function()
    local _, msg = spectatePlayer(findPlayer(specQuery))
    Hub:Notify("Spectate", msg, 3)
end)
button("Misc", "Stop Spectating", nil, stopSpectate)

-- Binds
section("Binds", "Hotkeys")
keybind("Binds", "Aim Key", "None", "Used when Aim Activation is Hold Key or Toggle Key", function() end, setAimKey)
keybind("Binds", "Bind: Aimbot", "None", nil, function() flip("Aimbot") end)
keybind("Binds", "Bind: Silent Aim", "None", nil, function() flip("Silent Aim") end)
keybind("Binds", "Bind: Fly", "G", nil, function() flip("Fly") end)
keybind("Binds", "Bind: Noclip", "N", nil, function() flip("Noclip") end)
keybind("Binds", "Bind: ESP Box", "None", nil, function() flip("ESP Box") end)
keybind("Binds", "Bind: Panic", "End", nil, panic)

Hub:Build(Elements, { "Main", "Combat", "Visuals", "Movement", "Misc", "Binds", "Settings" })

-- Character Lifecycle & Full Unload
local function onCharacter(char)
    task.wait(0.25)
    if not S.alive then return end
    rebuildCharItems(char)
    ragdoll.was = false
    invulnFF = nil
    fly.bv, fly.bg, fly.vel, fly.wasActive = nil, nil, Vector3.zero, false
end
Janitor:Add(LP.CharacterAdded:Connect(onCharacter))
if LP.Character then task.spawn(onCharacter, LP.Character) end

local destroyed = false
local origDestroy = Hub.Destroy
function Hub:Destroy(instant)
    if destroyed then return end
    destroyed = true
    S.alive = false
    pcall(origDestroy, self, instant)
    destroyFlyObjects()
    pcall(stopSpectate)
    local hum = localHumanoid()
    if hum then
        hum.PlatformStand = false
        if origWS[hum] then hum.WalkSpeed = origWS[hum]; origWS[hum] = nil end
        if origJump[hum] then hum.UseJumpPower = origJump[hum][1]; hum.JumpPower = origJump[hum][2]; origJump[hum] = nil end
        if ragdoll.was then
            hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
            hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
        end
    end
    restoreKeys(INVIS_KEYS)
    restoreKeys(NOCLIP_KEYS)
    if invulnFF then invulnFF:Destroy(); invulnFF = nil end
    Janitor:Clean()
end
