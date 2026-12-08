--[[
    SITHRA ESP  |  Roblox
    ------------------------------------------------------------------
    Kullanim:
        Executor'a yukle veya loadstring ile calistir.
        RightShift : arayuzu gizle/goster
        -          : aimbot ac/kapa
        +          : mouse serbest (kilitsiz imlec)
        T          : triggerbot ac/kapa
        End        : panik - tum ozellikleri kapat
        Varsayilan: sadece ESP acik (kutu, isim, saglik, mesafe).

    Icerik:
        V4 arayuz, ESP, Chams, insancil aimbot, recoil control, triggerbot,
        spinbot, fullbright, anti-afk, 3. sahis, serbest mouse.

    Guvenli mod (Xeno / mobil):
        Tween, UIGradient, Stats ve Highlight kullanilmaz. Arayuz ayni
        kalir; animasyonlar anlik uygulanir. Bu dort API cihazda cokme
        yapiyordu. Masaustunde tam animasyonlu surum calisir.

    Gereksinim:
        Xeno dahil tum executorlar. ESP tamamen ScreenGui tabanlidir;
        Drawing API kullanilmaz. Boylece harici Drawing katmanindan
        kaynaklanan cokmeler olusmaz.
    ------------------------------------------------------------------
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

-- Mobil profil: Xeno/Arceus gibi Android executorlarda agir yukleri kisar.
-- Masaustunde davranis 4.8 ile aynidir.
local IS_MOBILE = UIS.TouchEnabled and not UIS.MouseEnabled

-- task.delay yerine Heartbeat tabanli zamanlayici.
-- Xeno'da task kutuphanesi kaynakli cokmeleri onler.
local function after(seconds, fn)
    local elapsed = 0
    local conn
    conn = RunService.Heartbeat:Connect(function(dt)
        elapsed = elapsed + dt
        if elapsed >= seconds then
            conn:Disconnect()
            local ok, err = pcall(fn)
            if not ok then
                warn("[SITHRA] after hatasi: " .. tostring(err))
            end
        end
    end)
end

local VirtualUser = nil
local function getVirtualUser()
    if VirtualUser then
        return VirtualUser
    end
    pcall(function()
        VirtualUser = game:GetService("VirtualUser")
    end)
    return VirtualUser
end

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
    return
end

-- ====================================================================
-- AYARLAR
-- ====================================================================

local Settings = {
    Enabled = true,
    TeamCheck = false,
    EspFPS = IS_MOBILE and 20 or 30,
    EspMaxTargets = IS_MOBILE and 8 or 24,
    EspVisibleOnly = false,
    EspTeamColor = false,
    EspTargetHighlight = true,
    MaxDistance = IS_MOBILE and 550 or 800,
    TextSize = 14,
    Color = Color3.fromRGB(0, 162, 255),

    Box = true,
    Fill = false,
    Name = true,
    Health = true,
    Distance = true,
    Tool = false,
    Skeleton = false,
    Tracer = false,
    HeadDot = false,
    CornerBox = false,
    DisplayName = false,
    HealthText = false,

    Chams = false,
    ChamsTransparency = 0.55,

    Rainbow = false,
    Watermark = false,
    Notifications = true,

    Aimbot = false,
    RecoilControl = false,
    RecoilStrength = 80,
    AimbotMode = "Crosshair",
    AimbotSticky = true,
    AimbotAutoFire = false,
    AimbotAutoDelay = 120,
    AimbotFOV = 140,
    AimbotRange = 500,
    AimbotSmooth = 55,
    AimbotHead = false,
    AimbotTeamCheck = false,
    AimbotWallCheck = false,
    AimbotPredict = 100,
    AimbotProjectileSpeed = 0,
    AimbotPingLead = true,
    AimbotSnapFire = true,
    AimbotHardLock = false,
    AimbotMarker = false,
    AimbotHuman = false,
    AimbotReaction = 120,
    AimbotJitter = 0.4,
    ThirdPerson = false,
    FreeMouse = false,

    Triggerbot = false,
    TriggerFOV = 18,
    TriggerRange = 500,
    TriggerDelay = 90,
    TriggerTeamCheck = false,
    TriggerWallCheck = false,

    Spinbot = false,
    SpinCamera = false,
    SpinSpeed = 720,

    Fullbright = false,
    AntiAFK = false,

    UiEffects = true,
    UiClock = true,
    UiScale = 100,
}

local Keybinds = {
    Gui = Enum.KeyCode.RightShift,
    Aimbot = Enum.KeyCode.Minus,
    FreeMouse = Enum.KeyCode.Equals,
    Trigger = Enum.KeyCode.T,
    Panic = Enum.KeyCode.End,
}

local DEFAULT_KEYBINDS = {
    Gui = Enum.KeyCode.RightShift,
    Aimbot = Enum.KeyCode.Minus,
    FreeMouse = Enum.KeyCode.Equals,
    Trigger = Enum.KeyCode.T,
    Panic = Enum.KeyCode.End,
}

local DEFAULT_SETTINGS = {}
for k, v in pairs(Settings) do
    DEFAULT_SETTINGS[k] = v
end

local running = true

local uiScaleFactor = Settings.UiScale / 100
local uiScaleApplyToken = 0
local applyInterfaceScale

-- ====================================================================
-- EXECUTOR TESPITI
-- ====================================================================

local executorName = ""
pcall(function()
    local name = nil
    if type(identifyexecutor) == "function" then
        name = identifyexecutor()
    end
    if (not name or name == "") and type(getexecutorname) == "function" then
        name = getexecutorname()
    end
    executorName = tostring(name or "")
end)

-- ====================================================================
-- GUVENLI MOD
-- Xeno/mobil: Tween, UIGradient, Stats ve Highlight devre disi.
-- Calisan 5.0-Xeno surumu de bu dort API'yi bilerek kullanmiyordu.
-- ====================================================================

local SAFE_MODE = IS_MOBILE
pcall(function()
    local lower = string.lower(executorName or "")
    if string.find(lower, "xeno", 1, true) then
        SAFE_MODE = true
    end
    local env = getgenv()
    if env and env.SITHRA_SAFE_MODE ~= nil then
        SAFE_MODE = env.SITHRA_SAFE_MODE and true or false
    end
end)

if SAFE_MODE then
    Settings.EspFPS = math.min(Settings.EspFPS, 20)
    Settings.EspMaxTargets = math.min(Settings.EspMaxTargets, 8)
    Settings.MaxDistance = math.min(Settings.MaxDistance, 600)
    Settings.UiEffects = false
    Settings.Chams = false
    DEFAULT_SETTINGS.EspFPS = Settings.EspFPS
    DEFAULT_SETTINGS.EspMaxTargets = Settings.EspMaxTargets
    DEFAULT_SETTINGS.MaxDistance = Settings.MaxDistance
    DEFAULT_SETTINGS.UiEffects = false
    DEFAULT_SETTINGS.Chams = false
end

-- Tween sarmalayici: guvenli modda anlik uygular, TweenService'e gitmez.
local FAKE_CONN = { Disconnect = function() end }
local function tween(instance, info, props)
    if SAFE_MODE then
        for k, v in pairs(props) do
            pcall(function()
                instance[k] = v
            end)
        end
        return {
            Play = function() end,
            Cancel = function() end,
            Completed = {
                Connect = function(_, fn)
                    if type(fn) == "function" then
                        local ok, err = pcall(fn)
                        if not ok then
                            warn("[SITHRA] tween callback: " .. tostring(err))
                        end
                    end
                    return FAKE_CONN
                end,
            },
        }
    end
    return TweenService:Create(instance, info, props)
end

pcall(function()
    local env = getgenv()
    if env then
        env.SITHRA_SAFE_MODE = SAFE_MODE
    end
end)

-- ====================================================================
-- CIZIM MODU
-- ESP her zaman ScreenGui tabanlidir. Drawing API'ye hic dokunulmaz;
-- Xeno ve benzeri executorlarda harici overlay cokmesini onler.
-- ====================================================================

local guiEspMode = true

local SITHRA_BUILD = "4.9-full"
print(string.format(
    "[SITHRA] build %s | executor: %s | mod: GUI",
    SITHRA_BUILD,
    executorName ~= "" and executorName or "?"
))
print(string.format(
    "[SITHRA] profil: %s | ESP %d FPS / %d hedef | guvenli mod: %s",
    IS_MOBILE and "mobil" or "masaustu",
    Settings.EspFPS,
    Settings.EspMaxTargets,
    SAFE_MODE and "acik" or "kapali"
))

if not game:IsLoaded() then
    warn("[SITHRA] Oyun henuz yuklenmedi. Yukleme bitince scripti tekrar calistir.")
    return
end

-- ====================================================================
-- CIKIM TEMIZLIGI (yeniden calistirmada cift cizim olmasin)
-- ====================================================================

pcall(function()
    local env = getgenv()
    if env and type(env.SITHRA_ESP_Cleanup) == "function" then
        env.SITHRA_ESP_Cleanup()
    end
end)

-- ====================================================================
-- ESP CIZIM SISTEMI
-- ====================================================================

local highlights = {}
local visibleCount = 0
local ESP_MAX = 24

local lastAimPoint = nil
local lastAimName = nil
local lastAimDist = nil

local function project(cam, pos)
    local sp = cam:WorldToViewportPoint(pos)
    local x, y, z = sp.X, sp.Y, sp.Z
    if z > 0
        and x == x and y == y
        and math.abs(x) < 1e6
        and math.abs(y) < 1e6 then
        return sp
    end
    return nil
end

local function skeletonConnections(char)
    if char:FindFirstChild("UpperTorso") then
        return {
            { "Head", "UpperTorso" },
            { "UpperTorso", "LowerTorso" },
            { "UpperTorso", "LeftUpperArm" },
            { "LeftUpperArm", "LeftLowerArm" },
            { "LeftLowerArm", "LeftHand" },
            { "UpperTorso", "RightUpperArm" },
            { "RightUpperArm", "RightLowerArm" },
            { "RightLowerArm", "RightHand" },
            { "LowerTorso", "LeftUpperLeg" },
            { "LeftUpperLeg", "LeftLowerLeg" },
            { "LeftLowerLeg", "LeftFoot" },
            { "LowerTorso", "RightUpperLeg" },
            { "RightUpperLeg", "RightLowerLeg" },
            { "RightLowerLeg", "RightFoot" },
        }
    end
    return {
        { "Head", "Torso" },
        { "Torso", "Left Arm" },
        { "Torso", "Right Arm" },
        { "Torso", "Left Leg" },
        { "Torso", "Right Leg" },
    }
end
local renderGuiEsp = nil
local renderGuiAim = nil

local function render()
    local cam = Workspace.CurrentCamera
    if not cam then
        return
    end

    if renderGuiAim then
        renderGuiAim(cam)
    end
    if renderGuiEsp then
        renderGuiEsp(cam)
    end
end

local function refreshChams()
    -- Highlight guvenli modda tamamen kapali (Xeno cokme korumasi).
    if SAFE_MODE then
        return
    end
    -- Chams kapaliyken ve hic Highlight yokken oyuncu listesini tarama.
    if not Settings.Chams and next(highlights) == nil then
        return
    end
    for _, plr in ipairs(Players:GetPlayers()) do
        local char = plr.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local teamOk = true
        if Settings.TeamCheck and plr.Team ~= nil and LocalPlayer.Team ~= nil then
            teamOk = plr.Team ~= LocalPlayer.Team
        end
        local want = Settings.Enabled
            and Settings.Chams
            and plr ~= LocalPlayer
            and char ~= nil
            and hum ~= nil
            and hum.Health > 0
            and teamOk

        local h = char and highlights[char]
        if want and char then
            if not h then
                h = Instance.new("Highlight")
                h.Name = "SITHRA_Chams"
                h.Parent = char
                highlights[char] = h
            end
            h.FillColor = Settings.Color
            h.FillTransparency = Settings.ChamsTransparency
            h.OutlineColor = Settings.Color
            h.OutlineTransparency = 0.6
            h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        elseif h then
            h:Destroy()
            highlights[char] = nil
        end
    end

    for char, h in pairs(highlights) do
        if not char.Parent then
            pcall(function()
                h:Destroy()
            end)
            highlights[char] = nil
        end
    end
end

-- ====================================================================
-- AIMBOT
-- ====================================================================

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function wallBlocked(origin, part, char)
    local filter = { char }
    if LocalPlayer.Character then
        table.insert(filter, LocalPlayer.Character)
    end
    rayParams.FilterDescendantsInstances = filter
    local hit = Workspace:Raycast(origin, part.Position - origin, rayParams)
    return hit ~= nil
end

local pingMs = 0
local pingNextAt = 0

-- Stats servisi yerine Player:GetNetworkPing kullanilir. Xeno/Android'de
-- Stats.Network erisimi istemciyi cokertiyordu.
local function getPingMs()
    local now = os.clock()
    if now >= pingNextAt then
        pingNextAt = now + 1
        local ok, value = pcall(function()
            return LocalPlayer:GetNetworkPing()
        end)
        if ok and type(value) == "number" and value == value then
            pingMs = math.clamp(value * 1000, 0, 1000)
        end
    end
    return pingMs
end

local function getPingSeconds()
    return getPingMs() / 1000
end

local aimLockName = nil
local aimLockUntil = 0

local function getAimPosition(cam)
    local me = LocalPlayer
    local camPos = cam.CFrame.Position
    local center = cam.ViewportSize * 0.5
    local bestPos, bestPart, bestScore = nil, nil, math.huge
    local bestName, bestDist, bestChar = nil, nil, nil
    local now = os.clock()
    local mode = Settings.AimbotMode
    local wantHead = Settings.AimbotHead

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= me then
            local char = plr.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local teamOk = true
            if Settings.AimbotTeamCheck and plr.Team ~= nil and me.Team ~= nil then
                teamOk = plr.Team ~= me.Team
            end
            if teamOk and char and hum and hum.Health > 0 then
                local part
                if wantHead then
                    part = char:FindFirstChild("Head")
                end
                part = part
                    or char:FindFirstChild("UpperTorso")
                    or char:FindFirstChild("Torso")
                    or char:FindFirstChild("HumanoidRootPart")
                if part then
                    local dist = (camPos - part.Position).Magnitude
                    if dist > 0.5 and dist <= Settings.AimbotRange then
                        local screenPos, onScreen = cam:WorldToViewportPoint(part.Position)
                        if onScreen and screenPos.Z > 0 then
                            local dx = screenPos.X - center.X
                            local dy = screenPos.Y - center.Y
                            local cross = math.sqrt(dx * dx + dy * dy)
                            if cross <= Settings.AimbotFOV then
                                local visible = true
                                if Settings.AimbotWallCheck then
                                    visible = not wallBlocked(camPos, part, char)
                                end
                                if visible then
                                    local score
                                    if mode == "Distance" then
                                        score = dist
                                    elseif mode == "Health" then
                                        score = hum.Health * 2 + cross * 0.01
                                    else
                                        score = cross
                                    end
                                    if Settings.AimbotSticky
                                        and aimLockName
                                        and now < aimLockUntil
                                        and plr.Name == aimLockName then
                                        score = score * 0.72
                                    end
                                    if score < bestScore then
                                        bestScore = score
                                        bestPos = part.Position
                                        bestPart = part
                                        bestName = plr.Name
                                        bestDist = dist
                                        bestChar = char
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    if bestPos then
        if Settings.AimbotPredict > 0 and bestPart then
            local hrp = bestChar and bestChar:FindFirstChild("HumanoidRootPart")
            local vel = (hrp or bestPart).AssemblyLinearVelocity
            local travel = 0
            local proj = Settings.AimbotProjectileSpeed or 0
            if proj > 0 then
                travel = bestDist / proj
            end
            if Settings.AimbotPingLead then
                travel = travel + getPingSeconds() * 0.5
            end
            travel = math.clamp(travel, 0, 0.6)
            local lead = vel * (travel * (Settings.AimbotPredict / 100))
            if lead.Magnitude > 12 then
                lead = lead.Unit * 12
            end
            bestPos = bestPos + lead
        end
        lastAimPoint = bestPos
        lastAimName = bestName
        lastAimDist = bestDist
        aimLockName = bestName
        aimLockUntil = now + 0.45
        return bestPos, bestPart
    end

    lastAimPoint = nil
    lastAimName = nil
    lastAimDist = nil
    if now > aimLockUntil then
        aimLockName = nil
    end
    return nil
end

-- ====================================================================
-- TRIGGERBOT
-- ====================================================================

local function getTriggerTarget(cam)
    local me = LocalPlayer
    local camPos = cam.CFrame.Position
    local center = cam.ViewportSize * 0.5
    local best, bestDist = nil, Settings.TriggerFOV

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= me then
            local char = plr.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local teamOk = true
            if Settings.TriggerTeamCheck and plr.Team ~= nil and me.Team ~= nil then
                teamOk = plr.Team ~= me.Team
            end
            if teamOk and char and hum and hum.Health > 0 then
                for _, part in ipairs(char:GetChildren()) do
                    if part:IsA("BasePart") then
                        local dist = (camPos - part.Position).Magnitude
                        if dist <= Settings.TriggerRange then
                            local sp, onScreen = cam:WorldToViewportPoint(part.Position)
                            if onScreen and sp.Z > 0 then
                                local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                                if d <= bestDist then
                                    local clear = true
                                    if Settings.TriggerWallCheck then
                                        clear = not wallBlocked(camPos, part, char)
                                    end
                                    if clear then
                                        best = part
                                        bestDist = d
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    return best
end

local function executorClick()
    local env
    pcall(function()
        env = getgenv()
    end)

    local click = (env and type(env.mouse1click) == "function" and env.mouse1click)
        or (type(mouse1click) == "function" and mouse1click)
    if click then
        local ok = pcall(click)
        if ok then
            return true
        end
    end

    local press = (env and type(env.mouse1press) == "function" and env.mouse1press)
        or (type(mouse1press) == "function" and mouse1press)
    local release = (env and type(env.mouse1release) == "function" and env.mouse1release)
        or (type(mouse1release) == "function" and mouse1release)
    if press and release then
        pcall(press)
        pcall(release)
        return true
    end

    return false
end

local function virtualInputClick()
    local ok, vim = pcall(function()
        return game:GetService("VirtualInputManager")
    end)
    if not (ok and vim) then
        return false
    end
    local cam = Workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1, 1)
    local x = math.floor(vp.X * 0.5)
    local y = math.floor(vp.Y * 0.5)
    local down = pcall(function()
        vim:SendMouseButtonEvent(x, y, 0, true, game, 1)
    end)
    pcall(function()
        vim:SendMouseButtonEvent(x, y, 0, false, game, 1)
    end)
    return down
end

local triggerFlip = false
local function doTriggerClick(cam, part)
    triggerFlip = not triggerFlip

    local char = LocalPlayer.Character
    local tool = char and char:FindFirstChildOfClass("Tool")
    if tool and triggerFlip then
        local ok = pcall(function()
            tool:Activate()
        end)
        if ok then
            return
        end
    end

    if executorClick() then
        return
    end
    if virtualInputClick() then
        return
    end

    local vu = getVirtualUser()
    if vu then
        local vp = cam.ViewportSize
        local pos = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
        if part then
            local sp = cam:WorldToViewportPoint(part.Position)
            pos = Vector2.new(
                math.clamp(sp.X, 1, vp.X - 1),
                math.clamp(sp.Y, 1, vp.Y - 1)
            )
        end
        pcall(function()
            vu:ClickButton1(pos, cam.CFrame)
        end)
    end

    if tool then
        pcall(function()
            tool:Activate()
        end)
    end
end

local humanTarget, humanLockAt = nil, 0
local triggerNext = 0
local aimNextFire = 0

local defaultCameraMode = LocalPlayer.CameraMode
local defaultMinZoom = LocalPlayer.CameraMinZoomDistance
local defaultMaxZoom = LocalPlayer.CameraMaxZoomDistance
local thirdApplied = false
local freeMouseApplied = false

local aimBound = false

-- ====================================================================
-- RECOIL CONTROL
-- Kamera yukari tepme yaptiginda bunun bir kismini ayni karede geri
-- bastirir. Tool.Activated mobilde de kisa bir ates penceresi acar.
-- ====================================================================

local recoilLastPitch = nil
local recoilActiveUntil = 0
local recoilToolConns = {}
local recoilCharConn = nil
local recoilCharAddedConn = nil

local function recoilPulse()
    recoilActiveUntil = math.max(recoilActiveUntil, os.clock() + 0.22)
end

local function clearRecoilTools()
    for _, c in ipairs(recoilToolConns) do
        pcall(function()
            c:Disconnect()
        end)
    end
    recoilToolConns = {}
    if recoilCharConn then
        pcall(function()
            recoilCharConn:Disconnect()
        end)
        recoilCharConn = nil
    end
end

local function watchRecoilTool(tool)
    if not tool or not tool:IsA("Tool") then
        return
    end
    table.insert(recoilToolConns, tool.Activated:Connect(recoilPulse))
end

local function bindRecoilCharacter(char)
    clearRecoilTools()
    recoilLastPitch = nil
    if not char then
        return
    end
    for _, child in ipairs(char:GetChildren()) do
        if child:IsA("Tool") then
            watchRecoilTool(child)
        end
    end
    recoilCharConn = char.ChildAdded:Connect(function(child)
        if child:IsA("Tool") then
            watchRecoilTool(child)
        end
    end)
end

bindRecoilCharacter(LocalPlayer.Character)
recoilCharAddedConn = LocalPlayer.CharacterAdded:Connect(bindRecoilCharacter)

local function aimStep(deltaTime)
    if not running then
        return
    end

    local cam = Workspace.CurrentCamera
    if not cam then
        return
    end
    local dt = deltaTime or (1 / 60)

    -- 3. sahis kamera zorlamasi
    if Settings.ThirdPerson then
        if not thirdApplied then
            thirdApplied = true
            defaultCameraMode = LocalPlayer.CameraMode
            defaultMinZoom = LocalPlayer.CameraMinZoomDistance
            defaultMaxZoom = LocalPlayer.CameraMaxZoomDistance
            pcall(function()
                LocalPlayer.CameraMode = Enum.CameraMode.Classic
                LocalPlayer.CameraMinZoomDistance = math.max(defaultMinZoom, 10)
                LocalPlayer.CameraMaxZoomDistance = math.max(defaultMaxZoom, 12)
            end)
        elseif LocalPlayer.CameraMode ~= Enum.CameraMode.Classic then
            LocalPlayer.CameraMode = Enum.CameraMode.Classic
        end
        if LocalPlayer.CameraMinZoomDistance < 10 then
            LocalPlayer.CameraMinZoomDistance = 10
        end
        if LocalPlayer.CameraMaxZoomDistance < 12 then
            LocalPlayer.CameraMaxZoomDistance = 12
        end
    elseif thirdApplied then
        thirdApplied = false
        pcall(function()
            LocalPlayer.CameraMode = defaultCameraMode
            LocalPlayer.CameraMinZoomDistance = defaultMinZoom
            LocalPlayer.CameraMaxZoomDistance = defaultMaxZoom
        end)
    end

    -- fare kilidi kapali (serbest imlec)
    if Settings.FreeMouse then
        freeMouseApplied = true
        UIS.MouseBehavior = Enum.MouseBehavior.Default
        if not UIS.MouseIconEnabled then
            UIS.MouseIconEnabled = true
        end
    elseif freeMouseApplied then
        freeMouseApplied = false
        pcall(function()
            UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
        end)
    end

    -- SPINBOT
    if Settings.Spinbot then
        if Settings.SpinCamera then
            cam.CFrame = cam.CFrame * CFrame.Angles(0, math.rad(Settings.SpinSpeed) * dt, 0)
        else
            local spChar = LocalPlayer.Character
            local spHrp = spChar and spChar:FindFirstChild("HumanoidRootPart")
            if spHrp then
                spHrp.CFrame = spHrp.CFrame * CFrame.Angles(0, math.rad(Settings.SpinSpeed) * dt, 0)
            end
        end
    end

    -- GERI TEPME KONTROLU
    -- Aimbot acikken kamera zaten hedefe kilitlendigi icin carpismamasi
    -- adina devre disi kalir.
    if Settings.RecoilControl and not Settings.Aimbot then
        local rChar = LocalPlayer.Character
        local rHum = rChar and rChar:FindFirstChildOfClass("Humanoid")
        local look = cam.CFrame.LookVector
        local pitch = math.asin(math.clamp(look.Y, -1, 1))

        local firing = false
        pcall(function()
            firing = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
        end)
        firing = firing or os.clock() < recoilActiveUntil

        if firing and rHum and rHum.Health > 0 then
            if recoilLastPitch then
                local delta = pitch - recoilLastPitch
                if delta > 0.0006 then
                    local strength = math.clamp(Settings.RecoilStrength / 100, 0, 1)
                    local counter = delta * strength
                    cam.CFrame = cam.CFrame * CFrame.Angles(-counter, 0, 0)
                    pitch = pitch - counter
                end
            end
            recoilLastPitch = pitch
        else
            recoilLastPitch = pitch
        end
    else
        recoilLastPitch = nil
    end

    -- TRIGGERBOT
    if Settings.Triggerbot and not UIS:GetFocusedTextBox() then
        local now = os.clock()
        if now >= triggerNext then
            local triggerPart = getTriggerTarget(cam)
            if triggerPart then
                triggerNext = now + math.max(0.01, (Settings.TriggerDelay / 1000) * (0.8 + math.random() * 0.4))
                doTriggerClick(cam, triggerPart)
            else
                triggerNext = now + 0.03
            end
        end
    end

    -- kamera tabanli aim (fare kilidi yok)
    if Settings.Aimbot then
        local target, targetPart = getAimPosition(cam)
        if target then
            local now = os.clock()
            local goal = CFrame.lookAt(cam.CFrame.Position, target)
            local baseAlpha = 1 - math.clamp(Settings.AimbotSmooth / 100, 0, 0.98)
            local alpha = math.clamp(
                1 - (1 - baseAlpha) ^ math.max(0.1, dt * 60),
                0.01,
                1
            )
            local locked = true
            if Settings.AimbotSnapFire then
                local firingNow = false
                pcall(function()
                    firingNow = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
                end)
                if firingNow or Settings.AimbotAutoFire then
                    alpha = math.max(alpha, 0.85)
                end
            end
            if Settings.AimbotHuman then
                if humanTarget ~= lastAimName then
                    humanTarget = lastAimName
                    humanLockAt = now + (Settings.AimbotReaction / 1000) * (0.6 + math.random() * 0.8)
                end
                if now < humanLockAt then
                    goal = nil
                    locked = false
                else
                    local jitter = math.rad(Settings.AimbotJitter)
                    goal = goal * CFrame.Angles(
                        math.sin(now * 7.1) * jitter,
                        math.cos(now * 5.7) * jitter,
                        0
                    )
                    alpha = math.clamp(alpha * (0.7 + math.random() * 0.6), 0.02, 1)
                end
            else
                humanTarget = nil
            end
            if Settings.AimbotHardLock then
                alpha = 1
            end
            if goal then
                cam.CFrame = cam.CFrame:Lerp(goal, alpha)
            end
            if locked and Settings.AimbotAutoFire and not Settings.Triggerbot and targetPart then
                if now >= aimNextFire then
                    aimNextFire = now + math.max(0.03, Settings.AimbotAutoDelay / 1000)
                    if goal then
                        cam.CFrame = goal
                    end
                    doTriggerClick(cam, targetPart)
                end
            end
        else
            humanTarget = nil
        end
    else
        humanTarget = nil
    end
end

local function ensureAimStep()
    if aimBound then
        return
    end
    local ok = pcall(function()
        RunService:BindToRenderStep(
            "SITHRA_AIM",
            Enum.RenderPriority.Camera.Value + 1,
            aimStep
        )
    end)
    aimBound = ok
end

local function stopAimStep()
    if not aimBound then
        return
    end
    aimBound = false
    pcall(function()
        RunService:UnbindFromRenderStep("SITHRA_AIM")
    end)
end

-- ====================================================================
-- EKSTRA OZELLIKLER
-- ====================================================================

local lightSaved = nil

local function applyFullbright(on)
    if on then
        if not lightSaved then
            lightSaved = {
                Ambient = Lighting.Ambient,
                OutdoorAmbient = Lighting.OutdoorAmbient,
                Brightness = Lighting.Brightness,
                ClockTime = Lighting.ClockTime,
                FogEnd = Lighting.FogEnd,
            }
        end
        pcall(function()
            Lighting.Ambient = Color3.fromRGB(178, 178, 178)
            Lighting.OutdoorAmbient = Color3.fromRGB(178, 178, 178)
            Lighting.Brightness = 2
            Lighting.ClockTime = 14
            Lighting.FogEnd = 100000
        end)
    elseif lightSaved then
        pcall(function()
            Lighting.Ambient = lightSaved.Ambient
            Lighting.OutdoorAmbient = lightSaved.OutdoorAmbient
            Lighting.Brightness = lightSaved.Brightness
            Lighting.ClockTime = lightSaved.ClockTime
            Lighting.FogEnd = lightSaved.FogEnd
        end)
        lightSaved = nil
    end
end

LocalPlayer.Idled:Connect(function()
    if not running or not Settings.AntiAFK then
        return
    end
    local vu = getVirtualUser()
    if vu then
        pcall(function()
            vu:CaptureController()
            vu:ClickButton2(Vector2.new(0, 0))
        end)
    end
end)

-- ====================================================================
-- ARAYUZ
-- ====================================================================

local C = {
    bg = Color3.fromRGB(13, 15, 20),
    panel = Color3.fromRGB(19, 22, 29),
    row = Color3.fromRGB(23, 26, 33),
    stroke = Color3.fromRGB(44, 49, 59),
    text = Color3.fromRGB(232, 236, 242),
    sub = Color3.fromRGB(138, 146, 160),
    off = Color3.fromRGB(40, 44, 54),
}

local guiBuildYield = SAFE_MODE and 20 or 0
local guiBuildCount = 0
local buildingGui = true

local function inst(class, props)
    -- Guvenli modda UIGradient hic olusturulmaz; Xeno'da gradyan
    -- katmani cokme sebebi olabiliyor. Cagiran kod property yazabilsin
    -- diye kucuk bir vekil tablo donuyoruz.
    if SAFE_MODE and class == "UIGradient" then
        return {
            Color = props.Color,
            Transparency = props.Transparency,
            Offset = Vector2.new(0, 0),
            Rotation = props.Rotation or 0,
            Enabled = false,
            Parent = props.Parent,
        }
    end
    local o = Instance.new(class)
    for k, v in pairs(props) do
        if k ~= "Parent" then
            o[k] = v
        end
    end
    if props.Parent then
        o.Parent = props.Parent
    end
    if buildingGui and guiBuildYield > 0 then
        guiBuildCount = guiBuildCount + 1
        if guiBuildCount % guiBuildYield == 0 then
            -- Xeno'da tek karede 700+ GUI nesnesi kurmak ANR/cokme
            -- uretebiliyor; insaati kareler arasina bol.
            RunService.Heartbeat:Wait()
        end
    end
    return o
end

local function getGuiParent()
    -- Tum executorlarda en guvenli katman: PlayerGui.
    -- gethui/CoreGui/syn.protect_gui kullanilmaz.
    return LocalPlayer:FindFirstChildOfClass("PlayerGui")
end

local guiParent = getGuiParent()
if not guiParent then
    warn("[SITHRA] PlayerGui bulunamadi. Oyun tamamen yuklendikten sonra tekrar calistir.")
    return
end

pcall(function()
    local old = guiParent:FindFirstChild("SITHRA_ESP")
    if old then
        old:Destroy()
    end
end)

local screen = inst("ScreenGui", {
    Name = "SITHRA_ESP",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 9999,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
local parentOk = pcall(function()
    screen.Parent = guiParent
end)
if not parentOk or not screen.Parent then
    warn("[SITHRA] Arayuz PlayerGui'ye yerlestirilemedi.")
    pcall(function()
        screen:Destroy()
    end)
    return
end
print("[SITHRA] asama 1/6: ScreenGui yerlesti")

-- ====================================================================
-- GUI ESP (tum executorlar)
-- Drawing API yerine ScreenGui cerceveleri kullanir.
-- ====================================================================

local guiEspLayer = nil
local guiAimLayer = nil
local guiCache = {}
local guiEspNextDraw = 0
local guiEspStartAt = os.clock() + (SAFE_MODE and 2.5 or 0.4)
local guiAimCircle = nil
local guiAimStroke = nil
local guiAimMarker = nil
local guiAimMarkerStroke = nil
local guiAimInfo = nil
local guiTriggerDot = nil

if guiEspMode then
    guiEspLayer = inst("Frame", {
        Name = "ESP_Layer",
        BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1),
        ZIndex = 1,
        Parent = screen,
    })
    guiAimLayer = inst("Frame", {
        Name = "Aim_Layer",
        BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1),
        ZIndex = 3,
        Parent = screen,
    })

    guiAimCircle = inst("Frame", {
        Name = "AimCircle",
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1,
        Visible = false,
        ZIndex = 3,
        Parent = guiAimLayer,
    })
    inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = guiAimCircle })
    guiAimStroke = inst("UIStroke", {
        Thickness = 1.5,
        Color = Settings.Color,
        Transparency = 0.25,
        Parent = guiAimCircle,
    })

    guiAimMarker = inst("Frame", {
        Name = "AimMarker",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Size = UDim2.fromOffset(14, 14),
        BackgroundTransparency = 1,
        Visible = false,
        ZIndex = 4,
        Parent = guiAimLayer,
    })
    inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = guiAimMarker })
    guiAimMarkerStroke = inst("UIStroke", {
        Thickness = 2,
        Color = Settings.Color,
        Parent = guiAimMarker,
    })

    guiAimInfo = inst("TextLabel", {
        Name = "AimInfo",
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0, 0.5),
        Size = UDim2.fromOffset(170, 16),
        Font = Enum.Font.Gotham,
        TextSize = 12,
        Text = "",
        TextXAlignment = Enum.TextXAlignment.Left,
        TextColor3 = Settings.Color,
        Visible = false,
        ZIndex = 4,
        Parent = guiAimLayer,
    })
    inst("UIStroke", {
        Thickness = 1,
        Color = Color3.fromRGB(0, 0, 0),
        Transparency = 0.2,
        Parent = guiAimInfo,
    })

    guiTriggerDot = inst("Frame", {
        Name = "TriggerDot",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Size = UDim2.fromOffset(5, 5),
        BackgroundColor3 = Color3.fromRGB(255, 70, 90),
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 4,
        Parent = guiAimLayer,
    })
    inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = guiTriggerDot })
