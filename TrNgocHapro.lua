-- VIP CYBER EDITION v7.12 (Fixed Layout + Deep Vehicle Check + Key Dates in Header)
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
    ["TRUONGNGOCHA2011"] = 999999999 * 86400,
    ["TTKTNHTTHV"]       = 7 * 86400,
}

local function loadKeyRecord()
    local data = nil
    pcall(function()
        if isfile and readfile and isfile(KEY_FILE) then
            data = HttpService:JSONDecode(readfile(KEY_FILE))
        end
    end)
    if type(data) ~= "table" then return nil end
    if type(data.key) ~= "string" then return nil end
    return data
end

local function saveKeyRecord(keyStr, durationSec, existingStartedAt)
    local now = os.time()
    local startedAt = existingStartedAt or now
    local expiresAt = existingStartedAt and (existingStartedAt + durationSec) or (now + durationSec)
    local payload = { key = keyStr, startedAt = startedAt, expiresAt = expiresAt }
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
    if days >= 999999999 then return "999999999 ngày" end
    return tostring(days) .. " ngày"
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
    local HealthConn, HeartbeatConn, RenderConn
    local lastGlobalTeleTime, lastDamageTime, lastTp = 0, 0, 0
    local comboWatchUntil = 0
    local lastAttackerRoot = nil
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
        local th = theme or TearThemes.SAFE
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

    local stunKeywords = {"stun", "ragdoll", "knock", "down", "freeze", "grab", "bind", "slow", "disable", "hitstun", "nojump", "nowalk"}
    local skillKeywords = {"hitbox", "projectile", "bullet", "beam", "slash", "wave", "meteor", "orb", "blast", "shock", "missile", "spear", "arrow", "skill", "atk", "punch", "kick", "ground", "slam", "aoe", "zone", "spike", "rock", "pillar", "fire", "ice", "lightning"}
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

    local function scanAllIncomingSkills30m()
        if not Root or not Root.Parent or isInVehicle(Humanoid, Character) then return false, nil, false, nil, nil end
        local now = os.clock()
        local myPos = Root.Position
        local scanRange = Config.AFKRetreat and 60 or 16
        local strictDot = math.max(Config.AimDotThresh, 0.85)
        local threats = collectNearbyThreats(scanRange)

        for _, th in ipairs(threats) do
            local oRoot = th.root
            local aiming, dot = isEnemyAimingAtMe(oRoot, myPos, strictDot)
            local velTowardMe = (th.vel.Magnitude > 14) and (th.vel.Unit:Dot((myPos - oRoot.Position).Unit) > 0.72)
            local verticalThreat = math.abs((myPos - oRoot.Position).Y) > 10 and th.dist <= 45 and th.attacking
            if (th.dist <= (Config.AFKRetreat and 60 or 14) and (aiming or velTowardMe or verticalThreat) and (th.attacking or velTowardMe)) then
                local memExp = dodgedMemory[oRoot]
                if not memExp or now > memExp then
                    local away = myPos - oRoot.Position
                    if away.Magnitude < 0.1 then away = -Root.CFrame.LookVector end
                    return true, away.Unit, now < comboWatchUntil, oRoot, threats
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
        local bb = Instance.new("BillboardGui", head); bb.Size = UDim2.new(0, 120, 0, 45); bb.StudsOffset = Vector3.new(0, 2.5, 0); bb.AlwaysOnTop = true
        local nl = Instance.new("TextLabel", bb); nl.Size = UDim2.new(1,0,0,16); nl.BackgroundTransparency = 1; nl.Text = pl.Name; nl.TextColor3 = Color3.fromRGB(0,255,255); nl.Font = Enum.Font.GothamBold; nl.TextSize = 12
        local bg = Instance.new("Frame", bb); bg.Size = UDim2.new(1,-20,0,8); bg.Position = UDim2.new(0,10,0,18); bg.BackgroundColor3 = Color3.fromRGB(30,30,30); bg.BorderSizePixel = 0
        local fill = Instance.new("Frame", bg); fill.Size = UDim2.new(1,0,1,0); fill.BackgroundColor3 = Color3.fromRGB(0,255,0)
        local ht = Instance.new("TextLabel", bb); ht.Size = UDim2.new(1,0,0,12); ht.Position = UDim2.new(0,0,0,28); ht.BackgroundTransparency = 1; ht.TextColor3 = Color3.fromRGB(255,255,255); ht.Font = Enum.Font.GothamBold; ht.TextSize = 10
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

    local g = Instance.new("ScreenGui", pg); g.Name = "VipMenu"; g.ResetOnSpawn = false
    local BASE_W, BASE_H = 290, 224
    local f = Instance.new("Frame", g)
    f.Size = UDim2.new(0, BASE_W, 0, BASE_H); f.Position = UDim2.new(0, 8, 0, 10)
    f.BackgroundColor3 = Color3.fromRGB(12,12,22); f.BorderSizePixel = 0
    Instance.new("UICorner", f).CornerRadius = UDim.new(0,12)
    local uiScale = Instance.new("UIScale", f); uiScale.Scale = savedScaleVal

    local borderFrame = Instance.new("Frame", f)
    borderFrame.Size = UDim2.new(1, 8, 1, 8); borderFrame.Position = UDim2.new(0, -4, 0, -4)
    borderFrame.BackgroundColor3 = Color3.fromRGB(255,255,255); borderFrame.BorderSizePixel = 0; borderFrame.ZIndex = 0
    Instance.new("UICorner", borderFrame).CornerRadius = UDim.new(0, 15)
    local borderGrad = Instance.new("UIGradient", borderFrame)
    borderGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255,0,120)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(0,255,255)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(255,0,120))
    })
    track(RunService.RenderStepped:Connect(function(dt) borderGrad.Rotation = (borderGrad.Rotation + dt * 90) % 360 end))

    local hd = Instance.new("Frame", f); hd.Size = UDim2.new(1, 0, 0, 28); hd.BackgroundColor3 = Color3.fromRGB(20,20,40); hd.BorderSizePixel = 0
    Instance.new("UICorner", hd).CornerRadius = UDim.new(0,12)

    local title = Instance.new("TextLabel", hd)
    title.Size = UDim2.new(1, -34, 1, 0); title.Position = UDim2.new(0, 8, 0, 0); title.BackgroundTransparency = 1
    title.Text = "KEY: --"; title.TextColor3 = Color3.fromRGB(0, 255, 220)
    title.Font = Enum.Font.GothamBold; title.TextSize = 10; title.TextXAlignment = Enum.TextXAlignment.Left

    local closeBtn = Instance.new("TextButton", hd)
    closeBtn.Size = UDim2.new(0, 22, 0, 22); closeBtn.Position = UDim2.new(1, -26, 0, 3)
    closeBtn.BackgroundColor3 = Color3.fromRGB(180, 40, 40); closeBtn.Text = "X"; closeBtn.TextColor3 = Color3.fromRGB(255,255,255)
    closeBtn.Font = Enum.Font.GothamBold; Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(1,0)

    local cont = Instance.new("Frame", f); cont.Size = UDim2.new(1, 0, 1, -28); cont.Position = UDim2.new(0, 0, 0, 28); cont.BackgroundTransparency = 1
    local function mk(txt, x, y, w)
        local b = Instance.new("TextButton", cont)
        b.Size = UDim2.new(0, w, 0, 22); b.Position = UDim2.new(0, x, 0, y); b.BackgroundColor3 = Color3.fromRGB(35,35,55)
        b.Text = txt; b.TextColor3 = Color3.fromRGB(0,255,255); b.Font = Enum.Font.GothamBold; b.TextSize = 9
        Instance.new("UICorner", b).CornerRadius = UDim.new(0,6)
        local st = Instance.new("UIStroke", b); st.Thickness = 1.2; st.Color = Color3.fromRGB(0,200,255)
        return b
    end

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

    local function slider(label, y, min, max, init, cb)
        local lbl = Instance.new("TextLabel", cont); lbl.Size = UDim2.new(1, -12, 0, 13); lbl.Position = UDim2.new(0, 6, 0, y); lbl.BackgroundTransparency = 1
        lbl.Text = label .. ": " .. init; lbl.TextColor3 = Color3.fromRGB(0,255,255); lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 9; lbl.TextXAlignment = Enum.TextXAlignment.Left
        local tr = Instance.new("TextButton", cont); tr.Size = UDim2.new(1, -12, 0, 10); tr.Position = UDim2.new(0, 6, 0, y + 13); tr.BackgroundColor3 = Color3.fromRGB(30,30,45); tr.Text = ""
        Instance.new("UICorner", tr).CornerRadius = UDim.new(0,5)
        local fill = Instance.new("Frame", tr); fill.Size = UDim2.new((init-min)/(max-min), 0, 1, 0); fill.BackgroundColor3 = Color3.fromRGB(0,200,255); Instance.new("UICorner", fill).CornerRadius = UDim.new(0,5)
        local hd2 = Instance.new("TextButton", tr); hd2.Size = UDim2.new(0, 14, 0, 14); hd2.Position = UDim2.new((init-min)/(max-min), -7, 0.5, -7); hd2.BackgroundColor3 = Color3.fromRGB(255,255,255); hd2.Text = ""; Instance.new("UICorner", hd2).CornerRadius = UDim.new(1,0)
        local function upd(x)
            local r = math.clamp((x - tr.AbsolutePosition.X) / math.max(1, tr.AbsoluteSize.X), 0, 1)
            local v = math.floor(min + r * (max - min))
            fill.Size = UDim2.new(r, 0, 1, 0); hd2.Position = UDim2.new(r, -7, 0.5, -7)
            lbl.Text = label .. ": " .. v; cb(v)
        end
        local function beginDrag(inp)
            if activeSliderFn then return end
            if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                activeSliderInput = inp; activeSliderFn = upd; upd(inp.Position.X)
            end
        end
        tr.InputBegan:Connect(beginDrag); hd2.InputBegan:Connect(beginDrag)
    end

    local bAFK = mk("💤 AFK: TẮT", 6, 4, 90)
    local bSave = mk("Lưu Điểm", 100, 4, 90)
    local bAutoRetreat = mk("🛡️ Tự Né: BẬT", 194, 4, 90)
    local bBack = mk("Về Điểm", 100, 30, 90)

    local lblR = Instance.new("TextLabel", cont); lblR.Size = UDim2.new(0, 90, 0, 11); lblR.Position = UDim2.new(0, 194, 0, 29); lblR.BackgroundTransparency = 1
    lblR.Text = "Phạm vi: 30"; lblR.TextColor3 = Color3.fromRGB(0,255,255); lblR.Font = Enum.Font.GothamBold; lblR.TextSize = 8; lblR.TextXAlignment = Enum.TextXAlignment.Left
    local trR = Instance.new("TextButton", cont); trR.Size = UDim2.new(0, 90, 0, 9); trR.Position = UDim2.new(0, 194, 0, 41); trR.BackgroundColor3 = Color3.fromRGB(30,30,45); trR.Text = ""
    Instance.new("UICorner", trR).CornerRadius = UDim.new(0,5)
    local fillR = Instance.new("Frame", trR); fillR.Size = UDim2.new(0.333, 0, 1, 0); fillR.BackgroundColor3 = Color3.fromRGB(0,200,255); Instance.new("UICorner", fillR).CornerRadius = UDim.new(0,5)
    trR.InputBegan:Connect(function(inp)
        if activeSliderFn then return end
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            activeSliderInput = inp
            local function upd(x)
                local r = math.clamp((x - trR.AbsolutePosition.X) / math.max(1, trR.AbsoluteSize.X), 0, 1)
                local v = math.floor(15 + r * 45); fillR.Size = UDim2.new(r, 0, 1, 0); lblR.Text = "Phạm vi: " .. v; Config.SafeDistance = v
            end
            activeSliderFn = upd; upd(inp.Position.X)
        end
    end)

    slider("Tốc độ bay", 56, 20, 300, 60, function(v) Config.FlySpeed = v end)
    slider("Tốc độ chạy", 84, 16, 200, 50, function(v) Config.RunSpeed = v end)

    local bFly = mk("Bay", 6, 114, 90)
    local bNoclip = mk("Xuyên Map", 100, 114, 90)
    local bNoRagdoll = mk("Không Ngã", 194, 114, 90)
    local bTp = mk("Dịch Chuyển", 6, 140, 90)
    local bESP = mk("ESP Kẻ Địch", 100, 140, 90)
    local bFast = mk("Chạy Nhanh", 194, 140, 90)
    local bLock = mk("Khóa mục tiêu", 100, 166, 90)

    local resizeBtn = Instance.new("TextButton", f); resizeBtn.Size = UDim2.new(0, 26, 0, 26); resizeBtn.Position = UDim2.new(1, -22, 1, -22)
    resizeBtn.BackgroundColor3 = Color3.fromRGB(45, 35, 70); resizeBtn.Text = "◢"; resizeBtn.TextColor3 = Color3.fromRGB(0, 255, 255); resizeBtn.Font = Enum.Font.GothamBold; resizeBtn.TextSize = 13; resizeBtn.ZIndex = 20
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

    local openBtn = Instance.new("TextButton", g); openBtn.Size = UDim2.new(0, 44, 0, 44); openBtn.Position = UDim2.new(0, 8, 0, 10)
    openBtn.BackgroundColor3 = Color3.fromRGB(20,20,40); openBtn.Text = "VIP"; openBtn.TextColor3 = Color3.fromRGB(0,255,255); openBtn.Font = Enum.Font.GothamBold; openBtn.TextSize = 11; openBtn.Visible = false; Instance.new("UICorner", openBtn).CornerRadius = UDim.new(1,0)
    closeBtn.MouseButton1Click:Connect(function() f.Visible = false; openBtn.Visible = true end)
    openBtn.MouseButton1Click:Connect(function() f.Visible = true; openBtn.Visible = false end)

    local upBtn = Instance.new("TextButton", g); upBtn.Size = UDim2.new(0, 50, 0, 50); upBtn.Position = UDim2.new(1, -70, 0.5, 20); upBtn.BackgroundColor3 = Color3.fromRGB(0,180,0); upBtn.Text = "▲"; upBtn.TextColor3 = Color3.fromRGB(255,255,255); upBtn.Font = Enum.Font.GothamBold; upBtn.TextSize = 24; upBtn.Visible = false; Instance.new("UICorner", upBtn).CornerRadius = UDim.new(1,0)
    local dnBtn = Instance.new("TextButton", g); dnBtn.Size = UDim2.new(0, 50, 0, 50); dnBtn.Position = UDim2.new(1, -70, 0.5, 80); dnBtn.BackgroundColor3 = Color3.fromRGB(180,0,0); dnBtn.Text = "▼"; dnBtn.TextColor3 = Color3.fromRGB(255,255,255); dnBtn.Font = Enum.Font.GothamBold; dnBtn.TextSize = 24; dnBtn.Visible = false; Instance.new("UICorner", dnBtn).CornerRadius = UDim.new(1,0)
    upBtn.MouseButton1Down:Connect(function() upS = 1 end); upBtn.MouseButton1Up:Connect(function() upS = 0 end)
    dnBtn.MouseButton1Down:Connect(function() dnS = 1 end); dnBtn.MouseButton1Up:Connect(function() dnS = 0 end)

    local function set(b, on, onT, offT) b.Text = on and onT or offT; b.BackgroundColor3 = on and Color3.fromRGB(0,150,60) or Color3.fromRGB(35,35,55) end
    set(bAutoRetreat, Config.AutoRetreat, "🛡️ Tự Né: BẬT", "🛡️ Tự Né: TẮT")
    set(bAFK, Config.AFKRetreat, "💤 AFK: BẬT", "💤 AFK: TẮT")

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

    bLock.MouseButton1Click:Connect(function()
        Config.Lock = not Config.Lock
        if Config.Lock then
            local t = findT()
            if t and t.Character then
                local rp = t.Character:FindFirstChild("HumanoidRootPart"); local h = t.Character:FindFirstChildOfClass("Humanoid")
                if rp and h then
                    if diedConn then diedConn:Disconnect() end
                    tgt = {Root = rp, Humanoid = h}
                    diedConn = h.Died:Connect(function() Config.Lock = false; set(bLock, false, "Khóa mục tiêu", "Khóa mục tiêu"); cam.CameraType = Enum.CameraType.Custom; tgt = nil end)
                    set(bLock, true, "Đang khóa", "Khóa mục tiêu"); cam.CameraType = Enum.CameraType.Scriptable
                end
            else Config.Lock = false end
        else set(bLock, false, "Khóa mục tiêu", "Khóa mục tiêu"); if diedConn then diedConn:Disconnect() end; tgt = nil; cam.CameraType = Enum.CameraType.Custom end
    end)

    bFly.MouseButton1Click:Connect(function()
        Config.Fly = not Config.Fly; local ch = p.Character; local h = ch and ch:FindFirstChildOfClass("Humanoid")
        if Config.Fly then
            set(bFly, true, "Bay: BAT", "Bay: TAT"); if h then h.PlatformStand = true; keepArmsDownWhenFlying(h) end
            local rp = ch and ch:FindFirstChild("HumanoidRootPart")
            if rp then flyBV = Instance.new("BodyVelocity", rp); flyBV.MaxForce = Vector3.new(9e9, 9e9, 9e9); flyBG = Instance.new("BodyGyro", rp); flyBG.MaxTorque = Vector3.new(9e9, 9e9, 9e9); flyBG.P = 10000 end
            upBtn.Visible = true; dnBtn.Visible = true
        else
            set(bFly, false, "Bay: BAT", "Bay: TAT"); if h then h.PlatformStand = false end
            if flyBV then flyBV:Destroy() flyBV = nil end; if flyBG then flyBG:Destroy() flyBG = nil end
            upBtn.Visible = false; dnBtn.Visible = false
        end
    end)

    bFast.MouseButton1Click:Connect(function() Config.Fast = not Config.Fast; set(bFast, Config.Fast, "Chạy Nhanh: BAT", "Chạy Nhanh") end)
    bNoclip.MouseButton1Click:Connect(function() Config.Noclip = not Config.Noclip; set(bNoclip, Config.Noclip, "Xuyên Map: BAT", "Xuyên Map: TAT") end)
    bNoRagdoll.MouseButton1Click:Connect(function() Config.NoRagdoll = not Config.NoRagdoll; Config.FallBoost = Config.NoRagdoll; set(bNoRagdoll, Config.NoRagdoll, "Không Ngã: BAT", "Không Ngã") end)
    bAutoRetreat.MouseButton1Click:Connect(function() Config.AutoRetreat = not Config.AutoRetreat; set(bAutoRetreat, Config.AutoRetreat, "🛡️ Tự Né: BẬT", "🛡️ Tự Né: TẮT") end)
    bAFK.MouseButton1Click:Connect(function()
        Config.AFKRetreat = not Config.AFKRetreat
        set(bAFK, Config.AFKRetreat, "💤 AFK: BẬT", "💤 AFK: TẮT")
        if Config.AFKRetreat then
            task.spawn(afkScanAndEvade60m)
        end
    end)
    bESP.MouseButton1Click:Connect(function() Config.ESP = not Config.ESP; set(bESP, Config.ESP, "ESP: BAT", "ESP: TAT"); if not Config.ESP then clearESP() end end)

    bTp.MouseButton1Click:Connect(function()
        if os.clock() - lastTp < 0.1 then return end; lastTp = os.clock()
        local rp = p.Character and p.Character:FindFirstChild("HumanoidRootPart"); if not rp then return end
        local ray = cam:ViewportPointToRay(cam.ViewportSize.X/2, cam.ViewportSize.Y/2)
        local res = workspace:Raycast(ray.Origin, ray.Direction * 1000, RaycastParams.new())
        if res then local oldPos, endPos = rp.Position, res.Position + Vector3.new(0, 3, 0); rp.CFrame = CFrame.new(endPos); createSpaceTear(oldPos, endPos - oldPos, endPos, currentDodgeState) end
    end)
    bSave.MouseButton1Click:Connect(function() local rp = p.Character and p.Character:FindFirstChild("HumanoidRootPart"); if rp then savedPos = rp.Position; bSave.Text = "Da luu!"; task.wait(1); bSave.Text = "Lưu Điểm" end end)
    bBack.MouseButton1Click:Connect(function() local rp = p.Character and p.Character:FindFirstChild("HumanoidRootPart"); if savedPos and rp then rp.CFrame = CFrame.new(savedPos + Vector3.new(0, 3, 0)) end end)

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

