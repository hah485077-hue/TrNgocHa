-- VIP CYBER EDITION v8.0 OVERDRIVE (Animated Cyber UI + Tabbed Hub + Full Core Logic)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")
local HttpService = game:GetService("HttpService")

local p = Players.LocalPlayer
local pg = p:WaitForChild("PlayerGui")
local cam = workspace.CurrentCamera

if _G.__COMBINED_CLEANUP then pcall(_G.__COMBINED_CLEANUP) end
local conns = {}
local function track(c) table.insert(conns, c); return c end
_G.__COMBINED_CLEANUP = function()
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    conns = {}
    for _, name in ipairs({"VipMenu", "VipKeyModal", "VipKeyTimerGui"}) do
        local old = pg:FindFirstChild(name)
        if old then old:Destroy() end
    end
end
pcall(_G.__COMBINED_CLEANUP)

local KEY_FILE = "VipCyber_KeyState.json"
local KeysConfig = {
    ["TUONGNGOCHA2011"] = 9999999999 * 86400,
    ["TTLTNHTTHV"]      = 7 * 86400,
}

local function loadKeyRecord()
    local data = nil
    pcall(function()
        if isfile and readfile and isfile(KEY_FILE) then
            data = HttpService:JSONDecode(readfile(KEY_FILE))
        end
    end)
    if type(data) ~= "table" or type(data.key) ~= "string" then return nil end
    return data
end

local function saveKeyRecord(keyStr, durationSec)
    local now = os.time()
    local payload = { key = keyStr, startedAt = now, expiresAt = now + durationSec }
    pcall(function()
        if writefile then writefile(KEY_FILE, HttpService:JSONEncode(payload)) end
    end)
    return payload
end

local function fmtDateShort(ts)
    local d = os.date("*t", ts)
    return string.format("%02d/%02d/%02d", d.day, d.month, d.year % 100)
end

local function fmtDaysLeft(sec)
    local days = math.max(0, math.ceil(sec / 86400))
    if days >= 999999999 then return "9999999999 ngày" end
    return tostring(days) .. " ngày"
end

-- Hiệu ứng nền động (hạt cyber bay + đường quét scanner) cho Frame
local function attachAnimatedCyberBg(parentFrame, particleCount, accentA, accentB)
    local bgLayer = Instance.new("Frame", parentFrame)
    bgLayer.Name = "CyberBgLayer"
    bgLayer.Size = UDim2.new(1, 0, 1, 0)
    bgLayer.BackgroundTransparency = 1
    bgLayer.ClipsDescendants = true
    bgLayer.ZIndex = 1

    -- Lưới ngang & dọc mờ tạo chiều sâu công nghệ
    for i = 1, 5 do
        local hLine = Instance.new("Frame", bgLayer)
        hLine.Size = UDim2.new(1, 0, 0, 1)
        hLine.Position = UDim2.new(0, 0, i / 6, 0)
        hLine.BackgroundColor3 = accentA
        hLine.BackgroundTransparency = 0.91
        hLine.BorderSizePixel = 0
        hLine.ZIndex = 1
    end
    for i = 1, 6 do
        local vLine = Instance.new("Frame", bgLayer)
        vLine.Size = UDim2.new(0, 1, 1, 0)
        vLine.Position = UDim2.new(i / 7, 0, 0, 0)
        vLine.BackgroundColor3 = accentB
        vLine.BackgroundTransparency = 0.92
        vLine.BorderSizePixel = 0
        vLine.ZIndex = 1
    end

    -- Đường quét Scanner chạy dọc
    local scanLine = Instance.new("Frame", bgLayer)
    scanLine.Size = UDim2.new(1, 0, 0, 2)
    scanLine.Position = UDim2.new(0, 0, 0, 0)
    scanLine.BackgroundColor3 = accentA
    scanLine.BackgroundTransparency = 0.55
    scanLine.BorderSizePixel = 0
    scanLine.ZIndex = 2
    local scanGrad = Instance.new("UIGradient", scanLine)
    scanGrad.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.5, 0.15),
        NumberSequenceKeypoint.new(1, 1)
    })

    -- Các hạt năng lượng trôi nổi
    local particles = {}
    for i = 1, particleCount do
        local dot = Instance.new("Frame", bgLayer)
        local sz = math.random(2, 5)
        dot.Size = UDim2.new(0, sz, 0, sz)
        dot.Position = UDim2.new(math.random(), 0, math.random(), 0)
        dot.BackgroundColor3 = (i % 2 == 0) and accentA or accentB
        dot.BackgroundTransparency = math.random(35, 70) / 100
        dot.BorderSizePixel = 0
        dot.ZIndex = 2
        Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
        table.insert(particles, {
            obj = dot,
            x = math.random(),
            y = math.random(),
            speedY = (math.random(12, 35) / 100),
            driftX = (math.random(-10, 10) / 100),
            phase = math.random() * 6.28
        })
    end

    local t = 0
    track(RunService.RenderStepped:Connect(function(dt)
        if not parentFrame or not parentFrame.Parent or not parentFrame.Visible then return end
        t = t + dt
        local scanY = (t * 0.28) % 1
        scanLine.Position = UDim2.new(0, 0, scanY, 0)

        for _, pt in ipairs(particles) do
            pt.y = pt.y - pt.speedY * dt
            pt.x = (pt.x + math.sin(t * 1.6 + pt.phase) * pt.driftX * dt) % 1
            if pt.y < -0.05 then
                pt.y = 1.05
                pt.x = math.random()
            end
            pt.obj.Position = UDim2.new(pt.x, 0, pt.y, 0)
        end
    end))
end

-- Kéo thả khung UI mượt cho cả chuột và cảm ứng
local function makeDraggable(dragHandle, targetFrame)
    local dragging, dragInput, dragStart, startPos = false, nil, nil, nil
    track(dragHandle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragInput = input
            dragStart = input.Position
            startPos = targetFrame.Position
        end
    end))
    track(UIS.InputChanged:Connect(function(input)
        if dragging and input == dragInput and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType.Touch) then
            local delta = input.Position - dragStart
            targetFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end))
    track(UIS.InputEnded:Connect(function(input)
        if input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
            dragInput = nil
        end
    end))
end

local savedKeyRecord = loadKeyRecord()
local keyHolder = { current = nil }

