--[[
    SITHRA XENO  |  Roblox
    ------------------------------------------------------------------
    Amac: Xeno / mobil executorlarda cokmeyen sade surum.

    - Sadece PlayerGui + ScreenGui. Drawing/CoreGui/gethui yok.
    - Tween, Highlight, Stats, config dosyasi, renk gradyani yok.
    - Tek RenderStepped baglantisi; agir GUI kurulumu yok.
    - ESP varsayilan acik. Diger hileler kapali.

    Tuslar:
        RightShift : panel
        -          : aimbot
        +          : mouse serbest
        T          : triggerbot
        End        : panik
    ------------------------------------------------------------------
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local BUILD = "5.0-xeno"

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
    return
end
if not game:IsLoaded() then
    warn("[SITHRA-X] Oyun yuklenmedi. Yukleme bitince tekrar calistir.")
    return
end

print("[SITHRA-X] baslatiliyor | build " .. BUILD)

-- onceki calistirmayi temizle
pcall(function()
    local env = getgenv()
    if env then
        if type(env.SITHRA_ESP_Cleanup) == "function" then
            env.SITHRA_ESP_Cleanup()
            env.SITHRA_ESP_Cleanup = nil
        end
        if type(env.SITHRA_X_Cleanup) == "function" then
            env.SITHRA_X_Cleanup()
        end
    end
end)

local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
if not playerGui then
    warn("[SITHRA-X] PlayerGui yok.")
    return
end

pcall(function()
    for _, name in ipairs({ "SITHRA_X", "SITHRA_ESP" }) do
        local old = playerGui:FindFirstChild(name)
        if old then
            old:Destroy()
        end
    end
end)

-- ====================================================================
-- AYARLAR
-- ====================================================================

local Settings = {
    Enabled = true,
    Box = true,
    Name = true,
    Health = true,
    Distance = true,
    Tracer = false,
    HeadDot = false,
    TeamCheck = false,
    Highlight = true,
    MaxDistance = 600,
    Color = Color3.fromRGB(0, 162, 255),

    Aimbot = false,
    AimbotFOV = 140,
    AimbotRange = 500,
    AimbotSmooth = 55,
    AimbotHead = false,
    AimbotTeamCheck = false,
    AimbotWallCheck = false,
    AimbotPredict = 80,
    AimbotHardLock = false,

    Triggerbot = false,
    TriggerFOV = 24,
    TriggerRange = 400,
    TriggerDelay = 90,
    TriggerTeamCheck = false,
    TriggerWallCheck = false,

    Recoil = false,
    RecoilStrength = 80,
    FreeMouse = false,
}

local running = true
local espAccum = 0
local noticeUntil = 0
local aimTargetName = nil
local aimTargetAt = 0
local recoilLastPitch = nil
local triggerNext = 0
local lastError = ""

local Ray = RaycastParams.new()
Ray.FilterType = Enum.RaycastFilterType.Exclude
Ray.IgnoreWater = true

-- ====================================================================
-- YARDIMCILAR
-- ====================================================================

local function inst(class, props)
    local o = Instance.new(class)
    for k, v in pairs(props) do
        if k ~= "Parent" then
            o[k] = v
        end
    end
    if props.Parent then
        o.Parent = props.Parent
    end
    return o
end

local C = {
    bg = Color3.fromRGB(12, 14, 19),
    panel = Color3.fromRGB(18, 21, 28),
    row = Color3.fromRGB(23, 26, 34),
    stroke = Color3.fromRGB(42, 47, 58),
    text = Color3.fromRGB(232, 236, 242),
    sub = Color3.fromRGB(136, 144, 158),
    off = Color3.fromRGB(38, 42, 52),
}

local function clamp(v, lo, hi)
    if v < lo then
        return lo
    end
    if v > hi then
        return hi
    end
    return v
end

local function teamAllowed(plr, check)
    if not check then
        return true
    end
    if plr.Team == nil or LocalPlayer.Team == nil then
        return true
    end
    return plr.Team ~= LocalPlayer.Team
end

local function wallBlocked(camPos, part, char)
    local filter = { char }
    if LocalPlayer.Character then
        table.insert(filter, LocalPlayer.Character)
    end
    Ray.FilterDescendantsInstances = filter
    local hit = Workspace:Raycast(camPos, part.Position - camPos, Ray)
    return hit ~= nil
end

local function getCharacter(plr)
    local char = plr.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if char and hum and hum.Health > 0 then
        return char, hum
    end
    return nil, nil
end

-- ====================================================================
-- ESP KATMANI
-- ====================================================================

local screen = inst("ScreenGui", {
    Name = "SITHRA_X",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 5000,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
local parentOk = pcall(function()
    screen.Parent = playerGui
end)
if not parentOk or not screen.Parent then
    warn("[SITHRA-X] Arayuz PlayerGui'ye yerlestirilemedi.")
    pcall(function()
        screen:Destroy()
    end)
    return
end
print("[SITHRA-X] 1/4 ScreenGui")

local espLayer = inst("Frame", {
    Name = "ESP",
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    ZIndex = 1,
    Parent = screen,
})

local notice = inst("TextLabel", {
    Name = "Bildirim",
    Size = UDim2.fromOffset(240, 26),
    Position = UDim2.new(0.5, -120, 0, 14),
    BackgroundColor3 = Color3.fromRGB(16, 19, 25),
    BackgroundTransparency = 0.15,
    BorderSizePixel = 0,
    Font = Enum.Font.GothamBold,
    TextSize = 12,
    TextColor3 = C.text,
    Text = "",
    Visible = false,
    ZIndex = 20,
    Parent = screen,
})
inst("UICorner", { CornerRadius = UDim.new(0, 6), Parent = notice })

local function notify(text)
    notice.Text = text
    notice.Visible = true
    noticeUntil = os.clock() + 1.4
end

local function line(parent, color, thickness)
    return inst("Frame", {
        BackgroundColor3 = color,
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(1, thickness or 1),
        Visible = false,
        ZIndex = 2,
        Parent = parent,
    })
end

local function setLine(l, x1, y1, x2, y2, color)
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 1 then
        l.Visible = false
        return
    end
    l.BackgroundColor3 = color
    l.Position = UDim2.fromOffset((x1 + x2) * 0.5, (y1 + y2) * 0.5)
    l.Size = UDim2.fromOffset(len, 1)
    l.Rotation = math.deg(math.atan2(dy, dx))
    l.Visible = true
end

local function makeBucket()
    local root = inst("Frame", {
        BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1),
        Visible = false,
        Parent = espLayer,
    })
    local b = { root = root }
    for i = 1, 4 do
        b["box" .. i] = line(root, Settings.Color, 1)
    end
    b.name = inst("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(220, 15),
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = Settings.Color,
        Text = "",
        TextStrokeTransparency = 0.5,
        Parent = espLayer,
    })
    b.dist = inst("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(120, 13),
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextColor3 = Color3.fromRGB(235, 238, 244),
        Text = "",
        TextStrokeTransparency = 0.5,
        Parent = espLayer,
    })
    b.hpBg = inst("Frame", {
        BackgroundColor3 = Color3.fromRGB(10, 12, 16),
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(3, 1),
        Visible = false,
        ZIndex = 2,
        Parent = espLayer,
    })
    b.hp = inst("Frame", {
        BackgroundColor3 = Color3.fromRGB(0, 230, 120),
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(3, 1),
        Visible = false,
        ZIndex = 3,
        Parent = espLayer,
    })
    b.head = inst("Frame", {
        BackgroundColor3 = Settings.Color,
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(5, 5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Visible = false,
        ZIndex = 3,
        Parent = espLayer,
    })
    b.tracer = line(espLayer, Settings.Color, 1)
    return b
end

local function hideBucket(b)
    b.root.Visible = false
    b.box1.Visible = false
    b.box2.Visible = false
    b.box3.Visible = false
    b.box4.Visible = false
    b.name.Visible = false
    b.dist.Visible = false
    b.hpBg.Visible = false
    b.hp.Visible = false
    b.head.Visible = false
    b.tracer.Visible = false
end

local buckets = {}
local visibleCount = 0

local function project(cam, pos)
    local sp = cam:WorldToViewportPoint(pos)
    if sp.Z > 0 then
        return sp
    end
    return nil
end

local function drawEsp(cam)
    if not running then
        return
    end
    if not Settings.Enabled then
        for _, b in pairs(buckets) do
            hideBucket(b)
        end
        visibleCount = 0
        return
    end

    local camPos = cam.CFrame.Position
    local list = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and teamAllowed(plr, Settings.TeamCheck) then
            local char, hum = getCharacter(plr)
            local head = char and char:FindFirstChild("Head")
            local hrp = char and (
                char:FindFirstChild("HumanoidRootPart")
                or char:FindFirstChild("UpperTorso")
                or char:FindFirstChild("Torso")
            )
            if char and hum and head and hrp then
                local dist = (camPos - hrp.Position).Magnitude
                if dist <= Settings.MaxDistance then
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
    local color = Settings.Color

    for i = 1, math.min(#list, 6) do
        local info = list[i]
        seen[info.plr] = true
        local b = buckets[info.plr]
        if not b then
            b = makeBucket()
            buckets[info.plr] = b
        end

        local topPos = info.head.Position + Vector3.new(0, math.max(info.head.Size.Y * 0.5, 0.3), 0)
        local bottomPos = info.hrp.Position - Vector3.new(0, 3, 0)
        local half = math.max((topPos - bottomPos).Magnitude * 0.31, 0.5)
        local right = cam.CFrame.RightVector

        local tl = project(cam, topPos - right * half)
        local tr = project(cam, topPos + right * half)
        local br = project(cam, bottomPos + right * half)
        local bl = project(cam, bottomPos - right * half)

        if tl and tr and br and bl then
            local minX = math.min(tl.X, tr.X, br.X, bl.X)
            local maxX = math.max(tl.X, tr.X, br.X, bl.X)
            local minY = math.min(tl.Y, tr.Y, br.Y, bl.Y)
            local maxY = math.max(tl.Y, tr.Y, br.Y, bl.Y)

            if maxX - minX >= 2 and maxY - minY >= 2 then
                local w, h = maxX - minX, maxY - minY
                b.root.Visible = true

                local boxColor = color
                local locked = Settings.Highlight
                    and Settings.Aimbot
                    and aimTargetName == info.plr.Name
                    and os.clock() < aimTargetAt
                if locked then
                    boxColor = Color3.fromRGB(255, 88, 120)
                end

                if Settings.Box then
                    setLine(b.box1, minX, minY, maxX, minY, boxColor)
                    setLine(b.box2, maxX, minY, maxX, maxY, boxColor)
                    setLine(b.box3, maxX, maxY, minX, maxY, boxColor)
                    setLine(b.box4, minX, maxY, minX, minY, boxColor)
                else
                    b.box1.Visible = false
                    b.box2.Visible = false
                    b.box3.Visible = false
                    b.box4.Visible = false
                end

                if Settings.Name then
                    b.name.Text = info.plr.Name
                    b.name.TextColor3 = boxColor
                    b.name.Size = UDim2.fromOffset(220, 15)
                    b.name.Position = UDim2.fromOffset((tl.X + tr.X) * 0.5 - 110, minY - 16)
                    b.name.Visible = true
                else
                    b.name.Visible = false
                end

                if Settings.Distance then
                    b.dist.Text = string.format("%dm", math.floor(info.dist))
                    b.dist.Size = UDim2.fromOffset(120, 13)
                    b.dist.Position = UDim2.fromOffset((bl.X + br.X) * 0.5 - 60, maxY + 2)
                    b.dist.Visible = true
                else
                    b.dist.Visible = false
                end

                if Settings.Health and info.hum.MaxHealth > 0 then
                    local frac = clamp(info.hum.Health / info.hum.MaxHealth, 0, 1)
                    local barH = math.max(h, 4)
                    b.hpBg.Position = UDim2.fromOffset(minX - 5, minY)
                    b.hpBg.Size = UDim2.fromOffset(3, barH)
                    b.hpBg.Visible = true
                    b.hp.Position = UDim2.fromOffset(minX - 5, minY + barH * (1 - frac))
                    b.hp.Size = UDim2.fromOffset(3, math.max(barH * frac, 1))
                    b.hp.BackgroundColor3 = Color3.fromHSV(frac * 0.33, 0.85, 1)
                    b.hp.Visible = true
                else
                    b.hpBg.Visible = false
                    b.hp.Visible = false
                end

                if Settings.HeadDot then
                    local hp = project(cam, info.head.Position)
                    if hp then
                        b.head.BackgroundColor3 = boxColor
                        b.head.Position = UDim2.fromOffset(hp.X, hp.Y)
                        b.head.Visible = true
                    end
                else
                    b.head.Visible = false
                end

                if Settings.Tracer then
                    local vp = cam.ViewportSize
                    setLine(
                        b.tracer,
                        vp.X * 0.5,
                        vp.Y,
                        (bl.X + br.X) * 0.5,
                        maxY,
                        boxColor
                    )
                else
                    b.tracer.Visible = false
                end

                count = count + 1
            else
                hideBucket(b)
            end
        else
            hideBucket(b)
        end
    end

    for plr, b in pairs(buckets) do
        if not seen[plr] then
            hideBucket(b)
            if not plr.Parent then
                b.root:Destroy()
                b.name:Destroy()
                b.dist:Destroy()
                b.hpBg:Destroy()
                b.hp:Destroy()
                b.head:Destroy()
                b.tracer:Destroy()
                buckets[plr] = nil
            end
        end
    end

    visibleCount = count
end

-- ====================================================================
-- HEDEF / AIMBOT / TRIGGER / RECOIL
-- ====================================================================

local function getTarget(cam)
    local me = LocalPlayer
    local camPos = cam.CFrame.Position
    local vp = cam.ViewportSize
    local cx, cy = vp.X * 0.5, vp.Y * 0.5
    local best, bestPos, bestPart, bestScore = nil, nil, nil, math.huge
    local bestDist = 0

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= me and teamAllowed(plr, Settings.AimbotTeamCheck) then
            local char, hum = getCharacter(plr)
            if char and hum then
                local part
                if Settings.AimbotHead then
                    part = char:FindFirstChild("Head")
                end
                part = part
                    or char:FindFirstChild("UpperTorso")
                    or char:FindFirstChild("Torso")
                    or char:FindFirstChild("HumanoidRootPart")
                if part then
                    local dist = (camPos - part.Position).Magnitude
                    if dist > 0.5 and dist <= Settings.AimbotRange then
                        local sp = project(cam, part.Position)
                        if sp then
                            local dx = sp.X - cx
                            local dy = sp.Y - cy
                            local score = math.sqrt(dx * dx + dy * dy)
                            if score <= Settings.AimbotFOV and score < bestScore then
                                local clear = true
                                if Settings.AimbotWallCheck then
                                    clear = not wallBlocked(camPos, part, char)
                                end
                                if clear then
                                    bestScore = score
                                    best = plr
                                    bestPart = part
                                    bestPos = part.Position
                                    bestDist = dist
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    if not best then
        return nil
    end

    local hrp = best.Character and best.Character:FindFirstChild("HumanoidRootPart")
    if Settings.AimbotPredict > 0 and (hrp or bestPart) then
        local vel = (hrp or bestPart).AssemblyLinearVelocity
        local t = (Settings.AimbotPredict / 100) * 0.10
        local lead = vel * t
        if lead.Magnitude > 8 then
            lead = lead.Unit * 8
        end
        bestPos = bestPos + lead
    end

    aimTargetName = best.Name
    aimTargetAt = os.clock() + 0.5
    return bestPos, bestPart, bestDist
end

local function click()
    local char = LocalPlayer.Character
    local tool = char and char:FindFirstChildOfClass("Tool")
    if tool then
        local ok = pcall(function()
            tool:Activate()
        end)
        if ok then
            return
        end
    end
    pcall(function()
        local vim = game:GetService("VirtualInputManager")
        local cam = Workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1, 1)
        local x = math.floor(vp.X * 0.5)
        local y = math.floor(vp.Y * 0.5)
        vim:SendMouseButtonEvent(x, y, 0, true, game, 1)
        vim:SendMouseButtonEvent(x, y, 0, false, game, 1)
    end)
end

local function getTriggerPart(cam)
    local camPos = cam.CFrame.Position
    local vp = cam.ViewportSize
    local cx, cy = vp.X * 0.5, vp.Y * 0.5
    local best, bestScore = nil, Settings.TriggerFOV

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and teamAllowed(plr, Settings.TriggerTeamCheck) then
            local char, hum = getCharacter(plr)
            if char and hum then
                for _, part in ipairs(char:GetChildren()) do
                    if part:IsA("BasePart") then
                        local dist = (camPos - part.Position).Magnitude
                        if dist <= Settings.TriggerRange then
                            local sp = project(cam, part.Position)
                            if sp then
                                local d = math.sqrt((sp.X - cx) ^ 2 + (sp.Y - cy) ^ 2)
                                if d <= bestScore then
                                    local clear = true
                                    if Settings.TriggerWallCheck then
                                        clear = not wallBlocked(camPos, part, char)
                                    end
                                    if clear then
                                        best = part
                                        bestScore = d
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

local function aimStep(dt, cam)
    local now = os.clock()

    -- GERI TEPME
    if Settings.Recoil and not Settings.Aimbot then
        local look = cam.CFrame.LookVector
        local pitch = math.asin(clamp(look.Y, -1, 1))
        local firing = false
        pcall(function()
            firing = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
        end)
        if firing then
            if recoilLastPitch then
                local delta = pitch - recoilLastPitch
                if delta > 0.0006 then
                    local strength = clamp(Settings.RecoilStrength / 100, 0, 1)
                    cam.CFrame = cam.CFrame * CFrame.Angles(-delta * strength, 0, 0)
                    pitch = pitch - delta * strength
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
        if now >= triggerNext then
            local part = getTriggerPart(cam)
            if part then
                triggerNext = now + math.max(0.01, Settings.TriggerDelay / 1000)
                click()
            else
                triggerNext = now + 0.04
            end
        end
    end

    -- AIMBOT
    if Settings.Aimbot then
        local target, part, dist = getTarget(cam)
        if target then
            local goal = CFrame.lookAt(cam.CFrame.Position, target)
            local alpha = 1 - clamp(Settings.AimbotSmooth / 100, 0, 0.98)
            alpha = clamp(1 - (1 - alpha) ^ math.max(0.1, dt * 60), 0.01, 1)
            if Settings.AimbotHardLock then
                alpha = 1
            end
            cam.CFrame = cam.CFrame:Lerp(goal, alpha)
        end
    end
end

-- ====================================================================
-- GUI
-- ====================================================================

local ui = {
    window = nil,
    toggles = {},
    sliders = {},
    pages = {},
    tabs = {},
}

local cleanup
local inputConns = {}
local hotkeyConn = nil

local function applyFreeMouse()
    pcall(function()
        if Settings.FreeMouse then
            UIS.MouseBehavior = Enum.MouseBehavior.Default
        else
            UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
        end
    end)
end

local function setSetting(key, value)
    Settings[key] = value
    if key == "FreeMouse" then
        applyFreeMouse()
    end
    local handle = ui.toggles[key]
    if handle then
        handle.Paint()
    end
end

local function buildGui()
    local window = inst("Frame", {
        Name = "Panel",
        Size = UDim2.fromOffset(330, 388),
        Position = UDim2.new(0.5, -165, 0.5, -194),
        BackgroundColor3 = C.bg,
        BorderSizePixel = 0,
        Active = true,
        ZIndex = 10,
        Parent = screen,
    })
    ui.window = window
    inst("UICorner", { CornerRadius = UDim.new(0, 10), Parent = window })
    inst("UIStroke", {
        Color = Settings.Color,
        Thickness = 1,
        Transparency = 0.35,
        Parent = window,
    })

    local header = inst("Frame", {
        Size = UDim2.new(1, 0, 0, 40),
        BackgroundColor3 = C.panel,
        BorderSizePixel = 0,
        ZIndex = 11,
        Parent = window,
    })
    inst("UICorner", { CornerRadius = UDim.new(0, 10), Parent = header })
    inst("Frame", {
        Size = UDim2.new(1, 0, 0, 16),
        Position = UDim2.new(0, 0, 1, -16),
        BackgroundColor3 = C.panel,
        BorderSizePixel = 0,
        ZIndex = 11,
        Parent = header,
    })
    inst("Frame", {
        Size = UDim2.new(1, -20, 0, 1),
        Position = UDim2.new(0, 10, 1, -1),
        BackgroundColor3 = Settings.Color,
        BackgroundTransparency = 0.45,
        BorderSizePixel = 0,
        ZIndex = 12,
        Parent = header,
    })

    local title = inst("TextLabel", {
        Size = UDim2.new(1, -70, 0, 20),
        Position = UDim2.new(0, 14, 0, 6),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        TextColor3 = C.text,
        Text = "SITHRA",
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 12,
        Parent = header,
    })
    inst("TextLabel", {
        Size = UDim2.new(1, -70, 0, 12),
        Position = UDim2.new(0, 14, 0, 23),
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextSize = 9,
        TextColor3 = C.sub,
        Text = BUILD .. "  |  ESP varsayilan acik",
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 12,
        Parent = header,
    })

    local close = inst("TextButton", {
        Size = UDim2.fromOffset(24, 24),
        Position = UDim2.new(1, -32, 0, 8),
        BackgroundColor3 = C.off,
        BackgroundTransparency = 0.2,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = C.sub,
        Text = "X",
        ZIndex = 13,
        Parent = header,
    })
    inst("UICorner", { CornerRadius = UDim.new(0, 6), Parent = close })

    local tabBar = inst("Frame", {
        Size = UDim2.new(1, -20, 0, 26),
        Position = UDim2.new(0, 10, 0, 44),
        BackgroundTransparency = 1,
        ZIndex = 11,
        Parent = window,
    })
    local tabLayout = inst("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        Padding = UDim.new(0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = tabBar,
    })
    tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left

    local pageHolder = inst("Frame", {
        Size = UDim2.new(1, -20, 1, -78),
        Position = UDim2.new(0, 10, 0, 74),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
        ZIndex = 11,
        Parent = window,
    })

    local function newPage(name)
        local page = inst("ScrollingFrame", {
            Name = name,
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = C.sub,
            CanvasSize = UDim2.new(0, 0, 0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            Visible = false,
            ZIndex = 12,
            Parent = pageHolder,
        })
        local layout = inst("UIListLayout", {
            Padding = UDim.new(0, 5),
            SortOrder = Enum.SortOrder.LayoutOrder,
            Parent = page,
        })
        layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
        ui.pages[name] = page
        return page
    end

    local pageVisual = newPage("Gorsel")
    local pageAim = newPage("Aim")
    local pageSet = newPage("Ayarlar")

    local function selectPage(name)
        for key, page in pairs(ui.pages) do
            page.Visible = (key == name)
        end
        for key, btn in pairs(ui.tabs) do
            btn.TextColor3 = (key == name) and Settings.Color or C.sub
            btn.BackgroundColor3 = (key == name) and C.row or C.off
        end
    end

    local tabOrder = 0
    local function tabButton(name, label)
        tabOrder = tabOrder + 1
        local btn = inst("TextButton", {
            Size = UDim2.new(0, 94, 1, 0),
            BackgroundColor3 = C.off,
            BorderSizePixel = 0,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            TextColor3 = C.sub,
            Text = label,
            LayoutOrder = tabOrder,
            ZIndex = 12,
            Parent = tabBar,
        })
        inst("UICorner", { CornerRadius = UDim.new(0, 6), Parent = btn })
        btn.MouseButton1Click:Connect(function()
            selectPage(name)
        end)
        ui.tabs[name] = btn
    end

    tabButton("Gorsel", "GORSEL")
    tabButton("Aim", "AIM")
    tabButton("Ayarlar", "AYARLAR")

    local order = 0
    local function section(parent, text)
        order = order + 1
        local lbl = inst("TextLabel", {
            Size = UDim2.new(1, 0, 0, 16),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold,
            TextSize = 9,
            TextColor3 = C.sub,
            Text = text,
            TextXAlignment = Enum.TextXAlignment.Left,
            LayoutOrder = order,
            Parent = parent,
        })
        return lbl
    end

    local function toggle(parent, label, key)
        order = order + 1
        local row = inst("Frame", {
            Size = UDim2.new(1, 0, 0, 29),
            BackgroundColor3 = C.row,
            BorderSizePixel = 0,
            LayoutOrder = order,
            Parent = parent,
        })
        inst("UICorner", { CornerRadius = UDim.new(0, 6), Parent = row })
        inst("TextLabel", {
            Size = UDim2.new(1, -70, 1, 0),
            Position = UDim2.new(0, 10, 0, 0),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamMedium,
            TextSize = 11,
            TextColor3 = C.text,
            Text = label,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = row,
        })
        local sw = inst("Frame", {
            Size = UDim2.fromOffset(34, 18),
            Position = UDim2.new(1, -44, 0.5, -9),
            BackgroundColor3 = C.off,
            BorderSizePixel = 0,
            Parent = row,
        })
        inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = sw })
        local knob = inst("Frame", {
            Size = UDim2.fromOffset(14, 14),
            Position = UDim2.fromOffset(2, 2),
            BackgroundColor3 = Color3.fromRGB(210, 216, 226),
            BorderSizePixel = 0,
            Parent = sw,
        })
        inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = knob })

        local function paint()
            local on = Settings[key] == true
            sw.BackgroundColor3 = on and Settings.Color or C.off
            knob.Position = on and UDim2.fromOffset(18, 2) or UDim2.fromOffset(2, 2)
        end

        local btn = inst("TextButton", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Text = "",
            Parent = row,
        })
        btn.MouseButton1Click:Connect(function()
            setSetting(key, not Settings[key])
        end)

        ui.toggles[key] = { Paint = paint }
        paint()
        return row
    end

    local dragging = nil
    local function slider(parent, label, key, minV, maxV)
        order = order + 1
        local row = inst("Frame", {
            Size = UDim2.new(1, 0, 0, 38),
            BackgroundColor3 = C.row,
            BorderSizePixel = 0,
            LayoutOrder = order,
            Parent = parent,
        })
        inst("UICorner", { CornerRadius = UDim.new(0, 6), Parent = row })
        inst("TextLabel", {
            Size = UDim2.new(1, -70, 0, 16),
            Position = UDim2.new(0, 10, 0, 3),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamMedium,
            TextSize = 10,
            TextColor3 = C.text,
            Text = label,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = row,
        })
        local val = inst("TextLabel", {
            Size = UDim2.new(0, 60, 0, 16),
            Position = UDim2.new(1, -70, 0, 3),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            TextColor3 = Settings.Color,
            Text = tostring(Settings[key]),
            TextXAlignment = Enum.TextXAlignment.Right,
            Parent = row,
        })
        local track = inst("Frame", {
            Size = UDim2.new(1, -20, 0, 5),
            Position = UDim2.new(0, 10, 0, 26),
            BackgroundColor3 = C.off,
            BorderSizePixel = 0,
            Parent = row,
        })
        inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = track })
        local fill = inst("Frame", {
            Size = UDim2.new(0, 0, 1, 0),
            BackgroundColor3 = Settings.Color,
            BorderSizePixel = 0,
            Parent = track,
        })
        inst("UICorner", { CornerRadius = UDim.new(1, 0), Parent = fill })

        local function setValue(v, fire)
            v = clamp(math.floor(v + 0.5), minV, maxV)
            Settings[key] = v
            val.Text = tostring(v)
            local frac = (v - minV) / math.max(maxV - minV, 1)
            fill.Size = UDim2.new(frac, 0, 1, 0)
            if fire then
                -- anlik uygulanacak ek islem yok
            end
        end

        track.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch then
                dragging = { track = track, set = setValue, minV = minV, maxV = maxV }
                local w = track.AbsoluteSize.X
                if w > 0 then
                    setValue(minV + clamp((input.Position.X - track.AbsolutePosition.X) / w, 0, 1) * (maxV - minV), true)
                end
            end
        end)

        ui.sliders[key] = { Set = setValue }
        setValue(Settings[key], false)
        return row
    end

    local function colorButton(parent, color, x)
        local btn = inst("TextButton", {
            Size = UDim2.fromOffset(28, 28),
            Position = UDim2.fromOffset(x, 0),
            BackgroundColor3 = color,
            BorderSizePixel = 0,
            Text = "",
            Parent = parent,
        })
        inst("UICorner", { CornerRadius = UDim.new(0, 6), Parent = btn })
        inst("UIStroke", { Color = C.stroke, Thickness = 1, Parent = btn })
        btn.MouseButton1Click:Connect(function()
            Settings.Color = color
            notify("Renk degisti")
        end)
        return btn
    end

    -- GORSEL
    section(pageVisual, "ESP")
    toggle(pageVisual, "ESP Acik", "Enabled")
    toggle(pageVisual, "Kutu", "Box")
    toggle(pageVisual, "Isim", "Name")
    toggle(pageVisual, "Saglik", "Health")
    toggle(pageVisual, "Mesafe", "Distance")
    toggle(pageVisual, "Tracer", "Tracer")
    toggle(pageVisual, "Kafa Noktasi", "HeadDot")
    toggle(pageVisual, "Takim Kontrolu", "TeamCheck")
    toggle(pageVisual, "Hedef Vurgusu", "Highlight")

    -- AIM
    section(pageAim, "AIMBOT")
    toggle(pageAim, "Aimbot  ( - )", "Aimbot")
    toggle(pageAim, "Kafa Vurusu", "AimbotHead")
    toggle(pageAim, "Takim Kontrolu", "AimbotTeamCheck")
    toggle(pageAim, "Duvar Kontrolu", "AimbotWallCheck")
    toggle(pageAim, "Aninda Kilit", "AimbotHardLock")
    slider(pageAim, "FOV", "AimbotFOV", 20, 400)
    slider(pageAim, "Mesafe", "AimbotRange", 50, 800)
    slider(pageAim, "Yumusatma", "AimbotSmooth", 0, 90)
    slider(pageAim, "Tahmin", "AimbotPredict", 0, 100)

    section(pageAim, "TRIGGERBOT")
    toggle(pageAim, "Triggerbot  ( T )", "Triggerbot")
    toggle(pageAim, "Takim Kontrolu", "TriggerTeamCheck")
    toggle(pageAim, "Duvar Kontrolu", "TriggerWallCheck")
    slider(pageAim, "Trigger FOV", "TriggerFOV", 5, 100)
    slider(pageAim, "Trigger Mesafe", "TriggerRange", 20, 600)
    slider(pageAim, "Trigger Gecikme", "TriggerDelay", 10, 400)

    section(pageAim, "GERI TEPME")
    toggle(pageAim, "Recoil Control", "Recoil")
    slider(pageAim, "Recoil Gucu", "RecoilStrength", 0, 100)

    section(pageAim, "MOUSE")
    toggle(pageAim, "Mouse Serbest  ( + )", "FreeMouse")

    -- AYARLAR
    section(pageSet, "RENK")
    local colors = {
        Color3.fromRGB(0, 162, 255),
        Color3.fromRGB(0, 230, 140),
        Color3.fromRGB(255, 180, 0),
        Color3.fromRGB(255, 70, 90),
        Color3.fromRGB(235, 238, 245),
    }
    local colorRow = inst("Frame", {
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundTransparency = 1,
        LayoutOrder = order + 1,
        Parent = pageSet,
    })
    order = order + 1
    for i, col in ipairs(colors) do
        colorButton(colorRow, col, (i - 1) * 34)
    end
    section(pageSet, "DURUM")
    local info = inst("TextLabel", {
        Size = UDim2.new(1, 0, 0, 62),
        BackgroundColor3 = C.row,
        BorderSizePixel = 0,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextColor3 = C.sub,
        TextWrapped = true,
        Text = "Build " .. BUILD .. "\nESP varsayilan acik. Panel: RightShift\nAimbot: -  |  Trigger: T  |  Panik: End",
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        LayoutOrder = order + 1,
        Parent = pageSet,
    })
    order = order + 1
    inst("UICorner", { CornerRadius = UDim.new(0, 6), Parent = info })

    local panicBtn = inst("TextButton", {
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = Color3.fromRGB(120, 30, 44),
        BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        TextColor3 = Color3.fromRGB(255, 220, 225),
        Text = "PANIK - HEPSINI KAPAT",
        LayoutOrder = order + 1,
        Parent = pageSet,
    })
    order = order + 1
    inst("UICorner", { CornerRadius = UDim.new(0, 6), Parent = panicBtn })

    local function syncAll()
        for key, handle in pairs(ui.toggles) do
            handle.Paint()
        end
        for key, handle in pairs(ui.sliders) do
            handle.Set(Settings[key], false)
        end
    end

    local function panic()
        Settings.Enabled = false
        Settings.Aimbot = false
        Settings.Triggerbot = false
        Settings.Recoil = false
        Settings.FreeMouse = false
        applyFreeMouse()
        syncAll()
        notify("Panik: tum ozellikler kapali")
    end

    panicBtn.MouseButton1Click:Connect(panic)

    close.MouseButton1Click:Connect(function()
        if cleanup then
            cleanup()
        end
    end)

    -- surukleme
    local dragStart = nil
    header.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragStart = {
                x = input.Position.X,
                y = input.Position.Y,
                px = window.Position.X.Offset,
                py = window.Position.Y.Offset,
            }
        end
    end)

    local function clampWindow()
        local vp = screen.AbsoluteSize
        local size = window.AbsoluteSize
        local pos = window.Position
        local x = clamp(pos.X.Offset, 4, math.max(4, vp.X - size.X - 4))
        local y = clamp(pos.Y.Offset, 4, math.max(4, vp.Y - size.Y - 4))
        window.Position = UDim2.fromOffset(x, y)
    end

    table.insert(inputConns, UIS.InputChanged:Connect(function(input)
        if dragging then
            local w = dragging.track.AbsoluteSize.X
            if w > 0 then
                local frac = clamp((input.Position.X - dragging.track.AbsolutePosition.X) / w, 0, 1)
                dragging.set(dragging.minV + frac * (dragging.maxV - dragging.minV), true)
            end
        end
        if dragStart
            and (input.UserInputType == Enum.UserInputType.MouseMovement
                or input.UserInputType == Enum.UserInputType.Touch) then
            window.Position = UDim2.fromOffset(
                dragStart.px + (input.Position.X - dragStart.x),
                dragStart.py + (input.Position.Y - dragStart.y)
            )
        end
    end))

    table.insert(inputConns, UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = nil
            if dragStart then
                dragStart = nil
                clampWindow()
            end
        end
    end))

    selectPage("Gorsel")
    print("[SITHRA-X] 2/4 GUI")
