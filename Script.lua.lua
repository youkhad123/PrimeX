--[[
    PRIMEX v2 | Voxel Wars
    Custom hub UI + rewritten universal feature layer
    Open / close: RightShift (rebindable in Settings)
    Status: syntax-checked with Luau only; NOT run inside Roblox by the author.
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
		for _, k in ipairs({ "__PrimeXHub", "__WyvernHub" }) do
			local old = rawget(G, k)
			if old and old ~= self and old.Destroy then old:Destroy(true) end
		end
	end)
	pcall(function() rawset(G, "__PrimeXHub", self) end)
	local u = tonumber(rawget(G, "__PrimeXMenuSize"))
	if not u then pcall(function() if isfile and readfile and isfile("PrimeX_size.txt") then u = tonumber(readfile("PrimeX_size.txt")) end end) end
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
		if ok then self.Sty = h else warn("[PrimeX UI] design: " .. tostring(h)) end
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
	self.SaveFile = "PrimeX/" .. name .. ".json"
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
			if makefolder and isfolder and not isfolder("PrimeX") then makefolder("PrimeX") end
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
	local gui = make("ScreenGui", { Name = "PX_" .. tostring(math.random(1000, 9999)), ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = true, DisplayOrder = 999 })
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
	local title = make("TextLabel", { Parent = header, BackgroundTransparency = 1, Position = UDim2.fromOffset(tx, 7), Size = UDim2.new(1, -120 - tx, 0, 22), Font = self.TF, Text = cfg.Title or "PrimeX", TextSize = 19, TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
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

	local brandH = 0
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
			self.ClickSnd = make("Sound", { Name = "PXClick", SoundId = sid, Volume = math.clamp(tonumber(cfg.SoundVolume) or 50, 0, 100) / 100, Parent = game:GetService("SoundService") })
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
	pcall(function() rawset(self.G, "__PrimeXMenuSize", u) end)
	if not live then
		self._saveToken = (self._saveToken or 0) + 1
		local my = self._saveToken
		task.delay(0.6, function()
			if my ~= self._saveToken then return end
			pcall(function() if writefile then writefile("PrimeX_size.txt", tostring(self.UserScale)) end end)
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
		if not ok then warn("[PrimeX UI] element " .. tostring(e.Name) .. ": " .. tostring(err)) end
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
	pcall(function() if rawget(self.G, "__PrimeXHub") == self then rawset(self.G, "__PrimeXHub", nil) end end)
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
-- PRIMEX FEATURE LAYER v2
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
local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

-- ------------------------------------------------------------
-- Executor capabilities (every one is optional, nothing is assumed)
-- ------------------------------------------------------------
local GENV = _G
pcall(function() if getgenv then GENV = getgenv() end end)

local mouseMoveRel = mousemoverel or (Input and Input.MouseMove)
local HAS_DRAWING = false
pcall(function()
    if Drawing and Drawing.new then
        local probe = Drawing.new("Square")
        probe:Remove()
        HAS_DRAWING = true
    end
end)


-- ============================================================
-- BOOT: logo + game detection splash (runs BEFORE the hub window is created)
-- ============================================================
local Detect, LOGO_ASSET, runDetection, Boot
do
local SKIP_SPLASH = false -- set true to skip the detection splash (detection still runs)
local LOGO_B64 = table.concat({
    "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",
    "AABJRU5ErkJggg==",
})

local function b64decode(s)
    local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local lookup = {}
    for i = 1, 64 do lookup[string.byte(alphabet, i)] = i - 1 end
    local out = {}
    local len, i = #s, 1
    while i <= len do
        local a, b = lookup[string.byte(s, i)], lookup[string.byte(s, i + 1)]
        local c, d = lookup[string.byte(s, i + 2)], lookup[string.byte(s, i + 3)]
        if not a or not b then break end
        local n = a * 262144 + b * 4096 + (c or 0) * 64 + (d or 0)
        out[#out + 1] = string.char(math.floor(n / 65536) % 256)
        if c then out[#out + 1] = string.char(math.floor(n / 256) % 256) end
        if d then out[#out + 1] = string.char(n % 256) end
        i += 4
    end
    return table.concat(out)
end

-- the logo is written to the executor workspace and loaded as a custom asset; without file APIs the hub falls back to a letter icon
LOGO_ASSET = nil
pcall(function()
    local getAsset = getcustomasset or getsynasset
    if not (writefile and getAsset) then return end
    if makefolder and isfolder and not isfolder("PrimeX") then makefolder("PrimeX") end
    writefile("PrimeX/logo_v4.png", b64decode(LOGO_B64))
    local a = getAsset("PrimeX/logo_v4.png")
    if type(a) == "string" and a ~= "" then LOGO_ASSET = a end
end)

-- Name keywords -> preset. These are generic starting points; none of them were measured on the real game.
local NAME_PROFILES = {
    { key = "rivals", label = "Rivals", genre = "FPS" },
    { key = "hypershot", label = "Hypershot", genre = "FPS" },
    { key = "voxel", label = "Voxel Wars", genre = "FPS" },
    { key = "arsenal", label = "Arsenal", genre = "FPS" },
    { key = "phantom forces", label = "Phantom Forces", genre = "FPS" },
    { key = "bad business", label = "Bad Business", genre = "FPS" },
    { key = "counter blox", label = "Counter Blox", genre = "FPS" },
    { key = "blox strike", label = "Blox Strike", genre = "FPS" },
    { key = "frontlines", label = "Frontlines", genre = "FPS" },
    { key = "big paintball", label = "Big Paintball", genre = "FPS" },
    { key = "strucid", label = "Strucid", genre = "TPS" },
    { key = "criminality", label = "Criminality", genre = "TPS" },
    { key = "da hood", label = "Da Hood", genre = "TPS" },
}
local PRESET_FOR_GENRE = { FPS = "Hitscan shooter", TPS = "Third-person shooter", PvE = "PvE (NPCs)" }

local function matchProfile(name)
    local lower = string.lower(name or "")
    for _, p in ipairs(NAME_PROFILES) do
        if string.find(lower, p.key, 1, true) then return p end
    end
    return nil
end

-- pure: signals in, genre out (so it can be tested without a game)
local function classify(sig)
    if sig.firstPerson or (sig.mouseLocked and sig.hasTools) then return "FPS" end
    if sig.npcs >= 5 then return "PvE" end
    if sig.hasTools then return "TPS" end
    return "Generic"
end

local function gatherSignals(report)
    local sig = { players = #Players:GetPlayers(), firstPerson = false, mouseLocked = false, hasTools = false, teams = 0, npcs = 0, rig = "Unknown" }
    report("Reading character setup", 0.32)
    local char = LocalPlayer.Character
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        sig.rig = hum and (hum.RigType == Enum.HumanoidRigType.R15 and "R15" or "R6") or "Custom"
        if char:FindFirstChildOfClass("Tool") then sig.hasTools = true end
    end
    pcall(function()
        local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
        if bp and #bp:GetChildren() > 0 then sig.hasTools = true end
    end)
    report("Probing camera and input", 0.48)
    pcall(function()
        if LocalPlayer.CameraMode == Enum.CameraMode.LockFirstPerson then sig.firstPerson = true end
        local head = char and char:FindFirstChild("Head")
        local cam = Workspace.CurrentCamera
        if head and cam and (cam.CFrame.Position - head.Position).Magnitude < 1.6 then sig.firstPerson = true end
        sig.mouseLocked = UIS.MouseBehavior == Enum.MouseBehavior.LockCenter
    end)
    report("Checking teams", 0.6)
    pcall(function() sig.teams = #game:GetService("Teams"):GetChildren() end)
    report("Scanning for NPCs", 0.74)
    pcall(function()
        local n = 0
        for _, d in ipairs(Workspace:GetDescendants()) do
            n += 1
            if d:IsA("Humanoid") then
                local m = d.Parent
                if m and m ~= char and not Players:GetPlayerFromCharacter(m) then sig.npcs += 1 end
            end
            if n >= 6000 then break end
            if n % 500 == 0 then task.wait() end
        end
    end)
    return sig
end

function runDetection(report)
    report = report or function() end
    local det = { placeId = game.PlaceId, gameId = game.GameId, name = "Unknown game", creator = "" }
    report("Reading game info", 0.15)
    local ok, info = pcall(function() return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId) end)
    if ok and type(info) == "table" then
        det.name = tostring(info.Name or det.name)
        det.creator = (type(info.Creator) == "table" and tostring(info.Creator.Name or "")) or ""
    end
    det.sig = gatherSignals(report)
    report("Matching profile", 0.92)
    local prof = matchProfile(det.name)
    if prof then
        det.genre, det.source, det.label = prof.genre, "name match", prof.label
    else
        det.genre, det.source = classify(det.sig), "heuristic"
    end
    det.preset = PRESET_FOR_GENRE[det.genre]
    det.summary = string.format("%s\nGenre: %s (%s)  |  Rig: %s  |  Teams: %d  |  NPCs: %d  |  Players: %d\nPreset: %s",
        det.name, det.genre, det.source, det.sig.rig, det.sig.teams, det.sig.npcs, det.sig.players, det.preset or "none (no clear genre)")
    return det
end

local function makeSplash()
    local ok, api = pcall(function()
        local host
        pcall(function() host = gethui and gethui() end)
        host = host or CoreGui
        local gui = Instance.new("ScreenGui")
        gui.Name = "PX_" .. tostring(math.random(1000, 9999))
        gui.ResetOnSpawn = false
        gui.IgnoreGuiInset = true
        gui.DisplayOrder = 1000
        gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        gui.Parent = host
        local grp = Instance.new("CanvasGroup")
        grp.AnchorPoint = Vector2.new(0.5, 0.5)
        grp.Position = UDim2.fromScale(0.5, 0.5)
        grp.Size = UDim2.fromOffset(380, 232)
        grp.BackgroundColor3 = Color3.fromRGB(9, 14, 25)
        grp.BorderSizePixel = 0
        grp.GroupTransparency = 1
        grp.Parent = gui
        local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0, 14); corner.Parent = grp
        local stroke = Instance.new("UIStroke"); stroke.Color = Color3.fromRGB(79, 209, 255); stroke.Thickness = 1.5; stroke.Transparency = 0.35; stroke.Parent = grp
        if LOGO_ASSET then
            local img = Instance.new("ImageLabel")
            img.BackgroundTransparency = 1
            img.AnchorPoint = Vector2.new(0.5, 0)
            img.Position = UDim2.new(0.5, 0, 0, 18)
            img.Size = UDim2.fromOffset(88, 88)
            img.Image = LOGO_ASSET
            img.Parent = grp
        else
            local l = Instance.new("TextLabel")
            l.BackgroundTransparency = 1; l.AnchorPoint = Vector2.new(0.5, 0); l.Position = UDim2.new(0.5, 0, 0, 18)
            l.Size = UDim2.fromOffset(88, 88); l.Font = Enum.Font.GothamBlack; l.Text = "P"; l.TextSize = 64
            l.TextColor3 = Color3.fromRGB(243, 247, 255); l.Parent = grp
        end
        local title = Instance.new("TextLabel")
        title.BackgroundTransparency = 1; title.Position = UDim2.new(0, 0, 0, 114); title.Size = UDim2.new(1, 0, 0, 26)
        title.Font = Enum.Font.GothamBlack; title.Text = "PRIMEX"; title.TextSize = 22; title.TextColor3 = Color3.fromRGB(243, 247, 255); title.Parent = grp
        local status = Instance.new("TextLabel")
        status.BackgroundTransparency = 1; status.Position = UDim2.new(0, 16, 0, 146); status.Size = UDim2.new(1, -32, 0, 38)
        status.Font = Enum.Font.Gotham; status.Text = "Starting..."; status.TextSize = 13; status.TextWrapped = true
        status.TextColor3 = Color3.fromRGB(141, 162, 198); status.Parent = grp
        local barBg = Instance.new("Frame")
        barBg.AnchorPoint = Vector2.new(0.5, 0); barBg.Position = UDim2.new(0.5, 0, 0, 200); barBg.Size = UDim2.fromOffset(300, 4)
        barBg.BackgroundColor3 = Color3.fromRGB(23, 35, 56); barBg.BorderSizePixel = 0; barBg.Parent = grp
        local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(1, 0); bc.Parent = barBg
        local bar = Instance.new("Frame")
        bar.Size = UDim2.fromScale(0, 1); bar.BackgroundColor3 = Color3.fromRGB(79, 209, 255); bar.BorderSizePixel = 0; bar.Parent = barBg
        local bc2 = Instance.new("UICorner"); bc2.CornerRadius = UDim.new(1, 0); bc2.Parent = bar
        local grad = Instance.new("UIGradient"); grad.Color = ColorSequence.new(Color3.fromRGB(79, 209, 255), Color3.fromRGB(124, 92, 255)); grad.Parent = bar
        TweenService:Create(grp, TweenInfo.new(0.25), { GroupTransparency = 0 }):Play()
        local api = {}
        function api.step(text, frac)
            status.Text = text .. "..."
            TweenService:Create(bar, TweenInfo.new(0.2), { Size = UDim2.fromScale(math.clamp(frac, 0, 1), 1) }):Play()
        end
        function api.finish(text, hold)
            status.Text = text
            TweenService:Create(bar, TweenInfo.new(0.2), { Size = UDim2.fromScale(1, 1) }):Play()
            task.wait(hold)
            TweenService:Create(grp, TweenInfo.new(0.25), { GroupTransparency = 1 }):Play()
            task.wait(0.28)
            gui:Destroy()
        end
        function api.abort() pcall(function() gui:Destroy() end) end
        return api
    end)
    return ok and api or nil
end

do
    local splash = (not SKIP_SPLASH) and makeSplash() or nil
    local okDet, res = pcall(runDetection, function(t, f)
        if splash then pcall(splash.step, t, f) end
        task.wait(0.12)
    end)
    if okDet then Detect = res else
        Detect = { name = "Unknown game", genre = "Generic", source = "failed", sig = { rig = "Unknown", teams = 0, npcs = 0, players = 0 }, summary = "Detection failed: " .. tostring(res), placeId = game.PlaceId, gameId = game.GameId }
    end
    if splash then
        pcall(splash.finish, "Detected: " .. (Detect.label or Detect.name) .. "  -  " .. Detect.genre, 1.0)
        pcall(splash.abort)
    end
end
Boot = { matchProfile = matchProfile, classify = classify, b64decode = b64decode, LOGO_B64 = LOGO_B64 }
end

-- ------------------------------------------------------------
-- Config (UI theme) and hub. Hub is created FIRST so that every
-- function below can safely reference it (the old script referenced
-- Hub before it existed, which silently broke the ESP labels).
-- ------------------------------------------------------------
local Config = {
    Animation = "Pop", Blur = false, Brand = true, ButtonShape = "Square",
    ClickSound = "None", Corner = 12, Font = "Gotham",
    Fx = { Amount = 24, Animated = true, Color1 = "#4fd1ff", Color2 = "#7c5cff", Particles = false, Speed = 60 },
    Glow = true, Gradient = true, Icon = LOGO_ASSET or "",
    IconData = {
        bell = { 16898612819, 820, 257 }, home = { 16898613509, 820, 147 },
        minus = { 16898613613, 771, 196 }, ["move-diagonal-2"] = { 16898613613, 967, 49 },
        search = { 16898613699, 918, 857 }, settings = { 16898613777, 771, 257 },
        x = { 16898613869, 869, 906 },
    },
    IconGlow = true, IconLetter = "P", IconMode = LOGO_ASSET and "Image" or "Letter", IconName = "crown",
    Intro = false, IntroText = "PrimeX", Language = "en", LoadNotify = true, LoadText = "PrimeX v4 loaded",
    MobileButton = true, NotifyPosition = "BottomRight", Rainbow = false, SaveSettings = true,
    SearchBar = true, SettingsTab = true, SettingsTabName = "",
    Size = { X = 660, Y = 470 },
    SoundId = "", SoundVolume = 50, Special = "",
    Subtitle = "universal hub  |  " .. (Detect.label or Detect.name),
    TabIcons = { Main = "home" },
    TabStyle = "Sidebar",
    Theme = {
        Accent = "#4fd1ff", Accent2 = "#7c5cff", Background = "#090e19",
        Stroke = "#22335a", SubText = "#8da2c6", Surface = "#101828",
        Surface2 = "#172338", Text = "#f3f7ff",
    },
    Title = "PRIMEX", ToggleKey = "RightShift", Transparency = 0, Watermark = false,
}

local Hub = Library.new(Config)

-- ------------------------------------------------------------
-- Janitor: everything that must die with the hub goes through here
-- ------------------------------------------------------------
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
            local t = typeof(x)
            if t == "function" then x()
            elseif t == "RBXScriptConnection" then x:Disconnect()
            elseif t == "Instance" then x:Destroy()
            elseif t == "thread" then task.cancel(x)
            else
                if x.Remove then x:Remove() elseif x.Destroy then x:Destroy() end
            end
        end)
    end
end

-- ------------------------------------------------------------
-- Settings. D = defaults (single source of truth, also used by the UI
-- elements), S = live values.
-- ------------------------------------------------------------
local D = {
    -- aim assist
    aimbot = false, aimMode = "CFrame", aimPart = "Head", aimFOV = 140, aimSmooth = 8, aimRange = 900,
    aimSmoothMode = "Adaptive", aimTrack = 0.85, autoCal = true, rcs = false, rcsStrength = 60, aimFilter = 25, aimMaxSpeed = 0, aimDeadzone = 0.15, aimHuman = 0, targetNPCs = false,
    aimActivation = "Hold RMB", aimPriority = "Closest to crosshair", stickyTarget = true,
    aimSens = 1.0, showFOV = true,
    prediction = false, predLatency = 0.05, projSpeed = 0,
    teamCheck = true, wallCheck = false, ignoreFF = true,
    -- silent aim / shoot-through-walls
    silentAim = false, silentPart = "Head", silentFOV = 160, silentHitChance = 100, stw = false,
    silentRay = true, silentMouse = true, silentCam = true, silentVisible = false,
    -- trigger
    triggerbot = false, triggerMode = "Crosshair", triggerDist = 350, triggerDelay = 0.09, triggerHold = false,
    -- movement
    fly = false, flySpeed = 50, speedHack = false, speedValue = 32, jumpHack = false, jumpValue = 70,
    noclip = false, infJump = false, tpType = "Instant",
    bhop = false, clickTP = false, hitbox = false, hitboxSize = 6, hitboxPart = "HumanoidRootPart",
    -- character
    invulnerable = false, invisible = false, ghost = false, antiRagdoll = false, antiAfk = false, autoReconnect = false,
    -- visuals
    fullbright = false, noFog = false, perfBoost = false, fovChanger = false, fovValue = 90, unlockZoom = false,
    espBox = false, espBoxStyle = "Full", espName = false, espDist = false, espHealth = false,
    espTracer = false, espTracerOrigin = "Bottom", espSkeleton = false, espHeadDot = false,
    espChams = false, espTeamColor = false, espVisCheck = false, espHideTeam = false,
    espMaxDist = 2000, espHideUnderMenu = true,
    espRadar = false, radarSize = 120, radarRange = 150,
    espOffscreen = false, crosshair = false, statsHud = false, espTool = false, espBoxFill = false,
    timeChanger = false, timeValue = 14, joinNotify = false,
}
local S = {}
for k, v in pairs(D) do S[k] = v end
S.alive = true
S.skipHook = false
S.aimKey = "None"
S.calX, S.calY = nil, nil -- radians per mouse unit, set by "Calibrate Mouse"
S.fps, S.ping = 60, 0

local Inp = { lmb = false, focused = true, mdy = 0 }
local Cache = { silentPart = nil, aimPart = nil, enemyChars = {}, enemyCharsAt = 0, hitRoll = true }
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

-- ------------------------------------------------------------
-- Generic helpers
-- ------------------------------------------------------------
local HEALTH_NAMES = { "Health", "health", "HP", "hp" }
-- Universal health: Humanoid first, then attributes / NumberValues on the character.
-- Unknown health systems count as alive (100/100) so custom-character games still get targeted.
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
    return char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart or char:FindFirstChild("UpperTorso")
        or char:FindFirstChild("Torso") or char:FindFirstChild("Head")
end

-- returns char, humanoid-like (Health / MaxHealth, maybe a stand-in table), root
local function getRig(plr)
    local char = plr.Character
    if not char or not char.Parent then return nil end
    local root = bestRoot(char)
    if not root then return nil end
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
    local c = LocalPlayer.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function localRoot()
    local c = LocalPlayer.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function insideWindow(x, y)
    if not Hub or not Hub.Main or not Hub.Visible or not Hub.Main.Visible then return false end
    local ap, as = Hub.Main.AbsolutePosition, Hub.Main.AbsoluteSize
    return x >= ap.X and x <= ap.X + as.X and y >= ap.Y and y <= ap.Y + as.Y
end

-- true when game input should be accepted from this script (focused window, not typing, not clicking the menu)
local function canAct()
    if not Inp.focused then return false end
    if UIS:GetFocusedTextBox() then return false end
    local m = UIS:GetMouseLocation()
    if insideWindow(m.X, m.Y) then return false end
    return true
end

local function project(world)
    local v = Camera:WorldToViewportPoint(world)
    if v.Z <= 0 then return nil end
    return Vector2.new(v.X, v.Y), v.Z
end

local function aimCenter()
    local vs = Camera.ViewportSize
    if UIS.MouseBehavior == Enum.MouseBehavior.LockCenter then
        return Vector2.new(vs.X * 0.5, vs.Y * 0.5)
    end
    return UIS:GetMouseLocation()
end

-- ------------------------------------------------------------
-- Entities: players, optionally plus NPC humanoids (PvE games).
-- NPCs are wrapped in player-shaped proxies so every feature treats them alike.
-- ------------------------------------------------------------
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
        if m and m:IsA("Model") and m ~= LocalPlayer.Character and not npcSet[m] then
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
        if p ~= LocalPlayer then list[#list + 1] = p end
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

-- ------------------------------------------------------------
-- Teams (free-for-all aware)
-- ------------------------------------------------------------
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
    local my, other = getTeamKey(LocalPlayer), getTeamKey(plr)
    return my ~= nil and my == other
end

-- ------------------------------------------------------------
-- Targeting
-- ------------------------------------------------------------
local function getPart(char, name)
    local part
    if name == "Torso" then
        part = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char:FindFirstChild("LowerTorso")
    else
        part = char:FindFirstChild(name)
    end
    return part or char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
end

local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude
losParams.IgnoreWater = true
local losCache = setmetatable({}, { __mode = "k" })

-- line of sight from the camera to a character part; transparent / non-collidable parts do not block
local function isVisible(part)
    local now = os.clock()
    local c = losCache[part]
    if c and now - c.t < 0.06 then return c.v end
    local origin = Camera.CFrame.Position
    local ignore = { part.Parent }
    if LocalPlayer.Character then ignore[2] = LocalPlayer.Character end
    S.skipHook = true
    local ok, result = pcall(function()
        losParams.FilterDescendantsInstances = ignore
        for _ = 1, 4 do
            local hit = Workspace:Raycast(origin, part.Position - origin, losParams)
            if not hit then return true end
            local inst = hit.Instance
            if inst.CanCollide == false or inst.Transparency >= 0.9 then
                ignore[#ignore + 1] = inst
                losParams.FilterDescendantsInstances = ignore
            else
                return false
            end
        end
        return false
    end)
    S.skipHook = false
    result = ok and result or false
    if not c then c = {}; losCache[part] = c end
    c.t, c.v = now, result
    return result
end

local NEAREST_SET = { "Head", "Torso", "HumanoidRootPart" }
-- "Auto" = head when visible else torso, "Nearest" = body part closest to the aim center
local function resolvePart(char, name, center)
    if name == "Auto" then
        local head = char:FindFirstChild("Head")
        if head and isVisible(head) then return head end
        return getPart(char, "Torso")
    elseif name == "Nearest" then
        local bestP, bestD
        for _, n in ipairs(NEAREST_SET) do
            local p = getPart(char, n)
            if p then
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
    if vel.Magnitude > 400 then vel = Vector3.zero end -- teleport / bad data
    local t = S.predLatency
    if S.projSpeed > 0 then t += dist / S.projSpeed end
    return part.Position + vel * t
end

local function candidate(plr, partName, fov, maxDist, center, camPos, needLOS)
    if plr == LocalPlayer then return nil end
    if S.teamCheck and isTeammate(plr) then return nil end
    local char, hum = getRig(plr)
    if not char then return nil end
    if S.ignoreFF and char:FindFirstChildOfClass("ForceField") then return nil end
    local part = resolvePart(char, partName, center)
    if not part then return nil end
    local dist = (part.Position - camPos).Magnitude
    if dist > maxDist then return nil end
    local sp = project(predict(part, dist))
    if not sp then return nil end
    local sd = (sp - center).Magnitude
    if sd > fov then return nil end
    if needLOS and not isVisible(part) then return nil end
    return part, sd, dist, hum
end

local function pickTarget(partName, fov, maxDist, needLOS, stickyKey)
    local center, camPos = aimCenter(), Camera.CFrame.Position
    if stickyKey and S.stickyTarget then
        local sp = Sticky[stickyKey]
        if sp and sp.Parent == Players then
            local part = candidate(sp, partName, fov * 1.3, maxDist, center, camPos, needLOS)
            if part then return part, sp end
        end
        Sticky[stickyKey] = nil
    end
    local best, bestPlr, bestScore
    for _, plr in ipairs(entities()) do
        local part, sd, dist, hum = candidate(plr, partName, fov, maxDist, center, camPos, needLOS)
        if part then
            local score = sd
            if S.aimPriority == "Closest by distance" then score = dist
            elseif S.aimPriority == "Lowest health" then score = hum.Health end
            if not bestScore or score < bestScore then best, bestPlr, bestScore = part, plr, score end
        end
    end
    if stickyKey and bestPlr then Sticky[stickyKey] = bestPlr end
    return best, bestPlr
end

-- ------------------------------------------------------------
-- Input tracking
-- ------------------------------------------------------------
local clickTeleport -- defined further down
local releaseHold   -- defined with the triggerbot
Janitor:Add(UIS.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        Inp.lmb = true
        Cache.hitRoll = S.silentHitChance >= 100 or math.random(100) <= S.silentHitChance
        if S.clickTP and UIS:IsKeyDown(Enum.KeyCode.LeftControl) then pcall(clickTeleport) end
    end
end))
Janitor:Add(UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then Inp.lmb = false end
end))
Janitor:Add(UIS.WindowFocused:Connect(function() Inp.focused = true end))
Janitor:Add(UIS.WindowFocusReleased:Connect(function()
    Inp.focused = false
    Inp.lmb = false
    if releaseHold then releaseHold() end
end))
Janitor:Add(UIS.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement then
        Inp.mdy += input.Delta.Y
    end
end))
Janitor:Add(Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    if Workspace.CurrentCamera then Camera = Workspace.CurrentCamera end
end))

local aimKeyCode = nil
local function setAimKey(name)
    S.aimKey = name
    aimKeyCode = nil
    if name and name ~= "None" then
        local ok, kc = pcall(function() return Enum.KeyCode[name] end)
        if ok then aimKeyCode = kc end
    end
end

local function aimActive()
    local m = S.aimActivation
    if m == "Always" then return true end
    if not canAct() then return false end
    if m == "Hold RMB" then return UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) end
    if m == "Hold LMB" then return UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) end
    if m == "Hold Key" then return aimKeyCode ~= nil and UIS:IsKeyDown(aimKeyCode) end
    return false
end

-- ------------------------------------------------------------
-- Hooks for silent aim. Installed lazily (only when a feature that needs them is switched on).
-- ONE hook per executor session: every script run just swaps the handler, so re-running never
-- stacks hooks and destroying the hub leaves a pure pass-through.
-- ------------------------------------------------------------
local HOOK_CAPABLE, ensureHooks, Hooks = nil, nil, {}
do
local Bridge = rawget(GENV, "__PrimeXBridge")
if type(Bridge) ~= "table" then
    Bridge = { installed = false, orig = nil, handler = nil }
    rawset(GENV, "__PrimeXBridge", Bridge)
end
HOOK_CAPABLE = getnamecallmethod ~= nil and (hookmetamethod ~= nil or (getrawmetatable ~= nil and setreadonly ~= nil))
local mouseObj = nil
pcall(function() mouseObj = LocalPlayer:GetMouse() end)

local function callOrig(method, self, ...)
    -- namecalls made while handling can clobber the stored method name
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
        if ok and old then
            Bridge.orig, Bridge.installed = old, true
            return true
        end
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
    if ok and old then
        Bridge.idxOrig, Bridge.idxInstalled = old, true
        return true
    end
    return false
end

local function aimPointFor(part, from)
    return predict(part, (part.Position - from).Magnitude)
end

local function onNamecall(method, self, ...)
    if not S.alive or S.skipHook then return callOrig(method, self, ...) end

    -- games that build their shot ray from the camera
    if (method == "ViewportPointToRay" or method == "ScreenPointToRay") and self == Camera
        and S.silentAim and S.silentCam and Inp.lmb and Cache.hitRoll and Cache.silentPart
        and not (checkcaller and checkcaller()) then
        local ray = callOrig(method, self, ...)
        local part = Cache.silentPart
        if typeof(ray) == "Ray" and part.Parent then
            local to = aimPointFor(part, ray.Origin) - ray.Origin
            if to.Magnitude > 0.01 then return Ray.new(ray.Origin, to.Unit * ray.Direction.Magnitude) end
        end
        return ray
    end

    if self ~= Workspace or not Inp.lmb or not (S.silentAim or S.stw) then
        return callOrig(method, self, ...)
    end
    local isRay = method == "Raycast"
    local isLegacy = method == "FindPartOnRay" or method == "FindPartOnRayWithIgnoreList" or method == "FindPartOnRayWithWhitelist"
    if not (isRay or isLegacy) then return callOrig(method, self, ...) end
    if checkcaller and checkcaller() then return callOrig(method, self, ...) end

    local args = table.pack(...)
    local changed = false

    local part = Cache.silentPart
    if S.silentAim and S.silentRay and part and part.Parent and Cache.hitRoll then
        if isRay then
            local o, d = args[1], args[2]
            if typeof(o) == "Vector3" and typeof(d) == "Vector3" then
                local to = aimPointFor(part, o) - o
                if to.Magnitude > 0.01 then
                    args[2] = to.Unit * math.max(d.Magnitude, to.Magnitude + 2)
                    changed = true
                end
            end
        else
            local ray = args[1]
            if typeof(ray) == "Ray" then
                local to = aimPointFor(part, ray.Origin) - ray.Origin
                if to.Magnitude > 0.01 then
                    args[1] = Ray.new(ray.Origin, to.Unit * math.max(ray.Direction.Magnitude, to.Magnitude + 2))
                    changed = true
                end
            end
        end
    end

    -- Heuristic: only rewrite rays that start near the camera (weapon rays), not every raycast the game makes.
    if S.stw and isRay and typeof(args[1]) == "Vector3" and #Cache.enemyChars > 0
        and (args[1] - Camera.CFrame.Position).Magnitude <= 15 then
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

-- games that read Mouse.Hit / Mouse.Target / Mouse.UnitRay when you click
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

local hookOk = false
function ensureHooks()
    local ok = installBridge()
    if ok then
        Bridge.handler = onNamecall
        hookOk = true
        if S.silentMouse and installIndexBridge() then Bridge.idxHandler = onIndex end
    end
    return ok
end
Janitor:Add(function()
    if Bridge.handler == onNamecall then Bridge.handler = nil end
    if Bridge.idxHandler == onIndex then Bridge.idxHandler = nil end
end)
Hooks.Bridge, Hooks.onNamecall, Hooks.onIndex = Bridge, onNamecall, onIndex
end

-- ------------------------------------------------------------
-- Clicking
-- ------------------------------------------------------------
local lastShot = -1e9
local function fire()
    if mouse1click then
        if pcall(mouse1click) then return end
    end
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

-- ------------------------------------------------------------
-- Aim assist
-- ------------------------------------------------------------
local aim = { vel = Vector2.zero, filt = nil, lastPart = nil, residual = Vector2.zero, ffYaw = 0, ffPitch = 0, prevYaw = nil, prevPitch = nil }

local function wrapPi(a) return (a + math.pi) % (2 * math.pi) - math.pi end
local function anglesOf(v) return math.atan2(v.X, v.Z), math.asin(math.clamp(v.Y, -1, 1)) end

-- returns the yaw / pitch step (radians) to apply this frame for the current smoothing style
local function smoothStep(eYaw, ePitch, dt, errMag)
    local rate = 40 / math.max(S.aimSmooth, 1) -- 1/s: Smoothness 1 is ~25 ms, 50 is ~1.2 s
    local mode = S.aimSmoothMode
    if mode == "Spring" then
        local h = dt / 2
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
        local step = math.min(mag, math.rad(20 + 900 / math.max(S.aimSmooth, 1)) * dt)
        return eYaw / mag * step, ePitch / mag * step
    elseif mode == "Adaptive" then
        -- full speed far from the target, gentle approach near it (no micro-jitter, no snap)
        local k = 0.4 + 0.6 * math.clamp(errMag / math.rad(12), 0, 1)
        local a = 1 - math.exp(-rate * k * dt)
        return eYaw * a, ePitch * a
    end
    local a = 1 - math.exp(-rate * dt)
    return eYaw * a, ePitch * a
end

-- pure helper: low-pass estimate of how fast the line of sight to the target rotates (rad/s)
local function updateTargetVelocity(tYaw, tPitch, dt, sameTarget)
    if sameTarget and aim.prevYaw then
        local vy = wrapPi(tYaw - aim.prevYaw) / dt
        local vp = (tPitch - aim.prevPitch) / dt
        local lim = math.rad(720)
        vy, vp = math.clamp(vy, -lim, lim), math.clamp(vp, -lim, lim)
        local a = 1 - math.exp(-dt * 10)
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
        eYaw += math.noise(t * 1.7, 0.31) * math.rad(1.2) * n
        ePitch += math.noise(t * 1.3, 7.13) * math.rad(1.0) * n
    end
    local errMag = math.sqrt(eYaw * eYaw + ePitch * ePitch)
    local sy, sp = 0, 0
    if errMag < math.rad(S.aimDeadzone) then
        aim.vel = Vector2.zero
    else
        sy, sp = smoothStep(eYaw, ePitch, dt, errMag)
    end
    -- feed-forward: keep up with a strafing target instead of trailing behind it
    sy += aim.ffYaw * dt * S.aimTrack
    sp += aim.ffPitch * dt * S.aimTrack
    if S.aimMaxSpeed > 0 then
        local cap = math.rad(S.aimMaxSpeed) * dt
        local m = math.sqrt(sy * sy + sp * sp)
        if m > cap then sy, sp = sy / m * cap, sp / m * cap end
    end

    local locked = UIS.MouseBehavior == Enum.MouseBehavior.LockCenter
    if S.aimMode == "Mouse" and mouseMoveRel then
        local ux, uy
        if locked and S.calX and S.calY then
            -- calibrated: radians per mouse unit measured on this game / sensitivity
            ux, uy = sy / S.calX, sp / S.calY
        else
            -- uncalibrated: move the cursor / camera by the same fraction of the on-screen error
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
        local pitch = math.clamp(cPitch + sp, -1.5, 1.5)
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
local calibrateMouse -- defined below

local function maybeAutoCalibrate(now)
    if cal.busy or not S.autoCal or S.aimMode ~= "Mouse" or S.calX or not mouseMoveRel then return end
    if UIS.MouseBehavior ~= Enum.MouseBehavior.LockCenter then return end
    if cal.tries >= 3 or now - cal.lastTry < 5 then return end
    cal.busy, cal.tries, cal.lastTry = true, cal.tries + 1, now
    task.spawn(function()
        local ok, msg = calibrateMouse()
        cal.busy = false
        if S.alive then Hub:Notify(ok and "Mouse calibrated" or "Mouse calibration", msg, 3) end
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
    local same = aim.lastPart == part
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

-- measures radians-per-mouse-unit so Mouse mode needs no guessing. Needs a locked mouse.
calibrateMouse = function()
    if not mouseMoveRel then return false, "No relative mouse API in this executor" end
    if UIS.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
        return false, "Lock the mouse first (first person, shift-lock, or hold RMB) and press again"
    end
    local y0, p0 = anglesOf(Camera.CFrame.LookVector)
    pcall(mouseMoveRel, 80, 80)
    task.wait(0.25)
    local y1, p1 = anglesOf(Camera.CFrame.LookVector)
    pcall(mouseMoveRel, -80, -80)
    local cx, cy = wrapPi(y1 - y0) / 80, (p1 - p0) / 80
    if math.abs(cx) < 1e-5 or math.abs(cy) < 1e-5 then
        return false, "The camera did not respond to mouse movement"
    end
    S.calX, S.calY = cx, cy
    return true, string.format("Calibrated: %.5f / %.5f rad per unit", cx, cy)
end

local function updateTargets(now)
    if S.silentAim and Inp.lmb then
        Cache.silentPart = pickTarget(S.silentPart, S.silentFOV, S.aimRange, S.silentVisible, "silent")
    else
        Cache.silentPart = nil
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

local trigParams = RaycastParams.new()
trigParams.FilterType = Enum.RaycastFilterType.Exclude
trigParams.IgnoreWater = true

local function triggerHasTarget()
    if S.triggerMode == "FOV" then
        return pickTarget(S.aimPart, S.aimFOV, S.triggerDist, S.wallCheck, nil) ~= nil
    end
    local c = aimCenter()
    local ray = Camera:ViewportPointToRay(c.X, c.Y)
    trigParams.FilterDescendantsInstances = { LocalPlayer.Character or Workspace }
    S.skipHook = true
    local ok, hit = pcall(function()
        return Workspace:Raycast(ray.Origin, ray.Direction * S.triggerDist, trigParams)
    end)
    S.skipHook = false
    if not ok or not hit then return false end
    local model = hit.Instance:FindFirstAncestorOfClass("Model")
    local plr = model and (Players:GetPlayerFromCharacter(model) or npcSet[model])
    if not plr or plr == LocalPlayer then return false end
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
Janitor:Add(function() releaseHold() end)

local function triggerStep(now)
    if not S.triggerbot or not canAct() then
        releaseHold()
        return
    end
    local has = triggerHasTarget()
    if S.triggerHold and mouse1press and mouse1release then
        -- auto weapons: keep the button down while a target is under the crosshair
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

-- recoil compensation (experimental): cancels upward camera drift while firing when you are not moving the mouse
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
        if d > 1e-4 and d < 0.06 and math.abs(Inp.mdy) < 0.5 and rcs.total < 0.35 then
            local fix = d * S.rcsStrength / 100
            rcs.total += fix
            pitch -= fix
            local cp = math.cos(pitch)
            Camera.CFrame = CFrame.lookAt(cam.Position, cam.Position + Vector3.new(math.sin(yaw) * cp, math.sin(pitch), math.cos(yaw) * cp))
        end
    end
    rcs.pitch = pitch
end

-- ------------------------------------------------------------
-- Character item cache (parts + decals of the local character)
-- ------------------------------------------------------------
local rebuildCharItems, restoreKeys, INVIS_KEYS, NOCLIP_KEYS, visualStep, collisionStep
do
local charItems = {}
local charConn = nil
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

-- originals are stored the first time a property is changed and restored later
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
                if o[k] ~= nil then
                    pcall(function() item[k] = o[k] end)
                    o[k] = nil
                end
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
    local want = S.invisible or S.ghost
    if want then
        applied.invis = true
        for _, item in ipairs(charItems) do
            if item.Parent then
                mod(item, item:IsA("BasePart") and INVIS_PART or INVIS_DECAL)
            end
        end
    elseif applied.invis then
        applied.invis = false
        restoreKeys(INVIS_KEYS)
    end
end

function collisionStep()
    local want = S.noclip or S.ghost
    if want then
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

-- ------------------------------------------------------------
-- Movement
-- ------------------------------------------------------------
local origWS = setmetatable({}, { __mode = "k" })
local origJump = setmetatable({}, { __mode = "k" })

local function speedStep()
    local hum = localHumanoid()
    if not hum then return end
    if S.speedHack then
        if origWS[hum] == nil then origWS[hum] = hum.WalkSpeed end
        if hum.WalkSpeed ~= S.speedValue then hum.WalkSpeed = S.speedValue end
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
    if flat.Magnitude > 1e-3 then
        fly.bg.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
    end
end

Janitor:Add(UIS.JumpRequest:Connect(function()
    if not S.infJump or not S.alive then return end
    local hum = localHumanoid()
    if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
end))

-- ------------------------------------------------------------
-- Character (client side only; the server may ignore all of it)
-- ------------------------------------------------------------
local invulnFF = nil
local function invulnStep()
    if S.invulnerable or S.ghost then
        local c = LocalPlayer.Character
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

-- ------------------------------------------------------------
-- Hitbox expander (client side: only helps in games where hit detection runs on your client)
-- ------------------------------------------------------------
local hbOrig = {}
local function restoreHitboxes(onlyUnseen)
    for part, o in pairs(hbOrig) do
        if not onlyUnseen or not onlyUnseen[part] then
            if part.Parent then
                pcall(function()
                    part.Size, part.Transparency, part.CanCollide, part.Massless = o[1], o[2], o[3], o[4]
                end)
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
                part.Transparency = 0.7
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
    local m = UIS:GetMouseLocation()
    local ray = Camera:ViewportPointToRay(m.X, m.Y)
    clickParams.FilterDescendantsInstances = { LocalPlayer.Character or Workspace }
    S.skipHook = true
    local ok, hit = pcall(function() return Workspace:Raycast(ray.Origin, ray.Direction * 2000, clickParams) end)
    S.skipHook = false
    if ok and hit then
        r.CFrame = CFrame.new(hit.Position + Vector3.new(0, 3, 0))
        r.AssemblyLinearVelocity = Vector3.zero
    end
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

-- ------------------------------------------------------------
-- World: lighting, camera, performance
-- ------------------------------------------------------------
local lightingStep, cameraStep, setUnlockZoom, perfToggle
do
local lightGroups = {}
local function lightGroup(name, active, capture, apply, restore)
    local g = lightGroups[name]
    if active then
        if not g then
            g = { state = capture(), restore = restore }
            lightGroups[name] = g
        end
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
        function(s)
            Lighting.Brightness = s[1]
            Lighting.Ambient, Lighting.OutdoorAmbient = s[2], s[3]
        end)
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
            for a, v in pairs(s.atm) do
                if a.Parent then a.Density, a.Haze = v[1], v[2] end
            end
        end)
end
Janitor:Add(function()
    for name, g in pairs(lightGroups) do
        pcall(g.restore, g.state)
        lightGroups[name] = nil
    end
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
Janitor:Add(function()
    if camState.fov ~= nil and Camera then Camera.FieldOfView = camState.fov end
end)

local zoomState = { max = nil }
function setUnlockZoom(on)
    if on then
        if zoomState.max == nil then zoomState.max = LocalPlayer.CameraMaxZoomDistance end
        LocalPlayer.CameraMaxZoomDistance = 1e4
    elseif zoomState.max ~= nil then
        LocalPlayer.CameraMaxZoomDistance = zoomState.max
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
            terrain.WaterWaveSize = 0; terrain.WaterWaveSpeed = 0; terrain.WaterReflectance = 0
        end
        pcall(function()
            if not perf.quality then perf.quality = settings().Rendering.QualityLevel end
            settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
        end)
        if perf.conn then perf.conn:Disconnect() end
        perf.conn = Workspace.DescendantAdded:Connect(function(d)
            task.defer(function() pcall(perfApply, d) end)
        end)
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
        for e in pairs(perf.fx) do
            if e.Parent then e.Enabled = true end
            perf.fx[e] = nil
        end
        if terrain and perf.water then
            terrain.WaterWaveSize = perf.water[1]
            terrain.WaterWaveSpeed = perf.water[2]
            terrain.WaterReflectance = perf.water[3]
            perf.water = nil
        end
        if perf.quality then
            pcall(function() settings().Rendering.QualityLevel = perf.quality end)
            perf.quality = nil
        end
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

-- ------------------------------------------------------------
-- Drawing helpers
-- ------------------------------------------------------------
local drawings = {} -- every live Drawing object, so cleanup can remove all of them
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

-- per-entry pool: obj.d[key] = drawing (false = creation failed), obj.t[key] = used this frame
local function newObj() return { d = {}, t = {} } end
local function use(obj, key, class, props)
    local d = obj.d[key]
    if d == nil then
        d = newDraw(class, props) or false
        obj.d[key] = d
    end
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
        if d then
            drawings[d] = nil
            pcall(function() d:Remove() end)
        end
        obj.d[key] = nil
    end
end

-- ------------------------------------------------------------
-- ESP
-- ------------------------------------------------------------
local espStep, hideChams, espColor, COL_BLACK, COL_WHITE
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
local COL_ENEMY = Color3.fromRGB(255, 70, 70)
local COL_VISIBLE = Color3.fromRGB(90, 255, 120)
COL_BLACK = Color3.new(0, 0, 0)
COL_WHITE = Color3.new(1, 1, 1)
local GLOW_MAX = 30

local espObjs = {}   -- [Player] = drawing pool
local guiObjs = {}   -- [Player] = { label, line }  (fallback when Drawing is missing)
local chams = {}     -- [Player] = Highlight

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
    if S.joinNotify and S.alive then Hub:Notify("Player joined", p.DisplayName .. " (@" .. p.Name .. ")", 3) end
end))
Janitor:Add(Players.PlayerRemoving:Connect(function(p)
    if S.joinNotify and S.alive then Hub:Notify("Player left", p.DisplayName .. " (@" .. p.Name .. ")", 3) end
end))
Janitor:Add(function()
    for plr in pairs(espObjs) do freePlayer(plr) end
    for plr in pairs(guiObjs) do freePlayer(plr) end
    for plr in pairs(chams) do freePlayer(plr) end
end)