end

local function guiLine(root, thickness, z)
    return inst("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Size = UDim2.fromOffset(0, thickness or 1),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = z or 2,
        Parent = root,
    })
end

local function guiLabel(root, size, bold, anchorY)
    local t = inst("TextLabel", {
        AnchorPoint = Vector2.new(0.5, anchorY or 0),
        Size = UDim2.fromOffset(260, size + 4),
        BackgroundTransparency = 1,
        Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham,
        TextSize = size,
        Text = "",
        TextColor3 = Color3.fromRGB(255, 255, 255),
        Visible = false,
        ZIndex = 3,
        Parent = root,
    })
    if SAFE_MODE then
        -- UIStroke yerine yerlesik metin konturu: mobilde daha ucuz.
        t.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
        t.TextStrokeTransparency = 0.35
    else
        inst("UIStroke", {
            Thickness = 1,
            Color = Color3.fromRGB(0, 0, 0),
            Transparency = 0.35,
            Parent = t,
        })
    end
    return t
end

local function createGuiBucket()
    local b = { skel = {}, corners = {} }
    b.root = inst("Frame", {
        Name = "Target",
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(0, 0),
        ClipsDescendants = false,
        ZIndex = 1,
        Parent = guiEspLayer,
    })
    local root = b.root

    b.box = inst("Frame", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 2,
        Parent = root,
    })
    b.stroke = inst("UIStroke", {
        Thickness = 1,
        Color = Settings.Color,
        Parent = b.box,
    })

    b.fill = inst("Frame", {
        BackgroundColor3 = Settings.Color,
        BackgroundTransparency = 0.82,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 1,
        Parent = root,
    })

    b.tracer = guiLine(root, 1, 1)

    b.headDot = inst("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = Settings.Color,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 2,
        Parent = root,
    })
    inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = b.headDot })

    b.hpBg = inst("Frame", {
        BackgroundColor3 = Color3.fromRGB(10, 12, 16),
        BackgroundTransparency = 0.45,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 2,
        Parent = root,
    })
    b.hp = inst("Frame", {
        BackgroundColor3 = Color3.fromRGB(0, 230, 140),
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 3,
        Parent = root,
    })

    b.name = guiLabel(root, 14, true, 1)
    b.dist = guiLabel(root, 12, false, 0)
    b.tool = guiLabel(root, 12, false, 0)
    b.hpText = guiLabel(root, 12, false, 0)
    b.hpText.AnchorPoint = Vector2.new(0, 0)
    b.hpText.TextXAlignment = Enum.TextXAlignment.Left

    return b