local function startMainScript()
    local SCALE_FILE = "VipCyber_Scale.txt"
    local savedScaleVal = 1
    pcall(function()
        if isfile and readfile and isfile(SCALE_FILE) then
            local n = tonumber(readfile(SCALE_FILE))
            if n then savedScaleVal = math.clamp(n, 0.55, 1.35) end
        end
    end)

    local Config = {
        Lock = false, Fly = false, Fast = false, Noclip = false, ESP = false,
        NoRagdoll = false, FallBoost = true, FallBoostSpeed = 50,
        RunSpeed = 50, FlySpeed = 60,
        AutoRetreat = true, AFKRetreat = false, ScanRadius = 30,
        PredictiveRange = 80, SafeDistance = 30, RetreatDistance = 42,
        PredictTime = 0.25, AimSensitivity = 78, AimDotThresh = 0.85, RayMissThresh = 9.0,
        SoundEnabled = true
    }

    local Character, Humanoid, Root
    local HealthConn, HeartbeatConn
    local lastGlobalTeleTime, lastDamageTime, lastTp = 0, 0, 0
    local comboWatchUntil = 0
    local dodgedMemory = {}
    local tgt, flyBV, flyBG, savedPos, diedConn = nil, nil, nil, nil, nil
    local upS, dnS = 0, 0
    local espGuis = {}
    local currentDodgeState = "SAFE"
    local isRagdolledNow = false

    local function isInVehicle(hum, char)
        if not hum then return false end
        if hum.Sit or hum.SeatPart ~= nil then return true end
        local c = char or hum.Parent
        if not c then return false end
        local rp = c:FindFirstChild("HumanoidRootPart")
        if rp then
            for _, joint in ipairs(rp:GetJoints()) do
                if joint:IsA("Weld") or joint:IsA("WeldConstraint") or joint:IsA("Motor6D") then
                    local other = (joint.Part0 == rp) and joint.Part1 or joint.Part0
                    if other and not other:IsDescendantOf(c) then
                        local model = other:FindFirstAncestorOfClass("Model")
                        local mName = string.lower((model and model.Name or other.Name))
                        if string.find(mName, "sled", 1, true) or string.find(mName, "car", 1, true)
                            or string.find(mName, "kart", 1, true) or string.find(mName, "vehicle", 1, true)
                            or string.find(mName, "bike", 1, true) or string.find(mName, "seat", 1, true)
                            or other.Parent ~= workspace then
                            return true
                        end
                    end
                end
            end
        end
        return false
    end

    local TearThemes = {
        SAFE     = {Primary = Color3.fromRGB(0, 245, 255), Secondary = Color3.fromRGB(80, 255, 170),  Light = Color3.fromRGB(0, 255, 220)},
        SKILL    = {Primary = Color3.fromRGB(255, 40, 180), Secondary = Color3.fromRGB(0, 245, 255),  Light = Color3.fromRGB(255, 60, 200)},
        COMBO    = {Primary = Color3.fromRGB(255, 110, 20), Secondary = Color3.fromRGB(255, 220, 40), Light = Color3.fromRGB(255, 130, 30)},
        DANGER   = {Primary = Color3.fromRGB(255, 30, 60),  Secondary = Color3.fromRGB(190, 0, 255),  Light = Color3.fromRGB(255, 40, 70)},
        AFK_TELE = {Primary = Color3.fromRGB(255, 210, 40), Secondary = Color3.fromRGB(0, 255, 200),  Light = Color3.fromRGB(255, 220, 60)},
        FIGHT    = {Primary = Color3.fromRGB(0, 220, 255), Secondary = Color3.fromRGB(160, 70, 255), Light = Color3.fromRGB(0, 230, 255)}
    }

    local function playSoundLocal(soundId, volume, pitch)
        if not Config.SoundEnabled then return end
        task.spawn(function()
            pcall(function()
                local s = Instance.new("Sound")
                s.SoundId = soundId; s.Volume = volume or 1; s.PlaybackSpeed = pitch or 1
                s.Parent = SoundService; s:Play(); Debris:AddItem(s, 4)
            end)
        end)
    end

    local function spawnTearBurst(position, lookVector, scaleMult, theme)
        local mult = scaleMult or 1
        task.spawn(function()
            pcall(function()
                local dir = (lookVector and lookVector.Magnitude > 0.05) and lookVector.Unit or Vector3.new(0, 0, -1)
                local center = position + Vector3.new(0, 1.2, 0)
                local baseCF = CFrame.lookAt(center, center + dir)
                local tearCF = baseCF * CFrame.Angles(0, 0, math.rad(90))
                local folder = Instance.new("Folder"); folder.Name = "CyberSpaceTear"; folder.Parent = workspace; Debris:AddItem(folder, 1.2)
                local voidCore = Instance.new("Part")
                voidCore.Shape = Enum.PartType.Cylinder; voidCore.Size = Vector3.new(0.45 * mult, 1.4 * mult, 12.5 * mult)
                voidCore.Anchored = true; voidCore.CanCollide = false; voidCore.Material = Enum.Material.Neon
                voidCore.Color = Color3.fromRGB(8, 2, 18); voidCore.CFrame = tearCF; voidCore.Parent = folder
                TweenService:Create(voidCore, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                    Size = Vector3.new(0.05, 0.05, 0.05), Transparency = 1
                }):Play()
            end)
        end)
    end

    local function createSpaceTear(position, lookVector, endPosition, stateKey)
        local theme = TearThemes[stateKey or currentDodgeState] or TearThemes.SAFE
        playSoundLocal("rbxassetid://6042053626", 0.95, 1.15)
        spawnTearBurst(position, lookVector, 1.0, theme)
        if endPosition then spawnTearBurst(endPosition, lookVector, 0.78, theme) end
    end

    local attackAnimKeywords = {"atk", "attack", "punch", "kick", "slash", "swing", "hit", "strike", "combo", "m1", "m2", "skill", "cast", "slam", "lunge", "dash", "heavy"}

    local function isEnemyActivelyAttacking(char)
        if not char then return false end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if isInVehicle(hum, char) then return false end
        local animator = hum and hum:FindFirstChildOfClass("Animator")
        if animator then
            for _, trk in ipairs(animator:GetPlayingAnimationTracks()) do
                if trk.IsPlaying and trk.WeightCurrent > 0.2 then
                    local low = string.lower(trk.Name)
                    for _, kw in ipairs(attackAnimKeywords) do
                        if string.find(low, kw, 1, true) then return true end
                    end
                end
            end
        end
        return false
    end

    local function checkIsRagdolled(char, hum)
        if not char or not hum or isInVehicle(hum, char) then return false end
        local st = hum:GetState()
        if st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.FallingDown or st == Enum.HumanoidStateType.Physics then return true end
        return hum.PlatformStand and not Config.Fly
    end

    local function isEnemyAimingAtMe(oRoot, targetPos, maxAngleDot)
        local toMe3D = targetPos - oRoot.Position
        if toMe3D.Magnitude < 0.2 then return true, 1 end
        local flatToMe = Vector3.new(toMe3D.X, 0, toMe3D.Z)
        local flatLook = Vector3.new(oRoot.CFrame.LookVector.X, 0, oRoot.CFrame.LookVector.Z)
        local dot = (flatToMe.Magnitude > 0.1 and flatLook.Magnitude > 0.1) and flatLook.Unit:Dot(flatToMe.Unit) or -1
        return dot >= (maxAngleDot or Config.AimDotThresh), dot
    end

    local function pickSafestEnvPosition(origin, preferredDir, stepDist, threats)
        local rayParams = RaycastParams.new()
        rayParams.FilterDescendantsInstances = Character and {Character} or {}
        rayParams.FilterType = Enum.RaycastFilterType.Exclude

        local baseDir = (preferredDir and preferredDir.Magnitude > 0.05) and Vector3.new(preferredDir.X, 0, preferredDir.Z).Unit or -Root.CFrame.LookVector
        baseDir = Vector3.new(baseDir.X, 0, baseDir.Z)
        if baseDir.Magnitude < 0.05 then baseDir = Vector3.new(0, 0, -1) else baseDir = baseDir.Unit end

        local angles = {0, 28, -28, 56, -56, 88, -88, 122, -122, 155, -155, 180}
        local bestPos, bestDir, bestScore = origin + baseDir * math.max(6, stepDist * 0.5), baseDir, -math.huge

        for _, deg in ipairs(angles) do
            local rad = math.rad(deg)
            local dir = Vector3.new(
                baseDir.X * math.cos(rad) - baseDir.Z * math.sin(rad),
                0,
                baseDir.X * math.sin(rad) + baseDir.Z * math.cos(rad)
            ).Unit

            local hitWall = workspace:Raycast(origin + Vector3.new(0, 1.5, 0), dir * stepDist, rayParams)
            local d = hitWall and math.max(5, (hitWall.Position - origin).Magnitude - 3.5) or stepDist
            local cand = origin + dir * d

            local ceilHit = workspace:Raycast(cand + Vector3.new(0, 2.0, 0), Vector3.new(0, 16, 0), rayParams)
            local ground = workspace:Raycast(cand + Vector3.new(0, 12, 0), Vector3.new(0, -65, 0), rayParams)
            if ground then
                cand = Vector3.new(cand.X, ground.Position.Y + 3.2, cand.Z)
            else
                cand = Vector3.new(cand.X, math.max(origin.Y, cand.Y), cand.Z)
            end

            local score = 0
            if ground then score = score + 40 else score = score - 80 end
            if not ceilHit then score = score + 15 end
            if hitWall then score = score - 25 end

            if threats then
                for _, th in ipairs(threats) do
                    local tPos = th.pos
                    local tVel = th.vel or Vector3.zero
                    local distNow = (cand - tPos).Magnitude
                    score = score + math.min(distNow, 75) * 1.4

                    for _, dt in ipairs({0.25, 0.45, 0.65}) do
                        local predPos = tPos + tVel * dt
                        local dPred = (cand - predPos).Magnitude
                        if dPred < 16 then score = score - (16 - dPred) * 8 end
                    end

                    if th.dir and th.dir.Magnitude > 0.1 then
                        local toCand = cand - tPos
                        local proj = toCand:Dot(th.dir.Unit)
                        if proj > 0 and proj < 70 then
                            local perp = (toCand - th.dir.Unit * proj).Magnitude
                            if perp < 14 then score = score - (14 - perp) * 6 end
                        end
                    end
                end
            end

            if score > bestScore then
                bestScore = score
                bestPos = cand
                bestDir = dir
            end
        end

        return bestPos, bestDir
    end

    local function collectNearbyThreats(radius)
        local threats = {}
        if not Root then return threats end
        local myPos = Root.Position
        for _, other in ipairs(Players:GetPlayers()) do
            if other ~= p and other.Character then
                local oRoot = other.Character:FindFirstChild("HumanoidRootPart")
                local oHum = other.Character:FindFirstChildOfClass("Humanoid")
                if oRoot and oHum and oHum.Health > 0 and not isInVehicle(oHum, other.Character) then
                    local dist = (myPos - oRoot.Position).Magnitude
                    if dist <= radius then
                        local vel = oRoot.AssemblyLinearVelocity
                        local dir = vel.Magnitude > 8 and vel.Unit or oRoot.CFrame.LookVector
                        table.insert(threats, {root = oRoot, pos = oRoot.Position, vel = vel, dir = dir, dist = dist, attacking = isEnemyActivelyAttacking(other.Character)})
                    end
                end
            end
        end
        return threats
    end

    -- Chỉ kích hoạt khi kẻ địch thực sự dùng chiêu (không tự tele chỉ vì đứng gần)
    local function scanAllIncomingSkills30m()
        if not Root or not Root.Parent or isInVehicle(Humanoid, Character) then return false, nil, false, nil, nil end
        local now = os.clock()
        local myPos = Root.Position
        local scanRange = math.max(Config.SafeDistance, Config.AFKRetreat and 60 or 30)
        local strictDot = math.max(Config.AimDotThresh, 0.85)
        local threats = collectNearbyThreats(scanRange)

        for _, th in ipairs(threats) do
            local oRoot = th.root
            if th.attacking then
                local aiming = isEnemyAimingAtMe(oRoot, myPos, strictDot)
                local toMe = myPos - oRoot.Position
                local distFlat = Vector3.new(toMe.X, 0, toMe.Z).Magnitude
                local skillProjPos = oRoot.Position + oRoot.CFrame.LookVector * math.clamp(distFlat, 4, scanRange)
                local skillHitsMe = (skillProjPos - myPos).Magnitude <= 14
                local verticalThreat = math.abs(toMe.Y) > 10 and th.dist <= 45
                if th.dist <= scanRange and (aiming or skillHitsMe or verticalThreat) then
                    local memExp = dodgedMemory[oRoot]
                    if not memExp or now > memExp then
                        -- Tính hướng dự đoán chiêu để né vuông góc / tránh quỹ đạo chiêu
                        local skillDir = oRoot.CFrame.LookVector
                        local away = myPos - oRoot.Position
                        if away.Magnitude < 0.1 then away = -Root.CFrame.LookVector end
                        local perp = Vector3.new(-skillDir.Z, 0, skillDir.X)
                        if perp:Dot(away) < 0 then perp = -perp end
                        local evadeDir = (away.Unit * 0.65 + perp.Unit * 0.35)
                        if evadeDir.Magnitude < 0.05 then evadeDir = away else evadeDir = evadeDir.Unit end
                        return true, evadeDir, now < comboWatchUntil, oRoot, threats
                    end
                end
            end
        end
        return false, nil, false, nil, threats
    end

    local function executeEvade(mode, customDir, isComboFollow, threatKey, threats)
        if not Root or not Root.Parent or isInVehicle(Humanoid, Character) then return end
        if mode == "AFK" and not Config.AFKRetreat then return end
        if mode ~= "AFK" and not Config.AutoRetreat then return end
        local now = os.clock()
        if now - lastGlobalTeleTime < ((mode == "DAMAGE") and 0.35 or 0.5) then return end
        lastGlobalTeleTime = now
        if threatKey then dodgedMemory[threatKey] = now + 1.3 end
        local oldPos = Root.Position
        local step = (mode == "AFK") and 32 or 22
        local endPos, dir = pickSafestEnvPosition(oldPos, customDir or -Root.CFrame.LookVector, step, threats or collectNearbyThreats(60))
        Root.CFrame = CFrame.new(endPos, endPos + dir)
        Root.AssemblyLinearVelocity = Vector3.zero
        createSpaceTear(oldPos, dir, endPos, mode)
    end

    local function afkScanAndEvade60m()
        if not Root or not Root.Parent or isInVehicle(Humanoid, Character) then return end
        local threats = collectNearbyThreats(60)
        if #threats == 0 then return end
        local nearest = threats[1]
        for _, th in ipairs(threats) do
            if th.dist < nearest.dist then nearest = th end
        end
        if not nearest.attacking then return end
        local away = Root.Position - nearest.pos
        if away.Magnitude < 0.1 then away = -Root.CFrame.LookVector end
        currentDodgeState = "AFK_TELE"
        executeEvade("AFK", away.Unit, false, nearest.root, threats)
    end

    local function setupCharacter(char)
        Character = char; Humanoid = char:WaitForChild("Humanoid"); Root = char:WaitForChild("HumanoidRootPart")
        dodgedMemory = {}
        if HealthConn then HealthConn:Disconnect() end
        local lastHealth = Humanoid.Health
        HealthConn = Humanoid.HealthChanged:Connect(function(newHealth)
            local dmg = lastHealth - newHealth; lastHealth = newHealth
            if dmg > 0 and not isInVehicle(Humanoid, Character) then
                lastDamageTime = os.clock(); comboWatchUntil = os.clock() + 1.2; currentDodgeState = "DANGER"
                if Config.AutoRetreat or Config.AFKRetreat then
                    local mode = Config.AFKRetreat and "AFK" or "DAMAGE"
                    task.spawn(function() executeEvade(mode, nil, false, nil, collectNearbyThreats(60)) end)
                end
            end
        end)
        if HeartbeatConn then HeartbeatConn:Disconnect() end
        local lastCheck = 0
        HeartbeatConn = RunService.Heartbeat:Connect(function()
            if not Character or not Humanoid or not Root or not Root.Parent or isInVehicle(Humanoid, Character) then
                currentDodgeState = "SAFE"; return
            end
            isRagdolledNow = checkIsRagdolled(Character, Humanoid)
            local now = os.clock()
            if now - lastCheck >= 0.06 and (Config.AutoRetreat or Config.AFKRetreat) then
                lastCheck = now
                local hasDanger, dir, isCombo, key, threats = scanAllIncomingSkills30m()
                if hasDanger then
                    currentDodgeState = isCombo and "COMBO" or "SKILL"
                    executeEvade(Config.AFKRetreat and "AFK" or "SKILL", dir, isCombo, key, threats)
                end
            end
        end)
    end
    if p.Character then setupCharacter(p.Character) end
    track(p.CharacterAdded:Connect(setupCharacter))

    local function removeESP(pl) if espGuis[pl] then if espGuis[pl].Gui then espGuis[pl].Gui:Destroy() end; espGuis[pl] = nil end end
    track(Players.PlayerRemoving:Connect(removeESP))
    local function clearESP() for _, d in pairs(espGuis) do if d.Gui then d.Gui:Destroy() end end; espGuis = {} end

    local function createESP(pl)
        local char = pl.Character; local head = char and char:FindFirstChild("Head"); local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not head or not hum then return end
        local bb = Instance.new("BillboardGui", head); bb.Size = UDim2.new(0, 125, 0, 46); bb.StudsOffset = Vector3.new(0, 2.5, 0); bb.AlwaysOnTop = true
        local nl = Instance.new("TextLabel", bb); nl.Size = UDim2.new(1,0,0,16); nl.BackgroundTransparency = 1; nl.Text = "◈ " .. pl.Name; nl.TextColor3 = Color3.fromRGB(0,255,255); nl.Font = Enum.Font.GothamBold; nl.TextSize = 12
        local bg = Instance.new("Frame", bb); bg.Size = UDim2.new(1,-20,0,7); bg.Position = UDim2.new(0,10,0,18); bg.BackgroundColor3 = Color3.fromRGB(20,22,36); bg.BorderSizePixel = 0
        Instance.new("UICorner", bg).CornerRadius = UDim.new(1,0)
        local fill = Instance.new("Frame", bg); fill.Size = UDim2.new(1,0,1,0); fill.BackgroundColor3 = Color3.fromRGB(0,255,150)
        Instance.new("UICorner", fill).CornerRadius = UDim.new(1,0)
        local ht = Instance.new("TextLabel", bb); ht.Size = UDim2.new(1,0,0,12); ht.Position = UDim2.new(0,0,0,28); ht.BackgroundTransparency = 1; ht.TextColor3 = Color3.fromRGB(235,245,255); ht.Font = Enum.Font.GothamBold; ht.TextSize = 10
        espGuis[pl] = {Gui = bb, Char = char, HealthFill = fill, HealthText = ht}
    end

    local function findT()
        local c = Vector2.new(cam.ViewportSize.X/2, cam.ViewportSize.Y/2); local best, bd = nil, math.huge
        for _, pl in pairs(Players:GetPlayers()) do
            if pl ~= p and pl.Character then
                local rp = pl.Character:FindFirstChild("HumanoidRootPart"); local h = pl.Character:FindFirstChildOfClass("Humanoid")
                if rp and h and h.Health > 0 then
                    local sp, on = cam:WorldToViewportPoint(rp.Position)
                    if on then local d = (Vector2.new(sp.X, sp.Y) - c).Magnitude; if d < bd then bd = d; best = pl end end
                end
            end
        end
        return best
    end

    -- =========================================================================
    -- PRO CYBER MENU UI (NỀN ĐỘNG + TAB HUB + HUD TRẠNG THÁI)
    -- =========================================================================
    local g = Instance.new("ScreenGui", pg)
    g.Name = "VipMenu"
    g.ResetOnSpawn = false
    g.IgnoreGuiInset = true

    local BASE_W, BASE_H = 340, 278
    local f = Instance.new("Frame", g)
    f.Size = UDim2.new(0, BASE_W, 0, BASE_H)
    f.Position = UDim2.new(0, 14, 0, 48)
    f.BackgroundColor3 = Color3.fromRGB(10, 12, 24)
    f.BorderSizePixel = 0
    f.ClipsDescendants = true
    Instance.new("UICorner", f).CornerRadius = UDim.new(0, 14)
    local uiScale = Instance.new("UIScale", f)
    uiScale.Scale = savedScaleVal

    -- Viền RGB chạy xoay 360 độ
    local borderFrame = Instance.new("Frame", f)
    borderFrame.Size = UDim2.new(1, 6, 1, 6)
    borderFrame.Position = UDim2.new(0, -3, 0, -3)
    borderFrame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    borderFrame.BorderSizePixel = 0
    borderFrame.ZIndex = 0
    Instance.new("UICorner", borderFrame).CornerRadius = UDim.new(0, 16)
    local borderGrad = Instance.new("UIGradient", borderFrame)
    borderGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0.0, Color3.fromRGB(255, 0, 130)),
        ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 245, 255)),
        ColorSequenceKeypoint.new(0.66, Color3.fromRGB(140, 70, 255)),
        ColorSequenceKeypoint.new(1.0, Color3.fromRGB(255, 0, 130))
    })
    track(RunService.RenderStepped:Connect(function(dt)
        borderGrad.Rotation = (borderGrad.Rotation + dt * 110) % 360
    end))

    -- Nền động hạt năng lượng + lưới + scanner bên trong Menu
    attachAnimatedCyberBg(f, 22, Color3.fromRGB(0, 245, 255), Color3.fromRGB(255, 45, 175))

    -- Header bar (hỗ trợ kéo thả cả menu)
    local hd = Instance.new("Frame", f)
    hd.Size = UDim2.new(1, 0, 0, 36)
    hd.BackgroundColor3 = Color3.fromRGB(16, 20, 38)
    hd.BackgroundTransparency = 0.1
    hd.BorderSizePixel = 0
    hd.ZIndex = 4
    Instance.new("UICorner", hd).CornerRadius = UDim.new(0, 14)
    makeDraggable(hd, f)

    local hdAccent = Instance.new("Frame", hd)
    hdAccent.Size = UDim2.new(1, 0, 0, 2)
    hdAccent.Position = UDim2.new(0, 0, 1, -2)
    hdAccent.BackgroundColor3 = Color3.fromRGB(0, 245, 255)
    hdAccent.BorderSizePixel = 0
    hdAccent.ZIndex = 5
    local hdAccentGrad = Instance.new("UIGradient", hdAccent)
    hdAccentGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 140)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(0, 255, 230)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 140))
    })

    local badge = Instance.new("TextLabel", hd)
    badge.Size = UDim2.new(0, 62, 0, 18)
    badge.Position = UDim2.new(0, 8, 0, 4)
    badge.BackgroundColor3 = Color3.fromRGB(0, 220, 255)
    badge.BackgroundTransparency = 0.82
    badge.Text = "⚡ VIP v8.0"
    badge.TextColor3 = Color3.fromRGB(0, 255, 235)
    badge.Font = Enum.Font.GothamBlack
    badge.TextSize = 9
    badge.ZIndex = 5
    Instance.new("UICorner", badge).CornerRadius = UDim.new(0, 5)

    local title = Instance.new("TextLabel", hd)
    title.Size = UDim2.new(1, -108, 0, 14)
    title.Position = UDim2.new(0, 76, 0, 5)
    title.BackgroundTransparency = 1
    title.Text = "KEY: --"
    title.TextColor3 = Color3.fromRGB(0, 255, 220)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 9
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.ZIndex = 5

    local subStatus = Instance.new("TextLabel", hd)
    subStatus.Size = UDim2.new(1, -44, 0, 12)
    subStatus.Position = UDim2.new(0, 10, 0, 21)
    subStatus.BackgroundTransparency = 1
    subStatus.Text = "● HỆ THỐNG SẴN SÀNG | TRẠNG THÁI: SAFE"
    subStatus.TextColor3 = Color3.fromRGB(130, 220, 255)
    subStatus.Font = Enum.Font.Gotham
    subStatus.TextSize = 8
    subStatus.TextXAlignment = Enum.TextXAlignment.Left
    subStatus.ZIndex = 5

    local closeBtn = Instance.new("TextButton", hd)
    closeBtn.Size = UDim2.new(0, 24, 0, 24)
    closeBtn.Position = UDim2.new(1, -30, 0, 6)
    closeBtn.BackgroundColor3 = Color3.fromRGB(210, 35, 70)
    closeBtn.Text = "✕"
    closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextSize = 11
    closeBtn.ZIndex = 6
    Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(1, 0)

    -- Thanh chuyển Tab
    local tabBar = Instance.new("Frame", f)
    tabBar.Size = UDim2.new(1, -16, 0, 26)
    tabBar.Position = UDim2.new(0, 8, 0, 41)
    tabBar.BackgroundColor3 = Color3.fromRGB(16, 18, 34)
    tabBar.BackgroundTransparency = 0.25
    tabBar.BorderSizePixel = 0
    tabBar.ZIndex = 4
    Instance.new("UICorner", tabBar).CornerRadius = UDim.new(0, 8)
    local tabStroke = Instance.new("UIStroke", tabBar)
    tabStroke.Color = Color3.fromRGB(0, 200, 255)
    tabStroke.Transparency = 0.65
    tabStroke.Thickness = 1

    local pages = {}
    local tabBtns = {}

    local function createTab(idx, labelText)
        local tb = Instance.new("TextButton", tabBar)
        tb.Size = UDim2.new(1/3, -4, 1, -4)
        tb.Position = UDim2.new((idx - 1)/3, 2, 0, 2)
        tb.BackgroundColor3 = Color3.fromRGB(0, 200, 255)
        tb.BackgroundTransparency = (idx == 1) and 0.15 or 1
        tb.Text = labelText
        tb.TextColor3 = (idx == 1) and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(150, 195, 220)
        tb.Font = Enum.Font.GothamBold
        tb.TextSize = 10
        tb.ZIndex = 5
        Instance.new("UICorner", tb).CornerRadius = UDim.new(0, 6)

        local pgFrame = Instance.new("Frame", f)
        pgFrame.Size = UDim2.new(1, -16, 1, -76)
        pgFrame.Position = UDim2.new(0, 8, 0, 71)
        pgFrame.BackgroundTransparency = 1
        pgFrame.Visible = (idx == 1)
        pgFrame.ZIndex = 4

        tabBtns[idx] = tb
        pages[idx] = pgFrame

        tb.MouseButton1Click:Connect(function()
            for i = 1, 3 do
                local active = (i == idx)
                pages[i].Visible = active
                TweenService:Create(tabBtns[i], TweenInfo.new(0.18), {
                    BackgroundTransparency = active and 0.15 or 1,
                    TextColor3 = active and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(150, 195, 220)
                }):Play()
            end
        end)
        return pgFrame
    end

    local tabCombat = createTab(1, "⚔️ CHIẾN ĐẤU")
    local tabMove   = createTab(2, "⚡ DI CHUYỂN")
    local tabUtil   = createTab(3, "🌀 TIỆN ÍCH")

    local activeSliderFn, activeSliderInput = nil, nil
    track(UIS.InputChanged:Connect(function(inp)
        if activeSliderFn and inp == activeSliderInput and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
            activeSliderFn(inp.Position.X)
        end
    end))
    track(UIS.InputEnded:Connect(function(inp)
        if inp == activeSliderInput or inp.UserInputType == Enum.UserInputType.MouseButton1 then
            activeSliderFn = nil; activeSliderInput = nil
        end
    end))

    -- Helper tạo nút Cyber Card đẹp
    local function mkCyberBtn(parent, txt, subTxt, x, y, w, h)
        local b = Instance.new("TextButton", parent)
        b.Size = UDim2.new(0, w, 0, h or 34)
        b.Position = UDim2.new(0, x, 0, y)
        b.BackgroundColor3 = Color3.fromRGB(22, 26, 46)
        b.BackgroundTransparency = 0.12
        b.Text = ""
        b.AutoButtonColor = false
        b.ZIndex = 5
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)

        local st = Instance.new("UIStroke", b)
        st.Thickness = 1.2
        st.Color = Color3.fromRGB(0, 195, 255)
        st.Transparency = 0.35

        local dot = Instance.new("Frame", b)
        dot.Size = UDim2.new(0, 6, 0, 6)
        dot.Position = UDim2.new(1, -12, 0, 7)
        dot.BackgroundColor3 = Color3.fromRGB(90, 110, 140)
        dot.BorderSizePixel = 0
        dot.ZIndex = 6
        Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

        local mainL = Instance.new("TextLabel", b)
        mainL.Size = UDim2.new(1, -18, 0, 16)
        mainL.Position = UDim2.new(0, 8, 0, subTxt and 4 or 9)
        mainL.BackgroundTransparency = 1
        mainL.Text = txt
        mainL.TextColor3 = Color3.fromRGB(225, 248, 255)
        mainL.Font = Enum.Font.GothamBold
        mainL.TextSize = 10
        mainL.TextXAlignment = Enum.TextXAlignment.Left
        mainL.ZIndex = 6

        local subL = nil
        if subTxt then
            subL = Instance.new("TextLabel", b)
            subL.Size = UDim2.new(1, -14, 0, 11)
            subL.Position = UDim2.new(0, 8, 0, 19)
            subL.BackgroundTransparency = 1
            subL.Text = subTxt
            subL.TextColor3 = Color3.fromRGB(130, 175, 205)
            subL.Font = Enum.Font.Gotham
            subL.TextSize = 8
            subL.TextXAlignment = Enum.TextXAlignment.Left
            subL.ZIndex = 6
        end

        return b, mainL, subL, st, dot
    end

    local function setCardState(btnObj, on, onText, offText, onSub, offSub)
        local b, mainL, subL, st, dot = btnObj[1], btnObj[2], btnObj[3], btnObj[4], btnObj[5]
        mainL.Text = on and onText or offText
        if subL and onSub and offSub then subL.Text = on and onSub or offSub end
        TweenService:Create(b, TweenInfo.new(0.16), {
            BackgroundColor3 = on and Color3.fromRGB(0, 130, 95) or Color3.fromRGB(22, 26, 46)
        }):Play()
        st.Color = on and Color3.fromRGB(0, 255, 175) or Color3.fromRGB(0, 195, 255)
        dot.BackgroundColor3 = on and Color3.fromRGB(0, 255, 160) or Color3.fromRGB(90, 110, 140)
    end

    local function mkCyberSlider(parent, label, y, min, max, init, cb)
        local card = Instance.new("Frame", parent)
        card.Size = UDim2.new(1, 0, 0, 34)
        card.Position = UDim2.new(0, 0, 0, y)
        card.BackgroundColor3 = Color3.fromRGB(18, 22, 40)
        card.BackgroundTransparency = 0.25
        card.ZIndex = 5
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 8)
        local st = Instance.new("UIStroke", card); st.Color = Color3.fromRGB(0, 180, 240); st.Transparency = 0.55; st.Thickness = 1

        local lbl = Instance.new("TextLabel", card)
        lbl.Size = UDim2.new(1, -16, 0, 14)
        lbl.Position = UDim2.new(0, 8, 0, 3)
        lbl.BackgroundTransparency = 1
        lbl.Text = label .. ": " .. init
        lbl.TextColor3 = Color3.fromRGB(0, 245, 255)
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 9
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.ZIndex = 6

        local tr = Instance.new("TextButton", card)
        tr.Size = UDim2.new(1, -16, 0, 8)
        tr.Position = UDim2.new(0, 8, 0, 20)
        tr.BackgroundColor3 = Color3.fromRGB(32, 36, 58)
        tr.Text = ""
        tr.ZIndex = 6
        Instance.new("UICorner", tr).CornerRadius = UDim.new(1, 0)

        local fill = Instance.new("Frame", tr)
        fill.Size = UDim2.new((init - min) / (max - min), 0, 1, 0)
        fill.BackgroundColor3 = Color3.fromRGB(0, 235, 255)
        fill.ZIndex = 7
        Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

        local knob = Instance.new("TextButton", tr)
        knob.Size = UDim2.new(0, 14, 0, 14)
        knob.Position = UDim2.new((init - min) / (max - min), -7, 0.5, -7)
        knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        knob.Text = ""
        knob.ZIndex = 8
        Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

        local function upd(x)
            local r = math.clamp((x - tr.AbsolutePosition.X) / math.max(1, tr.AbsoluteSize.X), 0, 1)
            local v = math.floor(min + r * (max - min))
            fill.Size = UDim2.new(r, 0, 1, 0)
            knob.Position = UDim2.new(r, -7, 0.5, -7)
            lbl.Text = label .. ": " .. v
            cb(v)
        end
        local function beginDrag(inp)
            if activeSliderFn then return end
            if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                activeSliderInput = inp; activeSliderFn = upd; upd(inp.Position.X)
            end
        end
        tr.InputBegan:Connect(beginDrag)
        knob.InputBegan:Connect(beginDrag)
    end

    -- ==================== TAB 1: CHIẾN ĐẤU ====================
    local cAutoRetreat = {mkCyberBtn(tabCombat, "🛡️ Tự Né: BẬT", "Né skill tự động", 0, 2, 158, 36)}
    local cAFK         = {mkCyberBtn(tabCombat, "💤 AFK 60m: TẮT", "Quét 60m né tuyệt đối", 166, 2, 158, 36)}
    local cNoRagdoll   = {mkCyberBtn(tabCombat, "🦾 Không Ngã", "Chống choáng / té ngã", 0, 44, 158, 36)}
    local cESP         = {mkCyberBtn(tabCombat, "👁️ ESP Kẻ Địch", "Hiện tên & thanh máu", 166, 44, 158, 36)}

    mkCyberSlider(tabCombat, "📡 Phạm vi cảm biến né", 88, 15, 60, 30, function(v)
        Config.SafeDistance = v
    end)

    local combatInfo = Instance.new("TextLabel", tabCombat)
    combatInfo.Size = UDim2.new(1, 0, 0, 36)
    combatInfo.Position = UDim2.new(0, 0, 0, 130)
    combatInfo.BackgroundColor3 = Color3.fromRGB(16, 20, 36)
    combatInfo.BackgroundTransparency = 0.35
    combatInfo.Text = "  ✦ AFK 60m: Tự quét địa hình & dự đoán quỹ đạo chiêu trên trời / dưới đất"
    combatInfo.TextColor3 = Color3.fromRGB(140, 225, 245)
    combatInfo.Font = Enum.Font.Gotham
    combatInfo.TextSize = 8
    combatInfo.TextWrapped = true
    combatInfo.TextXAlignment = Enum.TextXAlignment.Left
    combatInfo.ZIndex = 5
    Instance.new("UICorner", combatInfo).CornerRadius = UDim.new(0, 8)

    -- ==================== TAB 2: DI CHUYỂN ====================
    local cFly    = {mkCyberBtn(tabMove, "🕊️ Bay: TẮT", "Bay tự do không giơ tay", 0, 2, 158, 35)}
    local cFast   = {mkCyberBtn(tabMove, "⚡ Chạy Nhanh", "Tăng tốc độ di chuyển", 166, 2, 158, 35)}
    local cNoclip = {mkCyberBtn(tabMove, "👻 Xuyên Map", "Đi xuyên tường & vật cản", 166, 42, 158, 35)}

    mkCyberSlider(tabMove, "🚀 Tốc độ bay", 84, 20, 300, 60, function(v) Config.FlySpeed = v end)
    mkCyberSlider(tabMove, "👟 Tốc độ chạy", 124, 16, 200, 50, function(v) Config.RunSpeed = v end)

    -- ==================== TAB 3: TIỆN ÍCH ====================
    local cTp    = {mkCyberBtn(tabUtil, "🌀 Dịch Chuyển", "Tele tới tâm ngắm", 0, 2, 158, 38)}
    local cSound = {mkCyberBtn(tabUtil, "🔊 Âm Thanh: BẬT", "Hiệu ứng không gian", 166, 2, 158, 38)}
    local cLock  = {mkCyberBtn(tabUtil, "🎯 Khóa Mục Tiêu", "Cam bám kẻ địch gần tâm", 0, 46, 158, 38)}
    local cSave  = {mkCyberBtn(tabUtil, "📍 Lưu Điểm", "Ghi nhớ tọa độ hiện tại", 166, 46, 158, 38)}
    local cBack  = {mkCyberBtn(tabUtil, "⏪ Về Điểm", "Quay lại điểm đã lưu", 0, 90, 158, 34)}

    local utilNote = Instance.new("TextLabel", tabUtil)
    utilNote.Size = UDim2.new(0, 158, 0, 34)
    utilNote.Position = UDim2.new(0, 166, 0, 90)
    utilNote.BackgroundColor3 = Color3.fromRGB(16, 20, 36)
    utilNote.BackgroundTransparency = 0.35
    utilNote.Text = "  ◈ Kéo header để di chuyển"
    utilNote.TextColor3 = Color3.fromRGB(155, 215, 240)
    utilNote.Font = Enum.Font.Gotham
    utilNote.TextSize = 8
    utilNote.TextWrapped = true
    utilNote.TextXAlignment = Enum.TextXAlignment.Left
    utilNote.ZIndex = 5
    Instance.new("UICorner", utilNote).CornerRadius = UDim.new(0, 8)

    -- Nút phóng to/thu nhỏ góc phải dưới
    local resizeBtn = Instance.new("TextButton", f)
    resizeBtn.Size = UDim2.new(0, 24, 0, 24)
    resizeBtn.Position = UDim2.new(1, -24, 1, -24)
    resizeBtn.BackgroundColor3 = Color3.fromRGB(32, 36, 65)
    resizeBtn.Text = "◢"
    resizeBtn.TextColor3 = Color3.fromRGB(0, 255, 255)
    resizeBtn.Font = Enum.Font.GothamBold
    resizeBtn.TextSize = 12
    resizeBtn.ZIndex = 20
    Instance.new("UICorner", resizeBtn).CornerRadius = UDim.new(0, 6)

    local resizing, resizeInput = false, nil
    local startPos, startScale = Vector2.zero, 1
    track(resizeBtn.InputBegan:Connect(function(inp)
        if activeSliderFn or resizing then return end
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            resizing = true; resizeInput = inp; startPos = inp.Position; startScale = uiScale.Scale
        end
    end))
    track(UIS.InputChanged:Connect(function(inp)
        if resizing and inp == resizeInput and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
            local delta = inp.Position - startPos
            uiScale.Scale = math.clamp(startScale + (delta.X + delta.Y) / 320, 0.55, 1.35)
        end
    end))
    track(UIS.InputEnded:Connect(function(inp)
        if resizing and (inp == resizeInput or inp.UserInputType == Enum.UserInputType.MouseButton1) then
            resizing = false; resizeInput = nil
            pcall(function() if writefile then writefile(SCALE_FILE, string.format("%.3f", uiScale.Scale)) end end)
        end
    end))

    -- Nút mở lại VIP khi thu gọn (có viền xoay)
    local openBtn = Instance.new("TextButton", g)
    openBtn.Size = UDim2.new(0, 48, 0, 48)
    openBtn.Position = UDim2.new(0, 14, 0, 48)
    openBtn.BackgroundColor3 = Color3.fromRGB(14, 18, 34)
    openBtn.Text = "⚡VIP"
    openBtn.TextColor3 = Color3.fromRGB(0, 255, 240)
    openBtn.Font = Enum.Font.GothamBlack
    openBtn.TextSize = 12
    openBtn.Visible = false
    Instance.new("UICorner", openBtn).CornerRadius = UDim.new(1, 0)
    local openStroke = Instance.new("UIStroke", openBtn)
    openStroke.Color = Color3.fromRGB(0, 245, 255)
    openStroke.Thickness = 2
    makeDraggable(openBtn, openBtn)

    closeBtn.MouseButton1Click:Connect(function() f.Visible = false; openBtn.Visible = true end)
    openBtn.MouseButton1Click:Connect(function() f.Visible = true; openBtn.Visible = false end)

    -- Nút nâng/hạ độ cao khi Bay
    local upBtn = Instance.new("TextButton", g)
    upBtn.Size = UDim2.new(0, 50, 0, 50); upBtn.Position = UDim2.new(1, -70, 0.5, 20)
    upBtn.BackgroundColor3 = Color3.fromRGB(0, 185, 110); upBtn.Text = "▲"; upBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    upBtn.Font = Enum.Font.GothamBold; upBtn.TextSize = 22; upBtn.Visible = false
    Instance.new("UICorner", upBtn).CornerRadius = UDim.new(1, 0)

    local dnBtn = Instance.new("TextButton", g)
    dnBtn.Size = UDim2.new(0, 50, 0, 50); dnBtn.Position = UDim2.new(1, -70, 0.5, 80)
    dnBtn.BackgroundColor3 = Color3.fromRGB(200, 40, 75); dnBtn.Text = "▼"; dnBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    dnBtn.Font = Enum.Font.GothamBold; dnBtn.TextSize = 22; dnBtn.Visible = false
    Instance.new("UICorner", dnBtn).CornerRadius = UDim.new(1, 0)

    upBtn.MouseButton1Down:Connect(function() upS = 1 end); upBtn.MouseButton1Up:Connect(function() upS = 0 end)
    dnBtn.MouseButton1Down:Connect(function() dnS = 1 end); dnBtn.MouseButton1Up:Connect(function() dnS = 0 end)

    -- Khởi tạo trạng thái ban đầu của các nút
    setCardState(cAutoRetreat, Config.AutoRetreat, "🛡️ Tự Né: BẬT", "🛡️ Tự Né: TẮT", "Né skill tự động", "Đang tắt")
    setCardState(cAFK, Config.AFKRetreat, "💤 AFK 60m: BẬT", "💤 AFK 60m: TẮT", "Đang quét 60m...", "Quét 60m né tuyệt đối")
    setCardState(cSound, Config.SoundEnabled, "🔊 Âm Thanh: BẬT", "🔇 Âm Thanh: TẮT", "Hiệu ứng không gian", "Đã tắt tiếng")

    local function keepArmsDownWhenFlying(hum)
        if not hum then return end
        local animator = hum:FindFirstChildOfClass("Animator")
        if not animator then return end
        for _, trk in ipairs(animator:GetPlayingAnimationTracks()) do
            local low = string.lower(trk.Name)
            if string.find(low, "climb", 1, true)
                or string.find(low, "fly", 1, true)
                or string.find(low, "swim", 1, true)
                or string.find(low, "tool", 1, true)
                or string.find(low, "cheer", 1, true)
                or string.find(low, "wave", 1, true) then
                pcall(function() trk:Stop(0.05) end)
            end
        end
    end

    cLock[1].MouseButton1Click:Connect(function()
        Config.Lock = not Config.Lock
        if Config.Lock then
            local t = findT()
            if t and t.Character then
                local rp = t.Character:FindFirstChild("HumanoidRootPart"); local h = t.Character:FindFirstChildOfClass("Humanoid")
                if rp and h then
                    if diedConn then diedConn:Disconnect() end
                    tgt = {Root = rp, Humanoid = h}
                    diedConn = h.Died:Connect(function()
                        Config.Lock = false
                        setCardState(cLock, false, "🎯 Đang Khóa", "🎯 Khóa Mục Tiêu", "Bám mục tiêu", "Cam bám kẻ địch gần tâm")
                        cam.CameraType = Enum.CameraType.Custom; tgt = nil
                    end)
                    setCardState(cLock, true, "🎯 Đang Khóa", "🎯 Khóa Mục Tiêu", "Đang khóa: " .. t.Name, "Cam bám kẻ địch gần tâm")
                    cam.CameraType = Enum.CameraType.Scriptable
                end
            else
                Config.Lock = false
            end
        else
            setCardState(cLock, false, "🎯 Đang Khóa", "🎯 Khóa Mục Tiêu", "Bám mục tiêu", "Cam bám kẻ địch gần tâm")
            if diedConn then diedConn:Disconnect() end; tgt = nil; cam.CameraType = Enum.CameraType.Custom
        end
    end)

    cFly[1].MouseButton1Click:Connect(function()
        Config.Fly = not Config.Fly; local ch = p.Character; local h = ch and ch:FindFirstChildOfClass("Humanoid")
        if Config.Fly then
            setCardState(cFly, true, "🕊️ Bay: BẬT", "🕊️ Bay: TẮT", "Đang bay trên không", "Bay tự do không giơ tay")
            if h then h.PlatformStand = true; keepArmsDownWhenFlying(h) end
            local rp = ch and ch:FindFirstChild("HumanoidRootPart")
            if rp then
                flyBV = Instance.new("BodyVelocity", rp); flyBV.MaxForce = Vector3.new(9e9, 9e9, 9e9)
                flyBG = Instance.new("BodyGyro", rp); flyBG.MaxTorque = Vector3.new(9e9, 9e9, 9e9); flyBG.P = 10000
            end
            upBtn.Visible = true; dnBtn.Visible = true
        else
            setCardState(cFly, false, "🕊️ Bay: BẬT", "🕊️ Bay: TẮT", "Đang bay trên không", "Bay tự do không giơ tay")
            if h then h.PlatformStand = false end
            if flyBV then flyBV:Destroy() flyBV = nil end; if flyBG then flyBG:Destroy() flyBG = nil end
            upBtn.Visible = false; dnBtn.Visible = false
        end
    end)

    cFast[1].MouseButton1Click:Connect(function()
        Config.Fast = not Config.Fast
        setCardState(cFast, Config.Fast, "⚡ Chạy Nhanh: BẬT", "⚡ Chạy Nhanh", "Đang tăng tốc", "Tăng tốc độ di chuyển")
    end)
    cNoclip[1].MouseButton1Click:Connect(function()
        Config.Noclip = not Config.Noclip
        setCardState(cNoclip, Config.Noclip, "👻 Xuyên Map: BẬT", "👻 Xuyên Map", "Đang xuyên vật thể", "Đi xuyên tường & vật cản")
    end)
    cNoRagdoll[1].MouseButton1Click:Connect(function()
        Config.NoRagdoll = not Config.NoRagdoll; Config.FallBoost = Config.NoRagdoll
        setCardState(cNoRagdoll, Config.NoRagdoll, "🦾 Không Ngã: BẬT", "🦾 Không Ngã", "Đã kích hoạt", "Chống choáng / té ngã")
    end)
    cAutoRetreat[1].MouseButton1Click:Connect(function()
        Config.AutoRetreat = not Config.AutoRetreat
        setCardState(cAutoRetreat, Config.AutoRetreat, "🛡️ Tự Né: BẬT", "🛡️ Tự Né: TẮT", "Né skill tự động", "Đang tắt")
    end)
    cAFK[1].MouseButton1Click:Connect(function()
        Config.AFKRetreat = not Config.AFKRetreat
        setCardState(cAFK, Config.AFKRetreat, "💤 AFK 60m: BẬT", "💤 AFK 60m: TẮT", "Đang quét 60m...", "Quét 60m né tuyệt đối")
        if Config.AFKRetreat then task.spawn(afkScanAndEvade60m) end
    end)
    cESP[1].MouseButton1Click:Connect(function()
        Config.ESP = not Config.ESP
        setCardState(cESP, Config.ESP, "👁️ ESP: BẬT", "👁️ ESP Kẻ Địch", "Đang hiển thị", "Hiện tên & thanh máu")
        if not Config.ESP then clearESP() end
    end)
    cSound[1].MouseButton1Click:Connect(function()
        Config.SoundEnabled = not Config.SoundEnabled
        setCardState(cSound, Config.SoundEnabled, "🔊 Âm Thanh: BẬT", "🔇 Âm Thanh: TẮT", "Hiệu ứng không gian", "Đã tắt tiếng")
    end)

    cTp[1].MouseButton1Click:Connect(function()
        if os.clock() - lastTp < 0.1 then return end; lastTp = os.clock()
        local rp = p.Character and p.Character:FindFirstChild("HumanoidRootPart"); if not rp then return end
        local ray = cam:ViewportPointToRay(cam.ViewportSize.X/2, cam.ViewportSize.Y/2)
        local res = workspace:Raycast(ray.Origin, ray.Direction * 1000, RaycastParams.new())
        if res then
            local oldPos, endPos = rp.Position, res.Position + Vector3.new(0, 3, 0)
            rp.CFrame = CFrame.new(endPos)
            createSpaceTear(oldPos, endPos - oldPos, endPos, currentDodgeState)
        end
    end)
    cSave[1].MouseButton1Click:Connect(function()
        local rp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
        if rp then
            savedPos = rp.Position
            cSave[2].Text = "✅ Đã Lưu Điểm!"
            task.wait(1)
            cSave[2].Text = "📍 Lưu Điểm"
        end
    end)
    cBack[1].MouseButton1Click:Connect(function()
        local rp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
        if savedPos and rp then rp.CFrame = CFrame.new(savedPos + Vector3.new(0, 3, 0)) end
    end)

    track(RunService.RenderStepped:Connect(function()
        local cur = keyHolder.current
        if cur then
            local rem = cur.expiresAt - os.time()
            if rem <= 0 then
                keyHolder.current = nil
                title.Text = "KEY HẾT HẠN"; title.TextColor3 = Color3.fromRGB(255, 70, 70)
                f.Visible = false; openBtn.Visible = false
                return
            end
            title.Text = string.format("BĐ:%s | HH:%s (%s)", fmtDateShort(cur.startedAt), fmtDateShort(cur.expiresAt), fmtDaysLeft(rem))
            title.TextColor3 = Color3.fromRGB(0, 255, 220)
        end

        subStatus.Text = string.format("● RADAR: %dm | AFK: %s | STATE: %s",
            Config.AFKRetreat and 60 or Config.SafeDistance,
            Config.AFKRetreat and "ON" or "OFF",
            currentDodgeState)

        local ch = p.Character; local h = ch and ch:FindFirstChildOfClass("Humanoid"); local rp = ch and ch:FindFirstChild("HumanoidRootPart")
        if not h or not rp then return end
        if Config.Noclip then for _, pt in pairs(ch:GetDescendants()) do if pt:IsA("BasePart") then pt.CanCollide = false end end end
        if Config.Lock and tgt and tgt.Root and tgt.Root.Parent then
            local tp = tgt.Root.Position; local hd2 = Vector3.new(tp.X - rp.Position.X, 0, tp.Z - rp.Position.Z)
            if hd2.Magnitude > 1 then cam.CFrame = cam.CFrame:Lerp(CFrame.new(rp.Position - hd2.Unit * 12 + Vector3.new(0, 4, 0), tp), 0.35) end
        end
        if Config.ESP then
            for _, pl in pairs(Players:GetPlayers()) do
                if pl ~= p and pl.Character then
                    if not espGuis[pl] or espGuis[pl].Char ~= pl.Character then removeESP(pl); createESP(pl) end
                    local hum = pl.Character:FindFirstChildOfClass("Humanoid")
                    if hum and espGuis[pl] then
                        espGuis[pl].HealthFill.Size = UDim2.new(hum.MaxHealth > 0 and (hum.Health / hum.MaxHealth) or 0, 0, 1, 0)
                        espGuis[pl].HealthText.Text = math.floor(hum.Health) .. " / " .. math.floor(hum.MaxHealth)
                    end
                else removeESP(pl) end
            end
        elseif next(espGuis) then clearESP() end
    end))

    track(RunService.Heartbeat:Connect(function()
        local ch = p.Character; local h = ch and ch:FindFirstChildOfClass("Humanoid"); local rp = ch and ch:FindFirstChild("HumanoidRootPart")
        if not h or not rp then return end
        if Config.Fly and flyBV and flyBG then
            h.PlatformStand = true
            keepArmsDownWhenFlying(h)
            local hm = Vector3.new(h.MoveDirection.X, 0, h.MoveDirection.Z)
            if hm.Magnitude > 0 then hm = hm.Unit * Config.FlySpeed end
            local u = (upS == 1 or UIS:IsKeyDown(Enum.KeyCode.Space)) and Config.FlySpeed or 0
            local d = (dnS == 1 or UIS:IsKeyDown(Enum.KeyCode.LeftControl)) and Config.FlySpeed or 0
            flyBV.Velocity = hm + Vector3.new(0, u - d, 0)
            if hm.Magnitude > 0 then flyBG.CFrame = CFrame.new(rp.Position, rp.Position + hm) end
        end
        if isInVehicle(h, ch) then return end
        if Config.Fast then h.WalkSpeed = Config.RunSpeed elseif h.WalkSpeed == Config.RunSpeed then h.WalkSpeed = 16 end
    end))