function espColor(plr, char)
    if S.espVisCheck then
        local head = char:FindFirstChild("Head")
        if head and isVisible(head) then return COL_VISIBLE end
    end
    if S.espTeamColor and plr.Team then return plr.TeamColor.Color end
    return COL_ENEMY
end

-- screen-space box from a world-aligned 3D box around the root part; nil when any corner is behind the camera
local function screenBoxSimple(root, head)
    local top = head and (head.Position + Vector3.new(0, head.Size.Y * 0.5 + 0.1, 0)) or (root.Position + Vector3.new(0, 3, 0))
    local bot = root.Position - Vector3.new(0, 3, 0)
    local vt, vb = Camera:WorldToViewportPoint(top), Camera:WorldToViewportPoint(bot)
    if vt.Z <= 0 or vb.Z <= 0 then return nil end
    local h = math.abs(vb.Y - vt.Y)
    local w = h * 0.5
    return vt.X - w * 0.5, math.min(vt.Y, vb.Y), w, h
end

local function screenBox(root, head)
    local p = root.Position
    local top = 3
    if head then top = math.max(2.5, (head.Position.Y - p.Y) + head.Size.Y * 0.5 + 0.1) end
    local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
    for _, sx in ipairs({ -2, 2 }) do
        for _, sy in ipairs({ top, -3 }) do
            for _, sz in ipairs({ -2, 2 }) do
                local v = Camera:WorldToViewportPoint(p + Vector3.new(sx, sy, sz))
                if v.Z <= 0 then return screenBoxSimple(root, head) end
                if v.X < minX then minX = v.X end
                if v.X > maxX then maxX = v.X end
                if v.Y < minY then minY = v.Y end
                if v.Y > maxY then maxY = v.Y end
            end
        end
    end
    -- use a tighter width than the 4x4 footprint: ~55% of the projected width
    local cx = (minX + maxX) * 0.5
    local w = (maxX - minX) * 0.55
    return cx - w * 0.5, minY, w, maxY - minY