end

local function cornerLine(b, idx)
    local l = b.corners[idx]
    if not l then
        l = guiLine(b.root, 2, 2)
        b.corners[idx] = l
    end
    return l
end

local function hideGuiBucket(b)
    if not b then
        return
    end
    b.box.Visible = false
    b.fill.Visible = false
    b.name.Visible = false
    b.dist.Visible = false
    b.tool.Visible = false
    b.hpBg.Visible = false
    b.hp.Visible = false
    b.hpText.Visible = false
    b.tracer.Visible = false
    b.headDot.Visible = false
    for _, l in ipairs(b.skel) do
        l.Visible = false
    end
    for _, l in ipairs(b.corners) do
        l.Visible = false
    end
end

local function setGuiLine(line, ax, ay, bx, by, thickness, color, transparency)
    local dx, dy = bx - ax, by - ay
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 0.8 then
        line.Visible = false
        return
    end
    line.Position = UDim2.fromOffset((ax + bx) * 0.5, (ay + by) * 0.5)
    line.Size = UDim2.fromOffset(len, thickness)
    line.Rotation = math.deg(math.atan2(dy, dx))
    line.BackgroundColor3 = color
    line.BackgroundTransparency = transparency or 0
    line.Visible = true
end

local function drawGuiPlayer(b, cam, plr, char, hum, head, hrp, dist)
    hideGuiBucket(b)

    local topPos = head.Position + Vector3.new(0, math.max(head.Size.Y * 0.5, 0.3), 0)
    local bottomPos = hrp.Position - Vector3.new(0, 3, 0)
    local hWorld = (topPos - bottomPos).Magnitude
    if hWorld < 0.5 then
        return false
    end

    local half = (hWorld * 0.62) * 0.5
    local right = cam.CFrame.RightVector
    local tl = project(cam, topPos - right * half)
    local tr = project(cam, topPos + right * half)
    local br = project(cam, bottomPos + right * half)
    local bl = project(cam, bottomPos - right * half)
    if not (tl and tr and br and bl) then
        return false
    end

    local minX = math.min(tl.X, tr.X, br.X, bl.X)
    local maxX = math.max(tl.X, tr.X, br.X, bl.X)
    local minY = math.min(tl.Y, tr.Y, br.Y, bl.Y)
    local maxY = math.max(tl.Y, tr.Y, br.Y, bl.Y)
    if maxX - minX < 2 or maxY - minY < 2 then
        return false
    end

    local color = Settings.Color
    if Settings.EspTeamColor then
        local tc = plr.TeamColor
        if tc then
            color = tc.Color
        end
    end
    local locked = Settings.EspTargetHighlight and Settings.Aimbot and lastAimName == plr.Name
    if locked then
        color = Color3.fromRGB(255, 88, 120)
    end
    local ts = Settings.TextSize
    local w, h = maxX - minX, maxY - minY

    -- KUTU / KOSE
    if Settings.Box then
        if Settings.CornerBox then
            local corners = { tl, tr, br, bl }
            for i = 1, 4 do
                local a = corners[i]
                local c = corners[(i % 4) + 1]
                local dx, dy = c.X - a.X, c.Y - a.Y
                local len = math.sqrt(dx * dx + dy * dy)
                if len > 1 then
                    local seg = math.min(22, math.max(6, len * 0.22))
                    local ux, uy = dx / len, dy / len
                    local l1 = cornerLine(b, (i - 1) * 2 + 1)
                    local l2 = cornerLine(b, (i - 1) * 2 + 2)
                    setGuiLine(l1, a.X, a.Y, a.X + ux * seg, a.Y + uy * seg, locked and 3 or 2, color, 0)
                    setGuiLine(l2, c.X, c.Y, c.X - ux * seg, c.Y - uy * seg, locked and 3 or 2, color, 0)
                end
            end
        else
            b.box.Position = UDim2.fromOffset(minX, minY)
            b.box.Size = UDim2.fromOffset(w, h)
            b.stroke.Color = color
            b.stroke.Transparency = 0
            b.stroke.Thickness = locked and 2 or 1
            b.box.Visible = true
        end
    end

    -- TRACER
    if Settings.Tracer then
        local vp = cam.ViewportSize
        setGuiLine(b.tracer, vp.X * 0.5, vp.Y, (bl.X + br.X) * 0.5, maxY, 1, color, 0.65)
    end

    -- KAFA NOKTASI
    if Settings.HeadDot then
        local hp = project(cam, head.Position)
        if hp then
            local dotSize = locked and 8 or 6
            b.headDot.Size = UDim2.fromOffset(dotSize, dotSize)
            b.headDot.Position = UDim2.fromOffset(hp.X, hp.Y)
            b.headDot.BackgroundColor3 = color
            b.headDot.Visible = true
        end
    end

    -- DOLGU
    if Settings.Fill then
        b.fill.Position = UDim2.fromOffset(minX, minY)
        b.fill.Size = UDim2.fromOffset(w, h)
        b.fill.BackgroundColor3 = color
        b.fill.Visible = true
    end

    -- ISIM
    if Settings.Name then
        local t = b.name
        t.Text = Settings.DisplayName and plr.DisplayName or plr.Name
        t.TextSize = ts
        t.TextColor3 = color
        t.Size = UDim2.fromOffset(260, ts + 4)
        t.Position = UDim2.fromOffset((tl.X + tr.X) * 0.5, minY - 3)
        t.Visible = true
    end

    -- MESAFE
    if Settings.Distance then
        local t = b.dist
        t.Text = string.format("%dm", math.floor(dist))
        t.TextSize = math.floor(ts * 0.85)
        t.TextColor3 = Color3.fromRGB(235, 238, 244)
        t.Size = UDim2.fromOffset(260, t.TextSize + 4)
        t.Position = UDim2.fromOffset((bl.X + br.X) * 0.5, maxY + 2)
        t.Visible = true
    end

    -- SILAH
    if Settings.Tool then
        local tool = char:FindFirstChildOfClass("Tool")
        if tool then
            local t = b.tool
            local sub = math.floor(ts * 0.85)
            t.Text = tool.Name
            t.TextSize = sub
            t.TextColor3 = color
            t.Size = UDim2.fromOffset(260, sub + 4)
            t.Position = UDim2.fromOffset((bl.X + br.X) * 0.5, maxY + sub + 4)
            t.Visible = true
        end
    end

    -- SAGLIK CUBUGU
    if Settings.Health and hum.MaxHealth > 0 then
        local frac = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
        local barX = minX - 6
        local barH = math.max(h, 4)
        b.hpBg.Position = UDim2.fromOffset(barX, minY)
        b.hpBg.Size = UDim2.fromOffset(3, barH)
        b.hpBg.Visible = true
        b.hp.Position = UDim2.fromOffset(barX, minY + barH * (1 - frac))
        b.hp.Size = UDim2.fromOffset(3, math.max(barH * frac, 1))
        b.hp.BackgroundColor3 = Color3.fromHSV(frac * 0.33, 0.85, 1)
        b.hp.Visible = true
    end

    -- SAGLIK YAZISI
    if Settings.HealthText and hum.MaxHealth > 0 then
        local t = b.hpText
        t.Text = string.format("%d", math.floor(hum.Health))
        t.TextSize = math.floor(ts * 0.8)
        t.TextColor3 = Color3.fromRGB(235, 238, 244)
        t.Size = UDim2.fromOffset(60, t.TextSize + 4)
        t.Position = UDim2.fromOffset(minX + 4, minY + 2)
        t.Visible = true
    end

    -- ISKELET
    if Settings.Skeleton then
        local conns = skeletonConnections(char)
        local idx = 1
        for i = 1, #conns do
            local p1 = char:FindFirstChild(conns[i][1])
            local p2 = char:FindFirstChild(conns[i][2])
            if p1 and p2 and p1:IsA("BasePart") and p2:IsA("BasePart") then
                local s1 = project(cam, p1.Position)
                local s2 = project(cam, p2.Position)
                local line = b.skel[idx]
                if not line then
                    line = guiLine(b.root, 1, 2)
                    b.skel[idx] = line
                end
                idx = idx + 1
                if s1 and s2 then
                    setGuiLine(line, s1.X, s1.Y, s2.X, s2.Y, 1, color, 0.35)
                end
            end
        end
    end

    return true
end