end

-- =============================================================================
-- MÀN HÌNH ĐĂNG NHẬP KEY (NỀN ĐỘNG CYBER VAULT + GIỮ KEY CŨ + NÚT ĐĂNG NHẬP)
-- =============================================================================
local kg = Instance.new("ScreenGui", pg)
kg.Name = "VipKeyModal"
kg.ResetOnSpawn = false
kg.IgnoreGuiInset = true

local box = Instance.new("Frame", kg)
box.Size = UDim2.new(0, 340, 0, 210)
box.Position = UDim2.new(0.5, -170, 0.5, -105)
box.BackgroundColor3 = Color3.fromRGB(10, 12, 24)
box.BorderSizePixel = 0
Instance.new("UICorner", box).CornerRadius = UDim.new(0, 14)
makeDraggable(box, box)

local keyBorder = Instance.new("Frame", box)
keyBorder.Size = UDim2.new(1, 6, 1, 6)
keyBorder.Position = UDim2.new(0, -3, 0, -3)
keyBorder.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
keyBorder.BorderSizePixel = 0
keyBorder.ZIndex = 0
Instance.new("UICorner", keyBorder).CornerRadius = UDim.new(0, 16)
local keyGrad = Instance.new("UIGradient", keyBorder)
keyGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 130)),
    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(0, 245, 255)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 130))
})
track(RunService.RenderStepped:Connect(function(dt)
    if keyGrad and keyGrad.Parent then
        keyGrad.Rotation = (keyGrad.Rotation + dt * 120) % 360
    end
end))