end

local guiOk, guiErr = pcall(buildGui)
if not guiOk then
    warn("[SITHRA-X] GUI hatasi: " .. tostring(guiErr))
end

-- ====================================================================
-- TUSLAR
-- ====================================================================

hotkeyConn = UIS.InputBegan:Connect(function(input, gpe)
    if gpe then
        return
    end
    local code = input.KeyCode
    if code == Enum.KeyCode.RightShift then
        if ui.window then
            ui.window.Visible = not ui.window.Visible
        end
    elseif code == Enum.KeyCode.Minus then
        setSetting("Aimbot", not Settings.Aimbot)
        notify("Aimbot: " .. (Settings.Aimbot and "ACIK" or "KAPALI"))
    elseif code == Enum.KeyCode.Equals then
        setSetting("FreeMouse", not Settings.FreeMouse)
        notify("Mouse: " .. (Settings.FreeMouse and "SERBEST" or "KILITLI"))
    elseif code == Enum.KeyCode.T then
        setSetting("Triggerbot", not Settings.Triggerbot)
        notify("Triggerbot: " .. (Settings.Triggerbot and "ACIK" or "KAPALI"))
    elseif code == Enum.KeyCode.End then
        Settings.Enabled = false
        Settings.Aimbot = false
        Settings.Triggerbot = false
        Settings.Recoil = false
        Settings.FreeMouse = false
        applyFreeMouse()
        for _, handle in pairs(ui.toggles) do
            handle.Paint()
        end
        notify("PANIK: hepsi kapali")
    end
end)