end

local function drawBox(o, x, y, w, h, col)
    if S.espBoxFill then
        local fill = use(o, "boxF", "Square", { Thickness = 1, Filled = true, Transparency = 0.12, ZIndex = 0 })
        if fill then fill.Color = col; fill.Position = Vector2.new(x, y); fill.Size = Vector2.new(w, h) end
    end
    local outline = use(o, "boxO", "Square", { Thickness = 3, Filled = false, Color = COL_BLACK, ZIndex = 1 })
    if S.espBoxStyle == "Corners" then
        if outline then outline.Visible = false end
        local len = math.min(w, h) * 0.3
        local corners = {
            { x, y, 1, 1 }, { x + w, y, -1, 1 }, { x, y + h, 1, -1 }, { x + w, y + h, -1, -1 },
        }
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
    local bg = use(o, "hpBg", "Square", { Thickness = 1, Filled = true, Color = Color3.fromRGB(20, 20, 20), Transparency = 0.7, ZIndex = 1 })
    local fg = use(o, "hp", "Square", { Thickness = 1, Filled = true, ZIndex = 2 })
    if bg then bg.Position = Vector2.new(x - 7, y - 1); bg.Size = Vector2.new(4, h + 2) end
    if fg then
        fg.Color = Color3.new(1 - pct, pct, 0.1)
        fg.Position = Vector2.new(x - 6, y + h * (1 - pct))
        fg.Size = Vector2.new(2, h * pct)
    end