renderGuiEsp = function(cam)
    if not guiEspLayer then
        return
    end

    local now = os.clock()
    if now < guiEspStartAt then
        return
    end
    if now < guiEspNextDraw then
        return
    end
    local fpsCap = SAFE_MODE and 20 or 120
    guiEspNextDraw = now + (1 / math.clamp(Settings.EspFPS or 30, 10, fpsCap))

    if not Settings.Enabled then
        for _, b in pairs(guiCache) do
            hideGuiBucket(b)
        end
        visibleCount = 0
        return
    end

    local camPos = cam.CFrame.Position
    local list = {}

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            local char = plr.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local head = char and char:FindFirstChild("Head")
            local hrp = char and (
                char:FindFirstChild("HumanoidRootPart")
                or char:FindFirstChild("UpperTorso")
                or char:FindFirstChild("Torso")
            )
            local teamOk = true
            if Settings.TeamCheck and plr.Team ~= nil and LocalPlayer.Team ~= nil then
                teamOk = plr.Team ~= LocalPlayer.Team
            end
            if teamOk and char and hum and head and hrp and hum.Health > 0 then
                local dist = (camPos - hrp.Position).Magnitude
                local visible = true
                if Settings.EspVisibleOnly then
                    visible = not wallBlocked(camPos, head, char)
                end
                if visible and dist <= Settings.MaxDistance then
                    list[#list + 1] = {
                        plr = plr,
                        char = char,
                        hum = hum,
                        head = head,
                        hrp = hrp,
                        dist = dist,
                    }
                end
            end
        end
    end

    table.sort(list, function(a, b)
        return a.dist < b.dist
    end)

    local seen = {}
    local count = 0
    local madeThisPass = 0
    local makeBudget = SAFE_MODE and 1 or 2

    local maxTargets = math.clamp(Settings.EspMaxTargets or ESP_MAX, 1, 64)
    if SAFE_MODE then
        maxTargets = math.min(maxTargets, 8)
    end
    for i = 1, math.min(#list, maxTargets) do
        local info = list[i]
        local b = guiCache[info.plr]
        if not b and madeThisPass < makeBudget then
            b = createGuiBucket()
            guiCache[info.plr] = b
            madeThisPass = madeThisPass + 1
        end
        if b then
            seen[info.plr] = true
            local ok, drawn = pcall(
                drawGuiPlayer,
                b,
                cam,
                info.plr,
                info.char,
                info.hum,
                info.head,
                info.hrp,
                info.dist
            )
            if ok and drawn then
                count = count + 1
            end
        end
    end

    visibleCount = count

    for plr, b in pairs(guiCache) do
        if not seen[plr] then
            -- Nesneyi yok etmek yerine sakla. Yok et/yeniden kur dongusu
            -- mobilde bellek ve GPU cokmesinin ana kaynagiydi.
            pcall(hideGuiBucket, b)
            if not plr.Parent then
                pcall(function()
                    b.root:Destroy()
                end)
                guiCache[plr] = nil
            end
        end
    end
end

renderGuiAim = function(cam)
    if not guiAimLayer then
        return
    end

    local vp = cam.ViewportSize

    if guiAimCircle then
        if Settings.Aimbot then
            local r = math.max(4, Settings.AimbotFOV)
            guiAimCircle.Size = UDim2.fromOffset(r * 2, r * 2)
            guiAimCircle.Position = UDim2.fromOffset(vp.X * 0.5, vp.Y * 0.5)
            guiAimStroke.Color = Settings.Color
            guiAimStroke.Transparency = 0.7 + math.sin(os.clock() * 2) * 0.08
            guiAimCircle.Visible = true
        else
            guiAimCircle.Visible = false
        end
    end

    local marker = nil
    if Settings.Aimbot and Settings.AimbotMarker and lastAimPoint then
        marker = project(cam, lastAimPoint)
    end

    if guiAimMarker then
        if marker then
            guiAimMarker.Position = UDim2.fromOffset(marker.X, marker.Y)
            guiAimMarker.Visible = true
            if guiAimMarkerStroke then
                guiAimMarkerStroke.Color = Settings.Color
            end
            if guiAimInfo then
                guiAimInfo.Text = string.format(
                    "%s  %dm",
                    lastAimName or "",
                    math.floor(lastAimDist or 0)
                )
                guiAimInfo.Position = UDim2.fromOffset(marker.X + 12, marker.Y)
                guiAimInfo.TextColor3 = Settings.Color
                guiAimInfo.Visible = true
            end
        else
            guiAimMarker.Visible = false
            if guiAimInfo then
                guiAimInfo.Visible = false
            end
        end
    end

    if guiTriggerDot then
        if Settings.Triggerbot then
            guiTriggerDot.Position = UDim2.fromOffset(vp.X * 0.5, vp.Y * 0.5)
            guiTriggerDot.Visible = true
        else
            guiTriggerDot.Visible = false
        end
    end
end

-- accent takip
local accentFns = {}
local function onAccent(fn)
    table.insert(accentFns, fn)
end
local function applyAccent()
    for _, fn in ipairs(accentFns) do
        pcall(fn)
    end
end

local savedColor = Settings.Color

local function ripple(btn)
    if SAFE_MODE then
        return
    end
    local size = math.max(btn.AbsoluteSize.X, btn.AbsoluteSize.Y)
    if size <= 1 then
        return
    end
    btn.ClipsDescendants = true
    local f = inst("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.new(0, 0, 0, 0),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BackgroundTransparency = 0.7,
        BorderSizePixel = 0,
        ZIndex = 20,
        Parent = btn,
    })
    inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = f })
    local tw = tween(f, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Size = UDim2.new(0, size * 1.6, 0, size * 1.6),
        BackgroundTransparency = 1,
    })
    tw:Play()
    tw.Completed:Connect(function()
        f:Destroy()
    end)
end

local toastHolder = inst("Frame", {
    AnchorPoint = Vector2.new(1, 1),
    Position = UDim2.new(1, -18, 1, -18),
    Size = UDim2.new(0, 250, 0, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
    ZIndex = 50,
    Parent = screen,
})
inst("UIListLayout", {
    Padding = UDim.new(0, 8),
    SortOrder = Enum.SortOrder.LayoutOrder,
    VerticalAlignment = Enum.VerticalAlignment.Bottom,
    Parent = toastHolder,
})

local toastOrder = 0
local function toast(title, text)
    if not Settings.Notifications then
        return
    end
    if not running or not screen or not screen.Parent then
        return
    end
    toastOrder = toastOrder + 1
    local card = inst("Frame", {
        Size = UDim2.new(0, 250, 0, 50),
        BackgroundColor3 = C.panel,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        LayoutOrder = toastOrder,
        Parent = toastHolder,
    })
    inst("UICorner", { CornerRadius = UDim.new(0, 8), Parent = card })
    local stroke = inst("UIStroke", {
        Color = Settings.Color,
        Thickness = 1,
        Transparency = 1,
        Parent = card,
    })
    local bar = inst("Frame", {
        Size = UDim2.new(0, 3, 1, -14),
        Position = UDim2.new(0, 8, 0, 7),
        BackgroundColor3 = Settings.Color,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Parent = card,
    })
    inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = bar })
    local titleLbl = inst("TextLabel", {
        Size = UDim2.new(1, -30, 0, 16),
        Position = UDim2.new(0, 18, 0, 7),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextColor3 = C.text,
        Text = title,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTransparency = 1,
        Parent = card,
    })
    local textLbl = inst("TextLabel", {
        Size = UDim2.new(1, -30, 0, 16),
        Position = UDim2.new(0, 18, 0, 25),
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextColor3 = C.sub,
        Text = text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTransparency = 1,
        Parent = card,
    })
    local scale = inst("UIScale", { Scale = 0.9, Parent = card })

    tween(card, TweenInfo.new(0.18), { BackgroundTransparency = 0.05 }):Play()
    tween(stroke, TweenInfo.new(0.18), { Transparency = 0.4 }):Play()
    tween(bar, TweenInfo.new(0.18), { BackgroundTransparency = 0 }):Play()
    tween(titleLbl, TweenInfo.new(0.18), { TextTransparency = 0 }):Play()
    tween(textLbl, TweenInfo.new(0.18), { TextTransparency = 0 }):Play()
    tween(scale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

    after(2.6, function()
        if not card.Parent then
            return
        end
        local out = tween(card, TweenInfo.new(0.2), { BackgroundTransparency = 1 })
        out:Play()
        tween(stroke, TweenInfo.new(0.2), { Transparency = 1 }):Play()
        tween(bar, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
        tween(titleLbl, TweenInfo.new(0.2), { TextTransparency = 1 }):Play()
        tween(textLbl, TweenInfo.new(0.2), { TextTransparency = 1 }):Play()
        tween(scale, TweenInfo.new(0.2), { Scale = 0.9 }):Play()
        out.Completed:Connect(function()
            card:Destroy()
        end)
    end)
end

local watermark = inst("Frame", {
    AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.new(0, 18, 1, -18),
    Size = UDim2.new(0, 280, 0, 26),
    BackgroundColor3 = C.panel,
    BackgroundTransparency = 0.15,
    BorderSizePixel = 0,
    Visible = not SAFE_MODE,
    ZIndex = 40,
    Parent = screen,
})
inst("UICorner", { CornerRadius = UDim.new(0, 6), Parent = watermark })
local wmStroke = inst("UIStroke", {
    Color = Settings.Color,
    Thickness = 1,
    Transparency = 0.55,
    Parent = watermark,
})
local wmDot = inst("Frame", {
    Size = UDim2.new(0, 6, 0, 6),
    Position = UDim2.new(0, 9, 0.5, -3),
    BackgroundColor3 = Settings.Color,
    BorderSizePixel = 0,
    Parent = watermark,
})
inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = wmDot })
local wmLabel = inst("TextLabel", {
    Size = UDim2.new(1, -24, 1, 0),
    Position = UDim2.new(0, 21, 0, 0),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold,
    TextSize = 10,
    TextColor3 = Color3.fromRGB(220, 225, 232),
    Text = "SITHRA",
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = watermark,
})
onAccent(function()
    wmStroke.Color = Settings.Color
    wmDot.BackgroundColor3 = Settings.Color
end)

watermark.Position = UDim2.new(0, -300, 1, -18)
tween(watermark, TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
    Position = UDim2.new(0, 18, 1, -18),
}):Play()

local window = inst("Frame", {
    Name = "Window",
    AnchorPoint = Vector2.new(0, 0),
    Position = UDim2.new(0.5, -180 * uiScaleFactor, 0.5, -235 * uiScaleFactor),
    Size = UDim2.new(0, 360, 0, 470),
    BackgroundColor3 = C.bg,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    Active = true,
    Visible = not SAFE_MODE,
    ZIndex = 10,
    Parent = screen,
})
inst("UICorner", { CornerRadius = UDim.new(0, 12), Parent = window })
local windowStroke = inst("UIStroke", {
    Color = Color3.fromRGB(255, 255, 255),
    Thickness = 1,
    Transparency = 0,
    Parent = window,
})
local strokeGradient = inst("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Settings.Color),
        ColorSequenceKeypoint.new(0.5, Settings.Color:Lerp(Color3.fromRGB(255, 255, 255), 0.45)),
        ColorSequenceKeypoint.new(1, Settings.Color),
    }),
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.45),
        NumberSequenceKeypoint.new(0.5, 0),
        NumberSequenceKeypoint.new(1, 0.45),
    }),
    Parent = windowStroke,
})
local winGradient = inst("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(19, 22, 31)),
        ColorSequenceKeypoint.new(0.55, Color3.fromRGB(13, 15, 21)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(8, 10, 15)),
    }),
    Rotation = 115,
    Parent = window,
})

-- ust bar
local topbar = inst("Frame", {
    Size = UDim2.new(1, 0, 0, 50),
    BackgroundColor3 = C.panel,
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Active = true,
    Parent = window,
})
local header = inst("Frame", {
    Size = UDim2.new(1, 0, 0, 50),
    BackgroundColor3 = C.panel,
    BackgroundTransparency = 0,
    BorderSizePixel = 0,
    Active = true,
    ClipsDescendants = true,
    ZIndex = 1,
    Parent = topbar,
})
inst("UICorner", { CornerRadius = UDim.new(0, 12), Parent = header })
inst("Frame", {
    Size = UDim2.new(1, 0, 0, 24),
    Position = UDim2.new(0, 0, 1, -24),
    BackgroundColor3 = C.panel,
    BorderSizePixel = 0,
    ZIndex = 2,
    Parent = header,
})

local shine = inst("Frame", {
    Size = UDim2.new(0, 80, 1, 20),
    Position = UDim2.new(0, -120, 0, -10),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BorderSizePixel = 0,
    Rotation = 16,
    ZIndex = 2,
    Parent = header,
})
inst("UIGradient", {
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.5, 0.85),
        NumberSequenceKeypoint.new(1, 1),
    }),
    Parent = shine,
})
if SAFE_MODE then
    shine.Visible = false
end
local headerGrad = inst("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(28, 32, 42)),
        ColorSequenceKeypoint.new(0.5, C.panel),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(15, 18, 24)),
    }),
    Rotation = 0,
    Parent = header,
})

local title = inst("TextLabel", {
    Size = UDim2.new(0, 0, 0, 20),
    Position = UDim2.new(0, 16, 0, 15),
    AutomaticSize = Enum.AutomaticSize.X,
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold,
    TextSize = 16,
    TextColor3 = C.text,
    Text = "SITHRA",
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 3,
    Parent = header,
})
local titleGrad = inst("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.6, Settings.Color:Lerp(Color3.fromRGB(255, 255, 255), 0.4)),
        ColorSequenceKeypoint.new(1, Settings.Color),
    }),
    Rotation = 0,
    Parent = title,
})
local badge = inst("Frame", {
    Size = UDim2.new(0, 24, 0, 16),
    Position = UDim2.new(0, 84, 0, 17),
    BackgroundColor3 = Settings.Color,
    BackgroundTransparency = 0.82,
    ZIndex = 3,
    Parent = header,
})
inst("UICorner", { CornerRadius = UDim.new(0, 4), Parent = badge })
local badgeText = inst("TextLabel", {
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold,
    TextSize = 9,
    TextColor3 = Settings.Color,
    Text = "V4",
    ZIndex = 4,
    Parent = badge,
})
local clockLbl = inst("TextLabel", {
    Size = UDim2.new(0, 48, 0, 16),
    Position = UDim2.new(1, -148, 0, 17),
    BackgroundTransparency = 1,
    Font = Enum.Font.Gotham,
    TextSize = 11,
    TextColor3 = C.sub,
    Text = "00:00",
    TextXAlignment = Enum.TextXAlignment.Right,
    ZIndex = 3,
    Parent = header,
})

local function topButton(glyph, x)
    local btn = inst("TextButton", {
        Size = UDim2.new(0, 26, 0, 26),
        Position = UDim2.new(1, x, 0, 12),
        BackgroundTransparency = 1,
        Text = glyph,
        Font = Enum.Font.GothamBold,
        TextSize = 15,
        TextColor3 = C.sub,
        ZIndex = 4,
        Parent = header,
    })
    inst("UICorner", { CornerRadius = UDim.new(0, 6), Parent = btn })
    btn.MouseEnter:Connect(function()
        btn.BackgroundTransparency = 0.85
        btn.BackgroundColor3 = C.stroke
        btn.TextColor3 = C.text
    end)
    btn.MouseLeave:Connect(function()
        btn.BackgroundTransparency = 1
        btn.TextColor3 = C.sub
    end)
    btn.MouseButton1Click:Connect(function()
        ripple(btn)
    end)
    return btn
end

local closeBtn = topButton("x", -36)
local minBtn = topButton("-", -66)
local panicBtn = topButton("!", -96)
closeBtn.MouseEnter:Connect(function()
    closeBtn.TextColor3 = Color3.fromRGB(255, 90, 110)
end)
panicBtn.MouseEnter:Connect(function()
    panicBtn.TextColor3 = Color3.fromRGB(255, 90, 110)
end)
panicBtn.MouseLeave:Connect(function()
    panicBtn.TextColor3 = C.sub
end)

inst("Frame", {
    Size = UDim2.new(1, -32, 0, 1),
    Position = UDim2.new(0, 16, 0, 50),
    BackgroundColor3 = C.stroke,
    BackgroundTransparency = 0.4,
    BorderSizePixel = 0,
    Parent = window,
})

-- sekmeler
local tabBar = inst("Frame", {
    Size = UDim2.new(1, -32, 0, 34),
    Position = UDim2.new(0, 16, 0, 54),
    BackgroundTransparency = 1,
    Parent = window,
})

local tabButtons, pages = {}, {}
local tabIndicator
local currentTab = 1
local function switchTab(active)
    currentTab = active
    for i, btn in ipairs(tabButtons) do
        btn.TextColor3 = (i == active) and C.text or C.sub
    end
    for i, page in ipairs(pages) do
        page.Visible = (i == active)
    end
    local activePage = pages[active]
    if activePage then
        activePage.Position = UDim2.new(0, 10, 0, 0)
        tween(activePage, TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
            Position = UDim2.new(0, 0, 0, 0),
        }):Play()
    end
    if tabIndicator then
        tween(tabIndicator, TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
            Position = UDim2.new(0, (active - 1) * 82, 0, 3),
        }):Play()
    end
end

local pageHolder = inst("Frame", {
    Size = UDim2.new(1, 0, 1, -126),
    Position = UDim2.new(0, 0, 0, 94),
    BackgroundTransparency = 1,
    Parent = window,
})

local function addPage(index)
    local page = inst("ScrollingFrame", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = C.stroke,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        Visible = (index == 1),
        Parent = pageHolder,
    })
    inst("UIPadding", {
        PaddingLeft = UDim.new(0, 16),
        PaddingRight = UDim.new(0, 10),
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 8),
        Parent = page,
    })
    inst("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 2),
        Parent = page,
    })
    pages[index] = page
    return page
end

