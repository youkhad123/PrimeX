--[[
    PRIMEX | Voxel Wars
    Wyvern Hub UI + Universal Script feature set
    Open / close: RightShift
]]

local Library = (function()
local Library = {}
Library.__index = Library

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local TextService = game:GetService("TextService")
local LP = Players.LocalPlayer
local typeof = typeof
pcall(function() local env = getfenv and getfenv(1); if env and type(rawget(env, "__typeof")) == "function" then typeof = rawget(env, "__typeof") end end)
local ContentProvider = game:GetService("ContentProvider")
local HttpService = game:GetService("HttpService")

local LANG = {
	en = { MenuSize = "Menu size", Search = "Search...", Settings = "Settings", ToggleKey = "Toggle key", Destroy = "Destroy hub", DestroyDesc = "Closes the hub and turns off every function", Loaded = "Loaded! Toggle key: ", Error = "Error: ", LoopError = "Loop error: ", Select = "Select...", Type = "Type...", Reset = "Reset saved settings", ResetDesc = "Next start uses the default values again", ResetDone = "Saved settings cleared", Update = "A new version is out - run the script again to get it." },
}

local function imageUrl(id)
	id = tostring(id or "")
	if tonumber(id) then return "rbxassetid://" .. id end
	return id
end
local function setImage(label, id)
	label.Image = imageUrl(id)
	if tonumber(id) then
		task.spawn(function()
			pcall(function()
				ContentProvider:PreloadAsync({ label }, function(_, status)
					if status ~= Enum.AssetFetchStatus.Success then
						label.Image = "rbxthumb://type=Asset&id=" .. tostring(id) .. "&w=150&h=150"
					end
				end)
			end)
		end)
	end
end
Library.setImage = setImage

local function hex(h, fallback)
	if typeof(h) == "Color3" then return h end
	local ok, c = pcall(function() return Color3.fromHex(h) end)
	if ok and c then return c end
	return fallback or Color3.new(1, 1, 1)
end

local BOLD = { Gotham = "GothamBold", SourceSans = "SourceSansBold", Roboto = "RobotoCondensed", Nunito = "Nunito", Ubuntu = "Ubuntu" }
local function font(name, bold)
	local n = name or "Gotham"
	if bold and BOLD[n] then n = BOLD[n] end
	local ok, f = pcall(function() return Enum.Font[n] end)
	if ok and f then return f end
	return bold and Enum.Font.GothamBold or Enum.Font.Gotham
end

local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t or 0.25, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function make(class, props, children)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then o[k] = v end
	end
	for _, c in ipairs(children or {}) do c.Parent = o end
	if props and props.Parent then o.Parent = props.Parent end
	return o
end

local function corner(r) return make("UICorner", { CornerRadius = UDim.new(0, r) }) end
local function pad(l, r, t, b)
	return make("UIPadding", { PaddingLeft = UDim.new(0, l), PaddingRight = UDim.new(0, r or l), PaddingTop = UDim.new(0, t or l), PaddingBottom = UDim.new(0, b or t or l) })
end

local function guiParent()
	local ok, h = pcall(function() return gethui and gethui() end)
	if ok and h then return h end
	local ok2, cg = pcall(function() return game:GetService("CoreGui") end)
	if ok2 and cg then
		local test = pcall(function() local f = Instance.new("Folder"); f.Parent = cg; f:Destroy() end)
		if test then return cg end
	end
	return LP:WaitForChild("PlayerGui")
end

local STYLES = nil

function Library.new(cfg)
	local self = setmetatable({}, Library)
	cfg = cfg or {}
	self.Config = cfg
	self.Flags = {}
	self.Alive = true
	self.Visible = true
	self.Conns = {}
	self.Pages = {}
	self.Minis = {}
	self.Kids = {}
	self.TabButtons = {}
	self.Elements = {}
	self.AccentObjs = {}
	self.Setters = {}
	self.UserConns = {}
	self.RenderBinds = {}
	self.Restores = {}
	self.Cards = {}
	local G = _G
	pcall(function() if getgenv then G = getgenv() end end)
	self.G = G
	pcall(function()
		local old = rawget(G, "__WyvernHub")
		if old and old ~= self and old.Destroy then old:Destroy(true) end
	end)
	pcall(function() rawset(G, "__WyvernHub", self) end)
	local u = tonumber(rawget(G, "__WyvernMenuSize"))
	if not u then pcall(function() if isfile and readfile and isfile("WyvernHub_size.txt") then u = tonumber(readfile("WyvernHub_size.txt")) end end) end
	self.UserScale = math.clamp(u or 1, 0.5, 1.6)
	self.S = setmetatable(LANG[cfg.Language or "en"] or {}, { __index = LANG.en })

	local th = cfg.Theme or {}
	self.T = {
		Accent = hex(th.Accent, Color3.fromRGB(230, 30, 50)),
		Accent2 = hex(th.Accent2, Color3.fromRGB(140, 0, 20)),
		Background = hex(th.Background, Color3.fromRGB(12, 12, 14)),
		Surface = hex(th.Surface, Color3.fromRGB(22, 22, 26)),
		Surface2 = hex(th.Surface2, Color3.fromRGB(32, 32, 38)),
		Text = hex(th.Text, Color3.fromRGB(245, 245, 245)),
		SubText = hex(th.SubText, Color3.fromRGB(150, 150, 160)),
		Stroke = hex(th.Stroke, Color3.fromRGB(50, 50, 58)),
	}
	self.R = tonumber(cfg.Corner) or 10
	self.F = font(cfg.Font, false)
	self.FB = font(cfg.Font, true)
	self.TF = self.FB
	if STYLES and type(cfg.LayoutSpec) == "table" then
		local ok, h = pcall(STYLES.make, self, cfg.LayoutSpec)
		if ok then self.Sty = h else warn("[WyvernHub] design: " .. tostring(h)) end
	end
	self:_build()
	return self
end

function Library:_conn(sig, fn)
	local c = sig:Connect(fn)
	table.insert(self.Conns, c)
	return c
end

function Library:_icon(parent, name, size, col, props)
	local d = self.Config.IconData and self.Config.IconData[name]
	if not d then return nil end
	local im = make("ImageLabel", { Parent = parent, BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size), Image = "rbxassetid://" .. tostring(d[1]), ImageRectSize = Vector2.new(48, 48), ImageRectOffset = Vector2.new(d[2], d[3]), ImageColor3 = col or self.T.Text, ScaleType = Enum.ScaleType.Fit })
	for k, v in pairs(props or {}) do im[k] = v end
	return im
end

function Library:_glow(parent, radius)
	if self.Config.IconGlow == false then return end
	for i, t in ipairs({ 0.45, 0.7, 0.86 }) do
		local g = make("Frame", { Name = "IconGlow", Parent = parent, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0 }, { make("UICorner", { CornerRadius = radius }) })
		self:_accent(make("UIStroke", { Parent = g, Thickness = i * 2, Transparency = t, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }), "Color")
	end
end

function Library:_letter(n)
	local cfg = self.Config
	local l = tostring(cfg.IconLetter or "")
	if l == "" then l = "W" end
	return string.upper(string.sub(l, 1, n or 2))
end

function Library:_brand(parent, size, textSize)
	local cfg = self.Config
	local mode = cfg.IconMode or "Letter"
	if mode == "None" then return nil end
	local radius = UDim.new(0, math.min(self.R, math.floor(size * 0.28)))
	local holder = make("Frame", { Name = "Brand", Parent = parent, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, BorderSizePixel = 0 })
	self:_glow(holder, radius)
	local box = make("Frame", { Name = "Box", Parent = holder, Size = UDim2.fromScale(1, 1), BackgroundColor3 = self.T.Surface2, BorderSizePixel = 0, ClipsDescendants = true }, { make("UICorner", { CornerRadius = radius }) })
	self:_accent(make("UIStroke", { Parent = box, Thickness = 1.5, Transparency = 0.1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }), "Color")
	if mode == "Icon" and self:_symbol(box, math.floor(size * 0.62)) then
	elseif mode == "Image" and cfg.Icon and tostring(cfg.Icon) ~= "" then
		local im = make("ImageLabel", { Parent = box, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop }, { make("UICorner", { CornerRadius = radius }) })
		setImage(im, cfg.Icon)
	else
		local l = make("TextLabel", { Parent = box, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBlack, Text = self:_letter(2), TextSize = textSize or 18, TextColor3 = Color3.new(1, 1, 1) })
		make("UIGradient", { Parent = l, Rotation = 90, Color = ColorSequence.new(self.T.Text, self.T.Accent) })
	end
	return holder
end

function Library:_symbol(parent, size)
	local im = self:_icon(parent, tostring(self.Config.IconName or ""), size, Color3.new(1, 1, 1), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	if not im then return nil end
	make("UIGradient", { Parent = im, Rotation = 90, Color = ColorSequence.new(self.T.Text, self.T.Accent) })
	return im
end

function Library:_loadSaved()
	self.Saved = {}
	if self.Config.SaveSettings == false then return end
	local name = string.gsub(tostring(self.Config.Title or "Hub"), "[^%w%-_ ]", "")
	if name == "" then name = "Hub" end
	self.SaveFile = "WyvernHub/" .. name .. ".json"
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
	task.delay(1, function()
		self.SavePending = false
		if not self.Alive then return end
		pcall(function()
			if not writefile then return end
			if makefolder and isfolder and not isfolder("WyvernHub") then makefolder("WyvernHub") end
			local out = {}
			for k, v in pairs(self.Flags) do local ty = type(v); if ty == "boolean" or ty == "number" or ty == "string" then out[k] = v end end
			writefile(self.SaveFile, HttpService:JSONEncode(out))
		end)
	end)
end

function Library:_click()
	if self.ClickSnd then pcall(function() self.ClickSnd:Play() end) end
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
			warn("[" .. tostring(self.Config.Title) .. "] " .. name .. ": " .. tostring(err))
			if self.Alive then self:Notify(self.S.Error .. name, tostring(err), 5) end
		end
	end)
end

local FX = {
	Winter = { p = "text", chars = { "❄", "❅", "❆", "•" }, move = "down", size = { 8, 16 }, speed = { 14, 34 }, sway = 12, anim = "none", snow = true, over = true },
}