end

local function drawSkeleton(o, char, hum, col)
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
            g.label = Instance.new("TextLabel")
            g.label.Size = UDim2.fromOffset(200, 16)
            g.label.AnchorPoint = Vector2.new(0.5, 1)
            g.label.BackgroundTransparency = 1
            g.label.TextColor3 = COL_WHITE
            g.label.TextStrokeTransparency = 0.5
            g.label.Font = Enum.Font.GothamBold
            g.label.TextSize = 12
            g.label.ZIndex = 0
            g.label.Parent = Hub.Gui
        end
        g.label.Text = text
        g.label.Position = UDim2.fromOffset(topX, topY)
        g.label.Visible = true
    elseif g.label then
        g.label.Visible = false
    end
    if S.espTracer then
        if not g.line then
            g.line = Instance.new("Frame")
            g.line.AnchorPoint = Vector2.new(0.5, 0.5)
            g.line.BackgroundColor3 = COL_WHITE
            g.line.BorderSizePixel = 0
            g.line.ZIndex = 0
            g.line.Parent = Hub.Gui
        end
        local vs = Camera.ViewportSize
        local origin = S.espTracerOrigin == "Center" and Vector2.new(vs.X / 2, vs.Y / 2)
            or S.espTracerOrigin == "Mouse" and aimCenter()
            or Vector2.new(vs.X / 2, vs.Y)
        local d = Vector2.new(bottomX, bottomY) - origin
        g.line.Size = UDim2.fromOffset(d.Magnitude, 1.5)
        g.line.Position = UDim2.fromOffset((origin.X + bottomX) / 2, (origin.Y + bottomY) / 2)
        g.line.Rotation = math.deg(math.atan2(d.Y, d.X))
        g.line.Visible = true
    elseif g.line then
        g.line.Visible = false
    end