for i, name in ipairs({ "Gorsel", "Aimbot", "Ekstra", "Ayarlar" }) do
    local btn = inst("TextButton", {
        Size = UDim2.new(0, 78, 1, 0),
        Position = UDim2.new(0, (i - 1) * 82, 0, 0),
        BackgroundTransparency = 1,
        Text = name,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        TextColor3 = (i == 1) and C.text or C.sub,
        ZIndex = 2,
        Parent = tabBar,
    })
    tabButtons[i] = btn
    btn.MouseButton1Click:Connect(function()
        ripple(btn)
        switchTab(i)
    end)
    btn.MouseEnter:Connect(function()
        if currentTab ~= i then
            tween(btn, TweenInfo.new(0.15), { TextColor3 = C.text }):Play()
        end
    end)
    btn.MouseLeave:Connect(function()
        if currentTab ~= i then
            tween(btn, TweenInfo.new(0.15), { TextColor3 = C.sub }):Play()
        end
    end)
end

tabIndicator = inst("Frame", {
    Size = UDim2.new(0, 78, 0, 28),
    Position = UDim2.new(0, 0, 0, 3),
    BackgroundColor3 = Settings.Color,
    BackgroundTransparency = 0.86,
    BorderSizePixel = 0,
    ZIndex = 1,
    Parent = tabBar,
})
inst("UICorner", { CornerRadius = UDim.new(0, 8), Parent = tabIndicator })
local tabStroke = inst("UIStroke", {
    Color = Settings.Color,
    Thickness = 1,
    Transparency = 0.55,
    Parent = tabIndicator,
})
onAccent(function()
    if tabIndicator then
        tabIndicator.BackgroundColor3 = Settings.Color
        tabStroke.Color = Settings.Color
    end
end)

local page1 = addPage(1) -- Gorsel
local page3 = addPage(2) -- Aimbot
local page4 = addPage(3) -- Ekstra
local page2 = addPage(4) -- Ayarlar

print("[SITHRA] asama 2/6: pencere ve sekmeler hazir")

-- widget fabrikalari
local order = 0
local toggleByLabel = {}
local sliderByLabel = {}
local choiceByLabel = {}

local function sectionLabel(parent, text)
    order = order + 1
    local holder = inst("Frame", {
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundTransparency = 1,
        LayoutOrder = order,
        Parent = parent,
    })
    local tick = inst("Frame", {
        Size = UDim2.new(0, 3, 0, 14),
        Position = UDim2.new(0, 0, 1, -9),
        BackgroundColor3 = Settings.Color,
        BorderSizePixel = 0,
        Parent = holder,
    })
    inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = tick })
    inst("TextLabel", {
        Size = UDim2.new(1, -22, 1, 0),
        Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        TextColor3 = C.sub,
        Text = text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Bottom,
        Parent = holder,
    })
    onAccent(function()
        tick.BackgroundColor3 = Settings.Color
    end)
    return holder
end

local toggleRegistry = {}

local function createToggle(parent, label, value, changed, keepOnPanic)
    order = order + 1
    local row = inst("Frame", {
        Size = UDim2.new(1, 0, 0, 34),
        BackgroundColor3 = C.row,
        BackgroundTransparency = 1,
        LayoutOrder = order,
        Parent = parent,
    })
    inst("UICorner", { CornerRadius = UDim.new(0, 6), Parent = row })
    inst("TextLabel", {
        Size = UDim2.new(1, -62, 1, 0),
        Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        TextColor3 = C.text,
        Text = label,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })
    local sw = inst("Frame", {
        Size = UDim2.new(0, 36, 0, 20),
        Position = UDim2.new(1, -46, 0.5, -10),
        BackgroundColor3 = C.off,
        BorderSizePixel = 0,
        Parent = row,
    })
    inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = sw })
    local swStroke = inst("UIStroke", {
        Color = Settings.Color,
        Thickness = 1,
        Transparency = 1,
        Parent = sw,
    })
    local knob = inst("Frame", {
        Size = UDim2.new(0, 16, 0, 16),
        Position = UDim2.new(0, 2, 0, 2),
        BackgroundColor3 = C.sub,
        BorderSizePixel = 0,
        Parent = sw,
    })
    inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = knob })
    local knobStroke = inst("UIStroke", {
        Color = Settings.Color,
        Thickness = 1,
        Transparency = 1,
        Parent = knob,
    })

    local state = not not value
    local ti = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

    local function paint(animate)
        local bg = state and Settings.Color or C.off
        local pos = state and UDim2.new(1, -18, 0, 2) or UDim2.new(0, 2, 0, 2)
        local knobColor = state and Color3.fromRGB(255, 255, 255) or C.sub
        local stroke = state and 0.3 or 1
        local knobStrokeT = state and 0.05 or 1
        if animate then
            tween(sw, ti, { BackgroundColor3 = bg }):Play()
            tween(knob, ti, { Position = pos, BackgroundColor3 = knobColor }):Play()
            tween(swStroke, ti, { Transparency = stroke }):Play()
            tween(knobStroke, ti, { Transparency = knobStrokeT }):Play()
        else
            sw.BackgroundColor3 = bg
            knob.Position = pos
            knob.BackgroundColor3 = knobColor
            swStroke.Transparency = stroke
            knobStroke.Transparency = knobStrokeT
        end
    end

    local btn = inst("TextButton", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = "",
        Parent = row,
    })

    local function set(v, animate)
        state = not not v
        paint(animate)
        if changed then
            changed(state)
        end
    end

    btn.MouseButton1Click:Connect(function()
        ripple(btn)
        set(not state, true)
    end)
    btn.MouseEnter:Connect(function()
        tween(row, TweenInfo.new(0.15), { BackgroundTransparency = 0.55 }):Play()
    end)
    btn.MouseLeave:Connect(function()
        tween(row, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
    end)
    onAccent(function()
        swStroke.Color = Settings.Color
        knobStroke.Color = Settings.Color
        if state then
            sw.BackgroundColor3 = Settings.Color
        end
    end)

    paint(false)
    table.insert(toggleRegistry, { set = set, get = function()
        return state
    end, keep = keepOnPanic })
    local handle = { Set = set, Get = function()
        return state
    end }
    toggleByLabel[label] = handle
    return handle
end
local function createSlider(parent, label, min, max, value, step, changed)
    order = order + 1
    local row = inst("Frame", {
        Size = UDim2.new(1, 0, 0, 48),
        BackgroundColor3 = C.row,
        BackgroundTransparency = 1,
        LayoutOrder = order,
        Parent = parent,
    })
    inst("UICorner", { CornerRadius = UDim.new(0, 6), Parent = row })
    inst("TextLabel", {
        Size = UDim2.new(0.62, 0, 0, 18),
        Position = UDim2.new(0, 10, 0, 3),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        TextColor3 = C.text,
        Text = label,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })
    local valueBox = inst("Frame", {
        Size = UDim2.new(0, 50, 0, 18),
        Position = UDim2.new(1, -60, 0, 3),
        BackgroundColor3 = C.off,
        BackgroundTransparency = 0.3,
        BorderSizePixel = 0,
        Parent = row,
    })
    inst("UICorner", { CornerRadius = UDim.new(0, 5), Parent = valueBox })
    local valueLbl = inst("TextLabel", {
        Size = UDim2.new(1, -8, 1, 0),
        Position = UDim2.new(0, 4, 0, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextColor3 = Settings.Color,
        Text = tostring(value),
        TextXAlignment = Enum.TextXAlignment.Center,
        Parent = valueBox,
    })
    local track = inst("Frame", {
        Size = UDim2.new(1, -20, 0, 6),
        Position = UDim2.new(0, 10, 0, 34),
        BackgroundColor3 = C.off,
        BorderSizePixel = 0,
        Active = true,
        Parent = row,
    })
    inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = track })
    local fill = inst("Frame", {
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BorderSizePixel = 0,
        Parent = track,
    })
    inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = fill })
    local fillGrad = inst("UIGradient", {
        Color = ColorSequence.new(Settings.Color, Settings.Color:Lerp(Color3.fromRGB(255, 255, 255), 0.4)),
        Parent = fill,
    })
    if SAFE_MODE then
        fill.BackgroundColor3 = Settings.Color
    end
    local knob = inst("Frame", {
        Size = UDim2.new(0, 14, 0, 14),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BorderSizePixel = 0,
        Parent = track,
    })
    inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = knob })
    local knobStroke = inst("UIStroke", {
        Color = Settings.Color,
        Thickness = 2,
        Transparency = 0.15,
        Parent = knob,
    })

    row.MouseEnter:Connect(function()
        tween(row, TweenInfo.new(0.15), { BackgroundTransparency = 0.65 }):Play()
    end)
    row.MouseLeave:Connect(function()
        tween(row, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
    end)

    local current = value
    local function fmt(v)
        if step and step < 1 then
            return string.format("%.1f", v)
        end
        return tostring(v)
    end

    local function setValue(v, fire)
        v = math.clamp(v, min, max)
        if step and step > 0 then
            v = math.floor(v / step + 0.5) * step
        end
        current = v
        local alpha = (v - min) / (max - min)
        fill.Size = UDim2.new(alpha, 0, 1, 0)
        knob.Position = UDim2.new(alpha, 0, 0.5, 0)
        valueLbl.Text = fmt(v)
        if fire and changed then
            changed(v)
        end
    end

    local dragging = false
    local function fromX(px)
        local abs = track.AbsolutePosition.X
        local w = track.AbsoluteSize.X
        if w <= 0 then
            return
        end
        setValue(min + (max - min) * math.clamp((px - abs) / w, 0, 1), true)
    end

    track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            fromX(input.Position.X)
        end
    end)
    UIS.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            fromX(input.Position.X)
        end
    end)
    UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
    onAccent(function()
        if SAFE_MODE then
            fill.BackgroundColor3 = Settings.Color
        else
            fillGrad.Color = ColorSequence.new(Settings.Color, Settings.Color:Lerp(Color3.fromRGB(255, 255, 255), 0.4))
        end
        knobStroke.Color = Settings.Color
        valueLbl.TextColor3 = Settings.Color
    end)

    setValue(value, false)
    if changed then
        changed(value)
    end
    local handle = { Set = setValue }
    sliderByLabel[label] = handle
    return handle
end