function Library:_special(main)
	local cfg = self.Config
	local st = FX[tostring(cfg.Special or "")]
	if not st then return end
	local fx = type(cfg.Fx) == "table" and cfg.Fx or {}
	local T, R = self.T, self.R
	local c1 = hex(fx.Color1, T.Accent)
	local c2 = hex(fx.Color2, T.Accent2)
	local amount = math.clamp(tonumber(fx.Amount) or 50, 0, 100)
	local speed = math.clamp(tonumber(fx.Speed) or 100, 10, 300) / 100
	self.FxOn = true
	local layer = make("Frame", { Name = "Special", Parent = main, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true }, { corner(R) })
	local bg = make("Frame", { Parent = layer, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, BorderSizePixel = 0 }, { corner(R) })
	local grad = make("UIGradient", { Parent = bg, Rotation = 90,
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, c1), ColorSequenceKeypoint.new(0.5, T.Background), ColorSequenceKeypoint.new(1, c2) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.5, 0.88), NumberSequenceKeypoint.new(1, 0.6) }) })
	local fxo = { layer = layer, bg = bg, grad = grad, parts = {} }
	local host = layer
	if st.over then
		host = make("Frame", { Name = "SpecialOver", Parent = main, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true, Active = false, ZIndex = 40 }, { corner(R) })
		fxo.over = host
	end
	self.Fx = fxo
	local n = (fx.Particles ~= false) and math.floor(4 + amount * 0.3) or 0
	local function place(p, initial)
		p.x = math.random()
		p.y = initial and math.random() or -0.05
		local sp = st.speed or { 0, 0 }
		p.v = sp[1] + math.random() * (sp[2] - sp[1])
		p.ph = math.random() * 6.28
	end
	for i = 1, n do
		local s = st.size[1] + math.random() * (st.size[2] - st.size[1])
		local o = make("TextLabel", { Parent = host, BackgroundTransparency = 1, Size = UDim2.fromOffset(s + 4, s + 4), Text = st.chars[(i % #st.chars) + 1], Font = Enum.Font.GothamBold, TextSize = s, TextColor3 = Color3.new(1, 1, 1), TextTransparency = 0.15 })
		o.AnchorPoint = Vector2.new(0.5, 0.5)
		o.ZIndex = st.over and 40 or 1
		local p = { o = o, s = s }
		place(p, true)
		table.insert(fxo.parts, p)
	end
	local tt = 0
	self:_conn(RunService.Heartbeat, function(dt)
		if not self.Alive or not self.Visible then return end
		dt = math.min(tonumber(dt) or 0.016, 0.1) * speed
		tt += dt
		local w, h = math.max(layer.AbsoluteSize.X, 1), math.max(layer.AbsoluteSize.Y, 1)
		for _, p in ipairs(fxo.parts) do
			p.y += p.v * dt / h
			if p.y > 1.05 then place(p) end
			local sx = math.sin(tt * 1.2 + p.ph) * (st.sway or 0)
			p.o.Position = UDim2.new(p.x, sx, p.y, 0)
		end
	end)
end

function Library:_build()
	local cfg, T, R = self.Config, self.T, self.R
	local gui = make("ScreenGui", { Name = "WyvernHub_" .. tostring(math.random(1000, 9999)), ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = true, DisplayOrder = 999 })
	pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
	gui.Parent = guiParent()
	self.Gui = gui

	local inset = 0
	pcall(function() inset = tonumber(game:GetService("GuiService"):GetGuiInset().Y) or 0 end)
	if type(inset) ~= "number" then inset = 0 end
	self.Inset = inset
	local sx = (cfg.Size and tonumber(cfg.Size.X)) or 580
	local sy = (cfg.Size and tonumber(cfg.Size.Y)) or 400
	local main = make("Frame", {
		Name = "Main", Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, math.floor(inset / 2)),
		Size = UDim2.fromOffset(sx, sy), BackgroundColor3 = T.Background, BackgroundTransparency = tonumber(cfg.Transparency) or 0,
		BorderSizePixel = 0, ClipsDescendants = false,
	}, { corner(R) })
	self.Main = main
	local scale = make("UIScale", { Parent = main })
	self.Scale = scale
	self.DesignW, self.DesignH = sx, sy
	self.BaseScale = 1
	if workspace.CurrentCamera then self:_conn(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), function() self:_layout() end) end

	local stroke = make("UIStroke", { Parent = main, Thickness = 1.5, Transparency = 0.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	self:_accent(stroke, "Color")
	self.MainStroke = stroke
	if cfg.Glow ~= false then
		for i = 1, 3 do
			local g = make("Frame", { Parent = main, Size = UDim2.new(1, i * 6, 1, i * 6), Position = UDim2.fromOffset(-i * 3, -i * 3), BackgroundTransparency = 1, ZIndex = 0 }, { corner(R + i * 3) })
			local gs = make("UIStroke", { Parent = g, Thickness = 3, Transparency = 0.55 + i * 0.13 })
			self:_accent(gs, "Color")
		end
	end

	local Sty = self.Sty
	if Sty then Sty.main(self, main) else self:_special(main) end
	local panelT = self.FxOn and math.max(tonumber(cfg.Transparency) or 0, 0.18) or (tonumber(cfg.Transparency) or 0)
	self.CardT = self.FxOn and 0.22 or 0
	if Sty then panelT = Sty.panelT; self.CardT = Sty.cardT end

	local header = make("Frame", { Parent = main, Size = UDim2.new(1, 0, 0, 50), BackgroundColor3 = T.Surface, BackgroundTransparency = panelT, BorderSizePixel = 0, ZIndex = 2 }, { corner(R) })
	make("Frame", { Parent = header, Size = UDim2.new(1, 0, 0, R), Position = UDim2.new(0, 0, 1, -R), BackgroundColor3 = T.Surface, BackgroundTransparency = panelT, BorderSizePixel = 0, ZIndex = 2 })
	local line = make("Frame", { Parent = header, Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, 0), BorderSizePixel = 0, ZIndex = 3, BackgroundColor3 = Color3.new(1, 1, 1) })
	local lineGrad = make("UIGradient", { Parent = line })
	self.LineGrad = lineGrad
	local brand = self:_brand(header, 34, 17)
	local tx = 16
	if brand then brand.Position = UDim2.fromOffset(10, 8); brand.ZIndex = 3; for _, d in ipairs(brand:GetDescendants()) do if d:IsA("GuiObject") then d.ZIndex = 3 end end; tx = 56 end
	local title = make("TextLabel", { Parent = header, BackgroundTransparency = 1, Position = UDim2.fromOffset(tx, 7), Size = UDim2.new(1, -120 - tx, 0, 22), Font = self.TF, Text = cfg.Title or "Wyvern Hub", TextSize = 19, TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
	local titleGrad = make("UIGradient", { Parent = title })
	self.TitleGrad = titleGrad
	local subL = make("TextLabel", { Parent = header, BackgroundTransparency = 1, Position = UDim2.fromOffset(tx, 28), Size = UDim2.new(1, -120 - tx, 0, 16), Font = self.F, Text = cfg.Subtitle or "", TextSize = 12, TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
	self:_paintGradients()
	if Sty then Sty.header(self, header, title, subL, brand) end

	local function hbtn(txt, x, icon)
		if Sty then
			local sb = Sty.hbtn(self, header, x, icon)
			if sb then return sb end
		end
		local b = make("TextButton", { Parent = header, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, x, 0.5, 0), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = T.Surface2, Text = txt, Font = self.FB, TextSize = 16, TextColor3 = T.Text, AutoButtonColor = false, ZIndex = 4 }, { corner(math.min(R, 8)) })
		if self:_icon(b, icon, 16, T.Text, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 5 }) then b.Text = "" end
		b.MouseEnter:Connect(function() tween(b, 0.15, { BackgroundColor3 = T.Accent }) end)
		b.MouseLeave:Connect(function() tween(b, 0.15, { BackgroundColor3 = T.Surface2 }) end)
		return b
	end
	local closeB = hbtn("×", -10, "x")
	local minB = hbtn("–", -46, "minus")
	closeB.MouseButton1Click:Connect(function() self:Destroy() end)
	minB.MouseButton1Click:Connect(function() self:SetVisible(false) end)

	do
		local dragging, start, startPos
		self:_conn(header.InputBegan, function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				dragging, start, startPos = true, i.Position, main.Position
				i.Changed:Connect(function() if i.UserInputState == Enum.UserInputState.End then dragging = false end end)
			end
		end)
		self:_conn(UIS.InputChanged, function(i)
			if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
				local d = (i.Position - start) / math.max(scale.Scale, 0.01)
				main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X * scale.Scale, startPos.Y.Scale, startPos.Y.Offset + d.Y * scale.Scale)
			end
		end)
	end

	local brandH = 16
	local top = cfg.TabStyle == "Top"
	local tabBar, content
	if top then
		tabBar = make("ScrollingFrame", { Parent = main, Position = UDim2.fromOffset(10, 58), Size = UDim2.new(1, -20, 0, 34), BackgroundTransparency = 1, ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X, ScrollingDirection = Enum.ScrollingDirection.X, BorderSizePixel = 0 }, {
			make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		content = make("Frame", { Parent = main, Position = UDim2.fromOffset(10, cfg.SearchBar ~= false and 136 or 100), Size = UDim2.new(1, -20, 1, (cfg.SearchBar ~= false and -146 or -110) - brandH), BackgroundTransparency = 1 })
	else
		local side = make("Frame", { Parent = main, Position = UDim2.fromOffset(10, 60), Size = UDim2.new(0, 150, 1, -70 - brandH), BackgroundColor3 = T.Surface, BackgroundTransparency = math.min(1, panelT + 0.2), BorderSizePixel = 0 }, { corner(R) })
		tabBar = make("ScrollingFrame", { Parent = side, Position = UDim2.fromOffset(0, cfg.SearchBar ~= false and 44 or 6), Size = UDim2.new(1, 0, 1, cfg.SearchBar ~= false and -50 or -12), BackgroundTransparency = 1, ScrollBarThickness = 2, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, BorderSizePixel = 0 }, {
			make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }),
			pad(6, 6, 2, 2),
		})
		self.Side = side
		if Sty then Sty.side(self, side) end
		content = make("Frame", { Parent = main, Position = UDim2.fromOffset(170, 60), Size = UDim2.new(1, -180, 1, -70 - brandH), BackgroundTransparency = 1 })
		self.SideW = 150
	end
	self.TabBar, self.Content, self.TopTabs = tabBar, content, top
	make("TextLabel", { Parent = main, BackgroundTransparency = 1, Position = UDim2.new(0, 10, 1, -24), Size = UDim2.new(1, -20, 0, 16), Font = self.F, Text = "Made with Wyvern Studio", TextSize = 11, TextColor3 = T.SubText, TextTransparency = 0.2, ZIndex = 3 })

	if cfg.SearchBar ~= false then
		local holder = top and make("Frame", { Parent = main, Position = UDim2.fromOffset(10, 98), Size = UDim2.new(1, -20, 0, 30), BackgroundColor3 = T.Surface2, BorderSizePixel = 0 }, { corner(math.min(R, 8)) })
			or make("Frame", { Parent = self.Side, Position = UDim2.fromOffset(6, 8), Size = UDim2.new(1, -12, 0, 30), BackgroundColor3 = T.Surface2, BorderSizePixel = 0 }, { corner(math.min(R, 8)) })
		if not self:_icon(holder, "search", 14, T.SubText, { Position = UDim2.fromOffset(8, 8) }) then
			make("TextLabel", { Parent = holder, BackgroundTransparency = 1, Size = UDim2.fromOffset(26, 30), Text = "⌕", Font = self.FB, TextSize = 16, TextColor3 = T.SubText })
		end
		local sb = make("TextBox", { Parent = holder, BackgroundTransparency = 1, Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -32, 1, 0), Font = self.F, Text = "", PlaceholderText = self.S.Search, PlaceholderColor3 = T.SubText, TextColor3 = T.Text, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false })
		self.SearchBox = sb
		sb:GetPropertyChangedSignal("Text"):Connect(function() self:_filter() end)
	end

	do
		local grip = make("TextButton", { Name = "Resize", Parent = main, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -3, 1, -3), Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 20 })
		local gi = self:_icon(grip, "move-diagonal-2", 14, T.SubText, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ImageTransparency = 0.35, ZIndex = 21 })
		if not gi then grip.Text = "◢"; grip.TextColor3 = T.SubText; grip.TextTransparency = 0.4; grip.TextSize = 14; grip.Font = Enum.Font.GothamBold end
		self.Grip = grip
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
				local grow = (d.X + d.Y)
				self:SetMenuSize(startU * math.max(startPhys + grow, 40) / math.max(startPhys, 1), true)
			end
		end)
		self:_conn(UIS.InputEnded, function(i)
			if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
				dragging = false
				self:SetMenuSize(self.UserScale)
			end
		end)
	end
	self:_layout()

	local np = tostring(cfg.NotifyPosition or "BottomRight")
	local nTop, nx = string.find(np, "Top") ~= nil, (np == "BottomLeft" and 0) or (np == "TopCenter" and 0.5) or 1
	self.NotifFrom = (nx == 0 and -320) or (nx == 0.5 and 0) or 320
	self.NotifHolder = make("Frame", { Parent = gui, AnchorPoint = Vector2.new(nx, nTop and 0 or 1), Position = UDim2.new(nx, (nx == 1 and -16) or (nx == 0 and 16) or 0, nTop and 0 or 1, nTop and (inset + 12) or -16), Size = UDim2.fromOffset(290, 500), BackgroundTransparency = 1 }, {
		make("UIListLayout", { VerticalAlignment = nTop and Enum.VerticalAlignment.Top or Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})

	local snd = tostring(cfg.ClickSound or "None")
	local sid = (snd == "Click" and "rbxasset://sounds/clickfast.wav") or (snd == "Ping" and "rbxasset://sounds/electronicpingshort.wav") or (snd == "Custom" and imageUrl(cfg.SoundId)) or nil
	if sid and sid ~= "" then
		pcall(function()
			self.ClickSnd = make("Sound", { Name = "WyvernClick", SoundId = sid, Volume = math.clamp(tonumber(cfg.SoundVolume) or 50, 0, 100) / 100, Parent = game:GetService("SoundService") })
		end)
	end

	self.ToggleKey = cfg.ToggleKey or "RightShift"
	self:_conn(UIS.InputBegan, function(i, gp)
		if gp then return end
		if i.KeyCode.Name == self.ToggleKey then self:SetVisible(not self.Visible) end
	end)

	if cfg.MobileButton ~= false and UIS.TouchEnabled then
		local mr = cfg.ButtonShape == "Round" and UDim.new(1, 0) or UDim.new(0, 12)
		local mb = make("TextButton", { Name = "OpenButton", Parent = gui, Position = UDim2.new(0, 20, 0.35, 0), Size = UDim2.fromOffset(50, 50), BackgroundColor3 = T.Background, Text = "", AutoButtonColor = false, ClipsDescendants = false, ZIndex = 50 }, { make("UICorner", { CornerRadius = mr }) })
		self:_glow(mb, mr)
		self:_accent(make("UIStroke", { Parent = mb, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }), "Color")
		local l = make("TextLabel", { Parent = mb, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBlack, Text = self:_letter(2), TextSize = 22, TextColor3 = Color3.new(1, 1, 1), ZIndex = 51 })
		make("UIGradient", { Parent = l, Rotation = 90, Color = ColorSequence.new(T.Text, T.Accent) })
		self.OpenButton = mb
		mb.MouseButton1Click:Connect(function() self:SetVisible(not self.Visible) end)
	end

	if cfg.Blur then
		self.BlurFx = make("BlurEffect", { Parent = Lighting, Size = 0 })
	end
end

function Library:_paintGradients()
	local seq = ColorSequence.new({ ColorSequenceKeypoint.new(0, self.T.Accent), ColorSequenceKeypoint.new(1, self.Config.Gradient == false and self.T.Accent or self.T.Accent2) })
	if self.LineGrad then self.LineGrad.Color = seq end
	if self.TitleGrad then
		self.TitleGrad.Color = self.Config.Gradient == false and ColorSequence.new(self.T.Text) or ColorSequence.new({ ColorSequenceKeypoint.new(0, self.T.Text), ColorSequenceKeypoint.new(1, self.T.Accent) })
	end
end

local MIN_SCALE = 0.62
local MIN_W, MIN_H = 360, 250

function Library:_layout()
	if not self.Main then return end
	local vx, vy = 1280, 720
	pcall(function()
		local vp = workspace.CurrentCamera.ViewportSize
		if tonumber(vp.X) and tonumber(vp.Y) and vp.X > 0 then vx, vy = vp.X, vp.Y end
	end)
	local ax, ay = math.max(vx - 24, 200), math.max(vy - (self.Inset or 0) - 24, 150)
	local W, H = self.DesignW or 580, self.DesignH or 400
	local fit = math.min(ax / W, ay / H)
	local e = math.max((self.UserScale or 1) * math.min(fit, 1), MIN_SCALE)
	local w, h = W, H
	if w * e > ax then w = math.max(MIN_W, ax / e) end
	if h * e > ay then h = math.max(MIN_H, ay / e) end
	e = math.min(e, ax / w, ay / h)
	w, h = math.floor(w), math.floor(h)
	self.Main.Size = UDim2.fromOffset(w, h)
	self.W, self.H = w, h
	if self.Side then
		local sw = w < 500 and 120 or 150
		self.SideW = sw
		self.Side.Size = UDim2.new(0, sw, 1, -70)
		self.Content.Position = UDim2.fromOffset(sw + 20, 60)
		self.Content.Size = UDim2.new(1, -(sw + 30), 1, -70)
	end
	self.BaseScale = e
	if self.Visible and self.Scale then self.Scale.Scale = e end
	for _, c in ipairs(self.Cards) do self:_fitCard(c) end
end

function Library:SetMenuSize(u, live)
	u = math.clamp(tonumber(u) or 1, 0.5, 1.6)
	self.UserScale = u
	self:_layout()
	local s = self.Setters and self.Setters[self.S.MenuSize]
	if s then s(math.floor(u * 100 + 0.5), false) end
	pcall(function() rawset(self.G, "__WyvernMenuSize", u) end)
	if not live then
		self._saveToken = (self._saveToken or 0) + 1
		local my = self._saveToken
		task.delay(0.6, function()
			if my ~= self._saveToken then return end
			pcall(function() if writefile then writefile("WyvernHub_size.txt", tostring(self.UserScale)) end end)
		end)
	end
end

function Library:SetVisible(v)
	if not self.Alive then return end
	self.Visible = v
	local main, anim = self.Main, self.Config.Animation or "Pop"
	if v then
		main.Visible = true
		if anim == "Slide" then
			local p = main.Position
			main.Position = p + UDim2.fromOffset(0, 40)
			self.Scale.Scale = self.BaseScale
			tween(main, 0.35, { Position = p }, Enum.EasingStyle.Back)
		elseif anim == "Fade" then
			self.Scale.Scale = self.BaseScale
			self:_cover(true)
		else
			self.Scale.Scale = self.BaseScale * 0.85
			tween(self.Scale, 0.35, { Scale = self.BaseScale }, Enum.EasingStyle.Back)
		end
		if self.BlurFx then tween(self.BlurFx, 0.3, { Size = 14 }) end
	else
		for _, m in pairs(self.Minis) do m.Win.Visible = false end
		if self.BlurFx then tween(self.BlurFx, 0.3, { Size = 0 }) end
		local tw = tween(self.Scale, 0.2, { Scale = self.BaseScale * 0.85 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		tw.Completed:Connect(function() if not self.Visible and self.Main then self.Main.Visible = false end end)
	end
end

function Library:_cover(fadeOut)
	local cv = make("Frame", { Parent = self.Main, Size = UDim2.fromScale(1, 1), BackgroundColor3 = self.T.Background, BackgroundTransparency = fadeOut and 0 or 1, ZIndex = 50, BorderSizePixel = 0 }, { corner(self.R) })
	local tw = tween(cv, 0.45, { BackgroundTransparency = fadeOut and 1 or 0 })
	tw.Completed:Connect(function() cv:Destroy() end)
end

function Library:Notify(title, text, dur)
	if not self.Alive then return end
	dur = dur or 3.5
	local T, R = self.T, math.min(self.R, 10)
	local card = make("Frame", { Parent = self.NotifHolder, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 })
	local from = self.NotifFrom or 320
	local inner = make("Frame", { Parent = card, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Position = UDim2.fromOffset(from, from == 0 and -40 or 0), BackgroundColor3 = T.Surface, BorderSizePixel = 0 }, { corner(R), pad(14, 12, 10, 12) })
	self:_accent(make("UIStroke", { Parent = inner, Thickness = 1, Transparency = 0.3 }), "Color")
	if self.Sty then self.Sty.notify(self, inner) end
	local bar = make("Frame", { Parent = inner, Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, 10), BorderSizePixel = 0 })
	self:_accent(bar, "BackgroundColor3")
	make("UIListLayout", { Parent = inner, Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder })
	local tl = make("TextLabel", { Parent = inner, LayoutOrder = 1, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Font = self.FB, Text = tostring(title or ""), TextSize = 14, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left })
	local bi = self:_icon(tl, "bell", 14, T.Accent, { Position = UDim2.fromOffset(-20, 2) })
	if bi then pad(20, 0, 0, 0).Parent = tl; table.insert(self.AccentObjs, { bi, "ImageColor3" }) end
	make("TextLabel", { Parent = inner, LayoutOrder = 2, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Font = self.F, Text = tostring(text or ""), TextSize = 13, TextWrapped = true, TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Left })
	bar.Parent = card
	bar.Position = UDim2.new(0, 0, 1, -2)
	tween(inner, 0.4, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Back)
	tween(bar, dur, { Size = UDim2.new(0, 0, 0, 2) }, Enum.EasingStyle.Linear)
	task.delay(dur, function()
		if not card.Parent then return end
		local tw = tween(inner, 0.3, { Position = UDim2.fromOffset(from, from == 0 and -40 or 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		tw.Completed:Connect(function() card:Destroy() end)
	end)
end

function Library:_tab(name)
	if self.Pages[name] then return self.Pages[name] end
	local T, R = self.T, self.R
	local order = 0
	for _ in pairs(self.Pages) do order += 1 end
	local page = make("ScrollingFrame", { Parent = self.Content, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = T.Accent, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false }, {
		make("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }),
		pad(2, 8, 2, 8),
	})
	local btn, icon
	local iconName = self.Config.TabIcons and self.Config.TabIcons[name]
	if self.TopTabs then
		btn = make("TextButton", { Parent = self.TabBar, LayoutOrder = order, Size = UDim2.fromOffset(0, 32), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = T.Surface, Text = name, Font = self.FB, TextSize = 13, TextColor3 = T.SubText, AutoButtonColor = false }, { corner(math.min(R, 8)) })
		icon = iconName and self:_icon(btn, iconName, 15, T.SubText, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -22, 0.5, 0) })
		pad(icon and 36 or 14, 14, 0, 0).Parent = btn
	else
		btn = make("TextButton", { Parent = self.TabBar, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = T.Surface2, BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, { corner(math.min(R, 8)) })
		icon = iconName and self:_icon(btn, iconName, 16, T.SubText, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0) })
		make("TextLabel", { Name = "L", Parent = btn, BackgroundTransparency = 1, Position = UDim2.fromOffset(icon and 38 or 16, 0), Size = UDim2.new(1, icon and -44 or -22, 1, 0), Text = name, Font = self.FB, TextSize = 13, TextScaled = true, TextWrapped = true, TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Left }, { make("UITextSizeConstraint", { MaxTextSize = 13, MinTextSize = 10 }) })
		local ind = make("Frame", { Name = "I", Parent = btn, Position = UDim2.new(0, 4, 0.5, -8), Size = UDim2.fromOffset(3, 16), BorderSizePixel = 0, BackgroundTransparency = 1 }, { corner(2) })
		self:_accent(ind, "BackgroundColor3")
	end
	local entry = { Page = page, Button = btn, Order = order, Icon = icon }
	self.Pages[name] = entry
	if self.Sty then self.Sty.tab(self, entry, name) end
	btn.MouseButton1Click:Connect(function() self:_click(); self:SelectTab(name) end)
	if not self.Current then self:SelectTab(name) end
	return entry
end

function Library:SelectTab(name)
	local T = self.T
	for n, e in pairs(self.Pages) do
		local on = n == name
		e.Page.Visible = on
		if self.Sty and self.Sty.select(self, e, on) then
		elseif self.TopTabs then
			tween(e.Button, 0.2, { BackgroundColor3 = on and T.Accent or T.Surface, TextColor3 = on and Color3.new(1, 1, 1) or T.SubText })
			if e.Icon then tween(e.Icon, 0.2, { ImageColor3 = on and Color3.new(1, 1, 1) or T.SubText }) end
		else
			local base = e.Icon and 38 or 14
			tween(e.Button, 0.2, { BackgroundTransparency = on and 0 or 1 })
			tween(e.Button.L, 0.2, { TextColor3 = on and T.Text or T.SubText, Position = UDim2.fromOffset(on and base + 4 or base, 0) })
			tween(e.Button.I, 0.2, { BackgroundTransparency = on and 0 or 1 })
			if e.Icon then tween(e.Icon, 0.2, { ImageColor3 = on and T.Accent or T.SubText, Position = UDim2.new(0, on and 16 or 14, 0.5, 0) }) end
		end
	end
	if self.Pages[name] then
		local p = self.Pages[name].Page
		p.Position = UDim2.fromOffset(0, 12)
		tween(p, 0.3, { Position = UDim2.fromOffset(0, 0) })
	end
	self.Current = name
	self:_filter()
end

function Library:_mini(id)
	if self.Minis[id] then return self.Minis[id] end
	local T, R = self.T, self.R
	local W = 400
	local win = make("Frame", { Name = "ExtraMenu", Parent = self.Gui, Size = UDim2.fromOffset(W, 120), BackgroundColor3 = T.Background, BackgroundTransparency = math.min(tonumber(self.Config.Transparency) or 0, 0.1), BorderSizePixel = 0, Visible = false, ZIndex = 20 }, { corner(math.min(R, 12)) })
	local sc = make("UIScale", { Parent = win })
	local stroke = make("UIStroke", { Parent = win, Thickness = 1.5, Transparency = 0.2 })
	self:_accent(stroke, "Color")
	local head = make("Frame", { Parent = win, Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = T.Surface, BorderSizePixel = 0, ZIndex = 21 }, { corner(math.min(R, 12)) })
	make("Frame", { Parent = head, Position = UDim2.new(0, 0, 1, -8), Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = T.Surface, BorderSizePixel = 0, ZIndex = 21 })
	local title = make("TextLabel", { Parent = head, BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -56, 1, 0), Font = self.FB, Text = "", TextSize = 14, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 22 })
	local x = make("TextButton", { Parent = head, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = T.Surface2, Text = "×", Font = self.FB, TextSize = 18, TextColor3 = T.Text, AutoButtonColor = false, ZIndex = 22 }, { corner(7) })
	x.MouseButton1Click:Connect(function() self:_click(); self:CloseMenu(id) end)
	local body = make("ScrollingFrame", { Parent = win, Position = UDim2.fromOffset(0, 38), Size = UDim2.new(1, 0, 1, -38), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = T.Accent, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 21 })
	local grid = make("Frame", { Parent = body, Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 })
	local cols = {}
	for i = 1, 2 do
		cols[i] = make("Frame", { Parent = grid, Position = UDim2.new((i - 1) * 0.5, i == 1 and 0 or 4, 0, 0), Size = UDim2.new(0.5, -4, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, {
			make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
	end
	local m = { Win = win, Title = title, Cols = cols, Count = 0, Scale = sc, ColW = (W - 20 - 8) / 2 }
	local function fit()
		local h = math.max(cols[1].AbsoluteSize.Y, cols[2].AbsoluteSize.Y) / math.max(sc.Scale, 0.01)
		win.Size = UDim2.fromOffset(W, 38 + math.min(h + 20, 380))
	end
	for _, c in ipairs(cols) do c:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit) end
	self.Minis[id] = m
	return m
end

function Library:CloseMenu(id)
	local m = self.Minis[id]
	if m and m.Win.Visible then
		local tw = tween(m.Scale, 0.15, { Scale = m.Scale.Scale * 0.9 })
		tw.Completed:Connect(function() if m.Closing then m.Win.Visible = false; m.Closing = false end end)
		m.Closing = true
	end
end

function Library:OpenMenu(id)
	local m = self.Minis[id]
	if not m then return end
	if m.Win.Visible and not m.Closing then self:CloseMenu(id) return end
	for k, o in pairs(self.Minis) do if k ~= id and o.Win.Visible then o.Win.Visible = false end end
	local s = self.Scale and self.Scale.Scale or 1
	local mp, ms = self.Main.AbsolutePosition, self.Main.AbsoluteSize
	local vw = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.X) or 1280
	local w = 400 * s
	local mpos = self.Main.Position
	local right = mp.X + ms.X + 12 + w <= vw
	local ox = right and (ms.X / 2 + 12) or (-ms.X / 2 - 12 - w)
	m.Win.Position = UDim2.new(mpos.X.Scale, mpos.X.Offset + ox, mpos.Y.Scale, mpos.Y.Offset - ms.Y / 2)
	m.Closing = false
	m.Win.Visible = true
	m.Scale.Scale = s * 0.9
	tween(m.Scale, 0.25, { Scale = s }, Enum.EasingStyle.Back)
end

function Library:_filter()
	local q = self.SearchBox and string.lower(self.SearchBox.Text) or ""
	for _, el in ipairs(self.Elements) do
		if el.Tab == self.Current and not el.Menu then
			el.Frame.Visible = q == "" or string.find(string.lower(el.Name), q, 1, true) ~= nil
		end
	end
end

local function textHeight(text, size, fnt, width)
	local h
	pcall(function()
		local v = TextService:GetTextSize(text, size, fnt, Vector2.new(width, 10000))
		h = tonumber(v.Y)
	end)
	if not h or h <= 0 then
		local per = math.max(1, math.floor(width / (size * 0.55)))
		h = math.ceil(math.max(#text, 1) / per) * math.ceil(size * 1.2)
	end
	return math.ceil(h)
end

function Library:_card(page, name, desc, opts)
	opts = opts or {}
	local T, R = self.T, self.R
	local hasDesc = desc and desc ~= ""
	local f = make("Frame", { Parent = page, Size = UDim2.new(1, 0, 0, hasDesc and 52 or 40), BackgroundColor3 = T.Surface, BackgroundTransparency = self.CardT or 0, BorderSizePixel = 0, ClipsDescendants = true }, { corner(math.min(R, 10)) })
	local st = make("UIStroke", { Parent = f, Color = T.Stroke, Thickness = 1, Transparency = 0.3 })
	if self.Sty then self.Sty.card(self, f, st) end
	local stC, stT = st.Color, st.Transparency
	f.MouseEnter:Connect(function() tween(st, 0.2, { Color = T.Accent, Transparency = 0.4 }) end)
	f.MouseLeave:Connect(function() tween(st, 0.2, { Color = stC, Transparency = stT }) end)
	local title = make("TextLabel", { Name = "Title", Parent = f, BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 11), Size = UDim2.new(1, -(14 + (opts.reserve or 70)), 0, 18), Font = self.FB, Text = name, TextSize = 14, TextWrapped = true, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center })
	local d
	if hasDesc then
		d = make("TextLabel", { Name = "Desc", Parent = f, BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 31), Size = UDim2.new(1, -(14 + (opts.descReserve or opts.reserve or 70)), 0, 15), Font = self.F, Text = desc, TextSize = 12, TextWrapped = true, TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
	end
	local more
	if self._more then
		local id = self._more
		self._more = nil
		more = make("TextButton", { Name = "More", Parent = f, AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(28, 24), BackgroundColor3 = T.Surface2, Text = "⋯", Font = self.FB, TextSize = 16, TextColor3 = T.Text, AutoButtonColor = false, ZIndex = 5 }, { corner(7) })
		self:_accent(more, "TextColor3")
		more.MouseButton1Click:Connect(function() self:_click(); self:OpenMenu(id) end)
	end
	local c = { Frame = f, Title = title, Desc = d, Name = name, DescText = desc, More = more, CW = self._cw, Reserve = opts.reserve or 70, DescReserve = opts.descReserve or opts.reserve or 70, Bottom = opts.bottom or 0, OnFit = opts.onFit,
		Stack = opts.stack, OnStack = opts.onStack }
	table.insert(self.Cards, c)
	self:_fitCard(c)
	return f, c
end

function Library:_fitCard(c)
	local cw
	if c.CW then cw = c.CW + 10 elseif self.TopTabs then cw = (self.W or 580) - 20 else cw = (self.W or 580) - (self.SideW or 150) - 30 end
	cw = cw - 10
	local stacked = c.Stack ~= nil and (cw - 14 - c.Reserve) < 150
	local reserve = stacked and 14 or c.Reserve
	local descReserve = stacked and 14 or c.DescReserve
	if c.More then
		c.More.Position = UDim2.new(1, -math.max(reserve - 8, 8), 0, 8)
		reserve = reserve + 34
	end
	local tw = math.max(cw - 14 - reserve, 60)
	local ts = tw < 110 and 13 or 14
	c.Title.TextSize = ts
	local th = textHeight(c.Name, ts, self.FB, tw)
	c.Title.Size = UDim2.new(1, -(14 + reserve), 0, th)
	local y = 11 + th
	if c.Desc then
		local dw = math.max(cw - 14 - descReserve, 60)
		local ds = dw < 110 and 11 or 12
		c.Desc.TextSize = ds
		local dh = textHeight(c.DescText, ds, self.F, dw)
		c.Desc.Position = UDim2.fromOffset(14, y + 3)
		c.Desc.Size = UDim2.new(1, -(14 + descReserve), 0, dh)
		y = y + 3 + dh
	end
	local sy
	if stacked then
		sy = y + 8
		y = sy + c.Stack
	end
	local h = math.max(y + 11 + c.Bottom, c.Desc and 52 or 40)
	if th <= 18 and not c.Desc and not stacked then
		c.Title.Position = UDim2.fromOffset(14, 0)
		c.Title.Size = UDim2.new(1, -(14 + reserve), 0, h - c.Bottom)
	else
		c.Title.Position = UDim2.fromOffset(14, 11)
	end
	c.Height = h
	c.Stacked, c.StackY = stacked, sy
	if c.OnStack then c.OnStack(stacked, sy) end
	if c.OnFit then c.OnFit(h, c) else c.Frame.Size = UDim2.new(1, 0, 0, h) end
end

function Library:_ripple(parent, x, y)
	local r = make("Frame", { Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x - parent.AbsolutePosition.X, y - parent.AbsolutePosition.Y), Size = UDim2.fromOffset(0, 0), BackgroundColor3 = self.T.Accent, BackgroundTransparency = 0.6, ZIndex = parent.ZIndex + 1 }, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
	local s = math.max(parent.AbsoluteSize.X, parent.AbsoluteSize.Y) * 2.2
	local tw = tween(r, 0.55, { Size = UDim2.fromOffset(s, s), BackgroundTransparency = 1 })
	tw.Completed:Connect(function() r:Destroy() end)
end

function Library:_element(e)
	local T, R = self.T, self.R
	local tabName = e.Tab or "Main"
	local page = self:_tab(tabName).Page
	local inMenu = e.Menu and tostring(e.Menu) or nil
	self._cw = nil
	if inMenu then
		local m = self:_mini(inMenu)
		m.Count += 1
		page = m.Cols[(m.Count - 1) % 2 + 1]
		self._cw = m.ColW
	end
	local name = e.Name or e.Type
	local myId = e.Id and tostring(e.Id) or nil
	if myId and (self.Kids[myId] or e.Type == "Menu") then
		self:_mini(myId).Title.Text = name
		if e.Type ~= "Menu" then self._more = myId end
	end
	local f
	if e.Type == "Menu" then
		local id = myId or name
		self:_mini(id).Title.Text = name
		f = self:_card(page, name, e.Desc, { reserve = 58 })
		local box = make("Frame", { Parent = f, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(30, 26), BackgroundColor3 = T.Surface2, BorderSizePixel = 0 }, { corner(7) })
		local arrow = make("TextLabel", { Parent = box, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "»", Font = self.FB, TextSize = 18 })
		self:_accent(arrow, "TextColor3")
		local b = make("TextButton", { Parent = f, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 3 })
		b.MouseButton1Down:Connect(function(x, y) self:_ripple(f, x, y) end)
		b.MouseButton1Click:Connect(function() self:_click(); self:OpenMenu(id) end)
	elseif e.Type == "Section" then
		f = make("Frame", { Parent = page, Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1 })
		local l = make("TextLabel", { Parent = f, BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 6), Size = UDim2.new(1, -8, 0, 18), Font = self.FB, Text = string.upper(name), TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left })
		self:_accent(l, "TextColor3")
		if self.Sty then self.Sty.section(self, f, l, name) end
	elseif e.Type == "Label" then
		f = make("Frame", { Parent = page, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = T.Surface, BackgroundTransparency = 0.4, BorderSizePixel = 0 }, { corner(math.min(R, 10)), pad(14, 14, 10, 10) })
		make("TextLabel", { Parent = f, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Font = self.F, Text = name, TextSize = 13, TextWrapped = true, TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Left })
	elseif e.Type == "Button" then
		f = self:_card(page, name, e.Desc, { reserve = 44 })
		local icon = make("TextLabel", { Parent = f, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, Text = "›", Font = self.FB, TextSize = 22 })
		self:_accent(icon, "TextColor3")
		local b = make("TextButton", { Parent = f, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 3 })
		b.MouseButton1Down:Connect(function(x, y) self:_ripple(f, x, y) end)
		b.MouseButton1Click:Connect(function()
			self:_click()
			tween(icon, 0.1, { Position = UDim2.new(1, -8, 0.5, 0) }).Completed:Connect(function() tween(icon, 0.2, { Position = UDim2.new(1, -14, 0.5, 0) }) end)
			self:_safe(name, e.Callback)
		end)
	elseif e.Type == "Toggle" then
		f = self:_card(page, name, e.Desc, { reserve = 70 })
		local sw = make("Frame", { Parent = f, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(42, 22), BackgroundColor3 = T.Surface2, BorderSizePixel = 0 }, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
		local swStroke = make("UIStroke", { Parent = sw, Color = T.Stroke, Thickness = 1 })
		local knob = make("Frame", { Parent = sw, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = T.SubText, BorderSizePixel = 0 }, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
		local state, token = false, 0
		local look = self.Sty and self.Sty.toggle(self, sw, knob, swStroke)
		if look then look(false) end
		local function set(v, silent)
			state = v and true or false
			self.Flags[name] = state
			self:_save()
			if look then look(state) else
				tween(sw, 0.25, { BackgroundColor3 = state and T.Accent or T.Surface2 })
				tween(swStroke, 0.25, { Color = state and T.Accent or T.Stroke })
				tween(knob, 0.3, { Position = state and UDim2.new(1, -19, 0.5, 0) or UDim2.new(0, 3, 0.5, 0), BackgroundColor3 = state and Color3.new(1, 1, 1) or T.SubText }, Enum.EasingStyle.Back)
			end
			if silent then return end
			token += 1
			local my = token
			if state then
				self:_safe(name, e.On)
				if type(e.Loop) == "function" then
					task.spawn(function()
						while self.Alive and state and token == my do
							local ok, err = pcall(e.Loop)
							if not ok then
								warn("[Loop] " .. name .. ": " .. tostring(err))
								self:Notify(self.S.LoopError .. name, tostring(err), 4)
								set(false)
								break
							end
							task.wait(tonumber(e.Interval) or 0.1)
						end
					end)
				end
			else
				self:_safe(name, e.Off)
			end
		end
		self.Setters[name] = set
		local b = make("TextButton", { Parent = f, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 3 })
		b.MouseButton1Click:Connect(function() self:_click(); set(not state) end)
		self.Flags[name] = false
		local sv = self.Saved and self.Saved[name]
		if sv == nil then sv = e.Default end
		if sv then task.defer(set, true) end
	elseif e.Type == "Slider" then
		local hasDesc = e.Desc and e.Desc ~= ""
		f = self:_card(page, name, e.Desc, { reserve = 84, descReserve = 14, bottom = 20 })
		local mn, mx = tonumber(e.Min) or 0, tonumber(e.Max) or 100
		if mx <= mn then mx = mn + 1 end
		local dec = tonumber(e.Decimals) or 0
		local valL = make("TextLabel", { Parent = f, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, hasDesc and 8 or 8), Size = UDim2.fromOffset(70, 20), BackgroundTransparency = 1, Font = self.FB, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right })
		self:_accent(valL, "TextColor3")
		local track = make("Frame", { Parent = f, Position = UDim2.new(0, 14, 1, -16), Size = UDim2.new(1, -28, 0, 6), BackgroundColor3 = T.Surface2, BorderSizePixel = 0 }, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
		local fill = make("Frame", { Parent = track, Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 }, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
		self:_accent(fill, "BackgroundColor3")
		local dot = make("Frame", { Parent = fill, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
		local look = self.Sty and self.Sty.slider(self, track, fill, dot)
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
			if look then look((v - mn) / (mx - mn)) end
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
				tween(dot, 0.15, { Size = UDim2.fromOffset(18, 18) })
				upd(i.Position.X)
			end
		end)
		self:_conn(UIS.InputChanged, function(i)
			if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then upd(i.Position.X) end
		end)
		self:_conn(UIS.InputEnded, function(i)
			if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
				dragging = false
				tween(dot, 0.15, { Size = UDim2.fromOffset(14, 14) })
			end
		end)
	elseif e.Type == "Keybind" then
		local kb
		local card
		f, card = self:_card(page, name, e.Desc, { reserve = 100, stack = 26, onStack = function(st, y)
			if not kb then return end
			if st then kb.AnchorPoint = Vector2.new(0, 0); kb.Position = UDim2.fromOffset(14, y)
			else kb.AnchorPoint = Vector2.new(1, 0.5); kb.Position = UDim2.new(1, -12, 0.5, 0) end
		end })
		local key = (self.Saved and type(self.Saved[name]) == "string" and self.Saved[name]) or e.Key or "E"
		if key ~= e.Key and e.OnChange and key ~= "None" then e.OnChange(key) end
		kb = make("TextButton", { Parent = f, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = T.Surface2, Font = self.FB, TextSize = 12, TextColor3 = T.Text, Text = key, AutoButtonColor = false, ZIndex = 3 }, { corner(6), pad(10, 10, 0, 0) })
		self:_accent(make("UIStroke", { Parent = kb, Thickness = 1, Transparency = 0.4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }), "Color")
		self:_fitCard(card)
		local waiting = false
		self.Flags[name] = key
		kb.MouseButton1Click:Connect(function() waiting = true; kb.Text = "..." end)
		self:_conn(UIS.InputBegan, function(i, gp)
			if waiting then
				if i.UserInputType == Enum.UserInputType.Keyboard then
					waiting = false
					if i.KeyCode == Enum.KeyCode.Escape or i.KeyCode == Enum.KeyCode.Backspace then key = "None" else key = i.KeyCode.Name end
					kb.Text = key
					self.Flags[name] = key
					self:_save()
					if e.OnChange then e.OnChange(key) end
				end
				return
			end
			if gp or key == "None" then return end
			if i.KeyCode.Name == key then
				tween(kb, 0.1, { BackgroundColor3 = T.Accent }).Completed:Connect(function() tween(kb, 0.3, { BackgroundColor3 = T.Surface2 }) end)
				self:_safe(name, e.Callback)
			end
		end)
	elseif e.Type == "Textbox" then
		local tb
		local card
		f, card = self:_card(page, name, e.Desc, { reserve = 186, stack = 28, onStack = function(st, y)
			if not tb then return end
			if st then tb.AnchorPoint = Vector2.new(0, 0); tb.Position = UDim2.fromOffset(14, y); tb.Size = UDim2.new(1, -28, 0, 28)
			else tb.AnchorPoint = Vector2.new(1, 0.5); tb.Position = UDim2.new(1, -12, 0.5, 0); tb.Size = UDim2.fromOffset(160, 26) end
		end })
		tb = make("TextBox", { Parent = f, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(160, 26), BackgroundColor3 = T.Surface2, Font = self.F, TextSize = 12, TextColor3 = T.Text, PlaceholderText = e.Placeholder or self.S.Type, PlaceholderColor3 = T.SubText, Text = "", ClearTextOnFocus = false, ZIndex = 3 }, { corner(6), pad(8, 8, 0, 0) })
		local st = make("UIStroke", { Parent = tb, Color = T.Stroke, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		self:_fitCard(card)
		if self.Saved and type(self.Saved[name]) == "string" then tb.Text = self.Saved[name]; self.Flags[name] = tb.Text end
		tb.Focused:Connect(function() tween(st, 0.2, { Color = T.Accent }) end)
		tb.FocusLost:Connect(function(enter)
			tween(st, 0.2, { Color = T.Stroke })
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
					cur.AnchorPoint = Vector2.new(0, 0); cur.Position = UDim2.fromOffset(14, sY); cur.Size = UDim2.new(1, -50, 0, 26); cur.TextXAlignment = Enum.TextXAlignment.Left
					arrow.Position = UDim2.new(1, -12, 0, sY); arrow.Size = UDim2.fromOffset(18, 26)
				else
					cur.AnchorPoint = Vector2.new(1, 0); cur.Position = UDim2.new(1, -34, 0, 0); cur.Size = UDim2.fromOffset(140, h); cur.TextXAlignment = Enum.TextXAlignment.Right
					arrow.Position = UDim2.new(1, -12, 0, 0); arrow.Size = UDim2.fromOffset(18, h)
				end
				list.Position = UDim2.fromOffset(8, h)
				hb.Size = UDim2.new(1, 0, 0, h)
			end
			local fr = (c and c.Frame) or f
			if fr then fr.Size = UDim2.new(1, 0, 0, h + (open and (#opts * 30 + 8) or 0)) end
		end
		local card
		f, card = self:_card(page, name, e.Desc, { reserve = 170, onFit = apply, stack = 26, onStack = function(st, y) sY = st and y or nil end })
		cur = make("TextLabel", { Parent = f, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -34, 0, 0), Size = UDim2.fromOffset(140, baseH), BackgroundTransparency = 1, Font = self.F, TextSize = 12, TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd, Text = "" })
		arrow = make("TextLabel", { Parent = f, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.fromOffset(18, baseH), BackgroundTransparency = 1, Font = self.FB, TextSize = 14, Text = "▾" })
		self:_accent(arrow, "TextColor3")
		list = make("Frame", { Parent = f, Position = UDim2.fromOffset(8, baseH), Size = UDim2.new(1, -16, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, { make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }), pad(0, 0, 0, 8) })
		local btns = {}
		local function set(o, fire)
			cur.Text = tostring(o)
			self.Flags[name] = o
			if fire ~= false then self:_save() end
			for k, b in pairs(btns) do tween(b, 0.15, { BackgroundColor3 = k == o and T.Accent or T.Surface2 }) end
			if fire ~= false then self:_safe(name, e.Callback, o) end
		end
		self.Setters[name] = set
		local function toggle()
			open = not open
			local h = baseH + (open and (#opts * 30 + 8) or 0)
			tween(f, 0.3, { Size = UDim2.new(1, 0, 0, h) })
			tween(arrow, 0.3, { Rotation = open and 180 or 0 })
		end
		for idx, o in ipairs(opts) do
			local b = make("TextButton", { Parent = list, LayoutOrder = idx, Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = T.Surface2, Font = self.F, TextSize = 12, TextColor3 = T.Text, Text = tostring(o), AutoButtonColor = false }, { corner(6) })
			btns[o] = b
			b.MouseButton1Click:Connect(function() self:_click(); set(o); toggle() end)
		end
		hb = make("TextButton", { Parent = f, Size = UDim2.new(1, 0, 0, baseH), BackgroundTransparency = 1, Text = "", ZIndex = 3 })
		hb.MouseButton1Click:Connect(toggle)
		self:_fitCard(card)
		local sv = self.Saved and self.Saved[name]
		if sv ~= nil and table.find(opts, sv) then task.defer(set, sv)
		elseif e.Default and e.Default ~= "" then set(e.Default, false) else cur.Text = self.S.Select end
	else
		self._more, self._cw = nil, nil
		return
	end
	self._more, self._cw = nil, nil
	table.insert(self.Elements, { Name = name, Tab = tabName, Frame = f, Menu = inMenu })
	f.LayoutOrder = #self.Elements
end

function Library:Build(elements, tabsOrder)
	self:_loadSaved()
	for _, t in ipairs(tabsOrder or {}) do self:_tab(t) end
	for _, e in ipairs(elements or {}) do if e.Menu then self.Kids[tostring(e.Menu)] = true end end
	for _, e in ipairs(elements or {}) do
		local ok, err = pcall(function() self:_element(e) end)
		if not ok then warn("[WyvernHub] element " .. tostring(e.Name) .. ": " .. tostring(err)) end
	end
	if self.Config.SettingsTab ~= false then
		local st = (self.Config.SettingsTabName and self.Config.SettingsTabName ~= "") and self.Config.SettingsTabName or self.S.Settings
		if self.Config.TabIcons and not self.Config.TabIcons[st] then self.Config.TabIcons[st] = "settings" end
		self:_element({ Type = "Section", Name = "Hub", Tab = st })
		self:_element({ Type = "Slider", Name = self.S.MenuSize, Desc = "", Tab = st, Min = 50, Max = 160, Default = math.floor(self.UserScale * 100 + 0.5), Internal = true, Callback = function(v) self:SetMenuSize(v / 100) end })
		self:_element({ Type = "Keybind", Name = self.S.ToggleKey, Tab = st, Key = self.ToggleKey, Callback = function() end, OnChange = function(k) if k ~= "None" then self.ToggleKey = k end end })
		if self.Config.SaveSettings ~= false then
			self:_element({ Type = "Button", Name = self.S.Reset, Desc = self.S.ResetDesc, Tab = st, Callback = function()
				pcall(function() if delfile and self.SaveFile and isfile and isfile(self.SaveFile) then delfile(self.SaveFile) end end)
				self.SaveFile = nil
				self:Notify(self.Config.Title or "Hub", self.S.ResetDone, 3)
			end })
		end
		self:_element({ Type = "Button", Name = self.S.Destroy, Desc = self.S.DestroyDesc, Tab = st, Callback = function() self:Destroy() end })
	end
	local first = (tabsOrder and tabsOrder[1])
	if first and self.Pages[first] then self:SelectTab(first) end
	self:_intro()
end

function Library:_watchUpdates() end

function Library:_intro()
	local cfg = self.Config
	self.Main.Visible = false
	local function show()
		self.Visible = false
		self:SetVisible(true)
		if cfg.LoadNotify ~= false then
			self:Notify(cfg.Title or "Hub", (cfg.LoadText and cfg.LoadText ~= "" and cfg.LoadText) or (self.S.Loaded .. self.ToggleKey), 4)
		end
	end
	if cfg.Intro == false then show() return end
	local T = self.T
	local ov = make("Frame", { Parent = self.Gui, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 100 })
	local t = make("TextLabel", { Parent = ov, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47), Size = UDim2.fromOffset(600, 60), BackgroundTransparency = 1, Font = self.TF, Text = cfg.IntroText ~= "" and cfg.IntroText or cfg.Title or "Hub", TextSize = 44, TextColor3 = Color3.new(1, 1, 1), TextTransparency = 1, ZIndex = 101 })
	make("UIGradient", { Parent = t, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, T.Text), ColorSequenceKeypoint.new(1, T.Accent) }) })
	tween(ov, 0.4, { BackgroundTransparency = 0.35 })
	tween(t, 0.6, { TextTransparency = 0, Position = UDim2.fromScale(0.5, 0.45) })
	task.delay(1.5, function()
		tween(t, 0.35, { TextTransparency = 1 })
		tween(ov, 0.45, { BackgroundTransparency = 1 }).Completed:Connect(function() ov:Destroy() end)
		show()
	end)
end

function Library:Set(name, value)
	local s = self.Setters[name]
	if s then s(value) end
end

local HELPERS = { BodyVelocity = true, BodyGyro = true, BodyPosition = true, BodyForce = true, BodyThrust = true, BodyAngularVelocity = true, LinearVelocity = true, AngularVelocity = true, AlignPosition = true, AlignOrientation = true, VectorForce = true, Highlight = true, SelectionBox = true, BoxHandleAdornment = true, BillboardGui = true }
local function sweep(t, seen)
	if type(t) ~= "table" or seen[t] then return end
	seen[t] = true
	for k, v in pairs(t) do
		local ty = typeof(v)
		if ty == "RBXScriptConnection" then
			pcall(function() v:Disconnect() end)
			t[k] = nil
		elseif ty == "thread" then
			pcall(task.cancel, v)
			t[k] = nil
		elseif ty == "Instance" then
			local ok, cls = pcall(function() return v.ClassName end)
			if ok and HELPERS[cls] then pcall(function() v:Destroy() end); t[k] = nil end
		elseif ty == "table" then
			sweep(v, seen)
		end
	end
end

function Library:Track(svc)
	local hub, cache, proxy = self, {}, nil
	local function track(c) table.insert(hub.UserConns, c) return c end
	proxy = setmetatable({}, {
		__index = function(_, k)
			local v = svc[k]
			if typeof(v) == "RBXScriptSignal" then
				if not cache[k] then
					cache[k] = {
						Connect = function(_, fn) return track(v:Connect(fn)) end,
						Once = function(_, fn) return track(v:Once(fn)) end,
						ConnectParallel = function(_, fn) return track(v:ConnectParallel(fn)) end,
						Wait = function(_) return v:Wait() end,
					}
				end
				return cache[k]
			elseif type(v) == "function" then
				if k == "BindToRenderStep" then
					return function(_, name, ...) table.insert(hub.RenderBinds, name) return v(svc, name, ...) end
				end
				return function(me, ...) if me == proxy then return v(svc, ...) end return v(me, ...) end
			end
			return v
		end,
		__newindex = function(_, k, v) svc[k] = v end,
		__tostring = function() return tostring(svc) end,
	})
	return proxy
end

function Library:Destroy(instant)
	if not self.Alive then return end
	self.Alive = false
	for n, v in pairs(self.Flags) do if v == true and self.Setters[n] then pcall(self.Setters[n], false) end end
	for _, r in ipairs(self.Restores) do pcall(r) end
	local function cleanup()
		for _, c in ipairs(self.UserConns) do pcall(function() c:Disconnect() end) end
		table.clear(self.UserConns)
		for _, n in ipairs(self.RenderBinds) do pcall(function() RunService:UnbindFromRenderStep(n) end) end
		if self.Store then sweep(self.Store, {}) end
	end
	cleanup()
	task.delay(0.5, cleanup)
	for _, c in ipairs(self.Conns) do pcall(function() c:Disconnect() end) end
	if self.BlurFx then self.BlurFx:Destroy() end
	if self.ClickSnd then pcall(function() self.ClickSnd:Destroy() end) end
	pcall(function() if rawget(self.G, "__WyvernHub") == self then rawset(self.G, "__WyvernHub", nil) end end)
	if self.Gui then
		if instant then
			self.Gui:Destroy()
		else
			local tw = tween(self.Scale, 0.25, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
			tw.Completed:Connect(function() if self.Gui then self.Gui:Destroy() end end)
		end
	end
	if self.OnDestroy then pcall(self.OnDestroy) end
end

return Library
end)()

-- ============================================================
-- PRIMEX FEATURE LAYER (COMPLETE)
-- ============================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local CoreGui = game:GetService("CoreGui")
local VirtualUser = game:GetService("VirtualUser")
local TeleportService = game:GetService("TeleportService")
local Camera = Workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer
local Store = {}

local mousemoverel = mousemoverel or (Input and Input.MouseMove)
local mouse1click = mouse1click
local mouse1press = mouse1press
local mouse1release = mouse1release

local S = {
    aimbot = false, aimMode = "Mouse", aimPart = "Head", aimFOV = 140, aimSmooth = 5, aimRange = 900,
    prediction = false, predMult = 0.05, teamCheck = true, wallCheck = false,
    silentAim = false, silentPart = "Head", silentFOV = 160, silentHeld = false, skipHook = false,
    autoShoot = false, autoShootDist = 350, autoShootDelay = 0.09, lastShot = 0,
    stw = false,
    fly = false, flySpeed = 50, speedHack = false, speedValue = 32, noclip = false, infJump = false,
    invulnerable = false, invisible = false, ghostMode = false,
    espPlayer = false, espLine = false, espBoxes = false, espHealth = false,
    fullbright = false, noFog = false, perfBoost = false, antiAfk = false, autoReconnect = false, antiRagdoll = false,
    flyConn = nil, flyBV = nil, noclipConn = nil, speedConn = nil, infJumpConn = nil,
    invulnConn = nil, invulnFF = nil, invisConn = nil, ghostConn = nil,
    aimBound = false, hook_ok = false, stw_ok = false,
    tpType = "Instant", tpTarget = nil,
}

-- Team helpers (FFA-aware)
local teamCache = { time = 0, ffa = true }
local function safeAttr(inst, name)
    local ok, v = pcall(function() return inst:GetAttribute(name) end)
    return ok and v or nil
end
local function getTeamKey(plr)
    if plr.Team then return "team:" .. tostring(plr.Team.Name or plr.Team) end
    local tc = plr.TeamColor
    if tc then return "color:" .. tostring(tc.Name or tc) end
    local attrs = {"Team","TeamId","TeamName","team","teamId"}
    for _, a in ipairs(attrs) do
        local v = safeAttr(plr, a)
        if v ~= nil then return "attr:" .. a .. ":" .. tostring(v) end
    end
    return nil
end
local function updateTeamCache()
    local now = tick()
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
    if not S.teamCheck then return false end
    updateTeamCache()
    if teamCache.ffa then return false end
    local my = getTeamKey(LocalPlayer)
    local other = getTeamKey(plr)
    if my and other and my == other then return true end
    return false
end

-- Targeting
local function getPart(plr, name)
    local char = plr.Character
    if not char then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return nil end
    local part
    if name == "Head" then part = char:FindFirstChild("Head")
    elseif name == "Torso" then part = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char:FindFirstChild("LowerTorso")
    else part = char:FindFirstChild(name) end
    if not part then part = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart") end
    return part
end

local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.IgnoreWater = true

local function hasLOS(origin, part)
    if not S.wallCheck then return true end
    local ignore = { part.Parent }
    if LocalPlayer.Character then ignore[#ignore + 1] = LocalPlayer.Character end
    wallParams.FilterDescendantsInstances = ignore
    S.skipHook = true
    for _ = 1, 4 do
        local hit = Workspace:Raycast(origin, part.Position - origin, wallParams)
        if not hit then S.skipHook = false return true end
        local inst = hit.Instance
        if inst.CanCollide == false or inst.Transparency >= 0.9 then
            ignore[#ignore + 1] = inst
            wallParams.FilterDescendantsInstances = ignore
        else
            S.skipHook = false
            return false
        end
    end
    S.skipHook = false
    return false
end

local function predict(part)
    if not S.prediction then return part.Position end
    local vel = part.AssemblyLinearVelocity
    if typeof(vel) ~= "Vector3" then vel = part.Velocity or Vector3.zero end
    local dist = (part.Position - Camera.CFrame.Position).Magnitude
    return part.Position + vel * (S.predMult * dist * 0.02)
end

local function project(world)
    local vp = Camera:WorldToViewportPoint(world)
    if vp.Z <= 0 then return nil end
    return Vector2.new(vp.X, vp.Y), vp.Z
end

local function findTarget(partName, fov, maxDist, useWall)
    local best, bestD = nil, fov
    local center = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y * 0.5)
    local camPos = Camera.CFrame.Position
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and not isTeammate(plr) then
            local part = getPart(plr, partName)
            if part then
                if (part.Position - camPos).Magnitude <= maxDist then
                    if not useWall or hasLOS(camPos, part) then
                        local sp = project(predict(part))
                        if sp then
                            local sd = (sp - center).Magnitude
                            if sd < bestD then best, bestD = part, sd end
                        end
                    end
                end
            end
        end
    end
    return best
end

-- Hooks
local old_namecall, old_namecall_2
local function installHooks()
    local function silentHandler(self, ...)
        if S.silentAim and S.silentHeld and not S.skipHook then
            local ok, method = pcall(getnamecallmethod)
            if ok and (method == "Raycast" or method == "FindPartOnRay" or method == "FindPartOnRayWithIgnoreList") then
                local target = findTarget(S.silentPart, S.silentFOV, S.aimRange, false)
                if target then
                    local args = { ... }
                    local modified = false
                    pcall(function()
                        local aimPos = predict(target)
                        if method == "Raycast" then
                            if typeof(args[1]) == "Vector3" and typeof(args[2]) == "Vector3" then
                                local mag = args[2].Magnitude
                                args[2] = (aimPos - args[1]).Unit * math.max(mag, 1000)
                                modified = true
                            end
                        else
                            local ray = args[1]
                            if ray and ray.Origin and ray.Direction then
                                local mag = ray.Direction.Magnitude
                                ray.Direction = (aimPos - ray.Origin).Unit * math.max(mag, 1000)
                                modified = true
                            end
                        end
                    end)
                    if modified and old_namecall then return old_namecall(self, table.unpack(args)) end
                end
            end
        end
        if old_namecall then return old_namecall(self, ...) end
    end
    if hookmetamethod then
        local ok, old = pcall(hookmetamethod, game, "__namecall", silentHandler)
        if ok and old then old_namecall = old end
    elseif getrawmetatable and setreadonly and newcclosure then
        local ok, mt = pcall(getrawmetatable, game)
        if ok and mt and mt.__namecall then
            old_namecall = mt.__namecall
            pcall(setreadonly, mt, false)
            mt.__namecall = newcclosure(silentHandler)
            pcall(setreadonly, mt, true)
        end
    end
    local function stwHandler(self, ...)
        if S.stw and not S.skipHook then
            local ok, method = pcall(getnamecallmethod)
            if ok and method == "Raycast" and self == Workspace then
                local args = { ... }
                if typeof(args[1]) == "Vector3" and typeof(args[2]) == "Vector3" then
                    local chars = {}
                    for _, pl in ipairs(Players:GetPlayers()) do
                        if pl ~= LocalPlayer and pl.Character then table.insert(chars, pl.Character) end
                    end
                    local newParams = RaycastParams.new()
                    newParams.FilterType = Enum.RaycastFilterType.Include
                    newParams.FilterDescendantsInstances = chars
                    if old_namecall_2 then return old_namecall_2(self, args[1], args[2], newParams) end
                end
            end
        end
        if old_namecall_2 then return old_namecall_2(self, ...) end
    end
    if hookmetamethod then
        local ok, old = pcall(hookmetamethod, Workspace, "__namecall", stwHandler)
        if ok and old then old_namecall_2 = old end
    elseif getrawmetatable and setreadonly and newcclosure then
        local ok, mt = pcall(getrawmetatable, Workspace)
        if ok and mt and mt.__namecall then
            old_namecall_2 = mt.__namecall
            pcall(setreadonly, mt, false)
            mt.__namecall = newcclosure(stwHandler)
            pcall(setreadonly, mt, true)
        end
    end
    return old_namecall ~= nil, old_namecall_2 ~= nil
end

local silOk, stwOk = installHooks()
S.hook_ok = silOk
S.stw_ok = stwOk

UIS.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 then S.silentHeld = true end
end)
UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then S.silentHeld = false end
end)

-- Aimbot
local function aimAtPart(part)
    if not part then return end
    local aimPos = predict(part)
    local factor = math.clamp(1 / math.max(S.aimSmooth, 1), 0.05, 1)
    if S.aimMode == "Mouse" and mousemoverel then
        local center = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y * 0.5)
        local sp = project(aimPos)
        if not sp then return end
        local delta = sp - center
        if delta.Magnitude < 1 then return end
        pcall(mousemoverel, delta.X * factor, delta.Y * factor)
    else
        local goal = CFrame.lookAt(Camera.CFrame.Position, aimPos)
        Camera.CFrame = Camera.CFrame:Lerp(goal, factor)
    end
end

local function runAimbot()
    if not S.aimbot then return end
    local target = findTarget(S.aimPart, S.aimFOV, S.aimRange, S.wallCheck)
    if target then aimAtPart(target) end
end

local function startAimbot()
    S.aimbot = true
    if not S.aimBound then
        local ok = pcall(function() RunService:BindToRenderStep("PrimeXAim", 1000, runAimbot) end)
        if ok then S.aimBound = true end
    end
end

local function stopAimbot()
    S.aimbot = false
    if S.aimBound then
        pcall(function() RunService:UnbindFromRenderStep("PrimeXAim") end)
        S.aimBound = false
    end
end

-- Auto-shoot
local function fire()
    if mouse1click then if pcall(mouse1click) then return end end
    if mouse1press and mouse1release then
        pcall(mouse1press); task.wait(0.008); pcall(mouse1release); return
    end
    local VIM = game:FindService("VirtualInputManager")
    if VIM then
        local pos = UIS:GetMouseLocation()
        pcall(function()
            VIM:SendMouseButtonEvent(pos.X, pos.Y, 0, true, game, 0)
            task.wait(0.008)
            VIM:SendMouseButtonEvent(pos.X, pos.Y, 0, false, game, 0)
        end)
    end
end

task.spawn(function()
    while true do
        task.wait(0.02)
        if S.autoShoot then
            local target = findTarget(S.aimPart, S.aimFOV, S.autoShootDist, S.wallCheck)
            if target and (tick() - S.lastShot >= S.autoShootDelay) then
                S.lastShot = tick()
                pcall(fire)
            end
        end
    end
end)

-- Movement
local function startSpeedLoop()
    if S.speedConn then return end
    S.speedConn = RunService.Heartbeat:Connect(function()
        if not S.speedHack then return end
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum and hum.WalkSpeed ~= S.speedValue then hum.WalkSpeed = S.speedValue end
    end)
end

local function stopSpeedLoop()
    if S.speedConn then S.speedConn:Disconnect(); S.speedConn = nil end
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then hum.WalkSpeed = 16 end
end

local function startFly()
    S.fly = true
    if S.flyConn then return end
    S.flyConn = RunService.Heartbeat:Connect(function()
        if not S.fly then return end
        local char = LocalPlayer.Character
        if not char then return end
        local root = char:FindFirstChild("HumanoidRootPart")
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not root or not hum then return end
        if not S.flyBV or S.flyBV.Parent ~= root then
            if S.flyBV then S.flyBV:Destroy() end
            local bv = Instance.new("BodyVelocity")
            bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
            bv.P = 10000
            bv.Name = "PrimeXFly"
            bv.Parent = root
            S.flyBV = bv
        end
        hum.PlatformStand = true
        local cam = Camera
        local dir = Vector3.zero
        if UIS:IsKeyDown(Enum.KeyCode.W) then dir += cam.CFrame.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.S) then dir -= cam.CFrame.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.A) then dir -= cam.CFrame.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.D) then dir += cam.CFrame.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
        if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.yAxis end
        if dir.Magnitude > 0 then dir = dir.Unit end
        S.flyBV.Velocity = dir * S.flySpeed
    end)
end

local function stopFly()
    S.fly = false
    if S.flyConn then S.flyConn:Disconnect(); S.flyConn = nil end
    if S.flyBV then S.flyBV:Destroy(); S.flyBV = nil end
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then hum.PlatformStand = false end
end

local noclipOrig = setmetatable({}, { __mode = "k" })
local function startNoclip()
    if S.noclipConn then return end
    S.noclipConn = RunService.Stepped:Connect(function()
        if not S.noclip then return end
        local char = LocalPlayer.Character
        if not char then return end
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") and p.CanCollide then
                noclipOrig[p] = true
                p.CanCollide = false
            end
        end
    end)
end

local function stopNoclip()
    if S.noclipConn then S.noclipConn:Disconnect(); S.noclipConn = nil end
    for part in pairs(noclipOrig) do
        if part.Parent then part.CanCollide = true end
        noclipOrig[part] = nil
    end
    local char = LocalPlayer.Character
    if char then
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = true end
        end
    end
end

local function startInfJump()
    if S.infJumpConn then return end
    S.infJumpConn = UIS.JumpRequest:Connect(function()
        if not S.infJump then return end
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
    end)
end

local function stopInfJump()
    if S.infJumpConn then S.infJumpConn:Disconnect(); S.infJumpConn = nil end
end

-- Character
local function startInvuln()
    if S.invulnConn then return end
    local char = LocalPlayer.Character
    if char and not S.invulnFF then
        S.invulnFF = Instance.new("ForceField")
        S.invulnFF.Visible = false
        S.invulnFF.Parent = char
    end
    S.invulnConn = RunService.Heartbeat:Connect(function()
        if not S.invulnerable then return end
        local c = LocalPlayer.Character
        if not c then return end
        if not c:FindFirstChildOfClass("ForceField") then
            local ff = Instance.new("ForceField")
            ff.Visible = false
            ff.Parent = c
            S.invulnFF = ff
        end
        local hum = c:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health < hum.MaxHealth then
            pcall(function() hum.Health = hum.MaxHealth end)
        end
    end)
end

local function stopInvuln()
    if S.invulnConn then S.invulnConn:Disconnect(); S.invulnConn = nil end
    if S.invulnFF then S.invulnFF:Destroy(); S.invulnFF = nil end
end

local function startInvis()
    if S.invisConn then return end
    S.invisConn = RunService.RenderStepped:Connect(function()
        if not S.invisible then return end
        local char = LocalPlayer.Character
        if not char then return end
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then
                p.LocalTransparencyModifier = 1
                p.Transparency = 1
                p.CanQuery = false
                p.CanTouch = false
            elseif p:IsA("Decal") then
                p.Transparency = 1
            end
        end
    end)
end

local function stopInvis()
    if S.invisConn then S.invisConn:Disconnect(); S.invisConn = nil end
    local char = LocalPlayer.Character
    if char then
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then
                p.LocalTransparencyModifier = 0
                p.Transparency = 0
                p.CanQuery = true
                p.CanTouch = true
            elseif p:IsA("Decal") then
                p.Transparency = 0
            end
        end
    end
end

local function startGhost()
    S.ghostMode = true
    S.invisible = true
    S.invulnerable = true
    startInvis()
    startInvuln()
    if S.ghostConn then return end
    S.ghostConn = RunService.RenderStepped:Connect(function()
        if not S.ghostMode then return end
        local char = LocalPlayer.Character
        if not char then return end
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then
                p.CanQuery = false
                p.CanTouch = false
                p.Transparency = 1
                p.LocalTransparencyModifier = 1
                p.CanCollide = false
            end
        end
    end)
end

local function stopGhost()
    S.ghostMode = false
    S.invisible = false
    S.invulnerable = false
    stopInvis()
    stopInvuln()
    if S.ghostConn then S.ghostConn:Disconnect(); S.ghostConn = nil end
    local char = LocalPlayer.Character
    if char then
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then
                p.CanQuery = true
                p.CanTouch = true
                p.CanCollide = true
            end
        end
    end
end

-- World lighting
local lightGroups = {}
local function lightGroup(name, active, capture, apply, restore)
    local g = lightGroups[name]
    if active then
        if not g then g = capture(); lightGroups[name] = g end
        apply()
    elseif g then
        restore(g)
        lightGroups[name] = nil
    end
end

RunService.Heartbeat:Connect(function()
    pcall(function()
        lightGroup("bright", S.fullbright,
            function() return { Lighting.Brightness, Lighting.ClockTime, Lighting.Ambient, Lighting.OutdoorAmbient } end,
            function()
                Lighting.Brightness = 2
                Lighting.ClockTime = 14
                Lighting.Ambient = Color3.fromRGB(178, 178, 178)
                Lighting.OutdoorAmbient = Color3.fromRGB(178, 178, 178)
            end,
            function(s)
                Lighting.Brightness, Lighting.ClockTime = s[1], s[2]
                Lighting.Ambient, Lighting.OutdoorAmbient = s[3], s[4]
            end)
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
                for a, v in pairs(s.atm) do
                    if a.Parent then a.Density, a.Haze = v[1], v[2] end
                end
            end)
    end)
end)

-- Perf boost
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

local function perfToggle(on)
    perf.token += 1
    local myToken = perf.token
    local terrain = Workspace:FindFirstChildOfClass("Terrain")
    if on then
        for _, e in ipairs(Lighting:GetChildren()) do
            if e:IsA("PostEffect") and e.Enabled then perf.fx[e] = true; e.Enabled = false end
        end
        if terrain then
            perf.water = { terrain.WaterWaveSize, terrain.WaterWaveSpeed, terrain.WaterReflectance }
            terrain.WaterWaveSize = 0; terrain.WaterWaveSpeed = 0; terrain.WaterReflectance = 0
        end
        pcall(function()
            perf.quality = settings().Rendering.QualityLevel
            settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
        end)
        if perf.conn then perf.conn:Disconnect() end
        perf.conn = Workspace.DescendantAdded:Connect(function(d) task.defer(function() pcall(perfApply, d) end) end)
        task.spawn(function()
            local n = 0
            for _, d in ipairs(Workspace:GetDescendants()) do
                if perf.token ~= myToken then return end
                pcall(perfApply, d)
                n += 1
                if n % 300 == 0 then task.wait() end
            end
        end)
    else
        if perf.conn then perf.conn:Disconnect(); perf.conn = nil end
        for e in pairs(perf.fx) do if e.Parent then e.Enabled = true end; perf.fx[e] = nil end
        if terrain and perf.water then
            terrain.WaterWaveSize = perf.water[1]
            terrain.WaterWaveSpeed = perf.water[2]
            terrain.WaterReflectance = perf.water[3]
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

-- Anti-AFK / Reconnect / Anti-Ragdoll
LocalPlayer.Idled:Connect(function()
    if S.antiAfk then
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    end
end)

task.spawn(function()
    pcall(function()
        local prompt = CoreGui:WaitForChild("RobloxPromptGui", 15):WaitForChild("promptOverlay", 15)
        prompt.ChildAdded:Connect(function(c)
            if c.Name == "ErrorPrompt" and S.autoReconnect then
                task.wait(2)
                pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end)
            end
        end)
    end)
end)

TeleportService.TeleportInitFailed:Connect(function()
    if S.autoReconnect then
        task.wait(2)
        pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end)
    end
end)

local ragdollWas = false
RunService.Heartbeat:Connect(function()
    local char = LocalPlayer.Character
    local h = char and char:FindFirstChildOfClass("Humanoid")
    if not h then return end
    if S.antiRagdoll then
        ragdollWas = true
        h:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
        h:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
        local st = h:GetState()
        if st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.FallingDown then
            h:ChangeState(Enum.HumanoidStateType.GettingUp)
        end
        for _, d in ipairs(h.Parent:GetDescendants()) do
            if d:IsA("Motor6D") and not d.Enabled then d.Enabled = true
            elseif d:IsA("BallSocketConstraint") and d.Enabled then d.Enabled = false end
        end
    elseif ragdollWas then
        ragdollWas = false
        h:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
        h:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
    end
end)

-- ESP
local espLabels = {}
local espLines = {}
local espGlows = {}
local espBoxSet = {}
local GLOW_MAX = 30
local espBoxReady = pcall(function() local d = Drawing.new("Square"); d:Remove() end) and Drawing ~= nil

local function insideWindow(x, y)
    if not Hub or not Hub.Main or not Hub.Main.Visible then return false end
    local ap, as = Hub.Main.AbsolutePosition, Hub.Main.AbsoluteSize
    return x >= ap.X and x <= ap.X + as.X and y >= ap.Y and y <= ap.Y + as.Y
end

local function newBoxSet()
    local function mk(class, props)
        local ok, d = pcall(function()
            local dd = Drawing.new(class)
            for k, v in pairs(props) do dd[k] = v end
            return dd
        end)
        return ok and d or nil
    end
    return {
        box = mk("Square", { Thickness=1, Filled=false, Visible=false }),
        hp_bg = mk("Square", { Thickness=0, Filled=true, Transparency=0.2, Visible=false }),
        hp_fg = mk("Square", { Thickness=0, Filled=true, Visible=false }),
        name = mk("Text", { Size=11, Center=true, Outline=true, Visible=false }),
        dist = mk("Text", { Size=10, Center=true, Outline=true, Visible=false }),
    }
end

local function hideBoxSet(s)
    if not s then return end
    for _, d in pairs(s) do if d then pcall(function() d.Visible = false end) end end
end

local function espStep()
    local c = Camera

    -- ESP Player labels + glow
    for pl, l in pairs(espLabels) do
        if not pl.Parent or not S.espPlayer then l:Destroy(); espLabels[pl] = nil end
    end
    if S.espPlayer and c then
        local myChar = LocalPlayer.Character
        local myR = myChar and myChar:FindFirstChild("HumanoidRootPart")
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LocalPlayer then
                local head = pl.Character and pl.Character:FindFirstChild("Head")
                local l = espLabels[pl]
                if head then
                    local v, on = c:WorldToViewportPoint(head.Position + Vector3.new(0, 1.6, 0))
                    if on and not insideWindow(v.X, v.Y) then
                        if not l then
                            l = Instance.new("TextLabel")
                            l.Size = UDim2.new(0, 180, 0, 16)
                            l.AnchorPoint = Vector2.new(0.5, 1)
                            l.BackgroundTransparency = 1
                            l.TextColor3 = Color3.new(1, 1, 1)
                            l.TextStrokeTransparency = 0.5
                            l.ZIndex = 0
                            l.Font = Enum.Font.GothamBold
                            l.TextSize = 12
                            l.Parent = Hub.Gui
                            espLabels[pl] = l
                        end
                        local dist = myR and math.floor((head.Position - myR.Position).Magnitude) or 0
                        l.Text = pl.DisplayName .. " [" .. dist .. "m]"
                        l.Position = UDim2.fromOffset(v.X, v.Y)
                        l.Visible = true
                    elseif l then
                        l.Visible = false
                    end
                elseif l then
                    l.Visible = false
                end
            end
        end
        for pl, h in pairs(espGlows) do
            if not pl.Parent or not pl.Character then h:Destroy(); espGlows[pl] = nil end
        end
        local count = 0
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LocalPlayer and pl.Character then
                count += 1
                if count > GLOW_MAX then break end
                local h = espGlows[pl]
                if not h then
                    h = Instance.new("Highlight")
                    h.FillColor = Color3.new(1, 1, 1)
                    h.FillTransparency = 0.7
                    h.OutlineColor = Color3.new(1, 1, 1)
                    h.OutlineTransparency = 0
                    h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    h.Parent = Hub.Gui
                    espGlows[pl] = h
                end
                h.Adornee = pl.Character
            end
        end
    else
        for pl, h in pairs(espGlows) do h:Destroy(); espGlows[pl] = nil end
    end

    -- ESP Line
    for pl, l in pairs(espLines) do
        if not pl.Parent or not S.espLine then l:Destroy(); espLines[pl] = nil end
    end
    if S.espLine and c then
        local vp = c.ViewportSize
        local origin
        local myHead = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Head")
        if myHead and (c.CFrame.Position - myHead.Position).Magnitude > 3 then
            local v, on = c:WorldToViewportPoint(myHead.Position)
            origin = on and Vector2.new(v.X, v.Y) or Vector2.new(vp.X / 2, vp.Y)
        else
            origin = Vector2.new(vp.X / 2, vp.Y)
        end
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LocalPlayer then
                local head = pl.Character and pl.Character:FindFirstChild("Head")
                local l = espLines[pl]
                local v, on
                if head then v, on = c:WorldToViewportPoint(head.Position) end
                if head and on then
                    if not l then
                        l = Instance.new("Frame")
                        l.AnchorPoint = Vector2.new(0.5, 0.5)
                        l.BackgroundColor3 = Color3.new(1, 1, 1)
                        l.BorderSizePixel = 0
                        l.Active = false
                        l.ZIndex = 0
                        l.Parent = Hub.Gui
                        espLines[pl] = l
                    end
                    local b = Vector2.new(v.X, v.Y)
                    local d = b - origin
                    l.Size = UDim2.fromOffset(d.Magnitude, 1.5)
                    l.Position = UDim2.fromOffset((origin.X + b.X) / 2, (origin.Y + b.Y) / 2)
                    l.Rotation = math.deg(math.atan2(d.Y, d.X))
                    l.Visible = true
                elseif l then
                    l.Visible = false
                end
            end
        end
    end

    -- ESP Boxes + Health
    if espBoxReady then
        if not S.espBoxes and not S.espHealth then
            for _, s in pairs(espBoxSet) do hideBoxSet(s) end
        else
            local camPos = c.CFrame.Position
            for _, pl in ipairs(Players:GetPlayers()) do
                if pl ~= LocalPlayer then
                    local char = pl.Character
                    local hum = char and char:FindFirstChildOfClass("Humanoid")
                    local root = char and char:FindFirstChild("HumanoidRootPart")
                    local head = char and char:FindFirstChild("Head")
                    if char and hum and root and head and hum.Health > 0 then
                        if not espBoxSet[pl] then espBoxSet[pl] = newBoxSet() end
                        local s = espBoxSet[pl]
                        local top, onTop = c:WorldToViewportPoint(head.Position + Vector3.new(0, 0.6, 0))
                        local bot, onBot = c:WorldToViewportPoint(root.Position - Vector3.new(0, 3, 0))
                        if onTop and onBot then
                            local w = 2.2 * (1 / math.max(top.Z, 0.1)) * 240
                            local h = math.abs(bot.Y - top.Y)
                            local x, y = top.X - w * 0.5, top.Y
                            if s.box then
                                s.box.Visible = S.espBoxes
                                s.box.Color = Color3.fromRGB(255, 70, 70)
                                s.box.Size = Vector2.new(w, h)
                                s.box.Position = Vector2.new(x, y)
                            end
                            if s.hp_bg and s.hp_fg then
                                if S.espHealth then
                                    local pct = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
                                    s.hp_bg.Visible = true
                                    s.hp_bg.Size = Vector2.new(4, h)
                                    s.hp_bg.Position = Vector2.new(x - 8, y)
                                    s.hp_bg.Color = Color3.fromRGB(40, 40, 40)
                                    s.hp_fg.Visible = true
                                    s.hp_fg.Size = Vector2.new(4, h * pct)
                                    s.hp_fg.Position = Vector2.new(x - 8, y + h * (1 - pct))
                                    s.hp_fg.Color = pct > 0.6 and Color3.fromRGB(80, 255, 80)
                                        or pct > 0.3 and Color3.fromRGB(255, 220, 100)
                                        or Color3.fromRGB(255, 80, 80)
                                else
                                    s.hp_bg.Visible = false
                                    s.hp_fg.Visible = false
                                end
                            end
                            local dist = (root.Position - camPos).Magnitude
                            if s.name then
                                s.name.Visible = S.espBoxes
                                s.name.Text = pl.Name
                                s.name.Color = Color3.new(1, 1, 1)
                                s.name.Position = Vector2.new(top.X, y - 16)
                            end
                            if s.dist then
                                s.dist.Visible = S.espBoxes
                                s.dist.Text = string.format("%d m", math.floor(dist))
                                s.dist.Color = Color3.new(1, 1, 1)
                                s.dist.Position = Vector2.new(top.X, bot.Y + 4)
                            end
                        else
                            hideBoxSet(s)
                        end
                    elseif espBoxSet[pl] then
                        hideBoxSet(espBoxSet[pl])
                    end
                end
            end
        end
    end
end

RunService.RenderStepped:Connect(function()
    pcall(espStep)
end)

-- Teleport
local tpTween
local function teleportToPlayer(name)
    local target = name and Players:FindFirstChild(name)
    if not target then return false, "Select a player first" end
    local tr = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
    local myChar = LocalPlayer.Character
    local r = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not tr then return false, name .. " has no character yet" end
    if not r then return false, "Your character is not ready" end
    local goal = tr.CFrame * CFrame.new(0, 0, 3)
    if S.tpType == "Tween" then
        if tpTween then tpTween:Cancel() end
        local dist = (r.Position - goal.Position).Magnitude
        local t = math.clamp(dist / 120, 0.25, 4)
        local tw = TweenService:Create(r, TweenInfo.new(t, Enum.EasingStyle.Linear), { CFrame = goal })
        tpTween = tw
        r.Anchored = true
        tw.Completed:Connect(function()
            if tpTween == tw then
                r.Anchored = false
                r.AssemblyLinearVelocity = Vector3.zero
                tpTween = nil
            end
        end)
        tw:Play()
        return true, "Tweening to " .. name
    end
    r.CFrame = goal
    return true, "Teleported to " .. name
end

-- ============================================================
-- CONFIG & UI BUILD
-- ============================================================
local Config = {
    Animation = "Pop", Blur = false, Brand = true, ButtonShape = "Square",
    ClickSound = "None", Corner = 10, Font = "Gotham",
    Fx = { Amount = 50, Animated = true, Color1 = "#9fd8ff", Color2 = "#2f7dd1", Particles = true, Speed = 100 },
    Glow = true, Gradient = true, Icon = "",
    IconData = {
        bell = { 16898612819, 820, 257 }, home = { 16898613509, 820, 147 },
        minus = { 16898613613, 771, 196 }, ["move-diagonal-2"] = { 16898613613, 967, 49 },
        search = { 16898613699, 918, 857 }, settings = { 16898613777, 771, 257 },
        x = { 16898613869, 869, 906 },
    },
    IconGlow = true, IconLetter = "P", IconMode = "Letter", IconName = "crown",
    Intro = false, IntroText = "Welcome", Language = "en", LoadNotify = true, LoadText = "",
    MobileButton = true, NotifyPosition = "BottomRight", Rainbow = false, SaveSettings = true,
    SearchBar = true, SettingsTab = true, SettingsTabName = "",
    Size = { X = 580, Y = 420 },
    SoundId = "", SoundVolume = 50, Special = "Winter",
    Subtitle = "made for Voxel Wars",
    TabIcons = { Main = "home" },
    TabStyle = "Sidebar",
    Theme = {
        Accent = "#5cc8ff", Accent2 = "#2f6fd1", Background = "#0b1220",
        Stroke = "#24344f", SubText = "#8ea6c4", Surface = "#121c2e",
        Surface2 = "#1a2740", Text = "#f2f8ff",
    },
    Title = "PRIMEX", ToggleKey = "RightShift", Transparency = 0, Watermark = false,
}

local Hub = Library.new(Config)
Hub.Store = Store
RunService = Hub:Track(RunService)
UIS = Hub:Track(UIS)
local Flags = Hub.Flags

local Elements = {}

table.insert(Elements, { Type = "Section", Name = "PrimeX", Tab = "Main" })
table.insert(Elements, { Type = "Label", Name = "Welcome to PrimeX for Voxel Wars. Toggle features on the left. Press RightShift to hide/show the menu.", Tab = "Main" })
table.insert(Elements, { Type = "Section", Name = "Status", Tab = "Main" })
table.insert(Elements, { Type = "Label", Name = "Silent Hook: " .. (S.hook_ok and "INSTALLED" or "UNAVAILABLE") .. "\nSTW Hook: " .. (S.stw_ok and "INSTALLED" or "UNAVAILABLE"), Tab = "Main" })
table.insert(Elements, { Type = "Section", Name = "Quick Toggles", Tab = "Main" })
table.insert(Elements, { Type = "Toggle", Name = "Aimbot", Tab = "Main", On = startAimbot, Off = stopAimbot })

-- Combat
table.insert(Elements, { Type = "Section", Name = "Aimbot", Tab = "Combat" })
table.insert(Elements, { Type = "Toggle", Name = "Aimbot", Tab = "Combat", On = startAimbot, Off = stopAimbot })
table.insert(Elements, { Type = "Dropdown", Name = "Aim Mode", Tab = "Combat", Options = {"Mouse", "CFrame"}, Default = "Mouse", Callback = function(v) S.aimMode = v end })
table.insert(Elements, { Type = "Dropdown", Name = "Aim Part", Tab = "Combat", Options = {"Head", "HumanoidRootPart", "Torso"}, Default = "Head", Callback = function(v) S.aimPart = v end })
table.insert(Elements, { Type = "Slider", Name = "Aim FOV", Tab = "Combat", Min = 20, Max = 500, Default = 140, Callback = function(v) S.aimFOV = v end })
table.insert(Elements, { Type = "Slider", Name = "Aim Smoothness", Tab = "Combat", Min = 1, Max = 50, Default = 5, Callback = function(v) S.aimSmooth = v end })
table.insert(Elements, { Type = "Slider", Name = "Aim Range", Tab = "Combat", Min = 100, Max = 3000, Default = 900, Callback = function(v) S.aimRange = v end })
table.insert(Elements, { Type = "Toggle", Name = "Prediction", Tab = "Combat", Default = false, On = function() S.prediction = true end, Off = function() S.prediction = false end })
table.insert(Elements, { Type = "Slider", Name = "Prediction Mult", Tab = "Combat", Min = 0.01, Max = 0.5, Default = 0.05, Decimals = 2, Callback = function(v) S.predMult = v end })
table.insert(Elements, { Type = "Toggle", Name = "Team Check", Tab = "Combat", Default = true, On = function() S.teamCheck = true end, Off = function() S.teamCheck = false end })
table.insert(Elements, { Type = "Toggle", Name = "Wall Check", Tab = "Combat", Default = false, On = function() S.wallCheck = true end, Off = function() S.wallCheck = false end })

table.insert(Elements, { Type = "Section", Name = "Silent Aim", Tab = "Combat" })
table.insert(Elements, { Type = "Toggle", Name = "Silent Aim (LMB hold)", Tab = "Combat", On = function() S.silentAim = true end, Off = function() S.silentAim = false end })
table.insert(Elements, { Type = "Dropdown", Name = "Silent Part", Tab = "Combat", Options = {"Head", "HumanoidRootPart", "Torso"}, Default = "Head", Callback = function(v) S.silentPart = v end })
table.insert(Elements, { Type = "Slider", Name = "Silent FOV", Tab = "Combat", Min = 40, Max = 500, Default = 160, Callback = function(v) S.silentFOV = v end })
table.insert(Elements, { Type = "Toggle", Name = "Shoot Through Walls", Tab = "Combat", On = function() S.stw = true end, Off = function() S.stw = false end })

table.insert(Elements, { Type = "Section", Name = "Auto-Shoot", Tab = "Combat" })
table.insert(Elements, { Type = "Toggle", Name = "Auto Shoot", Tab = "Combat", On = function() S.autoShoot = true end, Off = function() S.autoShoot = false end })
table.insert(Elements, { Type = "Slider", Name = "Auto Shoot Dist", Tab = "Combat", Min = 100, Max = 1500, Default = 350, Callback = function(v) S.autoShootDist = v end })
table.insert(Elements, { Type = "Slider", Name = "Auto Shoot Delay", Tab = "Combat", Min = 0.02, Max = 0.5, Default = 0.09, Decimals = 2, Callback = function(v) S.autoShootDelay = v end })

-- Movement
table.insert(Elements, { Type = "Section", Name = "Movement", Tab = "Movement" })
table.insert(Elements, { Type = "Toggle", Name = "Fly", Tab = "Movement", On = startFly, Off = stopFly })
table.insert(Elements, { Type = "Slider", Name = "Fly Speed", Tab = "Movement", Min = 10, Max = 300, Default = 50, Callback = function(v) S.flySpeed = v end })
table.insert(Elements, { Type = "Toggle", Name = "Speed Hack", Tab = "Movement",
    On = function() S.speedHack = true; startSpeedLoop() end,
    Off = function() S.speedHack = false; stopSpeedLoop() end })
table.insert(Elements, { Type = "Slider", Name = "Speed Value", Tab = "Movement", Min = 16, Max = 200, Default = 32, Callback = function(v)
    S.speedValue = v
    if S.speedHack then
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = v end
    end
end })
table.insert(Elements, { Type = "Toggle", Name = "Noclip", Tab = "Movement",
    On = function() S.noclip = true; startNoclip() end,
    Off = function() S.noclip = false; stopNoclip() end })
table.insert(Elements, { Type = "Toggle", Name = "Infinite Jump", Tab = "Movement",
    On = function() S.infJump = true; startInfJump() end,
    Off = function() S.infJump = false; stopInfJump() end })
table.insert(Elements, { Type = "Button", Name = "Reset Movement", Tab = "Movement", Callback = function()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then hum.WalkSpeed = 16; hum.JumpPower = 50 end
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if root then
        for _, v in ipairs(root:GetChildren()) do
            if v:IsA("BodyVelocity") or v:IsA("LinearVelocity") or v:IsA("BodyGyro") then v:Destroy() end
        end
    end
end })
table.insert(Elements, { Type = "Section", Name = "Teleport", Tab = "Movement" })
table.insert(Elements, { Type = "Dropdown", Name = "Teleport Type", Tab = "Movement", Options = {"Instant", "Tween"}, Default = "Instant", Callback = function(v) S.tpType = v end })
table.insert(Elements, { Type = "Dropdown", Name = "Teleport To", Tab = "Movement",
    Options = (function()
        local out = {}
        for _, pl in ipairs(Players:GetPlayers()) do if pl ~= LocalPlayer then out[#out + 1] = pl.Name end end
        table.sort(out)
        return out
    end)(),
    Default = "",
    Callback = function(v) S.tpTarget = v end })
table.insert(Elements, { Type = "Button", Name = "Teleport", Tab = "Movement", Callback = function()
    local _, msg = teleportToPlayer(S.tpTarget)
    Hub:Notify("Teleport", msg, 3)
end })

-- Visuals
table.insert(Elements, { Type = "Section", Name = "World", Tab = "Visuals" })
table.insert(Elements, { Type = "Toggle", Name = "Performance Boost", Tab = "Visuals",
    On = function() S.perfBoost = true; pcall(perfToggle, true) end,
    Off = function() S.perfBoost = false; pcall(perfToggle, false) end })
table.insert(Elements, { Type = "Toggle", Name = "Fullbright", Tab = "Visuals", On = function() S.fullbright = true end, Off = function() S.fullbright = false end })
table.insert(Elements, { Type = "Toggle", Name = "No Fog", Tab = "Visuals", On = function() S.noFog = true end, Off = function() S.noFog = false end })

table.insert(Elements, { Type = "Section", Name = "Player", Tab = "Visuals" })
table.insert(Elements, { Type = "Toggle", Name = "ESP Player", Tab = "Visuals", On = function() S.espPlayer = true end, Off = function() S.espPlayer = false end })
table.insert(Elements, { Type = "Toggle", Name = "ESP Line", Tab = "Visuals", On = function() S.espLine = true end, Off = function() S.espLine = false end })
table.insert(Elements, { Type = "Toggle", Name = "ESP Boxes", Tab = "Visuals", On = function() S.espBoxes = true end, Off = function() S.espBoxes = false end })
table.insert(Elements, { Type = "Toggle", Name = "ESP Health Bar", Tab = "Visuals", On = function() S.espHealth = true end, Off = function() S.espHealth = false end })

-- Character / Misc
table.insert(Elements, { Type = "Section", Name = "Character", Tab = "Character" })
table.insert(Elements, { Type = "Toggle", Name = "Invulnerability (client)", Tab = "Character",
    On = function() S.invulnerable = true; startInvuln() end,
    Off = function() S.invulnerable = false; stopInvuln() end })
table.insert(Elements, { Type = "Toggle", Name = "Invisible (client)", Tab = "Character",
    On = function() S.invisible = true; startInvis() end,
    Off = function() S.invisible = false; stopInvis() end })
table.insert(Elements, { Type = "Toggle", Name = "Ghost Mode (client)", Tab = "Character",
    On = startGhost, Off = stopGhost })
table.insert(Elements, { Type = "Section", Name = "Other", Tab = "Character" })
table.insert(Elements, { Type = "Toggle", Name = "Anti AFK", Tab = "Character", On = function() S.antiAfk = true end, Off = function() S.antiAfk = false end })
table.insert(Elements, { Type = "Toggle", Name = "Auto Reconnect", Tab = "Character", On = function() S.autoReconnect = true end, Off = function() S.autoReconnect = false end })
table.insert(Elements, { Type = "Toggle", Name = "Anti Ragdoll", Tab = "Character", On = function() S.antiRagdoll = true end, Off = function() S.antiRagdoll = false end })

Hub:Build(Elements, { "Main", "Combat", "Movement", "Visuals", "Character" })

LocalPlayer.CharacterAdded:Connect(function()
    task.wait(0.5)
    if S.speedHack then
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = S.speedValue end
        startSpeedLoop()
    end
    if S.fly then stopFly() end
    if S.noclip then S.noclip = true; startNoclip() end
    if S.ghostMode then S.ghostMode = true; startGhost()
    else
        if S.invisible then startInvis() end
        if S.invulnerable then startInvuln() end
    end
    if not S.hook_ok then
        local a, b = installHooks()
        S.hook_ok = a; S.stw_ok = b
    end
end)

local origDestroy = Hub.Destroy
function Hub:Destroy(instant)
    S.aimbot = false
    if S.aimBound then
        pcall(function() RunService:UnbindFromRenderStep("PrimeXAim") end)
        S.aimBound = false
    end
    stopFly(); stopSpeedLoop(); stopNoclip(); stopInfJump(); stopInvuln(); stopInvis(); stopGhost()
    S.silentAim = false; S.autoShoot = false; S.stw = false
    if perf.conn or next(perf.orig) then pcall(perfToggle, false) end
    origDestroy(self, instant)
end

task.delay(2, function()
    print("[PrimeX] diag | aimbot=" .. tostring(S.aimbot) .. " | bound=" .. tostring(S.aimBound) .. " | players=" .. tostring(#Players:GetPlayers()) .. " | ffa=" .. tostring(teamCache.ffa))
end)
print("[PrimeX] loaded | hook=" .. (S.hook_ok and "OK" or "FAIL") .. " | stw=" .. (S.stw_ok and "OK" or "FAIL"))
return Hub