attachAnimatedCyberBg(box, 18, Color3.fromRGB(0, 245, 255), Color3.fromRGB(255, 45, 175))

local lbl = Instance.new("TextLabel", box)
lbl.Size = UDim2.new(1, -24, 0, 26)
lbl.Position = UDim2.new(0, 12, 0, 12)
lbl.BackgroundTransparency = 1
lbl.Text = "⚡ VIP CYBER EDITION v8.0"
lbl.TextColor3 = Color3.fromRGB(0, 255, 230)
lbl.Font = Enum.Font.GothamBlack
lbl.TextSize = 15
lbl.ZIndex = 4

local subLbl = Instance.new("TextLabel", box)
subLbl.Size = UDim2.new(1, -24, 0, 14)
subLbl.Position = UDim2.new(0, 12, 0, 38)
subLbl.BackgroundTransparency = 1
subLbl.Text = "XÁC THỰC BẢN QUYỀN HỆ THỐNG"
subLbl.TextColor3 = Color3.fromRGB(140, 195, 230)
subLbl.Font = Enum.Font.GothamBold
subLbl.TextSize = 9
subLbl.ZIndex = 4

local inputWrap = Instance.new("Frame", box)
inputWrap.Size = UDim2.new(1, -32, 0, 40)
inputWrap.Position = UDim2.new(0, 16, 0, 62)
inputWrap.BackgroundColor3 = Color3.fromRGB(20, 24, 44)
inputWrap.ZIndex = 4
Instance.new("UICorner", inputWrap).CornerRadius = UDim.new(0, 9)
local inStroke = Instance.new("UIStroke", inputWrap)
inStroke.Color = Color3.fromRGB(0, 220, 255)
inStroke.Thickness = 1.4