end

function hideChams()
    for plr, h in pairs(chams) do
        h:Destroy()
        chams[plr] = nil
    end
end

function espStep()
    local anyText = S.espName or S.espDist
    local anyDraw = S.espBox or anyText or S.espHealth or S.espTracer or S.espSkeleton or S.espHeadDot or S.espTool
    local camPos = Camera.CFrame.Position
    local vs = Camera.ViewportSize
    local entries = {}

    for _, plr in ipairs(entities()) do
        do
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
                        local off = not sp or sp.X < 0 or sp.Y < 0 or sp.X > vs.X or sp.Y > vs.Y
                        if off then
                            local rel = Camera.CFrame:VectorToObjectSpace(root.Position - camPos)
                            local dir = Vector2.new(rel.X, -rel.Z)
                            if dir.Magnitude > 1e-4 then
                                dir = dir.Unit
                                local screenDir = Vector2.new(dir.X, -dir.Y)
                                local p = Vector2.new(vs.X * 0.5, vs.Y * 0.5) + screenDir * (math.min(vs.X, vs.Y) * 0.4)
                                local perp = Vector2.new(-screenDir.Y, screenDir.X)
                                local tri = use(o, "arrow", "Triangle", { Filled = true, Thickness = 1, ZIndex = 2 })
                                if tri then
                                    tri.Color = espColor(plr, char)
                                    tri.PointA = p + screenDir * 14
                                    tri.PointB = p - screenDir * 6 + perp * 8
                                    tri.PointC = p - screenDir * 6 - perp * 8
                                end
                            end
                        end
                    end
                    if anyDraw then
                        local head = char:FindFirstChild("Head")
                        local x, y, w, h = screenBox(root, head)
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
                                    if t then t.Text = string.format("[%d m]", math.floor(dist)); t.Color = COL_WHITE; t.Position = Vector2.new(x + w * 0.5, y + h + 2) end
                                end
                                if S.espTool then
                                    local tool = char:FindFirstChildOfClass("Tool")
                                    if tool then
                                        local t = use(o, "tool", "Text", { Size = 12, Center = true, Outline = true, OutlineColor = COL_BLACK, ZIndex = 3 })
                                        if t then
                                            t.Text = tool.Name
                                            t.Color = Color3.fromRGB(255, 214, 102)
                                            t.Position = Vector2.new(x + w * 0.5, y + h + (S.espDist and 15 or 2))
                                        end
                                    end
                                end
                                if S.espTracer then
                                    local ln = use(o, "tracer", "Line", { Thickness = 1, ZIndex = 1 })
                                    if ln then
                                        local origin = S.espTracerOrigin == "Center" and Vector2.new(vs.X * 0.5, vs.Y * 0.5)
                                            or S.espTracerOrigin == "Mouse" and aimCenter()
                                            or Vector2.new(vs.X * 0.5, vs.Y)
                                        ln.Color = col
                                        ln.From = origin
                                        ln.To = Vector2.new(x + w * 0.5, y + h)
                                    end
                                end
                                if S.espSkeleton then drawSkeleton(o, char, hum, col) end
                                if S.espHeadDot and head then
                                    local hv = Camera:WorldToViewportPoint(head.Position)
                                    if hv.Z > 0 then
                                        local c = use(o, "head", "Circle", { Thickness = 1, NumSides = 16, Filled = false, ZIndex = 2 })
                                        if c then c.Color = col; c.Position = Vector2.new(hv.X, hv.Y); c.Radius = math.max(2, h * 0.07) end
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
                if o then
                    for key, d in pairs(o.d) do if d and not o.t[key] and d.Visible then d.Visible = false end end
                end
                local g = guiObjs[plr]
                if g then guiFallback(plr, nil, 0, 0, 0, 0, false) end
            end
            if o then finish(o) end
        end
    end

    for plr in pairs(espObjs) do
        if plr.IsNPC and not npcSet[plr.Character] then freePlayer(plr) end
    end
    for plr in pairs(chams) do
        if plr.IsNPC and not npcSet[plr.Character] then freePlayer(plr) end
    end

    -- chams (Highlight): nearest GLOW_MAX players only (Roblox renders at most ~31 highlights)
    if S.espChams then
        table.sort(entries, function(a, b) return a.dist < b.dist end)
        local keep = {}
        for i = 1, math.min(#entries, GLOW_MAX) do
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
            h.FillColor = col
            h.OutlineColor = col
            h.Adornee = e.char
        end
        for plr, h in pairs(chams) do
            if not keep[plr] then h:Destroy(); chams[plr] = nil end
        end
    elseif next(chams) then
        hideChams()
    end
end
end

-- ------------------------------------------------------------
-- HUD: FOV circles + radar
-- ------------------------------------------------------------
local hud = newObj()
local radarDots = {} -- [Player] = pool

local function hudStep()
    local center = aimCenter()
    if S.showFOV and S.aimbot then
        local c = use(hud, "fovAim", "Circle", { NumSides = 64, Thickness = 1, Filled = false, Color = Color3.fromRGB(255, 255, 255), Transparency = 0.6 })
        if c then c.Position = center; c.Radius = S.aimFOV end
    end
    if S.showFOV and S.silentAim then
        local c = use(hud, "fovSilent", "Circle", { NumSides = 64, Thickness = 1, Filled = false, Color = Color3.fromRGB(255, 140, 60), Transparency = 0.6 })
        if c then c.Position = center; c.Radius = S.silentFOV end
    end

    if S.crosshair then
        local vs0 = Camera.ViewportSize
        local c0 = Vector2.new(vs0.X * 0.5, vs0.Y * 0.5)
        local gap, len = 4, 9
        local segs = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
        for i, sg in ipairs(segs) do
            local ln = use(hud, "xh" .. i, "Line", { Thickness = 1.5, Color = Color3.fromRGB(92, 200, 255), ZIndex = 4 })
            if ln then
                ln.From = c0 + Vector2.new(sg[1], sg[2]) * gap
                ln.To = c0 + Vector2.new(sg[1], sg[2]) * (gap + len)
            end
        end
    end
    if S.statsHud then
        local t = use(hud, "stats", "Text", { Size = 13, Outline = true, OutlineColor = COL_BLACK, Color = COL_WHITE, ZIndex = 4 })
        if t then
            t.Text = string.format("FPS %d  |  Ping %d ms", math.floor(S.fps + 0.5), math.floor(S.ping + 0.5))
            t.Position = Vector2.new(12, 10)
        end
    end

    if S.espRadar then
        local vs = Camera.ViewportSize
        local r = S.radarSize * 0.5
        local rc = Vector2.new(vs.X - r - 20, r + 20)
        local bg = use(hud, "radarBg", "Circle", { NumSides = 48, Filled = true, Color = Color3.fromRGB(10, 14, 24), Transparency = 0.5, ZIndex = 1 })
        local ring = use(hud, "radarRing", "Circle", { NumSides = 48, Filled = false, Thickness = 1.5, Color = Color3.fromRGB(92, 200, 255), ZIndex = 2 })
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
                do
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

-- ------------------------------------------------------------
-- Teleport
-- ------------------------------------------------------------
local tpTween = nil
local function findPlayer(query)
    if not query or query == "" then return nil end
    local lq = string.lower(query)
    local prefix, sub
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then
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
                if r.Parent then
                    r.Anchored = false
                    r.AssemblyLinearVelocity = Vector3.zero
                end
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
        tpTween:Cancel()
        tpTween = nil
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

local cycleIndex = 0
local function nextPlayer()
    local list = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and getRig(p) then list[#list + 1] = p end
    end
    if #list == 0 then return nil end
    table.sort(list, function(a, b) return a.Name < b.Name end)
    cycleIndex = cycleIndex % #list + 1
    return list[cycleIndex]
end

-- ------------------------------------------------------------
-- Misc services
-- ------------------------------------------------------------
local function rejoin()
    pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer) end)
    task.delay(6, function()
        if S.alive then
            pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end)
        end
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
    local HttpService = game:GetService("HttpService")
    local ok, data = pcall(HttpService.JSONDecode, HttpService, body)
    if not ok or type(data) ~= "table" or type(data.data) ~= "table" then return false, "Unexpected server list response" end
    local pool = {}
    for _, sv in ipairs(data.data) do
        if sv.id ~= game.JobId and sv.playing and sv.maxPlayers and sv.playing < sv.maxPlayers - 1 then
            pool[#pool + 1] = sv.id
        end
    end
    if #pool == 0 then return false, "No joinable server found" end
    local pick = pool[math.random(#pool)]
    local tok = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, pick, LocalPlayer) end)
    return tok, tok and "Joining another server..." or "Teleport failed"
end

local statsService = nil
pcall(function() statsService = game:GetService("Stats") end)
local lastPingAt = 0
local function updatePing(now)
    if now - lastPingAt < 0.5 then return end
    lastPingAt = now
    pcall(function()
        S.ping = statsService.Network.ServerStatsItem["Data Ping"]:GetValue()
    end)
end

Janitor:Add(LocalPlayer.Idled:Connect(function()
    if not S.antiAfk then return end
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
end))

task.spawn(function()
    pcall(function()
        local gui = CoreGui:WaitForChild("RobloxPromptGui", 15)
        local overlay = gui and gui:WaitForChild("promptOverlay", 15)
        if not overlay or not S.alive then return end
        Janitor:Add(overlay.ChildAdded:Connect(function(c)
            if c.Name == "ErrorPrompt" and S.autoReconnect and S.alive then
                task.wait(2)
                rejoin()
            end
        end))
    end)
end)
Janitor:Add(TeleportService.TeleportInitFailed:Connect(function()
    if S.autoReconnect and S.alive then
        task.wait(2)
        pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end)
    end
end))