local function createChoice(parent, label, options, current, changed)
    order = order + 1
    local row = inst("Frame", {
        Size = UDim2.new(1, 0, 0, 38),
        BackgroundColor3 = C.row,
        BackgroundTransparency = 1,
        LayoutOrder = order,
        Parent = parent,
    })
    inst("UICorner", { CornerRadius = UDim.new(0, 6), Parent = row })
    inst("TextLabel", {
        Size = UDim2.new(0.52, 0, 1, 0),
        Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        TextColor3 = C.text,
        Text = label,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })
    local btn = inst("TextButton", {
        Size = UDim2.new(0, 132, 0, 24),
        Position = UDim2.new(1, -142, 0.5, -12),
        BackgroundColor3 = C.off,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        TextColor3 = Settings.Color,
        Text = "",
        TextTruncate = Enum.TextTruncate.AtEnd,
        Parent = row,
    })
    inst("UICorner", { CornerRadius = UDim.new(0, 6), Parent = btn })
    local stroke = inst("UIStroke", {
        Color = Settings.Color,
        Thickness = 1,
        Transparency = 0.45,
        Parent = btn,
    })

    local state = current
    local function labelFor(v)
        for _, opt in ipairs(options) do
            if opt.value == v then
                return opt.label
            end
        end
        return tostring(v)
    end
    local function paint()
        btn.Text = labelFor(state)
    end
    local function set(v, fire)
        state = v
        paint()
        if fire and changed then
            changed(v)
        end
    end

    btn.MouseButton1Click:Connect(function()
        ripple(btn)
        local idx = 1
        for i, opt in ipairs(options) do
            if opt.value == state then
                idx = i
                break
            end
        end
        set(options[(idx % #options) + 1].value, true)
    end)
    onAccent(function()
        btn.TextColor3 = Settings.Color
        stroke.Color = Settings.Color
    end)

    paint()
    local handle = { Set = set, Get = function()
        return state
    end }
    choiceByLabel[label] = handle
    return handle
end

-- ====================================================================
-- SAYFA 1 - GORSEL
-- ====================================================================

sectionLabel(page1, "DURUM")

order = order + 1
local statCard = inst("Frame", {
    Size = UDim2.new(1, 0, 0, 74),
    BackgroundColor3 = C.panel,
    BackgroundTransparency = 0.2,
    BorderSizePixel = 0,
    LayoutOrder = order,
    Parent = page1,
})
inst("UICorner", { CornerRadius = UDim.new(0, 9), Parent = statCard })
local statStroke = inst("UIStroke", {
    Color = C.stroke,
    Thickness = 1,
    Transparency = 0.35,
    Parent = statCard,
})
local statLabels = {}
for i, data in ipairs({ { "FPS", "fps" }, { "PING", "ping" }, { "OYUNCU", "players" }, { "HEDEF", "target" } }) do
    local cell = inst("Frame", {
        Size = UDim2.new(0.25, 0, 1, 0),
        Position = UDim2.new((i - 1) * 0.25, 0, 0, 0),
        BackgroundTransparency = 1,
        Parent = statCard,
    })
    if i > 1 then
        inst("Frame", {
            Size = UDim2.new(0, 1, 0, 34),
            Position = UDim2.new(0, 0, 0, 8),
            BackgroundColor3 = C.stroke,
            BackgroundTransparency = 0.4,
            BorderSizePixel = 0,
            Parent = cell,
        })
    end
    local val = inst("TextLabel", {
        Size = UDim2.new(1, 0, 0, 22),
        Position = UDim2.new(0, 0, 0, 9),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = (data[2] == "target") and 11 or 15,
        TextColor3 = C.text,
        Text = "--",
        TextXAlignment = Enum.TextXAlignment.Center,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Parent = cell,
    })
    inst("TextLabel", {
        Size = UDim2.new(1, 0, 0, 12),
        Position = UDim2.new(0, 0, 0, 33),
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextSize = 8,
        TextColor3 = C.sub,
        Text = data[1],
        TextXAlignment = Enum.TextXAlignment.Center,
        Parent = cell,
    })
    statLabels[data[2]] = val
end
local sparkHolder = inst("Frame", {
    Size = UDim2.new(1, -20, 0, 10),
    Position = UDim2.new(0, 10, 0, 58),
    BackgroundTransparency = 1,
    ClipsDescendants = true,
    Parent = statCard,
})
local sparkBars = {}
for i = 1, 26 do
    local bar = inst("Frame", {
        Size = UDim2.new(0.022, 0, 0, 1),
        Position = UDim2.new((i - 1) * 0.038, 0, 1, 0),
        AnchorPoint = Vector2.new(0, 1),
        BackgroundColor3 = Settings.Color,
        BackgroundTransparency = 0.65,
        BorderSizePixel = 0,
        Parent = sparkHolder,
    })
    inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = bar })
    sparkBars[i] = bar
end
local fpsHistory = {}
onAccent(function()
    statStroke.Color = Settings.Color
    for _, bar in ipairs(sparkBars) do
        bar.BackgroundColor3 = Settings.Color
    end
end)

sectionLabel(page1, "ESP OGELLERI")

createToggle(page1, "ESP Acik", Settings.Enabled, function(v)
    Settings.Enabled = v
end)
createToggle(page1, "Kutu", Settings.Box, function(v)
    Settings.Box = v
end)
createToggle(page1, "Dolgu", Settings.Fill, function(v)
    Settings.Fill = v
end)
createToggle(page1, "Isim", Settings.Name, function(v)
    Settings.Name = v
end)
createToggle(page1, "Saglik", Settings.Health, function(v)
    Settings.Health = v
end)
createToggle(page1, "Mesafe", Settings.Distance, function(v)
    Settings.Distance = v
end)
createToggle(page1, "Silah", Settings.Tool, function(v)
    Settings.Tool = v
end)
createToggle(page1, "Iskelet", Settings.Skeleton, function(v)
    Settings.Skeleton = v
end)
createToggle(page1, "Chams", Settings.Chams, function(v)
    if v and SAFE_MODE then
        Settings.Chams = false
        local h = toggleByLabel["Chams"]
        if h then
            h.Set(false, true)
        end
        toast("Chams", "Guvenli modda Highlight kapali.")
        return
    end
    Settings.Chams = v
    pcall(refreshChams)
end)
createToggle(page1, "Tracer", Settings.Tracer, function(v)
    Settings.Tracer = v
end)
createToggle(page1, "Kafa Noktasi", Settings.HeadDot, function(v)
    Settings.HeadDot = v
end)
createToggle(page1, "Kose Stili", Settings.CornerBox, function(v)
    Settings.CornerBox = v
end)
createToggle(page1, "Display Name", Settings.DisplayName, function(v)
    Settings.DisplayName = v
end)
createToggle(page1, "Saglik Yazisi", Settings.HealthText, function(v)
    Settings.HealthText = v
end)

sectionLabel(page1, "PERFORMANS")

createSlider(page1, "ESP FPS", 15, 60, Settings.EspFPS, 5, function(v)
    Settings.EspFPS = v
end)
createSlider(page1, "Maks Hedef", 4, 64, Settings.EspMaxTargets, 4, function(v)
    Settings.EspMaxTargets = v
end)
createToggle(page1, "Sadece Gorunen", Settings.EspVisibleOnly, function(v)
    Settings.EspVisibleOnly = v
end)
createToggle(page1, "Takim Rengi", Settings.EspTeamColor, function(v)
    Settings.EspTeamColor = v
end)
createToggle(page1, "Hedef Vurgusu", Settings.EspTargetHighlight, function(v)
    Settings.EspTargetHighlight = v
end)

print("[SITHRA] asama 3/6: gorsel sekmesi hazir")

-- ====================================================================
-- SAYFA 3 - AIMBOT
-- ====================================================================

sectionLabel(page3, "AIMBOT")

local aimToggle = createToggle(page3, "Aimbot  ( - )", Settings.Aimbot, function(v)
    Settings.Aimbot = v
end)
createSlider(page3, "Aimbot FOV", 20, 400, Settings.AimbotFOV, 5, function(v)
    Settings.AimbotFOV = v
end)
createSlider(page3, "Aimbot Mesafe", 50, 1000, Settings.AimbotRange, 50, function(v)
    Settings.AimbotRange = v
end)
createSlider(page3, "Yumusatma", 0, 95, Settings.AimbotSmooth, 5, function(v)
    Settings.AimbotSmooth = v
end)
createSlider(page3, "Tahmin", 0, 100, Settings.AimbotPredict, 5, function(v)
    Settings.AimbotPredict = v
end)
createSlider(page3, "Mermi Hizi", 0, 3000, Settings.AimbotProjectileSpeed, 50, function(v)
    Settings.AimbotProjectileSpeed = v
end)
createToggle(page3, "Ping Telafisi", Settings.AimbotPingLead, function(v)
    Settings.AimbotPingLead = v
end)
createToggle(page3, "Ates Aninda Hizlan", Settings.AimbotSnapFire, function(v)
    Settings.AimbotSnapFire = v
end)
createToggle(page3, "Aninda Kilit", Settings.AimbotHardLock, function(v)
    Settings.AimbotHardLock = v
end)
createToggle(page3, "Insancil Aimbot", Settings.AimbotHuman, function(v)
    Settings.AimbotHuman = v
end)
createSlider(page3, "Tepki Suresi (ms)", 0, 500, Settings.AimbotReaction, 10, function(v)
    Settings.AimbotReaction = v
end)
createSlider(page3, "Titreme (derece)", 0, 2, Settings.AimbotJitter, 0.1, function(v)
    Settings.AimbotJitter = v
end)
createToggle(page3, "Kafa Vurusu", Settings.AimbotHead, function(v)
    Settings.AimbotHead = v
end)
createToggle(page3, "Takim Arkadasi Kontrolu", Settings.AimbotTeamCheck, function(v)
    Settings.AimbotTeamCheck = v
end)
createToggle(page3, "Duvar Kontrolu", Settings.AimbotWallCheck, function(v)
    Settings.AimbotWallCheck = v
end)
createToggle(page3, "Hedef Isareti", Settings.AimbotMarker, function(v)
    Settings.AimbotMarker = v
end)
createChoice(page3, "Hedef Modu", {
    { value = "Crosshair", label = "Nisan" },
    { value = "Distance", label = "Mesafe" },
    { value = "Health", label = "Dusuk HP" },
}, Settings.AimbotMode, function(v)
    Settings.AimbotMode = v
end)
createToggle(page3, "Sabit Hedef", Settings.AimbotSticky, function(v)
    Settings.AimbotSticky = v
end)
createToggle(page3, "Otomatik Ates", Settings.AimbotAutoFire, function(v)
    Settings.AimbotAutoFire = v
end)
createSlider(page3, "Ates Gecikmesi", 30, 500, Settings.AimbotAutoDelay, 10, function(v)
    Settings.AimbotAutoDelay = v
end)

sectionLabel(page3, "GERI TEPME")

createToggle(page3, "Recoil Control", Settings.RecoilControl, function(v)
    Settings.RecoilControl = v
end)
createSlider(page3, "Recoil Gucu", 0, 100, Settings.RecoilStrength, 5, function(v)
    Settings.RecoilStrength = v
end)

sectionLabel(page3, "KAMERA")

createToggle(page3, "3. Sahis Kamera", Settings.ThirdPerson, function(v)
    Settings.ThirdPerson = v
end)
local freeMouseToggle = createToggle(page3, "Mouse Serbest  ( + )", Settings.FreeMouse, function(v)
    Settings.FreeMouse = v
end)

order = order + 1
inst("TextLabel", {
    Size = UDim2.new(1, 0, 0, 64),
    BackgroundTransparency = 1,
    Font = Enum.Font.Gotham,
    TextSize = 11,
    TextColor3 = C.sub,
    Text = "-  : Aimbot ac/kapa\n+  : Mouse serbest\nT  : Triggerbot\nRShift : Arayuz",
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
    LayoutOrder = order,
    Parent = page3,
})

-- ====================================================================
-- SAYFA 4 - EKSTRA
-- ====================================================================

sectionLabel(page4, "SALDIRI")

local triggerToggle = createToggle(page4, "Triggerbot", Settings.Triggerbot, function(v)
    Settings.Triggerbot = v
end)
createSlider(page4, "Trigger FOV", 2, 60, Settings.TriggerFOV, 1, function(v)
    Settings.TriggerFOV = v
end)
createSlider(page4, "Trigger Mesafe", 50, 1000, Settings.TriggerRange, 50, function(v)
    Settings.TriggerRange = v
end)
createSlider(page4, "Trigger Gecikme (ms)", 0, 400, Settings.TriggerDelay, 10, function(v)
    Settings.TriggerDelay = v
end)
createToggle(page4, "Trigger Takim Kontrolu", Settings.TriggerTeamCheck, function(v)
    Settings.TriggerTeamCheck = v
end)
createToggle(page4, "Trigger Duvar Kontrolu", Settings.TriggerWallCheck, function(v)
    Settings.TriggerWallCheck = v
end)

sectionLabel(page4, "SPINBOT")

createToggle(page4, "Spinbot", Settings.Spinbot, function(v)
    Settings.Spinbot = v
end)
createToggle(page4, "Kamera Spin", Settings.SpinCamera, function(v)
    Settings.SpinCamera = v
end)
createSlider(page4, "Spin Hizi", 90, 3600, Settings.SpinSpeed, 30, function(v)
    Settings.SpinSpeed = v
end)

sectionLabel(page4, "DUNYA")

createToggle(page4, "Fullbright", Settings.Fullbright, function(v)
    Settings.Fullbright = v
    applyFullbright(v)
end)
createToggle(page4, "Anti-AFK", Settings.AntiAFK, function(v)
    Settings.AntiAFK = v
end)

order = order + 1
inst("TextLabel", {
    Size = UDim2.new(1, 0, 0, 58),
    BackgroundTransparency = 1,
    Font = Enum.Font.Gotham,
    TextSize = 11,
    TextColor3 = C.sub,
    Text = "T : Triggerbot\nEnd : Panik (tumunu kapat)\nSpinbot modeli karakteri dondurur.\nKamera Spin kamerayi dondurur.",
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
    LayoutOrder = order,
    Parent = page4,
})

print("[SITHRA] asama 4/6: aimbot ve ekstra sekmeleri hazir")

-- ====================================================================
-- SAYFA 2 - AYARLAR
-- ====================================================================

sectionLabel(page2, "GENEL")

createToggle(page2, "Takim Kontrolu", Settings.TeamCheck, function(v)
    Settings.TeamCheck = v
end)
createToggle(page2, "Gokkusagi", Settings.Rainbow, function(v)
    Settings.Rainbow = v
    if v then
        savedColor = Settings.Color
    else
        Settings.Color = savedColor
        applyAccent()
    end
end, true)
createToggle(page2, "Watermark", Settings.Watermark, function(v)
    Settings.Watermark = v
end, true)
createToggle(page2, "Bildirimler", Settings.Notifications, function(v)
    Settings.Notifications = v
end, true)
createToggle(page2, "Arayuz Efektleri", Settings.UiEffects, function(v)
    Settings.UiEffects = v
    shine.Visible = v and not SAFE_MODE
    if not v then
        winGradient.Offset = Vector2.new(0, 0)
    end
end, true)
createToggle(page2, "Saat", Settings.UiClock, function(v)
    Settings.UiClock = v
    clockLbl.Visible = v
end, true)
createSlider(page2, "Arayuz Olcegi", 75, 130, Settings.UiScale, 5, function(v)
    Settings.UiScale = v
    uiScaleFactor = v / 100
    uiScaleApplyToken = uiScaleApplyToken + 1
    local token = uiScaleApplyToken
    after(0.2, function()
        if token == uiScaleApplyToken and applyInterfaceScale then
            applyInterfaceScale()
        end
    end)
end)
createSlider(page2, "Maksimum Mesafe", 100, 2000, Settings.MaxDistance, 50, function(v)
    Settings.MaxDistance = v
end)
createSlider(page2, "Yazi Boyutu", 10, 22, Settings.TextSize, 1, function(v)
    Settings.TextSize = v
end)

sectionLabel(page2, "RENK PALETI")

local palette = {
    Color3.fromRGB(0, 162, 255),
    Color3.fromRGB(255, 64, 96),
    Color3.fromRGB(0, 230, 140),
    Color3.fromRGB(180, 90, 255),
    Color3.fromRGB(255, 190, 0),
    Color3.fromRGB(255, 120, 0),
    Color3.fromRGB(0, 230, 230),
    Color3.fromRGB(255, 70, 200),
    Color3.fromRGB(240, 240, 240),
    Color3.fromRGB(150, 155, 170),
    Color3.fromRGB(90, 120, 255),
    Color3.fromRGB(140, 230, 0),
}

order = order + 1
local colorRow = inst("Frame", {
    Size = UDim2.new(1, 0, 0, 70),
    BackgroundTransparency = 1,
    LayoutOrder = order,
    Parent = page2,
})

local swatches = {}
local hueKnob, hueHex, hueTrack

local function hexOf(c)
    return string.format(
        "#%02X%02X%02X",
        math.floor(c.R * 255 + 0.5),
        math.floor(c.G * 255 + 0.5),
        math.floor(c.B * 255 + 0.5)
    )
end

local function clearSwatchSelection()
    for _, s in ipairs(swatches) do
        s.stroke.Color = Color3.fromRGB(20, 22, 28)
        s.stroke.Thickness = 1
        s.stroke.Transparency = 0.25
    end
end

local function selectSwatch(color)
    Settings.Color = color
    applyAccent()
    for _, s in ipairs(swatches) do
        local selected = (s.color == color)
        s.stroke.Color = selected and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(20, 22, 28)
        s.stroke.Thickness = selected and 2 or 1
        s.stroke.Transparency = selected and 0 or 0.25
    end
    if hueKnob and hueHex then
        local h = Color3.toHSV(color)
        hueKnob.Position = UDim2.new(h, 0, 0.5, 0)
        hueHex.Text = hexOf(color)
        hueHex.TextColor3 = color
    end
end

for i, col in ipairs(palette) do
    local btn = inst("TextButton", {
        Size = UDim2.new(0, 30, 0, 30),
        Position = UDim2.new(0, ((i - 1) % 6) * 36, 0, math.floor((i - 1) / 6) * 36),
        BackgroundColor3 = col,
        BorderSizePixel = 0,
        Text = "",
        Parent = colorRow,
    })
    inst("UICorner", { CornerRadius = UDim.new(0, 7), Parent = btn })
    local stroke = inst("UIStroke", {
        Color = Color3.fromRGB(20, 22, 28),
        Thickness = 1,
        Transparency = 0.25,
        Parent = btn,
    })
    table.insert(swatches, { color = col, stroke = stroke })
    btn.MouseButton1Click:Connect(function()
        ripple(btn)
        selectSwatch(col)
    end)
end

order = order + 1
local hueRow = inst("Frame", {
    Size = UDim2.new(1, 0, 0, 56),
    BackgroundColor3 = C.row,
    BackgroundTransparency = 1,
    LayoutOrder = order,
    Parent = page2,
})
inst("UICorner", { CornerRadius = UDim.new(0, 6), Parent = hueRow })
inst("TextLabel", {
    Size = UDim2.new(0.62, 0, 0, 16),
    Position = UDim2.new(0, 10, 0, 4),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamMedium,
    TextSize = 12,
    TextColor3 = C.text,
    Text = "Ozel Renk",
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = hueRow,
})
hueHex = inst("TextLabel", {
    Size = UDim2.new(0, 74, 0, 18),
    Position = UDim2.new(1, -84, 0, 3),
    BackgroundColor3 = C.off,
    BackgroundTransparency = 0.3,
    Font = Enum.Font.GothamBold,
    TextSize = 11,
    TextColor3 = Settings.Color,
    Text = hexOf(Settings.Color),
    Parent = hueRow,
})
inst("UICorner", { CornerRadius = UDim.new(0, 5), Parent = hueHex })

local hueKeys = {}
for i = 0, 6 do
    hueKeys[#hueKeys + 1] = ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 0.9, 1))
end

hueTrack = inst("Frame", {
    Size = UDim2.new(1, -20, 0, 10),
    Position = UDim2.new(0, 10, 0, 32),
    BorderSizePixel = 0,
    ClipsDescendants = true,
    Active = true,
    Parent = hueRow,
})
inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = hueTrack })
if SAFE_MODE then
    -- UIGradient yerine 6 sabit renk blogu; ayni renk cubugu gorunumu.
    for i = 0, 5 do
        inst("Frame", {
            Size = UDim2.new(1 / 6, 0, 1, 0),
            Position = UDim2.new(i / 6, 0, 0, 0),
            BackgroundColor3 = Color3.fromHSV((i + 0.5) / 6, 0.9, 1),
            BorderSizePixel = 0,
            Parent = hueTrack,
        })
    end
else
    inst("UIGradient", {
        Color = ColorSequence.new(hueKeys),
        Parent = hueTrack,
    })
end
hueKnob = inst("Frame", {
    Size = UDim2.new(0, 16, 0, 16),
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0, 0, 0.5, 0),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BorderSizePixel = 0,
    Parent = hueTrack,
})
inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = hueKnob })
local hueKnobStroke = inst("UIStroke", {
    Color = Color3.fromRGB(10, 12, 16),
    Thickness = 2,
    Transparency = 0.25,
    Parent = hueKnob,
})

local function setCustomColor(c)
    Settings.Color = c
    clearSwatchSelection()
    applyAccent()
    hueKnob.Position = UDim2.new(Color3.toHSV(c), 0, 0.5, 0)
    hueHex.Text = hexOf(c)
    hueHex.TextColor3 = c
end

local hueDragging = false
local function hueFromX(px)
    local w = hueTrack.AbsoluteSize.X
    if w <= 0 then
        return
    end
    local a = math.clamp((px - hueTrack.AbsolutePosition.X) / w, 0, 1)
    setCustomColor(Color3.fromHSV(a, 0.85, 1))
end
hueTrack.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        hueDragging = true
        hueFromX(input.Position.X)
    end
