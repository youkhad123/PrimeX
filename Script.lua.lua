--[[
    PRIMEX v2 | Voxel Wars
    WindUI interface + untouched v2 feature layer
    Open / close: RightShift (rebindable in Settings)
    Status: NOT syntax-checked with Luau (no luau/lua binary in PATH); NOT run inside Roblox.
]]

local Library = (function()
local Library = {}
Library.__index = Library

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local LocalPlayer = Players.LocalPlayer

local WindUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua"))()

local function hex(h, fallback)
	if typeof(h) == "Color3" then return h end
	local ok, c = pcall(Color3.fromHex, h)
	return (ok and c) or fallback or Color3.new(1, 1, 1)
end

local function keyCodeFromName(name, fallback)
	if typeof(name) == "EnumItem" then return name end
	if type(name) == "string" and name ~= "" and name ~= "None" then
		local ok, kc = pcall(function() return Enum.KeyCode[name] end)
		if ok and kc then return kc end
	end
	return fallback or Enum.KeyCode.RightShift
end

local function guiParent()
	local ok, h = pcall(function() return gethui and gethui() end)
	if ok and h then return h end
	local ok2 = pcall(function()
		local f = Instance.new("Folder")
		f.Parent = CoreGui
		f:Destroy()
	end)
	if ok2 then return CoreGui end
	return LocalPlayer:WaitForChild("PlayerGui")
end

local TAB_ICONS = {
	Main = "home",
	Combat = "crosshair",
	Movement = "wind",
	Visuals = "eye",
	Character = "shield",
	Binds = "keyboard",
	Settings = "settings",
}

local SECTION_ICONS = {
	["PrimeX v2"] = "sparkles",
	Environment = "cpu",
	["Quick actions"] = "zap",
	["Aim assist"] = "crosshair",
	["Targeting filters"] = "filter",
	["Silent aim"] = "target",
	Triggerbot = "mouse-pointer-click",
	Movement = "wind",
	Teleport = "map-pin",
	ESP = "scan-eye",
	Radar = "radar",
	World = "sun",
	["Character (client side, the server may ignore it)"] = "shield",
	Other = "layers",
	["Hotkeys (defaults are unverified against the game's own binds, rebind freely)"] = "keyboard",
	Hub = "sliders-horizontal",
	Appearance = "palette",
}

local function sanitizeName(s)
	local clean = string.gsub(tostring(s or "Hub"), "[^%w%-_ ]", "")
	return clean ~= "" and clean or "Hub"
end

function Library.new(cfg)
	local self = setmetatable({}, Library)
	cfg = cfg or {}
	self.Config = cfg
	self.Flags = {}
	self.Setters = {}
	self.Alive = true
	self.Visible = true
	self.Tabs = {}
	self.Sections = {}
	self.Conns = {}
	self.Restores = {}
	self.Saved = {}
	self.SavePending = false
	self._destroyingWindow = false

	local G = _G
	pcall(function() if getgenv then G = getgenv() end end)
	self.G = G
	pcall(function()
		local old = rawget(G, "__PrimeXWindUI")
		if old and old ~= self and old.Destroy then old:Destroy(true) end
		rawset(G, "__PrimeXWindUI", self)
	end)

	self.Folder = "PrimeX_WindUI"
	self.SaveFile = self.Folder .. "/" .. sanitizeName(cfg.Title) .. ".json"
	self.ToggleKey = type(cfg.ToggleKey) == "string" and cfg.ToggleKey or "RightShift"
	self.UserScale = math.clamp(tonumber(rawget(G, "__WyvernMenuSize")) or 1, 0.6, 1.4)

	local th = cfg.Theme or {}
	local accent = hex(th.Accent, Color3.fromHex("#5cc8ff"))
	local accent2 = hex(th.Accent2, Color3.fromHex("#2f6fd1"))
	local bg = hex(th.Background, Color3.fromHex("#0b1220"))
	local surface = hex(th.Surface, Color3.fromHex("#121c2e"))
	local surface2 = hex(th.Surface2, Color3.fromHex("#1a2740"))
	local text = hex(th.Text, Color3.fromHex("#f2f8ff"))
	local sub = hex(th.SubText, Color3.fromHex("#8ea6c4"))
	local stroke = hex(th.Stroke, Color3.fromHex("#24344f"))

	pcall(function()
		WindUI:AddTheme({
			Name = "PrimeX",
			Accent = accent2,
			Dialog = surface,
			Outline = stroke,
			Text = text,
			Placeholder = sub,
			Background = bg,
			Button = surface2,
			Icon = accent,
			Toggle = accent,
			Slider = accent,
			Checkbox = accent,
			Primary = accent,
			PanelBackground = surface,
			PanelBackgroundTransparency = 0.85,
			LabelBackground = bg,
			LabelBackgroundTransparency = 0.78,
			ElementBackground = surface,
			ElementBackgroundTransparency = 0,
		})
	end)

	local espGui = Instance.new("ScreenGui")
	espGui.Name = "PrimeX_ESP_Overlay"
	espGui.ResetOnSpawn = false
	espGui.IgnoreGuiInset = true
	espGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	espGui.DisplayOrder = 1
	pcall(function() if syn and syn.protect_gui then syn.protect_gui(espGui) end end)
	espGui.Parent = guiParent()
	self.Gui = espGui

	local win = WindUI:CreateWindow({
		Title = cfg.Title or "PRIMEX",
		Author = cfg.Subtitle or "made for Voxel Wars",
		Icon = "shield-half",
		Folder = self.Folder,
		Size = UDim2.fromOffset(math.max((cfg.Size and cfg.Size.X) or 640, 620), math.max((cfg.Size and cfg.Size.Y) or 460, 460)),
		MinSize = Vector2.new(560, 360),
		MaxSize = Vector2.new(920, 640),
		SideBarWidth = 175,
		Theme = "PrimeX",
		Transparent = true,
		NewElements = true,
		HideSearchBar = cfg.SearchBar == false,
		ScrollBarEnabled = true,
		Resizable = true,
		ToggleKey = keyCodeFromName(self.ToggleKey, Enum.KeyCode.RightShift),
		Topbar = {
			Height = 46,
			ButtonsType = "Mac",
		},
		OpenButton = {
			Title = cfg.Title or "PRIMEX",
			Icon = "shield-half",
			CornerRadius = UDim.new(1, 0),
			StrokeThickness = 2,
			Enabled = cfg.MobileButton ~= false,
			Draggable = true,
			OnlyMobile = false,
			Scale = 0.85,
			Color = ColorSequence.new(accent, accent2),
		},
	})

	self.WindUI = WindUI
	self.Window = win
	self.Main = win.UIElements and win.UIElements.Main or nil
	self.Visible = not win.Closed

	pcall(function()
		win:Tag({
			Title = "v2",
			Icon = "sparkles",
			Color = accent2,
			Border = true,
		})
		win:Tag({
			Title = "Voxel Wars",
			Icon = "gamepad-2",
			Color = surface2,
			Border = true,
		})
	end)

	pcall(function()
		win:SetUIScale(self.UserScale)
	end)

	pcall(function()
		win:OnOpen(function() self.Visible = true end)
		win:OnClose(function() self.Visible = false end)
		win:OnDestroy(function()
			if not self._destroyingWindow and self.Alive then
				self._destroyingWindow = true
				self:Destroy(true)
			end
		end)
	end)

	self:_loadSaved()
	return self
end

function Library:_loadSaved()
	self.Saved = {}
	if self.Config.SaveSettings == false then return end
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
	task.delay(0.8, function()
		self.SavePending = false
		if not self.Alive then return end
		pcall(function()
			if not writefile then return end
			if makefolder and isfolder and not isfolder(self.Folder) then makefolder(self.Folder) end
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

function Library:_safe(name, fn, ...)
	if type(fn) ~= "function" then return end
	local args = table.pack(...)
	task.spawn(function()
		local ok, err = pcall(fn, table.unpack(args, 1, args.n))
		if not ok then
			warn("[" .. tostring(self.Config.Title) .. "] " .. tostring(name) .. ": " .. tostring(err))
			if self.Alive then self:Notify("Error: " .. tostring(name), tostring(err), 4) end
		end
	end)
end

function Library:Notify(title, text, dur)
	if not self.Alive then return end
	pcall(function()
		WindUI:Notify({
			Title = tostring(title or self.Config.Title or "PRIMEX"),
			Content = tostring(text or ""),
			Duration = tonumber(dur) or 3.5,
			Icon = "bell",
		})
	end)
end

function Library:_getTab(name)
	if self.Tabs[name] then return self.Tabs[name] end
	local tab = self.Window:Tab({
		Title = name,
		Icon = TAB_ICONS[name] or "circle",
		Locked = false,
	})
	self.Tabs[name] = tab
	return tab
end

function Library:_element(e)
	local tabName = e.Tab or "Main"
	local tab = self:_getTab(tabName)
	local name = e.Name or e.Type
	local container = self.Sections[tabName] or tab

	if e.Type == "Section" then
		local sec = tab:Section({
			Title = name,
			Icon = SECTION_ICONS[name] or "folder",
			Box = true,
			BoxBorder = true,
			Opened = true,
			TextSize = 15,
		})
		self.Sections[tabName] = sec
		return
	end

	if e.Type == "Label" then
		container:Paragraph({
			Title = "",
			Desc = tostring(name),
		})
		return
	end

	if e.Type == "Button" then
		container:Button({
			Title = name,
			Desc = e.Desc,
			Icon = "chevron-right",
			Callback = function()
				self:_safe(name, e.Callback)
			end,
		})
		return
	end

	if e.Type == "Toggle" then
		local state = false
		local token = 0
		local elem

		local function applyState(v, silent)
			v = v and true or false
			if state == v and not silent then return end
			state = v
			self.Flags[name] = state
			self:_save()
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
								self:Notify("Loop error: " .. name, tostring(err), 4)
								if elem then elem:Set(false, true) end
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

		local sv = self.Saved[name]
		if sv == nil then sv = e.Default end
		sv = sv and true or false

		self.Flags[name] = false
		elem = container:Toggle({
			Title = name,
			Desc = e.Desc,
			Value = false,
			Callback = function(v)
				applyState(v, false)
			end,
		})

		self.Setters[name] = function(v)
			v = v and true or false
			if elem then
				elem:Set(v, true)
			else
				applyState(v, false)
			end
		end

		if sv then
			task.defer(function()
				if self.Alive and elem then elem:Set(true, true) end
			end)
		end
		return
	end

	if e.Type == "Slider" then
		local mn = tonumber(e.Min) or 0
		local mx = tonumber(e.Max) or 100
		if mx <= mn then mx = mn + 1 end
		local dec = tonumber(e.Decimals) or 0
		local step = dec > 0 and (1 / (10 ^ dec)) or 1
		local startV = math.clamp(tonumber(e.Default) or mn, mn, mx)
		local saved = not e.Internal and tonumber(self.Saved[name])
		local initV = saved and math.clamp(saved, mn, mx) or startV

		local cur = initV
		self.Flags[name] = cur

		local elem = container:Slider({
			Title = name,
			Desc = e.Desc,
			Step = step,
			Value = {
				Min = mn,
				Max = mx,
				Default = initV,
			},
			Callback = function(v)
				local n = tonumber(v) or cur
				cur = n
				self.Flags[name] = n
				self:_save()
				self:_safe(name, e.Callback, n)
			end,
		})

		self.Setters[name] = function(v)
			local n = math.clamp(tonumber(v) or cur, mn, mx)
			cur = n
			self.Flags[name] = n
			pcall(function() if elem and elem.Set then elem:Set(n) end end)
			self:_safe(name, e.Callback, n)
		end

		if saved and saved ~= startV then
			task.defer(function()
				if self.Alive then self:_safe(name, e.Callback, initV) end
			end)
		end
		if not e.Internal then
			table.insert(self.Restores, function()
				if cur ~= startV then self:_safe(name, e.Callback, startV) end
			end)
		end
		return
	end

	if e.Type == "Dropdown" then
		local opts = e.Options or {}
		local default = e.Default
		local sv = self.Saved[name]
		if sv ~= nil and table.find(opts, sv) then
			default = sv
		end
		if default == "" or (default ~= nil and not table.find(opts, default)) then
			default = nil
		end

		self.Flags[name] = default
		local elem = container:Dropdown({
			Title = name,
			Desc = e.Desc,
			Values = opts,
			Value = default,
			AllowNone = true,
			SearchBarEnabled = #opts > 6,
			Callback = function(v)
				if v == nil then return end
				self.Flags[name] = v
				self:_save()
				self:_safe(name, e.Callback, v)
			end,
		})

		self.Setters[name] = function(v)
			self.Flags[name] = v
			pcall(function() if elem and elem.Select then elem:Select(v) end end)
			self:_safe(name, e.Callback, v)
		end

		if sv ~= nil and table.find(opts, sv) then
			task.defer(function()
				if self.Alive then self:_safe(name, e.Callback, sv) end
			end)
		end
		return
	end

	if e.Type == "Textbox" then
		local init = type(self.Saved[name]) == "string" and self.Saved[name] or ""
		self.Flags[name] = init
		local elem = container:Input({
			Title = name,
			Desc = e.Desc,
			Placeholder = e.Placeholder or "Type...",
			Value = init,
			ClearTextOnFocus = false,
			Callback = function(v)
				v = tostring(v or "")
				self.Flags[name] = v
				self:_save()
				self:_safe(name, e.Callback, v)
			end,
		})

		self.Setters[name] = function(v)
			v = tostring(v or "")
			self.Flags[name] = v
			pcall(function() if elem and elem.Set then elem:Set(v) end end)
		end
		return
	end

	if e.Type == "Keybind" then
		local key = (type(self.Saved[name]) == "string" and self.Saved[name]) or e.Key or "None"
		self.Flags[name] = key
		if key ~= "None" and e.OnChange then
			pcall(e.OnChange, key)
		end

		local elem = container:Keybind({
			Title = name,
			Desc = e.Desc,
			Value = key,
			Callback = function()
				self:_safe(name, e.Callback)
			end,
		})

		local lastKey = key
		pcall(function()
			local lbl = elem.UIElements and elem.UIElements.Keybind and elem.UIElements.Keybind.Frame.Frame.TextLabel
			if lbl then
				local conn = lbl:GetPropertyChangedSignal("Text"):Connect(function()
					if not self.Alive or elem.Picking then return end
					local newKey = tostring(elem.Value or "None")
					if newKey ~= lastKey then
						lastKey = newKey
						self.Flags[name] = newKey
						self:_save()
						if e.OnChange then pcall(e.OnChange, newKey) end
					end
				end)
				table.insert(self.Conns, conn)
			end
		end)

		self.Setters[name] = function(v)
			local str = typeof(v) == "EnumItem" and v.Name or tostring(v or "None")
			lastKey = str
			self.Flags[name] = str
			pcall(function() if elem and elem.Set then elem:Set(str) end end)
			if e.OnChange then pcall(e.OnChange, str) end
		end
		return
	end
end

function Library:Build(elements, tabsOrder)
	for _, t in ipairs(tabsOrder or {}) do
		self:_getTab(t)
	end
	for _, e in ipairs(elements or {}) do
		local ok, err = pcall(function() self:_element(e) end)
		if not ok then warn("[PrimeX WindUI] element " .. tostring(e.Name) .. ": " .. tostring(err)) end
	end

	if self.Config.SettingsTab ~= false then
		local st = (self.Config.SettingsTabName and self.Config.SettingsTabName ~= "") and self.Config.SettingsTabName or "Settings"
		local tab = self:_getTab(st)

		local appSec = tab:Section({ Title = "Appearance", Icon = "palette", Box = true, BoxBorder = true, Opened = true, TextSize = 15 })
		local themes = { "PrimeX", "Dark", "Sky", "Midnight", "Indigo", "Violet", "Emerald", "Rose", "Red", "Amber", "Light" }
		appSec:Dropdown({
			Title = "Theme",
			Desc = "Switch WindUI color palette",
			Values = themes,
			Value = "PrimeX",
			Callback = function(v)
				pcall(function() WindUI:SetTheme(v) end)
			end,
		})
		appSec:Toggle({
			Title = "Window Transparency",
			Desc = "Enable translucent glass window background",
			Value = true,
			Callback = function(v)
				pcall(function() self.Window:ToggleTransparency(v) end)
			end,
		})
		appSec:Slider({
			Title = "Menu Scale (%)",
			Desc = "Adjust overall UI size",
			Step = 5,
			Value = { Min = 60, Max = 140, Default = math.floor(self.UserScale * 100 + 0.5) },
			Callback = function(v)
				self.UserScale = math.clamp((tonumber(v) or 100) / 100, 0.6, 1.4)
				pcall(function() self.Window:SetUIScale(self.UserScale) end)
				pcall(function() rawset(self.G, "__WyvernMenuSize", self.UserScale) end)
			end,
		})

		local hubSec = tab:Section({ Title = "Hub", Icon = "sliders-horizontal", Box = true, BoxBorder = true, Opened = true, TextSize = 15 })
		local toggleKb = hubSec:Keybind({
			Title = "Toggle Key",
			Desc = "Show / hide the menu",
			Value = self.ToggleKey,
			Callback = function() end,
		})
		pcall(function()
			local lbl = toggleKb.UIElements and toggleKb.UIElements.Keybind and toggleKb.UIElements.Keybind.Frame.Frame.TextLabel
			if lbl then
				local conn = lbl:GetPropertyChangedSignal("Text"):Connect(function()
					if not self.Alive or toggleKb.Picking then return end
					local k = tostring(toggleKb.Value or "")
					if k ~= "" and k ~= "None" then
						self.ToggleKey = k
						self.Window:SetToggleKey(keyCodeFromName(k, Enum.KeyCode.RightShift))
					end
				end)
				table.insert(self.Conns, conn)
			end
		end)

		if self.Config.SaveSettings ~= false then
			hubSec:Button({
				Title = "Reset saved settings",
				Desc = "Next start uses the default values again",
				Icon = "rotate-ccw",
				Callback = function()
					pcall(function()
						if delfile and self.SaveFile and isfile and isfile(self.SaveFile) then
							delfile(self.SaveFile)
						end
					end)
					self.SaveFile = nil
					self:Notify(self.Config.Title or "PRIMEX", "Saved settings cleared", 3)
				end,
			})
		end

		hubSec:Button({
			Title = "Destroy hub",
			Desc = "Closes the hub and turns off every function",
			Icon = "power",
			Callback = function()
				self:Destroy()
			end,
		})
	end

	pcall(function() self.Window:SelectTab(1) end)
	if self.Config.LoadNotify ~= false then
		self:Notify(self.Config.Title or "PRIMEX", "Loaded! Toggle key: " .. self.ToggleKey, 4)
	end
end

function Library:Set(name, value)
	local s = self.Setters[name]
	if s then s(value) end
end

function Library:SetVisible(v)
	if not self.Alive then return end
	if v then
		pcall(function() self.Window:Open() end)
	else
		pcall(function() self.Window:Close() end)
	end
	self.Visible = v and true or false
end

function Library:Destroy()
	if not self.Alive then return end
	self.Alive = false
	for n, v in pairs(self.Flags) do
		if v == true and self.Setters[n] then
			pcall(self.Setters[n], false)
		end
	end
	for _, r in ipairs(self.Restores) do pcall(r) end
	for _, c in ipairs(self.Conns) do pcall(function() c:Disconnect() end) end
	table.clear(self.Conns)
	if self.Gui then
		pcall(function() self.Gui:Destroy() end)
		self.Gui = nil
	end
	pcall(function()
		if rawget(self.G, "__PrimeXWindUI") == self then
			rawset(self.G, "__PrimeXWindUI", nil)
		end
	end)
	if not self._destroyingWindow and self.Window then
		self._destroyingWindow = true
		pcall(function() self.Window:Destroy() end)
	end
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

-- ------------------------------------------------------------
-- Config (UI theme) and hub. Hub is created FIRST so that every
-- function below can safely reference it (the old script referenced
-- Hub before it existed, which silently broke the ESP labels).
-- ------------------------------------------------------------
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
    aimbot = false, aimMode = "Mouse", aimPart = "Head", aimFOV = 140, aimSmooth = 6, aimRange = 900,
    aimActivation = "Hold RMB", aimPriority = "Closest to crosshair", stickyTarget = true,
    aimSens = 1.0, showFOV = true,
    prediction = false, predLatency = 0.05, projSpeed = 0,
    teamCheck = true, wallCheck = false, ignoreFF = true,
    -- silent aim / shoot-through-walls
    silentAim = false, silentPart = "Head", silentFOV = 160, silentHitChance = 100, stw = false,
    -- trigger
    triggerbot = false, triggerMode = "Crosshair", triggerDist = 350, triggerDelay = 0.09,
    -- movement
    fly = false, flySpeed = 50, speedHack = false, speedValue = 32, jumpHack = false, jumpValue = 70,
    noclip = false, infJump = false, tpType = "Instant",
    -- character
    invulnerable = false, invisible = false, ghost = false, antiRagdoll = false, antiAfk = false, autoReconnect = false,
    -- visuals
    fullbright = false, noFog = false, perfBoost = false, fovChanger = false, fovValue = 90, unlockZoom = false,
    espBox = false, espBoxStyle = "Full", espName = false, espDist = false, espHealth = false,
    espTracer = false, espTracerOrigin = "Bottom", espSkeleton = false, espHeadDot = false,
    espChams = false, espTeamColor = false, espVisCheck = false, espHideTeam = false,
    espMaxDist = 2000, espHideUnderMenu = true,
    espRadar = false, radarSize = 120, radarRange = 150,
}
local S = {}
for k, v in pairs(D) do S[k] = v end
S.alive = true
S.skipHook = false
S.aimKey = "None"

local Inp = { lmb = false, focused = true }
local Cache = { silentPart = nil, aimPart = nil, enemyChars = {}, enemyCharsAt = 0 }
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
local function getRig(plr)
    local char = plr.Character
    if not char then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local root = char:FindFirstChild("HumanoidRootPart")
    if not hum or not root or hum.Health <= 0 then return nil end
    return char, hum, root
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
    local part = getPart(char, partName)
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
    for _, plr in ipairs(Players:GetPlayers()) do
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
Janitor:Add(UIS.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 then Inp.lmb = true end
end))
Janitor:Add(UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then Inp.lmb = false end
end))
Janitor:Add(UIS.WindowFocused:Connect(function() Inp.focused = true end))
Janitor:Add(UIS.WindowFocusReleased:Connect(function()
    Inp.focused = false
    Inp.lmb = false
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
-- Namecall hook (silent aim + shoot-through-walls).
-- ONE hook is installed per executor session and stays in place; each
-- script run only swaps the handler, so re-executing never stacks hooks
-- and destroying the hub leaves a pure pass-through.
-- ------------------------------------------------------------
local Bridge = rawget(GENV, "__PrimeXBridge")
if type(Bridge) ~= "table" then
    Bridge = { installed = false, orig = nil, handler = nil }
    rawset(GENV, "__PrimeXBridge", Bridge)
end

local function callOrig(method, self, ...)
    -- namecalls made while handling can clobber the stored method name
    if setnamecallmethod then pcall(setnamecallmethod, method) end
    return Bridge.orig(self, ...)
end

local function installBridge()
    if Bridge.installed then return true end
    if not getnamecallmethod then return false end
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
    if getrawmetatable and setreadonly then
        local ok, mt = pcall(getrawmetatable, game)
        if ok and mt and mt.__namecall then
            Bridge.orig = mt.__namecall
            pcall(setreadonly, mt, false)
            mt.__namecall = wrap(entry)
            pcall(setreadonly, mt, true)
            Bridge.installed = true
            return true
        end
    end
    return false
end

local function onNamecall(method, self, ...)
    if self ~= Workspace or not Inp.lmb or S.skipHook or not S.alive then
        return callOrig(method, self, ...)
    end
    if not (S.silentAim or S.stw) then return callOrig(method, self, ...) end
    local isRay = method == "Raycast"
    local isLegacy = method == "FindPartOnRay" or method == "FindPartOnRayWithIgnoreList" or method == "FindPartOnRayWithWhitelist"
    if not (isRay or isLegacy) then return callOrig(method, self, ...) end
    if checkcaller and checkcaller() then return callOrig(method, self, ...) end

    local args = table.pack(...)
    local changed = false

    local part = Cache.silentPart
    if S.silentAim and part and part.Parent and (S.silentHitChance >= 100 or math.random(100) <= S.silentHitChance) then
        if isRay then
            local o, d = args[1], args[2]
            if typeof(o) == "Vector3" and typeof(d) == "Vector3" then
                local to = predict(part, (part.Position - o).Magnitude) - o
                if to.Magnitude > 0.01 then
                    args[2] = to.Unit * math.max(d.Magnitude, to.Magnitude + 2)
                    changed = true
                end
            end
        else
            local ray = args[1]
            if typeof(ray) == "Ray" then
                local to = predict(part, (part.Position - ray.Origin).Magnitude) - ray.Origin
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

local hookOk = installBridge()
if hookOk then
    Bridge.handler = onNamecall
    Janitor:Add(function()
        if Bridge.handler == onNamecall then Bridge.handler = nil end
    end)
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
local residual = Vector2.zero

local function aimAt(pos, dt)
    local base = math.clamp(1 / math.max(S.aimSmooth, 1), 0.02, 1)
    local alpha = 1 - (1 - base) ^ (math.clamp(dt, 0, 0.1) * 60) -- frame-rate independent
    if S.aimMode == "Mouse" and mouseMoveRel then
        local sp = project(pos)
        if not sp then return end
        local delta = (sp - aimCenter()) * alpha * S.aimSens + residual
        local ix = delta.X >= 0 and math.floor(delta.X) or math.ceil(delta.X)
        local iy = delta.Y >= 0 and math.floor(delta.Y) or math.ceil(delta.Y)
        residual = delta - Vector2.new(ix, iy)
        if ix ~= 0 or iy ~= 0 then pcall(mouseMoveRel, ix, iy) end
    else
        local cf = Camera.CFrame
        Camera.CFrame = cf:Lerp(CFrame.lookAt(cf.Position, pos), alpha)
    end
end

local function aimStep(dt)
    if not S.aimbot or not aimActive() then
        Cache.aimPart = nil
        Sticky.aim = nil
        residual = Vector2.zero
        return
    end
    local part = pickTarget(S.aimPart, S.aimFOV, S.aimRange, S.wallCheck, "aim")
    Cache.aimPart = part
    if part then
        aimAt(predict(part, (part.Position - Camera.CFrame.Position).Magnitude), dt)
    else
        residual = Vector2.zero
    end
end

local function updateTargets(now)
    if S.silentAim and Inp.lmb then
        Cache.silentPart = pickTarget(S.silentPart, S.silentFOV, S.aimRange, false, "silent")
    else
        Cache.silentPart = nil
        Sticky.silent = nil
    end
    if S.stw and Inp.lmb then
        if now - Cache.enemyCharsAt > 0.2 then
            Cache.enemyCharsAt = now
            local list = {}
            for _, pl in ipairs(Players:GetPlayers()) do
                if pl ~= LocalPlayer and pl.Character and not (S.teamCheck and isTeammate(pl)) then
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
    local plr = model and Players:GetPlayerFromCharacter(model)
    if not plr or plr == LocalPlayer then return false end
    if S.teamCheck and isTeammate(plr) then return false end
    if not getRig(plr) then return false end
    if S.ignoreFF and model:FindFirstChildOfClass("ForceField") then return false end
    return true
end

local function triggerStep(now)
    if not S.triggerbot or not canAct() then return end
    if now - lastShot < S.triggerDelay then return end
    if triggerHasTarget() then
        lastShot = now
        task.spawn(fire)
    end
end

-- ------------------------------------------------------------
-- Character item cache (parts + decals of the local character)
-- ------------------------------------------------------------
local charItems = {}
local charConn = nil
local function isItem(i) return i:IsA("BasePart") or i:IsA("Decal") end
local function rebuildCharItems(char)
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
local function restoreKeys(keys)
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
local INVIS_KEYS = { "Transparency", "LocalTransparencyModifier", "CanQuery", "CanTouch" }
local NOCLIP_PART = { CanCollide = false }
local NOCLIP_KEYS = { "CanCollide" }
local applied = { invis = false, collide = false }

local function visualStep()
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

local function collisionStep()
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
-- World: lighting, camera, performance
-- ------------------------------------------------------------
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

local function lightingStep()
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
end
Janitor:Add(function()
    for name, g in pairs(lightGroups) do
        pcall(g.restore, g.state)
        lightGroups[name] = nil
    end
end)

local camState = { fov = nil }
local function cameraStep()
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
local function setUnlockZoom(on)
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

local function perfToggle(on)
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
local COL_BLACK = Color3.new(0, 0, 0)
local COL_WHITE = Color3.new(1, 1, 1)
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
Janitor:Add(function()
    for plr in pairs(espObjs) do freePlayer(plr) end
    for plr in pairs(guiObjs) do freePlayer(plr) end
    for plr in pairs(chams) do freePlayer(plr) end
end)

local function espColor(plr, char)
    if S.espVisCheck then
        local head = char:FindFirstChild("Head")
        if head and isVisible(head) then return COL_VISIBLE end
    end
    if S.espTeamColor and plr.Team then return plr.TeamColor.Color end
    return COL_ENEMY
end

-- screen-space box from a world-aligned 3D box around the root part; nil when any corner is behind the camera
local function screenBox(root, head)
    local p = root.Position
    local top = 3
    if head then top = math.max(2.5, (head.Position.Y - p.Y) + head.Size.Y * 0.5 + 0.1) end
    local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
    for _, sx in ipairs({ -2, 2 }) do
        for _, sy in ipairs({ top, -3 }) do
            for _, sz in ipairs({ -2, 2 }) do
                local v = Camera:WorldToViewportPoint(p + Vector3.new(sx, sy, sz))
                if v.Z <= 0 then return nil end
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
    local bones = hum.RigType == Enum.HumanoidRigType.R15 and R15_BONES or R6_BONES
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

local function hideChams()
    for plr, h in pairs(chams) do
        h:Destroy()
        chams[plr] = nil
    end
end

local function espStep()
    local anyText = S.espName or S.espDist
    local anyDraw = S.espBox or anyText or S.espHealth or S.espTracer or S.espSkeleton or S.espHeadDot
    local camPos = Camera.CFrame.Position
    local vs = Camera.ViewportSize
    local entries = {}

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            local char, hum, root = getRig(plr)
            local o = espObjs[plr]
            local shown = false
            if char and not (S.espHideTeam and isTeammate(plr)) then
                local dist = (root.Position - camPos).Magnitude
                if dist <= S.espMaxDist then
                    entries[#entries + 1] = { plr = plr, char = char, dist = dist }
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
                    for key, d in pairs(o.d) do if d and d.Visible then d.Visible = false end end
                end
                local g = guiObjs[plr]
                if g then guiFallback(plr, nil, 0, 0, 0, 0, false) end
            end
            if o then finish(o) end
        end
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
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= LocalPlayer then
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
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and not (S.teamCheck and isTeammate(p)) then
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
    guarded("targets", updateTargets, now)
    guarded("aim", aimStep, dt)
    guarded("trigger", triggerStep, now)
    guarded("camera", cameraStep)
    guarded("visual", visualStep)
    guarded("esp", espStep)
    guarded("hud", hudStep)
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
section("Main", "PrimeX v2")
label("Main", "Voxel Wars toolkit. Toggle features on the tabs on the left. RightShift hides / shows the menu (rebind it in Settings).")
section("Main", "Environment")
label("Main", "Namecall hook (silent aim / shoot-through-walls): " .. (hookOk and "INSTALLED" or "UNAVAILABLE")
    .. "\nDrawing API (boxes, skeleton, radar, FOV circle): " .. (HAS_DRAWING and "AVAILABLE" or "MISSING - GUI fallback for name + tracer only")
    .. "\nRelative mouse movement (Mouse aim mode): " .. (mouseMoveRel and "AVAILABLE" or "MISSING - CFrame mode only")
    .. "\nclick API: " .. ((mouse1click or (mouse1press and mouse1release)) and "AVAILABLE" or "VirtualInputManager fallback"))
section("Main", "Quick actions")
button("Main", "Panic (all off)", "Turns every toggle off", panic)
button("Main", "Rejoin server", "Teleports back into this server, falls back to any server", rejoin)

-- ---- Combat -----------------------------------------------------------
section("Combat", "Aim assist")
toggle("Combat", "Aimbot", "aimbot", "Pulls the aim toward the best target while the activation condition holds")
dropdown("Combat", "Aim Activation", "aimActivation", { "Hold RMB", "Hold LMB", "Hold Key", "Always" }, "When the aimbot is allowed to act")
dropdown("Combat", "Aim Mode", "aimMode", { "Mouse", "CFrame" }, "Mouse = relative mouse movement, CFrame = rotates the camera")
dropdown("Combat", "Aim Part", "aimPart", { "Head", "Torso", "HumanoidRootPart" })
dropdown("Combat", "Target Priority", "aimPriority", { "Closest to crosshair", "Closest by distance", "Lowest health" })
toggle("Combat", "Sticky Target", "stickyTarget", "Keeps the current target until it leaves the (widened) FOV")
slider("Combat", "Aim FOV", "aimFOV", 20, 600, 0, "Radius in pixels around the crosshair / cursor")
slider("Combat", "Aim Smoothness", "aimSmooth", 1, 50, 0, "Higher = slower, more human pull")
slider("Combat", "Aim Range", "aimRange", 100, 3000, 0, "Maximum target distance in studs")
slider("Combat", "Mouse Sensitivity Scale", "aimSens", 0.2, 3, 2, "Mouse mode only. Uncalibrated: tune against the game's own sensitivity")
toggle("Combat", "Show FOV Circle", "showFOV", "Needs the Drawing API")
section("Combat", "Targeting filters")
toggle("Combat", "Team Check", "teamCheck", "Skips teammates (free-for-all is detected automatically)")
toggle("Combat", "Wall Check", "wallCheck", "Only targets players with a clear line of sight")
toggle("Combat", "Ignore Spawn Protection", "ignoreFF", "Skips players that have a ForceField")
toggle("Combat", "Prediction", "prediction", "Leads the target by its velocity")
slider("Combat", "Prediction Latency", "predLatency", 0, 0.5, 2, "Seconds of extra lead. Uncalibrated")
slider("Combat", "Projectile Speed", "projSpeed", 0, 2000, 0, "Studs per second, 0 = hitscan. Uncalibrated: the game's real value is unknown")
section("Combat", "Silent aim")
toggle("Combat", "Silent Aim (LMB hold)", "silentAim", "Redirects the game's own weapon raycasts while LMB is held. Needs the namecall hook")
dropdown("Combat", "Silent Part", "silentPart", { "Head", "Torso", "HumanoidRootPart" })
slider("Combat", "Silent FOV", "silentFOV", 40, 600, 0)
slider("Combat", "Silent Hit Chance", "silentHitChance", 1, 100, 0, "Percent of shots that get redirected")
toggle("Combat", "Shoot Through Walls", "stw", "While LMB is held, weapon-like rays (start within 15 studs of the camera) only collide with enemy characters. Heuristic")
section("Combat", "Triggerbot")
toggle("Combat", "Triggerbot", "triggerbot", "Clicks for you when a target is found")
dropdown("Combat", "Trigger Mode", "triggerMode", { "Crosshair", "FOV" }, "Crosshair = only when the cursor is exactly on an enemy, FOV = anything inside the aim FOV")
slider("Combat", "Trigger Distance", "triggerDist", 50, 1500, 0)
slider("Combat", "Trigger Delay", "triggerDelay", 0.02, 0.5, 2, "Minimum seconds between clicks")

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
toggle("Visuals", "ESP Name", "espName")
toggle("Visuals", "ESP Distance", "espDist")
toggle("Visuals", "ESP Health Bar", "espHealth")
toggle("Visuals", "ESP Tracer", "espTracer")
dropdown("Visuals", "Tracer Origin", "espTracerOrigin", { "Bottom", "Center", "Mouse" })
toggle("Visuals", "ESP Skeleton", "espSkeleton", "Needs the Drawing API")
toggle("Visuals", "ESP Head Dot", "espHeadDot", "Needs the Drawing API")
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

-- ---- Binds ------------------------------------------------------------
section("Binds", "Hotkeys (defaults are unverified against the game's own binds, rebind freely)")
keybind("Binds", "Aim Hold Key", "None", "Used when Aim Activation is Hold Key", function() end, setAimKey)
keybind("Binds", "Bind: Aimbot", "None", nil, function() flip("Aimbot") end)
keybind("Binds", "Bind: Fly", "G", nil, function() flip("Fly") end)
keybind("Binds", "Bind: Noclip", "N", nil, function() flip("Noclip") end)
keybind("Binds", "Bind: ESP Box", "None", nil, function() flip("ESP Box") end)
keybind("Binds", "Bind: Panic", "End", "Turns everything off", panic)

Hub:Build(Elements, { "Main", "Combat", "Movement", "Visuals", "Character", "Binds" })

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

print("[PrimeX] v2 loaded | hook=" .. (hookOk and "OK" or "UNAVAILABLE") .. " | drawing=" .. (HAS_DRAWING and "OK" or "MISSING")
    .. " | mouse=" .. (mouseMoveRel and "OK" or "MISSING"))