-- ------------------------------------------------------------
-- Frame loops
-- ------------------------------------------------------------
local lastFrame = os.clock()
local function onFrame()
    local now = os.clock()
    local dt = now - lastFrame
    lastFrame = now
    if not S.alive then return end
    Camera = Workspace.CurrentCamera or Camera
    if not Camera then return end
    frameId += 1
    if dt > 0 then S.fps = S.fps + (1 / dt - S.fps) * math.min(1, dt * 2) end
    if S.statsHud then updatePing(now) end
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
    local dt = now - lastBeat
    lastBeat = now
    if not S.alive then return end
    guarded("speed", speedStep)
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
end
Janitor:Add(RunService.Heartbeat:Connect(onHeartbeat))
Janitor:Add(RunService.Stepped:Connect(function() if S.alive then guarded("collision", collisionStep) end end))

-- ============================================================
-- UI
-- ============================================================
local Elements = {}
local function add(e) table.insert(Elements, e) end
local function section(tab, name) add({ Type = "Section", Name = name, Tab = tab }) end
local function label(tab, text) add({ Type = "Label", Name = text, Tab = tab }) end
local function button(tab, name, desc, cb) add({ Type = "Button", Name = name, Tab = tab, Desc = desc, Callback = cb }) end
local function toggle(tab, name, key, desc, onFn, offFn)
    add({
        Type = "Toggle", Name = name, Tab = tab, Desc = desc, Default = D[key],
        On = function() S[key] = true; if onFn then onFn() end end,
        Off = function() S[key] = false; if offFn then offFn() end end,
    })
end
local function slider(tab, name, key, min, max, decimals, desc, after)
    add({
        Type = "Slider", Name = name, Tab = tab, Desc = desc, Min = min, Max = max, Decimals = decimals, Default = D[key],
        Callback = function(v) S[key] = v; if after then after(v) end end,
    })
end
local function dropdown(tab, name, key, options, desc, after)
    add({
        Type = "Dropdown", Name = name, Tab = tab, Desc = desc, Options = options, Default = D[key],
        Callback = function(v) S[key] = v; if after then after(v) end end,
    })
end
local function keybind(tab, name, key, desc, cb, onChange)
    add({ Type = "Keybind", Name = name, Tab = tab, Desc = desc, Key = key, Callback = cb, OnChange = onChange })
end

local function flip(name)
    Hub:Set(name, not Hub.Flags[name])
end