end)
UIS.InputChanged:Connect(function(input)
    if hueDragging and (input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch) then
        hueFromX(input.Position.X)
    end
end)
UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        hueDragging = false
    end
end)

hueKnob.Position = UDim2.new(Color3.toHSV(Settings.Color), 0, 0.5, 0)
onAccent(function()
    hueKnobStroke.Color = Color3.fromRGB(10, 12, 16)
end)

onAccent(function()
    windowStroke.Color = Settings.Color:Lerp(Color3.fromRGB(30, 34, 42), 0.55)
    strokeGradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Settings.Color),
        ColorSequenceKeypoint.new(0.5, Settings.Color:Lerp(Color3.fromRGB(255, 255, 255), 0.45)),
        ColorSequenceKeypoint.new(1, Settings.Color),
    })
    titleGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.6, Settings.Color:Lerp(Color3.fromRGB(255, 255, 255), 0.4)),
        ColorSequenceKeypoint.new(1, Settings.Color),
    })
    badgeText.TextColor3 = Settings.Color
    badge.BackgroundColor3 = Settings.Color
end)

-- ====================================================================
-- KISAYOLLAR
-- ====================================================================

sectionLabel(page2, "KISAYOLLAR")

local BIND_ROWS = {
    { id = "Gui", label = "Arayuz" },
    { id = "Aimbot", label = "Aimbot" },
    { id = "FreeMouse", label = "Mouse Serbest" },
    { id = "Trigger", label = "Triggerbot" },
    { id = "Panic", label = "Panik" },
}
local bindButtons = {}
local bindLabels = {}
local capturingBind = nil
local footerKeysLbl = nil

for _, row in ipairs(BIND_ROWS) do
    bindLabels[row.id] = row.label
end

local function refreshBindButtons()
    for id, btn in pairs(bindButtons) do
        local code = Keybinds[id]
        btn.Text = (capturingBind == id) and "Tus bekleniyor..." or (code and code.Name or "?")
    end
    if footerKeysLbl then
        local guiKey = Keybinds.Gui and Keybinds.Gui.Name or "?"
        local panicKey = Keybinds.Panic and Keybinds.Panic.Name or "?"
        footerKeysLbl.Text = guiKey .. " | " .. panicKey
    end
end

local function beginBindCapture(id)
    capturingBind = id
    refreshBindButtons()
    toast("Kisayol", bindLabels[id] .. " icin yeni tusa bas. ESC iptal.")
end

for _, row in ipairs(BIND_ROWS) do
    order = order + 1
    local bindId = row.id
    local fr = inst("Frame", {
        Size = UDim2.new(1, 0, 0, 34),
        BackgroundTransparency = 1,
        LayoutOrder = order,
        Parent = page2,
    })
    inst("TextLabel", {
        Size = UDim2.new(0.5, 0, 1, 0),
        Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        TextColor3 = C.text,
        Text = row.label,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = fr,
    })
    local btn = inst("TextButton", {
        Size = UDim2.new(0, 132, 0, 24),
        Position = UDim2.new(1, -142, 0.5, -12),
        BackgroundColor3 = C.off,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        TextColor3 = Settings.Color,
        Text = "",
        TextTruncate = Enum.TextTruncate.AtEnd,
        Parent = fr,
    })
    inst("UICorner", { CornerRadius = UDim.new(0, 6), Parent = btn })
    local stroke = inst("UIStroke", {
        Color = Settings.Color,
        Thickness = 1,
        Transparency = 0.45,
        Parent = btn,
    })
    btn.MouseButton1Click:Connect(function()
        ripple(btn)
        beginBindCapture(bindId)
    end)
    onAccent(function()
        btn.TextColor3 = Settings.Color
        stroke.Color = Settings.Color
    end)
    bindButtons[bindId] = btn
end
refreshBindButtons()

-- ====================================================================
-- PROFIL / AYAR KAYDI
-- ====================================================================

sectionLabel(page2, "PROFIL")

local CONFIG_FILE = "SITHRA_ESP.cfg"
-- Guvenli modda dosya API'sine hic dokunulmaz; ayarlar oturumda tutulur.
local canWriteFile = (not SAFE_MODE) and type(writefile) == "function"
local canReadFile = (not SAFE_MODE) and type(readfile) == "function"
local configStatus = nil

local function colorToConfig(c)
    return string.format(
        "%d,%d,%d",
        math.floor(c.R * 255 + 0.5),
        math.floor(c.G * 255 + 0.5),
        math.floor(c.B * 255 + 0.5)
    )
end

local function colorFromConfig(text)
    local r, g, b = string.match(text or "", "(%d+),(%d+),(%d+)")
    if not r then
        return nil
    end
    return Color3.fromRGB(
        math.clamp(tonumber(r) or 0, 0, 255),
        math.clamp(tonumber(g) or 0, 0, 255),
        math.clamp(tonumber(b) or 0, 0, 255)
    )
end

local function serializeConfig()
    local out = { "# SITHRA config v1" }
    local keys = {}
    for k in pairs(Settings) do
        table.insert(keys, k)
    end
    table.sort(keys)
    for _, k in ipairs(keys) do
        local v = Settings[k]
        local line = nil
        if type(v) == "boolean" then
            line = k .. "=" .. (v and "1" or "0")
        elseif type(v) == "number" then
            line = k .. "=" .. tostring(v)
        elseif type(v) == "string" then
            line = k .. "=" .. v
        elseif typeof(v) == "Color3" then
            line = k .. "=" .. colorToConfig(v)
        end
        if line then
            out[#out + 1] = line
        end
    end
    local binds = {}
    for k in pairs(Keybinds) do
        table.insert(binds, k)
    end
    table.sort(binds)
    for _, k in ipairs(binds) do
        local code = Keybinds[k]
        out[#out + 1] = "bind_" .. k .. "=" .. (code and code.Name or "Unknown")
    end
    return table.concat(out, "\n")
end

local function parseConfig(text)
    local count = 0
    for line in string.gmatch(text, "[^\r\n]+") do
        if line:sub(1, 1) ~= "#" then
            local key, value = string.match(line, "^([%w_]+)=(.*)$")
            if key then
                local bindAction = string.match(key, "^bind_(%w+)$")
                if bindAction then
                    if Keybinds[bindAction] ~= nil then
                        local ok, code = pcall(function()
                            return Enum.KeyCode[value]
                        end)
                        if ok and code then
                            Keybinds[bindAction] = code
                            count = count + 1
                        end
                    end
                elseif Settings[key] ~= nil then
                    local cur = Settings[key]
                    if type(cur) == "boolean" then
                        Settings[key] = (value == "1" or value == "true")
                        count = count + 1
                    elseif type(cur) == "number" then
                        local n = tonumber(value)
                        if n then
                            Settings[key] = n
                            count = count + 1
                        end
                    elseif type(cur) == "string" then
                        Settings[key] = value
                        count = count + 1
                    elseif typeof(cur) == "Color3" then
                        local c = colorFromConfig(value)
                        if c then
                            Settings[key] = c
                            count = count + 1
                        end
                    end
                end
            end
        end
    end
    return count
end

local SYNC_TOGGLES = {
    { "ESP Acik", "Enabled" },
    { "Kutu", "Box" },
    { "Dolgu", "Fill" },
    { "Isim", "Name" },
    { "Saglik", "Health" },
    { "Mesafe", "Distance" },
    { "Silah", "Tool" },
    { "Iskelet", "Skeleton" },
    { "Chams", "Chams" },
    { "Tracer", "Tracer" },
    { "Kafa Noktasi", "HeadDot" },
    { "Kose Stili", "CornerBox" },
    { "Display Name", "DisplayName" },
    { "Saglik Yazisi", "HealthText" },
    { "Sadece Gorunen", "EspVisibleOnly" },
    { "Takim Rengi", "EspTeamColor" },
    { "Hedef Vurgusu", "EspTargetHighlight" },
    { "Takim Kontrolu", "TeamCheck" },
    { "Gokkusagi", "Rainbow" },
    { "Watermark", "Watermark" },
    { "Bildirimler", "Notifications" },
    { "Arayuz Efektleri", "UiEffects" },
    { "Saat", "UiClock" },
    { "Aimbot  ( - )", "Aimbot" },
    { "Insancil Aimbot", "AimbotHuman" },
    { "Kafa Vurusu", "AimbotHead" },
    { "Takim Arkadasi Kontrolu", "AimbotTeamCheck" },
    { "Duvar Kontrolu", "AimbotWallCheck" },
    { "Hedef Isareti", "AimbotMarker" },
    { "Sabit Hedef", "AimbotSticky" },
    { "Otomatik Ates", "AimbotAutoFire" },
    { "Ping Telafisi", "AimbotPingLead" },
    { "Ates Aninda Hizlan", "AimbotSnapFire" },
    { "Aninda Kilit", "AimbotHardLock" },
    { "Recoil Control", "RecoilControl" },
    { "3. Sahis Kamera", "ThirdPerson" },
    { "Mouse Serbest  ( + )", "FreeMouse" },
    { "Triggerbot", "Triggerbot" },
    { "Trigger Takim Kontrolu", "TriggerTeamCheck" },
    { "Trigger Duvar Kontrolu", "TriggerWallCheck" },
    { "Spinbot", "Spinbot" },
    { "Kamera Spin", "SpinCamera" },
    { "Fullbright", "Fullbright" },
    { "Anti-AFK", "AntiAFK" },
}

local SYNC_SLIDERS = {
    { "ESP FPS", "EspFPS" },
    { "Maks Hedef", "EspMaxTargets" },
    { "Arayuz Olcegi", "UiScale" },
    { "Maksimum Mesafe", "MaxDistance" },
    { "Yazi Boyutu", "TextSize" },
    { "Aimbot FOV", "AimbotFOV" },
    { "Aimbot Mesafe", "AimbotRange" },
    { "Yumusatma", "AimbotSmooth" },
    { "Tahmin", "AimbotPredict" },
    { "Mermi Hizi", "AimbotProjectileSpeed" },
    { "Tepki Suresi (ms)", "AimbotReaction" },
    { "Titreme (derece)", "AimbotJitter" },
    { "Ates Gecikmesi", "AimbotAutoDelay" },
    { "Recoil Gucu", "RecoilStrength" },
    { "Trigger FOV", "TriggerFOV" },
    { "Trigger Mesafe", "TriggerRange" },
    { "Trigger Gecikme (ms)", "TriggerDelay" },
    { "Spin Hizi", "SpinSpeed" },
}

local SYNC_CHOICES = {
    { "Hedef Modu", "AimbotMode" },
}

local function syncUiFromSettings()
    for _, item in ipairs(SYNC_TOGGLES) do
        local handle = toggleByLabel[item[1]]
        if handle and type(Settings[item[2]]) == "boolean" then
            handle.Set(Settings[item[2]], false)
        end
    end
    for _, item in ipairs(SYNC_SLIDERS) do
        local handle = sliderByLabel[item[1]]
        if handle and type(Settings[item[2]]) == "number" then
            handle.Set(Settings[item[2]], false)
        end
    end
    for _, item in ipairs(SYNC_CHOICES) do
        local handle = choiceByLabel[item[1]]
        if handle and Settings[item[2]] ~= nil then
            handle.Set(Settings[item[2]], false)
        end
    end
end

local function applyDerivedSettings()
    uiScaleFactor = Settings.UiScale / 100
    if applyInterfaceScale then
        pcall(applyInterfaceScale)
    end
    pcall(function()
        applyFullbright(Settings.Fullbright)
    end)
    pcall(refreshChams)
    pcall(applyAccent)
    pcall(function()
        selectSwatch(Settings.Color)
    end)
    if clockLbl then
        clockLbl.Visible = Settings.UiClock
    end
    if shine then
        shine.Visible = Settings.UiEffects and not SAFE_MODE
    end
    if not Settings.UiEffects and winGradient then
        winGradient.Offset = Vector2.new(0, 0)
    end
end

local function saveConfig()
    local text = serializeConfig()
    local fileOk = false
    if canWriteFile then
        fileOk = pcall(function()
            writefile(CONFIG_FILE, text)
        end)
    end
    local env = nil
    pcall(function()
        env = getgenv()
    end)
    if env then
        env.SITHRA_ESP_Config = text
    end
    if configStatus then
        configStatus.Text = fileOk and "Kayit: dosya" or "Kayit: oturum"
    end
    toast("Profil", fileOk and "Dosyaya kaydedildi." or "Oturuma kaydedildi.")
end

local function loadConfig()
    local text = nil
    if canReadFile then
        pcall(function()
            text = readfile(CONFIG_FILE)
        end)
    end
    if type(text) ~= "string" then
        pcall(function()
            local env = getgenv()
            if env then
                text = env.SITHRA_ESP_Config
            end
        end)
    end
    if type(text) ~= "string" or text == "" then
        toast("Profil", "Kayit bulunamadi.")
        return
    end
    local n = parseConfig(text)
    if SAFE_MODE then
        Settings.EspFPS = math.min(Settings.EspFPS, 20)
        Settings.EspMaxTargets = math.min(Settings.EspMaxTargets, 8)
        Settings.MaxDistance = math.min(Settings.MaxDistance, 600)
        Settings.UiEffects = false
        Settings.Chams = false
    end
    savedColor = Settings.Color
    syncUiFromSettings()
    applyDerivedSettings()
    refreshBindButtons()
    if configStatus then
        configStatus.Text = "Yuklendi: " .. tostring(n) .. " ayar"
    end
    toast("Profil", string.format("%d ayar yuklendi.", n))
end

local function resetConfig()
    for k, v in pairs(DEFAULT_SETTINGS) do
        Settings[k] = v
    end
    for k, v in pairs(DEFAULT_KEYBINDS) do
        Keybinds[k] = v
    end
    savedColor = DEFAULT_SETTINGS.Color
    syncUiFromSettings()
    applyDerivedSettings()
    refreshBindButtons()
    if configStatus then
        configStatus.Text = "Kayit: varsayilan"
    end
    toast("Profil", "Varsayilan ayarlara donuldu.")
end

local function configAction(text, callback)
    order = order + 1
    local btn = inst("TextButton", {
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = C.row,
        BackgroundTransparency = 0.15,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        TextColor3 = Settings.Color,
        Text = text,
        LayoutOrder = order,
        Parent = page2,
    })
    inst("UICorner", { CornerRadius = UDim.new(0, 6), Parent = btn })
    local stroke = inst("UIStroke", {
        Color = Settings.Color,
        Thickness = 1,
        Transparency = 0.5,
        Parent = btn,
    })
    btn.MouseButton1Click:Connect(function()
        ripple(btn)
        callback()
    end)
    onAccent(function()
        btn.TextColor3 = Settings.Color
        stroke.Color = Settings.Color
    end)
    return btn
end

configAction("Ayarlari Kaydet", saveConfig)
configAction("Ayarlari Yukle", loadConfig)
configAction("Varsayilanlara Don", resetConfig)

order = order + 1
configStatus = inst("TextLabel", {
    Size = UDim2.new(1, 0, 0, 16),
    BackgroundTransparency = 1,
    Font = Enum.Font.Gotham,
    TextSize = 9,
    TextColor3 = C.sub,
    Text = canWriteFile and "Depolama: dosya" or "Depolama: oturum",
    TextXAlignment = Enum.TextXAlignment.Left,
    LayoutOrder = order,
    Parent = page2,
})

print("[SITHRA] asama 5/6: ayarlar sekmesi ve renkler hazir")

-- ====================================================================
-- ALT BAR
-- ====================================================================

inst("Frame", {
    Size = UDim2.new(1, -32, 0, 1),
    Position = UDim2.new(0, 16, 1, -32),
    BackgroundColor3 = C.stroke,
    BackgroundTransparency = 0.4,
    BorderSizePixel = 0,
    Parent = window,
})

local footer = inst("Frame", {
    Size = UDim2.new(1, 0, 0, 32),
    Position = UDim2.new(0, 0, 1, -32),
    BackgroundTransparency = 1,
    Parent = window,
})
local statusDot = inst("Frame", {
    Size = UDim2.new(0, 6, 0, 6),
    Position = UDim2.new(0, 17, 0.5, -3),
    BackgroundColor3 = Color3.fromRGB(0, 230, 140),
    BorderSizePixel = 0,
    Parent = footer,
})
inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = statusDot })
local statusLbl = inst("TextLabel", {
    Size = UDim2.new(1, -110, 1, 0),
    Position = UDim2.new(0, 28, 0, 0),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamMedium,
    TextSize = 10,
    TextColor3 = C.sub,
    Text = "HAZIR",
    TextTruncate = Enum.TextTruncate.AtEnd,
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = footer,
})
footerKeysLbl = inst("TextLabel", {
    Size = UDim2.new(0, 96, 1, 0),
    Position = UDim2.new(1, -106, 0, 0),
    BackgroundTransparency = 1,
    Font = Enum.Font.Gotham,
    TextSize = 10,
    TextColor3 = C.sub,
    Text = Keybinds.Gui.Name .. " | " .. Keybinds.Panic.Name,
    TextXAlignment = Enum.TextXAlignment.Right,
    Parent = footer,
})