local input = Instance.new("TextBox", inputWrap)
input.Size = UDim2.new(1, -40, 1, 0)
input.Position = UDim2.new(0, 10, 0, 0)
input.PlaceholderText = "Nhập key kích hoạt..."
input.Text = (savedKeyRecord and savedKeyRecord.key) or ""
input.BackgroundTransparency = 1
input.TextColor3 = Color3.fromRGB(255, 255, 255)
input.Font = Enum.Font.GothamBold
input.TextSize = 12
input.TextXAlignment = Enum.TextXAlignment.Left
input.ZIndex = 5

local clearInputBtn = Instance.new("TextButton", inputWrap)
clearInputBtn.Size = UDim2.new(0, 26, 0, 26)
clearInputBtn.Position = UDim2.new(1, -32, 0.5, -13)
clearInputBtn.BackgroundColor3 = Color3.fromRGB(45, 50, 80)
clearInputBtn.Text = "✕"
clearInputBtn.TextColor3 = Color3.fromRGB(220, 235, 255)
clearInputBtn.Font = Enum.Font.GothamBold
clearInputBtn.TextSize = 11
clearInputBtn.ZIndex = 5
Instance.new("UICorner", clearInputBtn).CornerRadius = UDim.new(1, 0)
clearInputBtn.MouseButton1Click:Connect(function()
    input.Text = ""
end)