-- ====================================================================
-- ANA DONGU
-- ====================================================================

local conn = RunService.RenderStepped:Connect(function(dt)
    if not running then
        return
    end

    if noticeUntil > 0 and os.clock() > noticeUntil then
        notice.Visible = false
        noticeUntil = 0
    end

    local cam = Workspace.CurrentCamera
    if not cam then
        return
    end

    local okAim, errAim = pcall(aimStep, dt, cam)
    if not okAim and errAim ~= lastError then
        lastError = tostring(errAim)
        warn("[SITHRA-X] aim hatasi: " .. lastError)
    end

    espAccum = espAccum + dt
    if espAccum >= 0.05 then
        espAccum = 0
        local okEsp, errEsp = pcall(drawEsp, cam)
        if not okEsp and errEsp ~= lastError then
            lastError = tostring(errEsp)
            warn("[SITHRA-X] esp hatasi: " .. lastError)
        end
    end
end)

print("[SITHRA-X] 3/4 dongu")

-- ====================================================================
-- TEMIZLIK
-- ====================================================================

cleanup = function()
    if not running then
        return
    end
    running = false
    pcall(function()
        conn:Disconnect()
    end)
    if hotkeyConn then
        pcall(function()
            hotkeyConn:Disconnect()
        end)
        hotkeyConn = nil
    end
    for _, c in ipairs(inputConns) do
        pcall(function()
            c:Disconnect()
        end)
    end
    inputConns = {}
    pcall(function()
        UIS.MouseBehavior = Enum.MouseBehavior.Default
    end)
    pcall(function()
        screen:Destroy()
    end)
    pcall(function()
        local env = getgenv()
        if env then
            env.SITHRA_X_Cleanup = nil
        end
    end)end

pcall(function()
    local env = getgenv()
    if env then
        env.SITHRA_X_Cleanup = cleanup
    end
end)

-- cleanup tanimi icinde kullanilan isimler icin bos bekci
print("[SITHRA-X] 4/4 hazir | ESP acik")