-- ====================================================================
-- EKRAN SINIRI
-- Pencere kucultulup yukari tasinsa bile geri buyutuldugunde
-- basligi ekranda kalir; tamamen yukari kacmaz.
-- ====================================================================

local WINDOW_MARGIN = 8

local function clampWindowToScreen()
    if not running then
        return
    end
    local viewport = screen.AbsoluteSize
    local abs = window.AbsolutePosition
    local size = window.AbsoluteSize
    if viewport.X < 1 or viewport.Y < 1 or size.X < 1 or size.Y < 1 then
        return
    end

    local maxX
    if size.X <= viewport.X - WINDOW_MARGIN * 2 then
        maxX = viewport.X - size.X - WINDOW_MARGIN
    else
        maxX = viewport.X - WINDOW_MARGIN - 80
    end

    local maxY
    if size.Y <= viewport.Y - WINDOW_MARGIN * 2 then
        maxY = viewport.Y - size.Y - WINDOW_MARGIN
    else
        maxY = viewport.Y - WINDOW_MARGIN - math.min(size.Y, 50)
    end

    maxX = math.max(WINDOW_MARGIN, maxX)
    maxY = math.max(WINDOW_MARGIN, maxY)

    local nx = math.clamp(abs.X, WINDOW_MARGIN, maxX)
    local ny = math.clamp(abs.Y, WINDOW_MARGIN, maxY)

    if nx ~= abs.X or ny ~= abs.Y then
        local px, py = window.Position.X, window.Position.Y
        window.Position = UDim2.new(
            px.Scale, px.Offset + (nx - abs.X),
            py.Scale, py.Offset + (ny - abs.Y)
        )
    end
end

-- ====================================================================
-- GIRIS ANIMASYONU
-- ====================================================================

local entranceScale = inst("UIScale", { Scale = 0.92 * uiScaleFactor, Parent = window })
window.Position = UDim2.new(
    0.5, -180 * uiScaleFactor,
    0.53, -235 * uiScaleFactor
)
tween(window, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
    Position = UDim2.new(
        0.5, -180 * uiScaleFactor,
        0.5, -235 * uiScaleFactor
    ),
}):Play()
tween(entranceScale, TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
    Scale = uiScaleFactor,
}):Play()

local windowVisible = true
applyInterfaceScale = function()
    if not entranceScale then
        return
    end
    entranceScale.Scale = (windowVisible and 1 or 0.92) * uiScaleFactor
    after(0, clampWindowToScreen)
end
local function setWindowVisible(v)
    windowVisible = v
    if v then
        window.Visible = true
        entranceScale.Scale = 0.92 * uiScaleFactor
        tween(entranceScale, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            Scale = uiScaleFactor,
        }):Play()
        after(0, clampWindowToScreen)
    else
        local tw = tween(entranceScale, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
            Scale = 0.92 * uiScaleFactor,
        })
        tw:Play()
        tw.Completed:Connect(function()
            if not windowVisible then
                window.Visible = false
            end
        end)
    end
end

-- ====================================================================
-- SURUKLEME
-- ====================================================================

local dragging = false
local dragStart, startPos
local function beginDrag(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = window.Position
    end
end
topbar.InputBegan:Connect(beginDrag)
header.InputBegan:Connect(beginDrag)
UIS.InputChanged:Connect(function(input)
    if not dragging then
        return
    end
    if input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch then
        local delta = input.Position - dragStart
        window.Position = UDim2.new(
            startPos.X.Scale,
            startPos.X.Offset + delta.X,
            startPos.Y.Scale,
            startPos.Y.Offset + delta.Y
        )
        clampWindowToScreen()
    end
end)
UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
        clampWindowToScreen()
    end
end)

-- ====================================================================
-- KUCULTME
-- ====================================================================

local expanded = true
local ti = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local function setExpanded(v)
    expanded = v
    local tw = tween(window, ti, {
        Size = v and UDim2.new(0, 360, 0, 470) or UDim2.new(0, 360, 0, 50),
    })
    tw:Play()
    tw.Completed:Connect(clampWindowToScreen)
    tabBar.Visible = v
    pageHolder.Visible = v
    footer.Visible = v
    minBtn.Text = v and "-" or "+"
end
minBtn.MouseButton1Click:Connect(function()
    setExpanded(not expanded)
end)

-- GUI insasi bitti; bundan sonra inst() asla yield etmez.
buildingGui = false

-- ====================================================================
-- KAPATMA / TEMIZLIK
-- ====================================================================

local connRender

local function cleanup()
    if not running then
        return
    end
    running = false
    if connRender then
        pcall(function()
            connRender:Disconnect()
        end)
    end
    stopAimStep()
    if recoilCharAddedConn then
        pcall(function()
            recoilCharAddedConn:Disconnect()
        end)
        recoilCharAddedConn = nil
    end
    clearRecoilTools()
    recoilLastPitch = nil
    if freeMouseApplied then
        pcall(function()
            UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
        end)
    end
    if thirdApplied then
        pcall(function()
            LocalPlayer.CameraMode = defaultCameraMode
            LocalPlayer.CameraMinZoomDistance = defaultMinZoom
            LocalPlayer.CameraMaxZoomDistance = defaultMaxZoom
        end)
    end
    pcall(function()
        applyFullbright(false)
    end)
    guiCache = {}
    for _, h in pairs(highlights) do
        pcall(function()
            h:Destroy()
        end)
    end
    highlights = {}
    pcall(function()
        screen:Destroy()
    end)
    pcall(function()
        local env = getgenv()
        if env then
            env.SITHRA_ESP_Cleanup = nil
        end
    end)
end

local closing = false
closeBtn.MouseButton1Click:Connect(function()
    if closing then
        return
    end
    closing = true
    local tw = tween(entranceScale, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
        Scale = 0.9 * uiScaleFactor,
    })
    tw:Play()
    after(0.18, cleanup)
end)
pcall(function()
    local env = getgenv()
    if env then
        env.SITHRA_ESP_Cleanup = cleanup
    end
end)

local function panicOff()
    local any = false
    for _, entry in ipairs(toggleRegistry) do
        if not entry.keep and entry.get and entry.get() then
            entry.set(false, true)
            any = true
        end
    end
    if any then
        toast("PANIK", "Tum ozellikler kapatildi.")
    else
        toast("PANIK", "Zaten her sey kapali.")
    end
end
panicBtn.MouseButton1Click:Connect(panicOff)

-- ====================================================================
-- KISAYOL
-- ====================================================================

UIS.InputBegan:Connect(function(input, gpe)
    if gpe then
        return
    end
    if capturingBind then
        local id = capturingBind
        capturingBind = nil
        if input.KeyCode ~= Enum.KeyCode.Escape and input.KeyCode ~= Enum.KeyCode.None then
            Keybinds[id] = input.KeyCode
            toast("Kisayol", bindLabels[id] .. " = " .. input.KeyCode.Name)
        else
            toast("Kisayol", "Iptal edildi.")
        end
        refreshBindButtons()
        return
    end
    if not (screen and screen.Parent) then
        return
    end
    if input.KeyCode == Keybinds.Gui then
        setWindowVisible(not windowVisible)
    elseif input.KeyCode == Keybinds.Aimbot
        or (Keybinds.Aimbot == Enum.KeyCode.Minus and input.KeyCode == Enum.KeyCode.KeypadMinus) then
        aimToggle.Set(not Settings.Aimbot, true)
        toast("Aimbot", Settings.Aimbot and "Acik" or "Kapali")
    elseif input.KeyCode == Keybinds.FreeMouse
        or (Keybinds.FreeMouse == Enum.KeyCode.Equals and input.KeyCode == Enum.KeyCode.KeypadPlus) then
        freeMouseToggle.Set(not Settings.FreeMouse, true)
        toast("Mouse", Settings.FreeMouse and "Serbest" or "Kilitli")
    elseif input.KeyCode == Keybinds.Trigger then
        triggerToggle.Set(not Settings.Triggerbot, true)
        toast("Triggerbot", Settings.Triggerbot and "Acik" or "Kapali")
    elseif input.KeyCode == Keybinds.Panic then
        panicOff()
    end
end)

-- ====================================================================
-- ANA DONGU
-- ====================================================================

print("[SITHRA] asama 6/6: olaylar baglandi")

if SAFE_MODE then
    -- Insaat kareler arasina bolundu; panel ancak hazir olunca gorunur.
    window.Visible = true
    watermark.Visible = Settings.Watermark
end

selectSwatch(Settings.Color)
applyAccent()
toast(
    "SITHRA",
    "GUI ESP aktif. Digerleri kapali. RightShift panel."
)
after(0.9, function()
    toast("Ipucu", "End tusu tum ozellikleri aninda kapatir.")
end)

local chamsTimer = 0
local statusTimer = 0
local fpsFrames, fpsTime = 0, 0
local lowFpsHits = 0
local errPrinted = false
local rainbowHue = 0
local rainbowTimer = 0
local uiTime = 0
local activeFeatures = 0
local aimNeeded = false

connRender = RunService.RenderStepped:Connect(function(dt)
    if not running then
        return
    end

    local needAim = Settings.Aimbot
        or Settings.RecoilControl
        or Settings.Triggerbot
        or Settings.ThirdPerson
        or Settings.FreeMouse
        or Settings.Spinbot
        or thirdApplied
        or freeMouseApplied
    if SAFE_MODE then
        -- BindToRenderStep yerine mevcut RenderStepped icinde calistir.
        if needAim then
            local okAim, errAim = pcall(aimStep, dt)
            if not okAim and not errPrinted then
                errPrinted = true
                warn("[SITHRA] aim hatasi: " .. tostring(errAim))
            end
        end
    elseif needAim ~= aimNeeded then
        aimNeeded = needAim
        if needAim then
            ensureAimStep()
        else
            stopAimStep()
        end
    end

    local ok, err = pcall(render)
    if not ok and not errPrinted then
        errPrinted = true
        warn("[SITHRA] render hatasi: " .. tostring(err))
    end

    uiTime = uiTime + dt
    if windowVisible and Settings.UiEffects and not SAFE_MODE then
        shine.Visible = true
        local sweep = (uiTime * 110) % 560
        shine.Position = UDim2.new(0, -120 + sweep, 0, -10)
        winGradient.Offset = Vector2.new(
            math.sin(uiTime * 0.5) * 0.025,
            math.sin(uiTime * 0.28) * 0.015
        )
    else
        shine.Visible = false
    end

    if activeFeatures > 0 then
        statusDot.BackgroundTransparency = 0.15 + 0.35 * (0.5 + 0.5 * math.sin(uiTime * 4))
    else
        statusDot.BackgroundTransparency = 0
    end

    fpsFrames = fpsFrames + 1
    fpsTime = fpsTime + dt

    if Settings.Rainbow then
        rainbowTimer = rainbowTimer + dt
        local rainbowStep = SAFE_MODE and 0.15 or 0.06
        if rainbowTimer >= rainbowStep then
            rainbowTimer = 0
            rainbowHue = (rainbowHue + (SAFE_MODE and 0.012 or 0.005)) % 1
            Settings.Color = Color3.fromHSV(rainbowHue, 0.85, 1)
            applyAccent()
        end
    end

    chamsTimer = chamsTimer + dt
    if chamsTimer >= 0.2 then
        chamsTimer = 0
        if Settings.Chams or next(highlights) ~= nil then
            pcall(refreshChams)
        end
    end

    statusTimer = statusTimer + dt
    if statusTimer >= 0.5 then
        statusTimer = 0
        local fps = math.floor(fpsFrames / math.max(fpsTime, 0.001))
        fpsFrames, fpsTime = 0, 0

        -- Mobil emniyet: cihaz zorlanirsa ESP yukunu kendiliginden dusur.
        if IS_MOBILE then
            if fps < 24 then
                lowFpsHits = lowFpsHits + 1
            else
                lowFpsHits = 0
            end
            if lowFpsHits >= 6 then
                lowFpsHits = 0
                local changed = false
                if Settings.EspMaxTargets > 6 then
                    Settings.EspMaxTargets = 6
                    changed = true
                end
                if Settings.EspFPS > 15 then
                    Settings.EspFPS = 15
                    changed = true
                end
                if changed then
                    print(string.format("[SITHRA] performans modu: fps=%d | hedef=6 | esp=15", fps))
                end
            end
        end

        local ping = math.floor(getPingMs() + 0.5)

        statLabels.fps.Text = tostring(fps)
        statLabels.fps.TextColor3 = fps >= 50 and Color3.fromRGB(0, 230, 140)
            or (fps >= 30 and Color3.fromRGB(255, 190, 0) or Color3.fromRGB(255, 70, 90))
        statLabels.ping.Text = ping > 0 and tostring(ping) or "--"
        statLabels.players.Text = tostring(#Players:GetPlayers())
        statLabels.target.Text = lastAimName and string.sub(lastAimName, 1, 9) or "--"
        statLabels.target.TextColor3 = lastAimName and Settings.Color or C.text

        if Settings.UiClock then
            pcall(function()
                clockLbl.Text = os.date("%H:%M")
            end)
        end

        table.insert(fpsHistory, fps)
        if #fpsHistory > #sparkBars then
            table.remove(fpsHistory, 1)
        end
        for i, bar in ipairs(sparkBars) do
            local v = fpsHistory[i] or 0
            local alpha = math.clamp(v / 90, 0, 1)
            bar.Size = UDim2.new(0.022, 0, 0, math.max(1, math.floor(alpha * 10 + 0.5)))
            bar.BackgroundTransparency = 0.72 - alpha * 0.52
        end

        activeFeatures = 0
        for _, entry in ipairs(toggleRegistry) do
            if not entry.keep and entry.get() then
                activeFeatures = activeFeatures + 1
            end
        end

        if activeFeatures > 0 then
            statusDot.BackgroundColor3 = Color3.fromRGB(0, 230, 140)
            local aimTag = Settings.Aimbot and "  AIM" or ""
            local modeTag = guiEspMode and "  GUI" or ""
            statusLbl.Text = string.format(
                "AKTIF %d | %d hedef | %d FPS%s%s",
                activeFeatures,
                visibleCount,
                fps,
                aimTag,
                modeTag
            )
            statusLbl.TextColor3 = C.sub
        else
            statusDot.BackgroundColor3 = Settings.Color
            statusLbl.Text = "HAZIR  |  tum ozellikler kapali"
            statusLbl.TextColor3 = C.sub
        end

        watermark.Visible = Settings.Watermark
        if Settings.Watermark then
            wmLabel.Text = string.format(
                "SITHRA  |  %d FPS  |  %d ms  |  %d oyuncu",
                fps,
                ping,
                #Players:GetPlayers()
            )
        end
    end
end)

print("[SITHRA] dongu aktif")
print("[SITHRA] Yuklendi. Varsayilan ESP acik. - aimbot, + mouse, T trigger, End panik, RightShift arayuz.")