local status = Instance.new("TextLabel", box)
status.Size = UDim2.new(1, -32, 0, 20)
status.Position = UDim2.new(0, 16, 0, 108)
status.BackgroundTransparency = 1
status.Text = (savedKeyRecord and ("Đã nhận diện key cũ: " .. savedKeyRecord.key) or "Vui lòng nhập key để tiếp tục")
status.TextColor3 = (savedKeyRecord and Color3.fromRGB(0, 255, 210) or Color3.fromRGB(160, 200, 230))
status.Font = Enum.Font.GothamBold
status.TextSize = 10
status.ZIndex = 4

local btn = Instance.new("TextButton", box)
btn.Size = UDim2.new(1, -32, 0, 42)
btn.Position = UDim2.new(0, 16, 0, 138)
btn.BackgroundColor3 = Color3.fromRGB(0, 185, 135)
btn.Text = "⚡ ĐĂNG NHẬP"
btn.TextColor3 = Color3.fromRGB(255, 255, 255)
btn.Font = Enum.Font.GothamBlack
btn.TextSize = 14
btn.ZIndex = 4
Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 9)
local btnGrad = Instance.new("UIGradient", btn)
btnGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 210, 160)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(0, 150, 255))
})

btn.MouseButton1Click:Connect(function()
    local entered = string.upper(string.gsub(input.Text, "%s+", ""))
    local dur = KeysConfig[entered]
    if not dur then
        status.TextColor3 = Color3.fromRGB(255, 85, 105)
        status.Text = "Key không hợp lệ!"
        return
    end

    local now = os.time()
    local rec = savedKeyRecord
    if rec and rec.key == entered and type(rec.expiresAt) == "number" then
        if now >= rec.expiresAt then
            status.TextColor3 = Color3.fromRGB(255, 70, 85)
            status.Text = "Key đã hết hạn!"
            return
        end
        keyHolder.current = rec
        kg:Destroy()
        startMainScript()
        return
    end

    local newRec = saveKeyRecord(entered, dur)
    savedKeyRecord = newRec
    keyHolder.current = newRec
    kg:Destroy()
    startMainScript()
end)