local function panic()
    local names = {}
    for n, v in pairs(Hub.Flags) do
        if v == true and Hub.Setters[n] then names[#names + 1] = n end
    end
    for _, n in ipairs(names) do pcall(Hub.Setters[n], false) end
    Hub:Notify("PrimeX", "All features switched off", 3)
end

-- ---- Main -------------------------------------------------------------
section("Main", "PrimeX v4 - universal")
section("Main", "Detected game")
label("Main", Detect.summary .. "\nPlaceId " .. tostring(game.PlaceId) .. "  |  GameId " .. tostring(game.GameId))
label("Main", "Presets are generic starting values, not measured on this game. RightShift hides / shows the menu.")
section("Main", "Environment")
label("Main", "Hooks (silent aim / shoot-through-walls): " .. (HOOK_CAPABLE and "AVAILABLE (installed only when you enable them)" or "UNAVAILABLE in this executor")
    .. "\nDrawing API (boxes, skeleton, radar, FOV circle): " .. (HAS_DRAWING and "AVAILABLE" or "MISSING - GUI fallback for name + tracer only")
    .. "\nRelative mouse movement (Mouse aim mode): " .. (mouseMoveRel and "AVAILABLE" or "MISSING - CFrame mode only")
    .. "\nclick API: " .. ((mouse1click or (mouse1press and mouse1release)) and "AVAILABLE" or "VirtualInputManager fallback"))
section("Main", "Quick actions")
button("Main", "Panic (all off)", "Turns every toggle off", panic)
button("Main", "Rejoin server", "Teleports back into this server, falls back to any server", rejoin)

-- ---- Combat -----------------------------------------------------------
D.preset = "Custom"; S.preset = "Custom"
local PRESETS = {
    ["Hitscan shooter"] = { ["Aim Mode"] = "CFrame", ["Aim FOV"] = 110, ["Aim Smoothness"] = 8, ["Smoothing Style"] = "Exponential", ["Aim Part"] = "Auto", ["Wall Check"] = true, ["Prediction"] = false, ["Projectile Speed"] = 0, ["Aim Activation"] = "Hold RMB", ["Silent FOV"] = 120, ["Trigger Mode"] = "Crosshair" },
    ["Projectile shooter"] = { ["Aim Mode"] = "CFrame", ["Aim FOV"] = 140, ["Aim Smoothness"] = 10, ["Prediction"] = true, ["Projectile Speed"] = 300, ["Prediction Latency"] = 0.08, ["Aim Part"] = "Torso", ["Wall Check"] = true },
    ["Arena / melee"] = { ["Aim Mode"] = "CFrame", ["Aim FOV"] = 220, ["Aim Smoothness"] = 5, ["Aim Part"] = "Torso", ["Aim Range"] = 120, ["Prediction"] = false, ["Trigger Mode"] = "FOV", ["Trigger Distance"] = 15 },
    ["PvE (NPCs)"] = { ["Target NPCs"] = true, ["Team Check"] = false, ["Aim FOV"] = 170, ["Aim Part"] = "Torso", ["Aim Range"] = 400, ["Aim Smoothness"] = 6, ["Wall Check"] = true },
    ["Third-person shooter"] = { ["Aim Mode"] = "CFrame", ["Aim Activation"] = "Hold RMB", ["Aim Part"] = "Torso", ["Aim FOV"] = 180, ["Aim Smoothness"] = 7, ["Prediction"] = true, ["Projectile Speed"] = 0, ["Prediction Latency"] = 0.06, ["Silent: Mouse.Hit"] = true, ["Silent: Raycast"] = true, ["Silent: Camera Rays"] = true, ["Trigger Mode"] = "FOV" },
    ["Legit (subtle)"] = { ["Aim Mode"] = "CFrame", ["Aim FOV"] = 70, ["Aim Smoothness"] = 18, ["Smoothing Style"] = "Spring", ["Humanization"] = 40, ["Max Aim Speed"] = 180, ["Aim Part"] = "Auto", ["Wall Check"] = true },
}
local function applyPreset(name)
    local p = PRESETS[name]
    if not p then return end
    for n, v in pairs(p) do Hub:Set(n, v) end
    Hub:Notify("Preset", name .. " applied (uncalibrated starting point)", 3)
end

section("Combat", "Preset")
dropdown("Combat", "Game Preset", "preset", { "Custom", "Hitscan shooter", "Projectile shooter", "Third-person shooter", "Arena / melee", "PvE (NPCs)", "Legit (subtle)" },
    "Bundles of starting values. They are generic guesses, not measured on any game", applyPreset)
section("Combat", "Aim assist")
toggle("Combat", "Aimbot", "aimbot", "Pulls the aim toward the best target while the activation condition holds")
dropdown("Combat", "Aim Activation", "aimActivation", { "Hold RMB", "Hold LMB", "Hold Key", "Always" }, "When the aimbot is allowed to act")
dropdown("Combat", "Aim Mode", "aimMode", { "CFrame", "Mouse" }, "CFrame rotates the camera in angle space (smoothest). Mouse sends relative mouse movement")
dropdown("Combat", "Aim Part", "aimPart", { "Head", "Torso", "HumanoidRootPart", "Auto", "Nearest" }, "Auto = head when visible else torso. Nearest = body part closest to the cursor")
dropdown("Combat", "Target Priority", "aimPriority", { "Closest to crosshair", "Closest by distance", "Lowest health" })
toggle("Combat", "Sticky Target", "stickyTarget", "Keeps the current target until it leaves the (widened) FOV")
toggle("Combat", "Target NPCs", "targetNPCs", "Also targets non-player humanoids (PvE games)", function() setNPCTracking(true) end, function() setNPCTracking(false) end)
slider("Combat", "Aim FOV", "aimFOV", 20, 600, 0, "Radius in pixels around the crosshair / cursor")
slider("Combat", "Aim Range", "aimRange", 100, 3000, 0, "Maximum target distance in studs")
toggle("Combat", "Show FOV Circle", "showFOV", "Needs the Drawing API")
section("Combat", "Smoothing")
dropdown("Combat", "Smoothing Style", "aimSmoothMode", { "Adaptive", "Exponential", "Spring", "Linear" }, "Adaptive = fast far away, gentle near the target (smoothest). Exponential = constant rate. Spring = critically damped. Linear = constant turn speed")
slider("Combat", "Aim Smoothness", "aimSmooth", 1, 50, 0, "Higher = slower, more human pull")
slider("Combat", "Aim Tracking", "aimTrack", 0, 1, 2, "Feed-forward on moving targets: 0 trails behind strafing players, 1 keeps up with them")
slider("Combat", "Target Smoothing", "aimFilter", 0, 60, 0, "Low-pass filter on the target point; removes jitter from animation. 0 = off")
slider("Combat", "Max Aim Speed", "aimMaxSpeed", 0, 1440, 0, "Degrees per second cap, 0 = no cap")
slider("Combat", "Aim Deadzone", "aimDeadzone", 0, 2, 2, "Degrees of error ignored to stop micro-jitter")
slider("Combat", "Humanization", "aimHuman", 0, 100, 0, "Adds slow, small aim wander")
toggle("Combat", "Auto Calibrate Mouse", "autoCal", "Mouse mode measures its own sensitivity the first time the mouse is locked")
slider("Combat", "Mouse Sensitivity Scale", "aimSens", 0.2, 3, 2, "Mouse mode without calibration only")
button("Combat", "Calibrate Mouse", "Measures radians per mouse unit. Lock the mouse first (first person / shift-lock / hold RMB)", function()
    task.spawn(function()
        local ok, msg = calibrateMouse()
        Hub:Notify(ok and "Calibration" or "Calibration failed", msg, 4)
    end)
end)
section("Combat", "Targeting filters")
toggle("Combat", "Team Check", "teamCheck", "Skips teammates (free-for-all is detected automatically)")
toggle("Combat", "Wall Check", "wallCheck", "Only targets players with a clear line of sight")
toggle("Combat", "Ignore Spawn Protection", "ignoreFF", "Skips targets that have a ForceField")
toggle("Combat", "Prediction", "prediction", "Leads the target by its velocity")
slider("Combat", "Prediction Latency", "predLatency", 0, 0.5, 2, "Seconds of extra lead. Uncalibrated")
slider("Combat", "Projectile Speed", "projSpeed", 0, 2000, 0, "Studs per second, 0 = hitscan. Uncalibrated: the game's real value is unknown")
section("Combat", "Silent aim")
toggle("Combat", "Silent Aim (LMB hold)", "silentAim", "Redirects the game's shot while LMB is held. Needs hooks; the method must match how the game aims", ensureHooks)
toggle("Combat", "Silent: Visible Only", "silentVisible", "Silent aim only picks targets with a clear line of sight")
toggle("Combat", "Silent: Raycast", "silentRay", "Workspace:Raycast / FindPartOnRay rewrite")
toggle("Combat", "Silent: Mouse.Hit", "silentMouse", "Mouse.Hit / Target / UnitRay (older games)", ensureHooks)
toggle("Combat", "Silent: Camera Rays", "silentCam", "ViewportPointToRay / ScreenPointToRay (games that build rays from the cursor)")
dropdown("Combat", "Silent Part", "silentPart", { "Head", "Torso", "HumanoidRootPart", "Auto", "Nearest" })
slider("Combat", "Silent FOV", "silentFOV", 40, 600, 0)
slider("Combat", "Silent Hit Chance", "silentHitChance", 1, 100, 0, "Rolled once per click")
toggle("Combat", "Shoot Through Walls", "stw", "While LMB is held, weapon-like rays (start within 15 studs of the camera) only collide with enemy characters. Heuristic", ensureHooks)
section("Combat", "Triggerbot")
toggle("Combat", "Triggerbot", "triggerbot", "Clicks for you when a target is found")
dropdown("Combat", "Trigger Mode", "triggerMode", { "Crosshair", "FOV" }, "Crosshair = only when the cursor is exactly on an enemy, FOV = anything inside the aim FOV")
toggle("Combat", "Trigger Hold Fire", "triggerHold", "Holds the mouse button while a target is under the crosshair (automatic weapons)")
slider("Combat", "Trigger Distance", "triggerDist", 5, 1500, 0)
slider("Combat", "Trigger Delay", "triggerDelay", 0.02, 0.5, 2, "Minimum seconds between clicks")
section("Combat", "Recoil")
toggle("Combat", "Recoil Compensation", "rcs", "Experimental: cancels upward camera drift while firing when you are not moving the mouse. Does nothing if the game ignores camera writes")
slider("Combat", "Recoil Strength", "rcsStrength", 10, 100, 0, "Percent of the drift that is cancelled. Uncalibrated")
section("Combat", "Hitbox expander (client side)")
toggle("Combat", "Hitbox Expander", "hitbox", "Only helps in games whose hit detection runs on your client")
dropdown("Combat", "Hitbox Part", "hitboxPart", { "HumanoidRootPart", "Head" })
slider("Combat", "Hitbox Size", "hitboxSize", 2, 30, 0)

-- ---- Movement ---------------------------------------------------------
section("Movement", "Movement")
toggle("Movement", "Fly", "fly", "WASD + Space / Left Ctrl")
slider("Movement", "Fly Speed", "flySpeed", 10, 300, 0)
toggle("Movement", "Speed Hack", "speedHack", nil, nil, nil)
slider("Movement", "Speed Value", "speedValue", 16, 200, 0)
toggle("Movement", "Jump Power Hack", "jumpHack")
slider("Movement", "Jump Power Value", "jumpValue", 50, 300, 0)
toggle("Movement", "Noclip", "noclip")
toggle("Movement", "Infinite Jump", "infJump")
toggle("Movement", "Bunny Hop", "bhop", "Hold Space to keep jumping")
toggle("Movement", "Click Teleport", "clickTP", "Ctrl + Left Click teleports to the cursor")
button("Movement", "Reset Movement", "Restores walk speed, jump power and removes fly helpers", function()
    local hum = localHumanoid()
    if hum then
        hum.PlatformStand = false
        if origWS[hum] then hum.WalkSpeed = origWS[hum] end
        if origJump[hum] then hum.UseJumpPower = origJump[hum][1]; hum.JumpPower = origJump[hum][2] end
    end
    destroyFlyObjects()
end)
section("Movement", "Teleport")
dropdown("Movement", "Teleport Type", "tpType", { "Instant", "Tween" })
local tpNames = {}
for _, pl in ipairs(Players:GetPlayers()) do
    if pl ~= LocalPlayer then tpNames[#tpNames + 1] = pl.Name end
end
table.sort(tpNames)
local tpTarget = nil
if #tpNames > 0 then
    add({ Type = "Dropdown", Name = "Teleport To", Tab = "Movement", Desc = "Players present when the hub loaded. Use the box below for anyone else", Options = tpNames, Default = "", Callback = function(v) tpTarget = v end })
end
local tpQuery = ""
add({ Type = "Textbox", Name = "Teleport Target (type name)", Tab = "Movement", Placeholder = "name or display name", Callback = function(v) tpQuery = v end, FireOnLeave = true })
button("Movement", "Teleport to Target", "Uses the typed name first, then the dropdown", function()
    local plr = findPlayer(tpQuery) or (tpTarget and Players:FindFirstChild(tpTarget))
    local _, msg = teleportToPlayer(plr)
    Hub:Notify("Teleport", msg, 3)
end)
button("Movement", "Teleport to Nearest Enemy", nil, function()
    local _, msg = teleportToPlayer(nearestEnemy())
    Hub:Notify("Teleport", msg, 3)
end)
button("Movement", "Teleport to Next Player", "Cycles through all living players by name", function()
    local _, msg = teleportToPlayer(nextPlayer())
    Hub:Notify("Teleport", msg, 3)
end)

-- ---- Visuals ----------------------------------------------------------
section("Visuals", "ESP")
toggle("Visuals", "ESP Box", "espBox")
dropdown("Visuals", "ESP Box Style", "espBoxStyle", { "Full", "Corners" })
toggle("Visuals", "ESP Box Fill", "espBoxFill", "Translucent fill behind the box")
toggle("Visuals", "ESP Name", "espName")
toggle("Visuals", "ESP Held Item", "espTool", "Shows the Tool the player is holding")
toggle("Visuals", "ESP Distance", "espDist")
toggle("Visuals", "ESP Health Bar", "espHealth")
toggle("Visuals", "ESP Tracer", "espTracer")
dropdown("Visuals", "Tracer Origin", "espTracerOrigin", { "Bottom", "Center", "Mouse" })
toggle("Visuals", "ESP Skeleton", "espSkeleton", "Needs the Drawing API")
toggle("Visuals", "ESP Head Dot", "espHeadDot", "Needs the Drawing API")
toggle("Visuals", "Off-screen Arrows", "espOffscreen", "Arrows around the screen for players you are not looking at")
toggle("Visuals", "ESP Chams", "espChams", "Highlight outline through walls (nearest 30 players)", nil, hideChams)
toggle("Visuals", "ESP Team Colors", "espTeamColor")
toggle("Visuals", "ESP Visibility Color", "espVisCheck", "Green when the player is in line of sight")
toggle("Visuals", "ESP Hide Teammates", "espHideTeam")
toggle("Visuals", "Hide ESP Under Menu", "espHideUnderMenu")
slider("Visuals", "ESP Max Distance", "espMaxDist", 100, 5000, 0)
section("Visuals", "Radar")
toggle("Visuals", "Radar", "espRadar", "Top-right radar, needs the Drawing API")
slider("Visuals", "Radar Size", "radarSize", 80, 260, 0)
slider("Visuals", "Radar Range", "radarRange", 50, 600, 0, "Studs from the center to the edge")
section("Visuals", "World")
toggle("Visuals", "Custom Crosshair", "crosshair", "Needs the Drawing API")
toggle("Visuals", "FPS / Ping Display", "statsHud", "Needs the Drawing API")
toggle("Visuals", "Time Changer", "timeChanger")
slider("Visuals", "Time Of Day", "timeValue", 0, 24, 1, "Clock time in hours")
toggle("Visuals", "Fullbright", "fullbright")
toggle("Visuals", "No Fog", "noFog")
toggle("Visuals", "Performance Boost", "perfBoost", nil, function() pcall(perfToggle, true) end, function() pcall(perfToggle, false) end)
toggle("Visuals", "Field Of View Changer", "fovChanger")
slider("Visuals", "Field Of View", "fovValue", 40, 120, 0)
toggle("Visuals", "Unlock Camera Zoom", "unlockZoom", nil, function() setUnlockZoom(true) end, function() setUnlockZoom(false) end)

-- ---- Character --------------------------------------------------------
section("Character", "Character (client side, the server may ignore it)")
toggle("Character", "Invulnerability (client)", "invulnerable")
toggle("Character", "Invisible (client)", "invisible")
toggle("Character", "Ghost Mode (client)", "ghost", "Invisible + invulnerable + no collision")
section("Character", "Other")
toggle("Character", "Anti AFK", "antiAfk")
toggle("Character", "Auto Reconnect", "autoReconnect")
toggle("Character", "Anti Ragdoll", "antiRagdoll")

-- ---- Misc ----------------------------------------------------------
section("Misc", "Game")
button("Misc", "Re-detect Game", "Runs the detection again and re-applies the matching preset", function()
    task.spawn(function()
        local det = runDetection(nil)
        Hub:Notify("Detected", (det.label or det.name) .. " - " .. det.genre .. " (" .. det.source .. ")", 4)
        if det.preset then applyPreset(det.preset) end
    end)
end)
button("Misc", "Reset All Settings", "Puts every toggle, slider and dropdown back to its default", function()
    panic()
    for _, e in ipairs(Elements) do
        if (e.Type == "Toggle" or e.Type == "Slider" or e.Type == "Dropdown") and e.Default ~= nil and e.Default ~= "" then
            Hub:Set(e.Name, e.Default)
        end
    end
    S.calX, S.calY = nil, nil
    Hub:Notify("PrimeX", "Settings reset to defaults", 3)
end)
section("Misc", "Notifications")
toggle("Misc", "Join / Leave Alerts", "joinNotify")
section("Misc", "Server")
button("Misc", "Rejoin Server", "Same server first, any server if that fails", rejoin)
button("Misc", "Server Hop", "Joins a different public server of this game (needs HTTP access)", function()
    task.spawn(function()
        local _, msg = serverHop()
        Hub:Notify("Server Hop", msg, 4)
    end)
end)
section("Misc", "Spectate")
local specQuery = ""
add({ Type = "Textbox", Name = "Spectate Target (type name)", Tab = "Misc", Placeholder = "name or display name", Callback = function(v) specQuery = v end, FireOnLeave = true })
button("Misc", "Spectate Target", nil, function()
    local _, msg = spectatePlayer(findPlayer(specQuery))
    Hub:Notify("Spectate", msg, 3)
end)
button("Misc", "Stop Spectating", nil, function() stopSpectate() end)

-- ---- Binds ------------------------------------------------------------
section("Binds", "Hotkeys (defaults are unverified against the game's own binds, rebind freely)")
keybind("Binds", "Aim Hold Key", "None", "Used when Aim Activation is Hold Key", function() end, setAimKey)
keybind("Binds", "Bind: Aimbot", "None", nil, function() flip("Aimbot") end)
keybind("Binds", "Bind: Silent Aim", "None", nil, function() flip("Silent Aim (LMB hold)") end)
keybind("Binds", "Bind: Fly", "G", nil, function() flip("Fly") end)
keybind("Binds", "Bind: Noclip", "N", nil, function() flip("Noclip") end)
keybind("Binds", "Bind: ESP Box", "None", nil, function() flip("ESP Box") end)
keybind("Binds", "Bind: Panic", "End", "Turns everything off", panic)

Hub:Build(Elements, { "Main", "Combat", "Movement", "Visuals", "Character", "Misc", "Binds" })
-- the library restores saved textbox text without firing the callback, so read it back here
do
    local v = Hub.Flags["Teleport Target (type name)"]
    if type(v) == "string" then tpQuery = v end
    v = Hub.Flags["Spectate Target (type name)"]
    if type(v) == "string" then specQuery = v end
end

-- ============================================================
-- Per-game profiles. Fill in your own, keyed by game.GameId or game.PlaceId (both shown on the Main tab).
-- Example:
--   [1234567890] = { preset = "Hitscan shooter", set = { ["Aim FOV"] = 90, ["Aim Part"] = "Head" } },
-- Nothing is pre-filled because no game has been measured here.
-- ============================================================
local GAME_PROFILES = {}
do
    local prof = GAME_PROFILES[game.GameId] or GAME_PROFILES[game.PlaceId]
    -- first run on this game: apply the detected preset once (a marker file stops it from overwriting your tuning later)
    local marker = "PrimeX/seen_" .. tostring(game.PlaceId) .. ".txt"
    local seen = false
    pcall(function() seen = isfile and isfile(marker) or false end)
    task.defer(function()
        if not S.alive then return end
        if prof then
            if prof.preset then applyPreset(prof.preset) end
            for n, v in pairs(prof.set or {}) do Hub:Set(n, v) end
        elseif not seen and Detect.preset then
            applyPreset(Detect.preset)
        end
        pcall(function() if writefile and not seen then writefile(marker, "1") end end)
    end)
end

-- ============================================================
-- Character lifecycle
-- ============================================================
local function onCharacter(char)
    task.wait(0.3)
    if not S.alive then return end
    rebuildCharItems(char)
    ragdoll.was = false
    invulnFF = nil
    fly.bv, fly.bg, fly.vel, fly.wasActive = nil, nil, Vector3.zero, false
end
Janitor:Add(LocalPlayer.CharacterAdded:Connect(onCharacter))
if LocalPlayer.Character then task.spawn(onCharacter, LocalPlayer.Character) end

-- ============================================================
-- Destroy
-- ============================================================
local destroyed = false
local origDestroy = Hub.Destroy
function Hub:Destroy(instant)
    if destroyed then return end
    destroyed = true
    S.alive = false
    -- toggles are switched off by the library first, then every restore / disconnect runs here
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

print("[PrimeX] v4 loaded | game=" .. tostring(Detect.name) .. " | genre=" .. tostring(Detect.genre)
    .. " | hook=" .. (HOOK_CAPABLE and "capable" or "UNAVAILABLE") .. " | drawing=" .. (HAS_DRAWING and "OK" or "MISSING")
    .. " | mouse=" .. (mouseMoveRel and "OK" or "MISSING"))