local kg = Instance.new("ScreenGui", pg); kg.Name = "VipKeyModal"; kg.ResetOnSpawn = false
local box = Instance.new("Frame", kg); box.Size = UDim2.new(0, 310, 0, 172); box.Position = UDim2.new(0.5, -155, 0.5, -86); box.BackgroundColor3 = Color3.fromRGB(14, 14, 28); Instance.new("UICorner", box).CornerRadius = UDim.new(0, 12)
local stroke = Instance.new("UIStroke", box); stroke.Color = Color3.fromRGB(0, 245, 255); stroke.Thickness = 2
local lbl = Instance.new("TextLabel", box); lbl.Size = UDim2.new(1, -20, 0, 32); lbl.Position = UDim2.new(0, 10, 0, 10); lbl.BackgroundTransparency = 1; lbl.Text = "⚡ VIP KEY ACCESS"; lbl.TextColor3 = Color3.fromRGB(0, 255, 220); lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 15
local input = Instance.new("TextBox", box); input.Size = UDim2.new(1, -28, 0, 36); input.Position = UDim2.new(0, 14, 0, 48); input.PlaceholderText = "Nhập key kích hoạt..."; input.Text = (savedKeyRecord and savedKeyRecord.key) or ""; input.BackgroundColor3 = Color3.fromRGB(28, 28, 48); input.TextColor3 = Color3.fromRGB(255, 255, 255); input.Font = Enum.Font.Gotham; input.TextSize = 12; Instance.new("UICorner", input).CornerRadius = UDim.new(0, 8)
local status = Instance.new("TextLabel", box); status.Size = UDim2.new(1, -28, 0, 18); status.Position = UDim2.new(0, 14, 0, 88); status.BackgroundTransparency = 1; status.Text = (savedKeyRecord and ("Key cũ: " .. savedKeyRecord.key .. " (nhấn Đăng Nhập)") or ""); status.TextColor3 = (savedKeyRecord and Color3.fromRGB(0, 255, 220) or Color3.fromRGB(255, 90, 90)); status.Font = Enum.Font.Gotham; status.TextSize = 10
local btn = Instance.new("TextButton", box); btn.Size = UDim2.new(1, -28, 0, 38); btn.Position = UDim2.new(0, 14, 0, 114); btn.BackgroundColor3 = Color3.fromRGB(0, 175, 130); btn.Text = "ĐĂNG NHẬP"; btn.TextColor3 = Color3.fromRGB(255, 255, 255); btn.Font = Enum.Font.GothamBold; btn.TextSize = 13; Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)

btn.MouseButton1Click:Connect(function()
    local entered = string.upper(string.gsub(input.Text, "%s+", ""))
    local dur = KeysConfig[entered]
    if not dur then
        status.TextColor3 = Color3.fromRGB(255, 90, 90)
        status.Text = "Key không hợp lệ!"
        return
    end

    local now = os.time()
    local rec = savedKeyRecord
    if rec and rec.key == entered and type(rec.expiresAt) == "number" then
        if now >= rec.expiresAt then
            status.TextColor3 = Color3.fromRGB(255, 70, 70)
            status.Text = "Key đã hết hạn!"
            return
        end
        keyHolder.current = rec
        kg:Destroy()
        startMainScript()
        return
    end

    local newRec = saveKeyRecord(entered, dur, nil)
    savedKeyRecord = newRec
    keyHolder.current = newRec
    kg:Destroy()
    startMainScript()
end)
