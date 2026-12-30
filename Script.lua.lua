--[[
    PRIMEX v5 | WindUI Edition (Universal Hub)
    UI Library: WindUI (Footagesus/WindUI)
    Toggle Key: RightShift (rebindable in Settings)
]]

if not game:IsLoaded() then
    pcall(function() game.Loaded:Wait() end)
end

-- ============================================================
-- Services & Executor Capabilities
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
    local old = rawget(GENV, "__PrimeXDestroy")
    if type(old) == "function" then old() end
end)

-- Load WindUI
local WindUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua"))()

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
-- Settings & Runtime State
-- ============================================================
local S = {
    alive = true,
    skipHook = false,
    aimKey = "None",
    calX = nil,
    calY = nil,
    fps = 60,
    ping = 0,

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

    -- Trigger, Recoil, Hitbox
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
    espMaxDist = 2500,
    espRadar = false, radarSize = 130, radarRange = 180,
    crosshair = false, statsHud = true, watermark = true,
    fullbright = false, noFog = false, perfBoost = false,
    fovChanger = false, fovValue = 90, unlockZoom = false,
    timeChanger = false, timeValue = 14, joinNotify = false,
}

local Inp = { lmb = false, rmb = false, focused = true, mdy = 0 }
local Cache = { silentPart = nil, aimPart = nil, enemyChars = {}, enemyCharsAt = 0, hitRoll = true }
local Sticky = {}
local errAt = {}
local Controls = {}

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
-- Entity, Team, Geometry & Raw Raycast Helpers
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
local npcSet, npcConn, frameId = {}, nil, 0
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
    return part, sd, dist, hum
end

local function pickTarget(partName, fov, maxDist, needLOS, stickyKey)
    local center, camPos = aimCenter(), Camera.CFrame.Position
    if stickyKey and S.stickyTarget then
        local sp = Sticky[stickyKey]
        if sp and (sp.Parent == Players or sp.IsNPC) then
            local part = candidate(sp, partName, fov * 1.35, maxDist, center, camPos, needLOS)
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
            if not bestScore or score < bestScore then
                best, bestPlr, bestScore = part, plr, score
            end
        end
    end
    if stickyKey and bestPlr then Sticky[stickyKey] = bestPlr end
    return best, bestPlr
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
-- Silent Aim Hooks (Shot-Cast Filtered)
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
-- Clicking, Aimbot, Triggerbot & RCS
-- ============================================================
local lastShot = -1e9
local function fire()
    if mouse1click and pcall(mouse1click) then return end
    if mouse1press and mouse1release then
        pcall(mouse1press); task.wait(0.008); pcall(mouse1release); return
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
    if mode == "Snap" or S.aimSmooth <= 1 then return eYaw, ePitch end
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
        Camera.CFrame = CFrame.lookAt(camPos, camPos + Vector3.new(math.sin(yaw) * cp, math.sin(pitch), math.cos(yaw) * cp))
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
    if math.abs(cx) < 1e-5 or math.abs(cy) < 1e-5 then return false, "Camera did not respond to mouse movement" end
    S.calX, S.calY = cx, cy
    return true, string.format("Calibrated: %.5f / %.5f rad/unit", cx, cy)
end

local function aimStep(dt)
    if not S.aimbot or not aimActive() then
        Cache.aimPart = nil; Sticky.aim = nil; resetAim(); return
    end
    if cal.busy then return end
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
        aim.filt = raw; aim.vel = Vector2.zero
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
        Cache.silentPart = pickTarget(S.silentPart, S.silentFOV, S.aimRange, S.silentVisible, "silent")
    else
        Cache.silentPart = nil; Sticky.silent = nil
    end
    if S.stw and Inp.lmb then
        if now - Cache.enemyCharsAt > 0.2 then
            Cache.enemyCharsAt = now
            local list = {}
            for _, pl in ipairs(entities()) do
                if pl.Character and not (S.teamCheck and isTeammate(pl)) then list[#list + 1] = pl.Character end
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
    if S.triggerMode == "FOV" then return pickTarget(S.aimPart, S.aimFOV, S.triggerDist, S.wallCheck, nil) ~= nil end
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
    if trig.holding then trig.holding = false; if mouse1release then pcall(mouse1release) end end
end
Janitor:Add(releaseHold)

local function triggerStep(now)
    if not S.triggerbot or not canAct() then releaseHold(); return end
    local has = triggerHasTarget()
    if S.triggerHold and mouse1press and mouse1release then
        if has and not trig.holding then trig.holding = true; pcall(mouse1press)
        elseif not has then releaseHold() end
        return
    end
    releaseHold()
    if has and now - lastShot >= S.triggerDelay then lastShot = now; task.spawn(fire) end
end

local rcs = { pitch = nil, total = 0 }
local function rcsStep()
    if not S.rcs or not Inp.lmb or Cache.aimPart or not canAct() then rcs.pitch, rcs.total = nil, 0; return end
    local cam = Camera.CFrame
    local yaw, pitch = anglesOf(cam.LookVector)
    if rcs.pitch then
        local d = pitch - rcs.pitch
        if d > 1e-4 and d < 0.06 and math.abs(Inp.mdy) < 0.5 and rcs.total < 0.4 then
            local fix = d * (S.rcsStrength / 100)
            rcs.total += fix; pitch -= fix
            local cp = math.cos(pitch)
            Camera.CFrame = CFrame.lookAt(cam.Position, cam.Position + Vector3.new(math.sin(yaw) * cp, math.sin(pitch), math.cos(yaw) * cp))
        end
    end
    rcs.pitch = pitch
end

-- ============================================================
-- Movement, Character, World & Hitbox Expander
-- ============================================================
local rebuildCharItems, restoreKeys, INVIS_KEYS, NOCLIP_KEYS, visualStep, collisionStep
do
    local charItems, charConn = {}, nil
    local function isItem(i) return i:IsA("BasePart") or i:IsA("Decal") end
    function rebuildCharItems(char)
        charItems = {}
        if charConn then charConn:Disconnect(); charConn = nil end
        if not char then return end
        for _, d in ipairs(char:GetDescendants()) do if isItem(d) then charItems[#charItems + 1] = d end end
        charConn = char.DescendantAdded:Connect(function(d) if isItem(d) then charItems[#charItems + 1] = d end end)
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
                for _, k in ipairs(keys) do if o[k] ~= nil then pcall(function() item[k] = o[k] end); o[k] = nil end end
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
            for _, item in ipairs(charItems) do if item.Parent then mod(item, item:IsA("BasePart") and INVIS_PART or INVIS_DECAL) end end
        elseif applied.invis then applied.invis = false; restoreKeys(INVIS_KEYS) end
    end
    function collisionStep()
        if S.noclip or S.ghost then
            applied.collide = true
            for _, item in ipairs(charItems) do if item.Parent and item:IsA("BasePart") then mod(item, NOCLIP_PART) end end
        elseif applied.collide then applied.collide = false; restoreKeys(NOCLIP_KEYS) end
    end
end

local origWS = setmetatable({}, { __mode = "k" })
local origJump = setmetatable({}, { __mode = "k" })
local function speedStep(dt)
    local hum, root = localHumanoid(), localRoot()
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
    elseif origWS[hum] ~= nil then hum.WalkSpeed = origWS[hum]; origWS[hum] = nil end
    if S.jumpHack then
        if origJump[hum] == nil then origJump[hum] = { hum.UseJumpPower, hum.JumpPower } end
        if not hum.UseJumpPower then hum.UseJumpPower = true end
        if hum.JumpPower ~= S.jumpValue then hum.JumpPower = S.jumpValue end
    elseif origJump[hum] ~= nil then hum.UseJumpPower = origJump[hum][1]; hum.JumpPower = origJump[hum][2]; origJump[hum] = nil end
end

local fly = { bv = nil, bg = nil, vel = Vector3.zero, wasActive = false }
local function destroyFlyObjects()
    if fly.bv then fly.bv:Destroy(); fly.bv = nil end
    if fly.bg then fly.bg:Destroy(); fly.bg = nil end
    fly.vel = Vector3.zero
end
local function flyStep(dt)
    if not S.fly then
        if fly.wasActive then fly.wasActive = false; destroyFlyObjects(); local hum = localHumanoid(); if hum then hum.PlatformStand = false end end
        return
    end
    local root, hum = localRoot(), localHumanoid()
    if not root or not hum then return end
    fly.wasActive = true
    if not fly.bv or fly.bv.Parent ~= root then
        destroyFlyObjects()
        local bv = Instance.new("BodyVelocity"); bv.Name = "PrimeXFly"; bv.MaxForce = Vector3.new(1e6, 1e6, 1e6); bv.P = 1e4; bv.Velocity = Vector3.zero; bv.Parent = root; fly.bv = bv
        local bg = Instance.new("BodyGyro"); bg.Name = "PrimeXFlyGyro"; bg.MaxTorque = Vector3.new(4e5, 4e5, 4e5); bg.P = 2e4; bg.D = 1e3; bg.CFrame = root.CFrame; bg.Parent = root; fly.bg = bg
    end
    hum.PlatformStand = true
    local dir, cf = Vector3.zero, Camera.CFrame
    if not UIS:GetFocusedTextBox() then
        if UIS:IsKeyDown(Enum.KeyCode.W) then dir += cf.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.S) then dir -= cf.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.A) then dir -= cf.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.D) then dir += cf.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
        if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.yAxis end
    end
    fly.vel = fly.vel:Lerp(dir.Magnitude > 0 and dir.Unit * S.flySpeed or Vector3.zero, math.clamp(dt * 10, 0, 1))
    fly.bv.Velocity = fly.vel
    local flat = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
    if flat.Magnitude > 1e-3 then fly.bg.CFrame = CFrame.lookAt(root.Position, root.Position + flat) end
end
Janitor:Add(UIS.JumpRequest:Connect(function()
    if not S.infJump or not S.alive then return end
    local hum = localHumanoid(); if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
end))

local invulnFF = nil
local function invulnStep()
    if S.invulnerable or S.ghost then
        local c = LP.Character; if not c then return end
        if not c:FindFirstChildOfClass("ForceField") then invulnFF = Instance.new("ForceField"); invulnFF.Visible = false; invulnFF.Parent = c end
        local hum = c:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health > 0 and hum.Health < hum.MaxHealth then pcall(function() hum.Health = hum.MaxHealth end) end
    elseif invulnFF then invulnFF:Destroy(); invulnFF = nil end
end

local ragdoll = { was = false, scanAt = 0 }
local function ragdollStep(now)
    local hum = localHumanoid(); if not hum then return end
    if S.antiRagdoll then
        ragdoll.was = true
        hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
        hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
        local st = hum:GetState()
        if st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.FallingDown then hum:ChangeState(Enum.HumanoidStateType.GettingUp) end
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
            if part.Parent then pcall(function() part.Size, part.Transparency, part.CanCollide, part.Massless = o[1], o[2], o[3], o[4] end) end
            hbOrig[part] = nil
        end
    end
end
local function hitboxStep()
    if not S.hitbox then if next(hbOrig) then restoreHitboxes() end; return end
    local seen, sz = {}, Vector3.new(S.hitboxSize, S.hitboxSize, S.hitboxSize)
    for _, plr in ipairs(entities()) do
        if not (S.teamCheck and isTeammate(plr)) then
            local char = getRig(plr)
            local part = char and getPart(char, S.hitboxPart)
            if part then
                seen[part] = true
                if not hbOrig[part] then hbOrig[part] = { part.Size, part.Transparency, part.CanCollide, part.Massless } end
                if part.Size ~= sz then part.Size = sz end
                part.Transparency, part.CanCollide, part.Massless = 0.72, false, true
            end
        end
    end
    restoreHitboxes(seen)
end
Janitor:Add(function() restoreHitboxes() end)

local function bhopStep()
    if not S.bhop or UIS:GetFocusedTextBox() then return end
    local hum = localHumanoid()
    if hum and UIS:IsKeyDown(Enum.KeyCode.Space) and hum.FloorMaterial ~= Enum.Material.Air then hum.Jump = true end
end

local clickParams = RaycastParams.new()
clickParams.FilterType = Enum.RaycastFilterType.Exclude
clickTeleport = function()
    local r = localRoot(); if not r then return end
    local m = getCursorViewport()
    local ray = Camera:ViewportPointToRay(m.X, m.Y)
    clickParams.FilterDescendantsInstances = { LP.Character or Workspace }
    local ok, hit = pcall(rawRaycast, Workspace, ray.Origin, ray.Direction * 2500, clickParams)
    if ok and hit then r.CFrame = CFrame.new(hit.Position + Vector3.new(0, 3, 0)); r.AssemblyLinearVelocity = Vector3.zero end
end

-- World: Lighting, Camera, Zoom, Perf
local lightingStep, cameraStep, setUnlockZoom, perfToggle
do
    local lightGroups = {}
    local function lightGroup(name, active, capture, apply, restore)
        local g = lightGroups[name]
        if active then if not g then g = { state = capture(), restore = restore }; lightGroups[name] = g end; apply()
        elseif g then g.restore(g.state); lightGroups[name] = nil end
    end
    function lightingStep()
        lightGroup("bright", S.fullbright,
            function() return { Lighting.Brightness, Lighting.Ambient, Lighting.OutdoorAmbient } end,
            function() Lighting.Brightness = 2; Lighting.Ambient = Color3.fromRGB(178, 178, 178); Lighting.OutdoorAmbient = Color3.fromRGB(178, 178, 178) end,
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
                for _, a in ipairs(Lighting:GetChildren()) do if a:IsA("Atmosphere") then s.atm[a] = { a.Density, a.Haze } end end
                return s
            end,
            function()
                Lighting.FogEnd = 9e9
                for _, a in ipairs(Lighting:GetChildren()) do if a:IsA("Atmosphere") then a.Density = 0; a.Haze = 0 end end
            end,
            function(s) Lighting.FogEnd = s[1]; for a, v in pairs(s.atm) do if a.Parent then a.Density, a.Haze = v[1], v[2] end end end)
    end
    Janitor:Add(function() for name, g in pairs(lightGroups) do pcall(g.restore, g.state); lightGroups[name] = nil end end)

    local camState = { fov = nil }
    function cameraStep()
        if S.fovChanger then if camState.fov == nil then camState.fov = Camera.FieldOfView end; if Camera.FieldOfView ~= S.fovValue then Camera.FieldOfView = S.fovValue end
        elseif camState.fov ~= nil then Camera.FieldOfView = camState.fov; camState.fov = nil end
    end
    Janitor:Add(function() if camState.fov ~= nil and Camera then Camera.FieldOfView = camState.fov end end)

    local zoomState = { max = nil }
    function setUnlockZoom(on)
        if on then if zoomState.max == nil then zoomState.max = LP.CameraMaxZoomDistance end; LP.CameraMaxZoomDistance = 1e4
        elseif zoomState.max ~= nil then LP.CameraMaxZoomDistance = zoomState.max; zoomState.max = nil end
    end
    Janitor:Add(function() setUnlockZoom(false) end)

    local perf = { orig = setmetatable({}, { __mode = "k" }), fx = {}, water = nil, quality = nil, conn = nil, token = 0 }
    local function perfApply(d)
        if d:IsA("Terrain") then return end
        if d:IsA("BasePart") then
            if not perf.orig[d] then perf.orig[d] = { d.Material, d.Reflectance, d.CastShadow } end
            d.Material, d.Reflectance, d.CastShadow = Enum.Material.SmoothPlastic, 0, false
        elseif d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Smoke") or d:IsA("Fire") or d:IsA("Sparkles") then
            if not perf.orig[d] then perf.orig[d] = { d.Enabled } end; d.Enabled = false
        end
    end
    function perfToggle(on)
        perf.token += 1; local myToken = perf.token; local terrain = Workspace:FindFirstChildOfClass("Terrain")
        if on then
            for _, e in ipairs(Lighting:GetChildren()) do if e:IsA("PostEffect") and e.Enabled then perf.fx[e] = true; e.Enabled = false end end
            if terrain and not perf.water then
                perf.water = { terrain.WaterWaveSize, terrain.WaterWaveSpeed, terrain.WaterReflectance }
                terrain.WaterWaveSize, terrain.WaterWaveSpeed, terrain.WaterReflectance = 0, 0, 0
            end
            pcall(function() if not perf.quality then perf.quality = settings().Rendering.QualityLevel end; settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
            if perf.conn then perf.conn:Disconnect() end
            perf.conn = Workspace.DescendantAdded:Connect(function(d) task.defer(function() pcall(perfApply, d) end) end)
            task.spawn(function()
                local n = 0
                for _, d in ipairs(Workspace:GetDescendants()) do
                    if perf.token ~= myToken or not S.alive then return end
                    pcall(perfApply, d); n += 1; if n % 300 == 0 then task.wait() end
                end
            end)
        else
            if perf.conn then perf.conn:Disconnect(); perf.conn = nil end
            for e in pairs(perf.fx) do if e.Parent then e.Enabled = true end; perf.fx[e] = nil end
            if terrain and perf.water then terrain.WaterWaveSize, terrain.WaterWaveSpeed, terrain.WaterReflectance = perf.water[1], perf.water[2], perf.water[3]; perf.water = nil end
            if perf.quality then pcall(function() settings().Rendering.QualityLevel = perf.quality end); perf.quality = nil end
            for d, v in pairs(perf.orig) do
                if d.Parent then pcall(function() if d:IsA("BasePart") then d.Material, d.Reflectance, d.CastShadow = v[1], v[2], v[3] else d.Enabled = v[1] end end) end
                perf.orig[d] = nil
            end
        end
    end
    Janitor:Add(function() if perf.conn or next(perf.orig) or next(perf.fx) then pcall(perfToggle, false) end end)
end

-- ============================================================
-- Drawing Pool, Bounding-Box ESP & HUD
-- ============================================================
local drawings = {}
Janitor:Add(function() for d in pairs(drawings) do pcall(function() d:Remove() end) end; table.clear(drawings) end)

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
    obj.t[key] = true; d.Visible = true; return d
end
local function finish(obj)
    for key, d in pairs(obj.d) do if d and not obj.t[key] and d.Visible then d.Visible = false end end
    table.clear(obj.t)
end
local function freeObj(obj)
    for key, d in pairs(obj.d) do if d then drawings[d] = nil; pcall(function() d:Remove() end) end; obj.d[key] = nil end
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
    local espObjs, chams = {}, {}
    local function freePlayer(plr)
        local o = espObjs[plr]; if o then freeObj(o); espObjs[plr] = nil end
        local h = chams[plr]; if h then h:Destroy(); chams[plr] = nil end
    end
    Janitor:Add(Players.PlayerRemoving:Connect(freePlayer))
    Janitor:Add(Players.PlayerAdded:Connect(function(p)
        if S.joinNotify and S.alive then WindUI:Notify({ Title = "Player Joined", Content = p.DisplayName .. " (@" .. p.Name .. ")", Duration = 3 }) end
    end))
    Janitor:Add(Players.PlayerRemoving:Connect(function(p)
        if S.joinNotify and S.alive then WindUI:Notify({ Title = "Player Left", Content = p.DisplayName .. " (@" .. p.Name .. ")", Duration = 3 }) end
    end))
    Janitor:Add(function() for plr in pairs(espObjs) do freePlayer(plr) end; for plr in pairs(chams) do freePlayer(plr) end end)

    function espColor(plr, char)
        if Cache.aimPart and Cache.aimPart:IsDescendantOf(char) then return COL_ACCENT end
        if S.espVisCheck then
            local head = char:FindFirstChild("Head")
            if head and isVisible(head) then return COL_VISIBLE end
        end
        if S.espTeamColor and plr.Team then return plr.TeamColor.Color end
        return COL_ENEMY
    end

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
                        minX = minX and math.min(minX, sp.X) or sp.X; maxX = maxX and math.max(maxX, sp.X) or sp.X
                        minY = minY and math.min(minY, sp.Y) or sp.Y; maxY = maxY and math.max(maxY, sp.Y) or sp.Y
                    end
                end
            end
        end
        if not any then return nil end
        local margin = 120
        minX = math.clamp(minX, -margin, vp.X + margin); maxX = math.clamp(maxX, -margin, vp.X + margin)
        minY = math.clamp(minY, -margin, vp.Y + margin); maxY = math.clamp(maxY, -margin, vp.Y + margin)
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
            for i, c in ipairs({ { x, y, 1, 1 }, { x + w, y, -1, 1 }, { x, y + h, 1, -1 }, { x + w, y + h, -1, -1 } }) do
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
        if fg then fg.Color = Color3.new(1 - pct, pct, 0.15); fg.Position = Vector2.new(x - 6, y + h * (1 - pct)); fg.Size = Vector2.new(2, h * pct) end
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

    function hideChams()
        for plr, h in pairs(chams) do h:Destroy(); chams[plr] = nil end
    end

    local chamHost = CoreGui
    pcall(function() if gethui then chamHost = gethui() or CoreGui end end)

    function espStep()
        local anyDraw = S.espBox or S.espName or S.espDist or S.espHealth or S.espTracer or S.espSkeleton or S.espHeadDot or S.espTool
        local camPos, vs = Camera.CFrame.Position, Camera.ViewportSize
        local entries = {}

        for _, plr in ipairs(entities()) do
            local char, hum, root = getRig(plr)
            local o = espObjs[plr]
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
                                    tri.PointA = p + sd * 13; tri.PointB = p - sd * 6 + perp * 7; tri.PointC = p - sd * 6 - perp * 7
                                end
                            end
                        end
                    end
                    if anyDraw and HAS_DRAWING then
                        local x, y, w, h = screenBox(char, root, vs)
                        if x then
                            local col = espColor(plr, char)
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
                        end
                    end
                end
            end
            if o then finish(o) end
        end

        if S.espChams then
            table.sort(entries, function(a, b) return a.dist < b.dist end)
            local keep = {}
            for i = 1, math.min(#entries, 30) do
                local e = entries[i]; keep[e.plr] = true
                local h = chams[e.plr]
                if not h then
                    h = Instance.new("Highlight"); h.FillTransparency = 0.65; h.OutlineTransparency = 0
                    h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop; h.Parent = chamHost; chams[e.plr] = h
                end
                local col = espColor(e.plr, e.char); h.FillColor = col; h.OutlineColor = col; h.Adornee = e.char
            end
            for plr, h in pairs(chams) do if not keep[plr] then h:Destroy(); chams[plr] = nil end end
        elseif next(chams) then hideChams() end
    end
end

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
        for i, sg in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
            local ln = use(hud, "xh" .. i, "Line", { Thickness = 1.5, Color = COL_ACCENT, ZIndex = 4 })
            if ln then ln.From = c0 + Vector2.new(sg[1], sg[2]) * 4; ln.To = c0 + Vector2.new(sg[1], sg[2]) * 12 end
        end
    end
    if S.statsHud or S.watermark then
        local t = use(hud, "stats", "Text", { Size = 13, Outline = true, OutlineColor = COL_BLACK, Color = COL_WHITE, ZIndex = 4 })
        if t then
            local prefix = S.watermark and "PRIMEX v5  |  " or ""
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
        for _, dot in pairs(radarDots) do for _, d in pairs(dot.d) do if d and d.Visible then d.Visible = false end end end
    end
    finish(hud)
end
Janitor:Add(Players.PlayerRemoving:Connect(function(plr) local dot = radarDots[plr]; if dot then freeObj(dot); radarDots[plr] = nil end end))
Janitor:Add(function() for plr, dot in pairs(radarDots) do freeObj(dot); radarDots[plr] = nil end; freeObj(hud) end)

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
    local _, _, tr = getRig(plr); local r = localRoot()
    if not tr then return false, plr.Name .. " has no live character" end
    if not r then return false, "Your character is not ready" end
    local goal = tr.CFrame * CFrame.new(0, 0, 3)
    if S.tpType == "Tween" then
        if tpTween then tpTween:Cancel() end
        local t = math.clamp((r.Position - goal.Position).Magnitude / 120, 0.25, 4)
        local tw = TweenService:Create(r, TweenInfo.new(t, Enum.EasingStyle.Linear), { CFrame = goal })
        tpTween = tw; r.Anchored = true
        tw.Completed:Connect(function() if tpTween == tw then tpTween = nil; if r.Parent then r.Anchored = false; r.AssemblyLinearVelocity = Vector3.zero end end end)
        tw:Play(); return true, "Tweening to " .. plr.Name
    end
    r.CFrame = goal; r.AssemblyLinearVelocity = Vector3.zero; return true, "Teleported to " .. plr.Name
end
Janitor:Add(function() if tpTween then tpTween:Cancel(); tpTween = nil; local r = localRoot(); if r then r.Anchored = false end end end)

local function nearestEnemy()
    local r = localRoot(); if not r then return nil end
    local best, bestD
    for _, p in ipairs(entities()) do
        if not (S.teamCheck and isTeammate(p)) then
            local _, _, root = getRig(p)
            if root then local d = (root.Position - r.Position).Magnitude; if not bestD or d < bestD then best, bestD = p, d end end
        end
    end
    return best
end

local function stopSpectate() local hum = localHumanoid(); if hum then Camera.CameraSubject = hum end end
local function spectatePlayer(plr)
    if not plr then return false, "Select a player first" end
    local char, hum = getRig(plr)
    if not char or hum.fake then return false, plr.Name .. " has no live humanoid" end
    Camera.CameraSubject = hum; return true, "Spectating " .. plr.Name
end

local function rejoin()
    pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP) end)
    task.delay(6, function() if S.alive then pcall(function() TeleportService:Teleport(game.PlaceId, LP) end) end end)
end

local function serverHop()
    local ok, body = pcall(function() return game:HttpGet(string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100", game.PlaceId)) end)
    if not ok or type(body) ~= "string" then return false, "HTTP unavailable" end
    local ok2, data = pcall(HttpService.JSONDecode, HttpService, body)
    if not ok2 or type(data) ~= "table" or type(data.data) ~= "table" then return false, "Bad server list" end
    local pool = {}
    for _, sv in ipairs(data.data) do
        if sv.id ~= game.JobId and sv.playing and sv.maxPlayers and sv.playing < sv.maxPlayers - 1 then pool[#pool + 1] = sv.id end
    end
    if #pool == 0 then return false, "No open server found" end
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
    local now = os.clock(); local dt = now - lastFrame; lastFrame = now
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
    local now = os.clock(); local dt = math.clamp(now - lastBeat, 1 / 240, 0.05); lastBeat = now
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
if okBind then Janitor:Add(function() pcall(function() RunService:UnbindFromRenderStep("PrimeXFrame") end) end)
else Janitor:Add(RunService.RenderStepped:Connect(onFrame)) end
Janitor:Add(RunService.Heartbeat:Connect(onHeartbeat))
Janitor:Add(RunService.Stepped:Connect(function() if S.alive then guarded("collision", collisionStep) end end))

-- ============================================================
-- WindUI Window & Tabs
-- ============================================================
local Window = WindUI:CreateWindow({
    Title = "PRIMEX v5",
    Author = "PrimeExecutor Universal Suite",
    Folder = "PrimeX_v5",
    Icon = "solar:shield-star-bold-duotone",
    NewElements = true,
    HideSearchBar = false,
    OpenButton = {
        Title = "Open PrimeX v5",
        CornerRadius = UDim.new(1, 0),
        StrokeThickness = 2,
        Enabled = true,
        Draggable = true,
        Scale = 0.5,
        Color = ColorSequence.new(Color3.fromHex("#38BDF8"), Color3.fromHex("#6366F1")),
    },
    Topbar = {
        Height = 44,
        ButtonsType = "Mac",
    },
})

Window:Tag({ Title = "v5.0", Icon = "zap", Color = Color3.fromHex("#18181D"), Border = true })
Window:SetToggleKey(Enum.KeyCode.RightShift)

local MainTab = Window:Tab({ Title = "Overview", Icon = "home" })
local CombatTab = Window:Tab({ Title = "Combat", Icon = "crosshair" })
local VisualsTab = Window:Tab({ Title = "Visuals", Icon = "eye" })
local MovementTab = Window:Tab({ Title = "Movement", Icon = "wind" })
local MiscTab = Window:Tab({ Title = "Misc", Icon = "sliders" })
local ConfigTab = Window:Tab({ Title = "Configs", Icon = "save" })

local function addToggle(tab, flag, title, desc, key, cb)
    local ctrl = tab:Toggle({
        Flag = flag,
        Title = title,
        Desc = desc,
        Value = S[key],
        Callback = function(v)
            S[key] = v
            if cb then cb(v) end
        end,
    })
    Controls[flag] = ctrl
    return ctrl
end

local function addSlider(tab, flag, title, desc, key, min, max, step, cb)
    local ctrl = tab:Slider({
        Flag = flag,
        Title = title,
        Desc = desc,
        Step = step or 1,
        Value = { Min = min, Max = max, Default = S[key] },
        Callback = function(v)
            S[key] = v
            if cb then cb(v) end
        end,
    })
    Controls[flag] = ctrl
    return ctrl
end

local function addDropdown(tab, flag, title, desc, key, values, cb)
    local ctrl = tab:Dropdown({
        Flag = flag,
        Title = title,
        Desc = desc,
        Values = values,
        Value = S[key],
        Callback = function(v)
            S[key] = v
            if cb then cb(v) end
        end,
    })
    Controls[flag] = ctrl
    return ctrl
end

local function panicAll()
    for _, c in pairs(Controls) do
        if c and c.Set and type(c.Value) == "boolean" then
            pcall(function() c:Set(false) end)
        end
    end
    WindUI:Notify({ Title = "PrimeX v5", Content = "All features disabled.", Duration = 2.5 })
end

-- Overview Tab
MainTab:Section({ Title = "Environment" })
MainTab:Button({ Title = "Panic (All Off)", Desc = "Instantly disables all active toggles", Icon = "shield-off", Callback = panicAll })
MainTab:Button({ Title = "Rejoin Server", Desc = "Reconnect to the current server", Icon = "rotate-ccw", Callback = rejoin })
MainTab:Button({ Title = "Server Hop", Desc = "Join a different public server", Icon = "shuffle", Callback = function()
    task.spawn(function() local _, msg = serverHop(); WindUI:Notify({ Title = "Server Hop", Content = msg, Duration = 3 }) end)
end })

-- Combat Tab
CombatTab:Section({ Title = "Aimbot" })
addToggle(CombatTab, "aimbot", "Aimbot", "Locks onto the best target", "aimbot")
addDropdown(CombatTab, "aimActivation", "Aim Activation", nil, "aimActivation", { "Hold RMB", "Hold LMB", "Hold Key", "Toggle Key", "Always" })
addDropdown(CombatTab, "aimMode", "Aim Mode", "CFrame = angle lock, Hybrid = Mouse when locked", "aimMode", { "CFrame", "Hybrid", "Mouse" })
addDropdown(CombatTab, "aimPart", "Aim Part", nil, "aimPart", { "Auto", "Head", "Torso", "HumanoidRootPart", "Nearest" })
addDropdown(CombatTab, "aimPriority", "Target Priority", nil, "aimPriority", { "Closest to crosshair", "Closest by distance", "Lowest health" })
addToggle(CombatTab, "stickyTarget", "Sticky Target", "Keep lock until target leaves widened FOV", "stickyTarget")
addToggle(CombatTab, "targetNPCs", "Target NPCs", nil, "targetNPCs", setNPCTracking)
addSlider(CombatTab, "aimFOV", "Aim FOV", "Radius in pixels", "aimFOV", 20, 720, 5)
addSlider(CombatTab, "aimRange", "Aim Range", "Max distance in studs", "aimRange", 100, 3000, 50)
addToggle(CombatTab, "showFOV", "Show FOV & Snapline", nil, "showFOV")

CombatTab:Section({ Title = "Smoothing & Prediction" })
addDropdown(CombatTab, "aimSmoothMode", "Smoothing Style", nil, "aimSmoothMode", { "Adaptive", "Snap", "Exponential", "Spring", "Linear" })
addSlider(CombatTab, "aimSmooth", "Aim Smoothness", "1 = instant lock", "aimSmooth", 1, 40, 1)
addSlider(CombatTab, "aimTrack", "Aim Tracking", "Velocity feed-forward", "aimTrack", 0, 1, 0.05)
addSlider(CombatTab, "aimFilter", "Target Smoothing", nil, "aimFilter", 0, 60, 1)
addSlider(CombatTab, "aimMaxSpeed", "Max Aim Speed (deg/s)", "0 = uncapped", "aimMaxSpeed", 0, 1440, 20)
addToggle(CombatTab, "teamCheck", "Team Check", nil, "teamCheck")
addToggle(CombatTab, "wallCheck", "Wall Check", nil, "wallCheck")
addToggle(CombatTab, "ignoreFF", "Ignore ForceField", nil, "ignoreFF")
addToggle(CombatTab, "prediction", "Velocity Prediction", nil, "prediction")
addSlider(CombatTab, "predLatency", "Prediction Latency", nil, "predLatency", 0, 0.3, 0.01)
addSlider(CombatTab, "projSpeed", "Projectile Speed", "0 = hitscan", "projSpeed", 0, 2000, 25)
CombatTab:Button({ Title = "Calibrate Mouse", Desc = "Lock cursor first before pressing", Icon = "mouse-pointer", Callback = function()
    task.spawn(function() local ok, msg = calibrateMouse(); WindUI:Notify({ Title = ok and "Calibrated" or "Failed", Content = msg, Duration = 3 }) end)
end })

CombatTab:Section({ Title = "Silent Aim & Shot Redirect" })
addToggle(CombatTab, "silentAim", "Silent Aim", "Redirects weapon raycasts, camera rays, and Mouse.Hit", "silentAim", function(v) if v then ensureHooks() end end)
addToggle(CombatTab, "silentVisible", "Silent: Visible Only", nil, "silentVisible")
addToggle(CombatTab, "silentRay", "Silent: Raycast", nil, "silentRay")
addToggle(CombatTab, "silentCam", "Silent: Camera Rays", nil, "silentCam")
addToggle(CombatTab, "silentMouse", "Silent: Mouse.Hit", nil, "silentMouse", function(v) if v then ensureHooks() end end)
addDropdown(CombatTab, "silentPart", "Silent Part", nil, "silentPart", { "Head", "Torso", "HumanoidRootPart", "Auto", "Nearest" })
addSlider(CombatTab, "silentFOV", "Silent FOV", nil, "silentFOV", 40, 720, 5)
addSlider(CombatTab, "silentHitChance", "Silent Hit Chance (%)", nil, "silentHitChance", 1, 100, 1)
addToggle(CombatTab, "stw", "Shoot Through Walls", nil, "stw", function(v) if v then ensureHooks() end end)

CombatTab:Section({ Title = "Triggerbot, Recoil & Hitbox" })
addToggle(CombatTab, "triggerbot", "Triggerbot", nil, "triggerbot")
addDropdown(CombatTab, "triggerMode", "Trigger Mode", nil, "triggerMode", { "Crosshair", "FOV" })
addToggle(CombatTab, "triggerHold", "Trigger Hold Fire", nil, "triggerHold")
addSlider(CombatTab, "triggerDist", "Trigger Distance", nil, "triggerDist", 10, 1500, 10)
addSlider(CombatTab, "triggerDelay", "Trigger Delay (s)", nil, "triggerDelay", 0.01, 0.4, 0.01)
addToggle(CombatTab, "rcs", "Recoil Control", nil, "rcs")
addSlider(CombatTab, "rcsStrength", "Recoil Strength (%)", nil, "rcsStrength", 10, 100, 5)
addToggle(CombatTab, "hitbox", "Hitbox Expander", nil, "hitbox")
addDropdown(CombatTab, "hitboxPart", "Hitbox Part", nil, "hitboxPart", { "HumanoidRootPart", "Head" })
addSlider(CombatTab, "hitboxSize", "Hitbox Size", nil, "hitboxSize", 2, 25, 1)

-- Visuals Tab
VisualsTab:Section({ Title = "Bounding-Box ESP" })
addToggle(VisualsTab, "espBox", "ESP Box", nil, "espBox")
addDropdown(VisualsTab, "espBoxStyle", "Box Style", nil, "espBoxStyle", { "Corners", "Full" })
addToggle(VisualsTab, "espBoxFill", "Box Fill", nil, "espBoxFill")
addToggle(VisualsTab, "espName", "ESP Name", nil, "espName")
addToggle(VisualsTab, "espTool", "ESP Held Tool", nil, "espTool")
addToggle(VisualsTab, "espDist", "ESP Distance", nil, "espDist")
addToggle(VisualsTab, "espHealth", "ESP Health Bar", nil, "espHealth")
addToggle(VisualsTab, "espTracer", "ESP Tracer", nil, "espTracer")
addDropdown(VisualsTab, "espTracerOrigin", "Tracer Origin", nil, "espTracerOrigin", { "Bottom", "Center", "Mouse" })
addToggle(VisualsTab, "espSkeleton", "ESP Skeleton", nil, "espSkeleton")
addToggle(VisualsTab, "espHeadDot", "ESP Head Dot", nil, "espHeadDot")
addToggle(VisualsTab, "espOffscreen", "Offscreen Arrows", nil, "espOffscreen")
addToggle(VisualsTab, "espChams", "ESP Chams", nil, "espChams", function(v) if not v then hideChams() end end)
addToggle(VisualsTab, "espTeamColor", "Team Colors", nil, "espTeamColor")
addToggle(VisualsTab, "espVisCheck", "Visibility Color", nil, "espVisCheck")
addToggle(VisualsTab, "espHideTeam", "Hide Teammates", nil, "espHideTeam")
addSlider(VisualsTab, "espMaxDist", "ESP Max Distance", nil, "espMaxDist", 100, 5000, 50)

VisualsTab:Section({ Title = "HUD & World" })
addToggle(VisualsTab, "espRadar", "Radar", nil, "espRadar")
addSlider(VisualsTab, "radarSize", "Radar Size", nil, "radarSize", 80, 240, 5)
addSlider(VisualsTab, "radarRange", "Radar Range", nil, "radarRange", 50, 600, 10)
addToggle(VisualsTab, "crosshair", "Custom Crosshair", nil, "crosshair")
addToggle(VisualsTab, "watermark", "Watermark & Stats", nil, "watermark")
addToggle(VisualsTab, "fullbright", "Fullbright", nil, "fullbright")
addToggle(VisualsTab, "noFog", "No Fog", nil, "noFog")
addToggle(VisualsTab, "timeChanger", "Time Changer", nil, "timeChanger")
addSlider(VisualsTab, "timeValue", "Time Of Day", nil, "timeValue", 0, 24, 0.5)
addToggle(VisualsTab, "fovChanger", "FOV Changer", nil, "fovChanger")
addSlider(VisualsTab, "fovValue", "Field Of View", nil, "fovValue", 40, 120, 1)
addToggle(VisualsTab, "unlockZoom", "Unlock Camera Zoom", nil, "unlockZoom", setUnlockZoom)
addToggle(VisualsTab, "perfBoost", "Performance Boost", nil, "perfBoost", perfToggle)

-- Movement Tab
MovementTab:Section({ Title = "Movement" })
addToggle(MovementTab, "fly", "Fly", "WASD + Space / LeftCtrl", "fly")
addSlider(MovementTab, "flySpeed", "Fly Speed", nil, "flySpeed", 10, 300, 5)
addToggle(MovementTab, "speedHack", "Speed Hack", nil, "speedHack")
addDropdown(MovementTab, "speedMode", "Speed Mode", nil, "speedMode", { "WalkSpeed", "CFrame" })
addSlider(MovementTab, "speedValue", "Speed Value", nil, "speedValue", 16, 220, 2)
addToggle(MovementTab, "jumpHack", "Jump Power Hack", nil, "jumpHack")
addSlider(MovementTab, "jumpValue", "Jump Power", nil, "jumpValue", 50, 300, 5)
addToggle(MovementTab, "noclip", "Noclip", nil, "noclip")
addToggle(MovementTab, "infJump", "Infinite Jump", nil, "infJump")
addToggle(MovementTab, "bhop", "Bunny Hop", nil, "bhop")
addToggle(MovementTab, "clickTP", "Click Teleport (Ctrl + LMB)", nil, "clickTP")

MovementTab:Section({ Title = "Player Teleport" })
addDropdown(MovementTab, "tpType", "Teleport Type", nil, "tpType", { "Instant", "Tween" })
local tpQuery = ""
MovementTab:Input({ Title = "Target Player", Placeholder = "name or display name", Callback = function(v) tpQuery = v end })
MovementTab:Button({ Title = "Teleport to Player", Icon = "navigation", Callback = function()
    local _, msg = teleportToPlayer(findPlayer(tpQuery))
    WindUI:Notify({ Title = "Teleport", Content = msg, Duration = 3 })
end })
MovementTab:Button({ Title = "Teleport to Nearest Enemy", Icon = "target", Callback = function()
    local _, msg = teleportToPlayer(nearestEnemy())
    WindUI:Notify({ Title = "Teleport", Content = msg, Duration = 3 })
end })

-- Misc Tab
MiscTab:Section({ Title = "Character & Protection" })
addToggle(MiscTab, "invulnerable", "Invulnerability (Client)", nil, "invulnerable")
addToggle(MiscTab, "invisible", "Invisible (Client)", nil, "invisible")
addToggle(MiscTab, "ghost", "Ghost Mode (Client)", nil, "ghost")
addToggle(MiscTab, "antiRagdoll", "Anti Ragdoll", nil, "antiRagdoll")
addToggle(MiscTab, "antiAfk", "Anti AFK", nil, "antiAfk")
addToggle(MiscTab, "autoReconnect", "Auto Reconnect", nil, "autoReconnect")
addToggle(MiscTab, "joinNotify", "Join / Leave Alerts", nil, "joinNotify")

MiscTab:Section({ Title = "Spectate" })
local specQuery = ""
MiscTab:Input({ Title = "Spectate Target", Placeholder = "name or display name", Callback = function(v) specQuery = v end })
MiscTab:Button({ Title = "Spectate Player", Icon = "eye", Callback = function()
    local _, msg = spectatePlayer(findPlayer(specQuery))
    WindUI:Notify({ Title = "Spectate", Content = msg, Duration = 3 })
end })
MiscTab:Button({ Title = "Stop Spectating", Icon = "eye-off", Callback = stopSpectate })

-- Configs & Keybinds Tab
ConfigTab:Section({ Title = "Keybinds" })
ConfigTab:Keybind({ Flag = "menuToggleKey", Title = "Menu Toggle Key", Value = "RightShift", Callback = function(v)
    local ok, kc = pcall(function() return Enum.KeyCode[v] end)
    if ok and kc then Window:SetToggleKey(kc) end
end })
ConfigTab:Keybind({ Flag = "aimHoldKey", Title = "Aim Hold / Toggle Key", Value = "E", Callback = setAimKey })

local ConfigManager = Window.ConfigManager
local ConfigName = "default"
ConfigTab:Section({ Title = "Config Profiles" })
ConfigTab:Input({ Title = "Config Name", Placeholder = "default", Callback = function(v) if v ~= "" then ConfigName = v end end })
ConfigTab:Button({ Title = "Save Config", Icon = "save", Callback = function()
    if ConfigManager then
        Window.CurrentConfig = ConfigManager:Config(ConfigName)
        Window.CurrentConfig:Save()
        WindUI:Notify({ Title = "Config Saved", Content = ConfigName, Duration = 2.5 })
    end
end })
ConfigTab:Button({ Title = "Load Config", Icon = "folder-open", Callback = function()
    if ConfigManager then
        Window.CurrentConfig = ConfigManager:Config(ConfigName)
        Window.CurrentConfig:Load()
        WindUI:Notify({ Title = "Config Loaded", Content = ConfigName, Duration = 2.5 })
    end
end })

-- Character Lifecycle & Cleanup
local function onCharacter(char)
    task.wait(0.25)
    if not S.alive then return end
    rebuildCharItems(char)
    ragdoll.was = false; invulnFF = nil
    fly.bv, fly.bg, fly.vel, fly.wasActive = nil, nil, Vector3.zero, false
end
Janitor:Add(LP.CharacterAdded:Connect(onCharacter))
if LP.Character then task.spawn(onCharacter, LP.Character) end

local destroyed = false
local function destroyAll()
    if destroyed then return end
    destroyed = true
    S.alive = false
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

rawset(GENV, "__PrimeXDestroy", function()
    destroyAll()
    pcall(function() Window:Destroy() end)
end)
if Window.OnDestroy then Window:OnDestroy(destroyAll) end

WindUI:Notify({ Title = "PrimeX v5 (WindUI)", Content = "Loaded! Press RightShift to toggle.", Duration = 3.5 })
