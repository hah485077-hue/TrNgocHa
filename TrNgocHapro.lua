-- VIP CYBER EDITION v7.6 (Dynamic Space Tear + Glitch Shards + SkillDodge/SFX Toggles + Aim Sensitivity + Persistent UIScale)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")

local p = Players.LocalPlayer
local pg = p:WaitForChild("PlayerGui")
local cam = workspace.CurrentCamera

if _G.__COMBINED_CLEANUP then pcall(_G.__COMBINED_CLEANUP) end
local conns = {}
local function track(c) table.insert(conns, c); return c end
_G.__COMBINED_CLEANUP = function()
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    conns = {}
    local old = pg:FindFirstChild("VipMenu")
    if old then old:Destroy() end
end
if pg:FindFirstChild("VipMenu") then pg.VipMenu:Destroy() end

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
    NoRagdoll = false, FallBoost = true, FallBoostSpeed = 110,
    RunSpeed = 50, FlySpeed = 60, AutoRetreat = true,
    PredictiveRange = 80, SafeDistance = 30, RetreatDistance = 42,
    IdleRetreatDelay = 5.0, SkillDodge = true, PredictTime = 0.24,
    AimSensitivity = 75, AimDotThresh = 0.84, RayMissThresh = 9.5,
    SoundEnabled = true
}

local function applyAimSensitivity(pct)
    Config.AimSensitivity = pct
    -- pct: 50 (rộng/nhạy cao) -> 95 (gắt/chỉ khóa thẳng mặt)
    local t = (pct - 50) / 45
    Config.AimDotThresh = 0.74 + t * 0.16
    Config.RayMissThresh = 12.0 - t * 5.0
end
applyAimSensitivity(Config.AimSensitivity)

local Character, Humanoid, Root
local HealthConn, HeartbeatConn, RenderConn
local lastRetreatTime, lastSkillDodgeTime, lastDamageTime, lastMoveTime, lastTp = 0, 0, 0, 0, 0
local comboWatchUntil = 0
local lastAttackerRoot = nil
local tgt, flyBV, flyBG, savedPos, diedConn = nil, nil, nil, nil, nil
local upS, dnS = 0, 0
local espGuis = {}
local currentDodgeState = "SAFE"
local isRagdolledNow = false
local isHoldingMove = false

-- ============ BẢNG MÀU VẾT RÁCH THEO TRẠNG THÁI ============
local TearThemes = {
    SAFE     = {Primary = Color3.fromRGB(0, 245, 255), Secondary = Color3.fromRGB(80, 255, 170),  Light = Color3.fromRGB(0, 255, 220)},
    SKILL    = {Primary = Color3.fromRGB(255, 40, 180), Secondary = Color3.fromRGB(0, 245, 255),  Light = Color3.fromRGB(255, 60, 200)},
    COMBO    = {Primary = Color3.fromRGB(255, 110, 20), Secondary = Color3.fromRGB(255, 220, 40), Light = Color3.fromRGB(255, 130, 30)},
    DANGER   = {Primary = Color3.fromRGB(255, 30, 60),  Secondary = Color3.fromRGB(190, 0, 255),  Light = Color3.fromRGB(255, 40, 70)},
    AFK_TELE = {Primary = Color3.fromRGB(255, 210, 40), Secondary = Color3.fromRGB(0, 255, 200),  Light = Color3.fromRGB(255, 220, 60)},
    FIGHT    = {Primary = Color3.fromRGB(0, 220, 255), Secondary = Color3.fromRGB(160, 70, 255), Light = Color3.fromRGB(0, 230, 255)}
}

-- ============ ÂM THANH & HIỆU ỨNG VẾT RÁCH + MẢNH VỠ GLITCH ============
local function playSoundLocal(soundId, volume, pitch)
    if not Config.SoundEnabled then return end
    task.spawn(function()
        pcall(function()
            local s = Instance.new("Sound")
            s.SoundId = soundId
            s.Volume = volume or 1
            s.PlaybackSpeed = pitch or 1
            s.Parent = SoundService
            s:Play()
            Debris:AddItem(s, 4)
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

            local folder = Instance.new("Folder")
            folder.Name = "CyberSpaceTear"
            folder.Parent = workspace
            Debris:AddItem(folder, 1.2)

            -- 1. Lõi vết rách đen sâu
            local voidCore = Instance.new("Part")
            voidCore.Shape = Enum.PartType.Cylinder
            voidCore.Size = Vector3.new(0.45 * mult, 1.4 * mult, 12.5 * mult)
            voidCore.Anchored = true
            voidCore.CanCollide = false
            voidCore.Material = Enum.Material.Neon
            voidCore.Color = Color3.fromRGB(8, 2, 18)
            voidCore.CFrame = tearCF
            voidCore.Parent = folder

            -- 2. Viền hào quang neon rách không gian đổi màu theo trạng thái
            local auraRing = Instance.new("Part")
            auraRing.Shape = Enum.PartType.Cylinder
            auraRing.Size = Vector3.new(0.25 * mult, 3.2 * mult, 14.5 * mult)
            auraRing.Anchored = true
            auraRing.CanCollide = false
            auraRing.Transparency = 0.3
            auraRing.Material = Enum.Material.Neon
            auraRing.Color = th.Primary
            auraRing.CFrame = tearCF * CFrame.Angles(0.2, 0, 0)
            auraRing.Parent = folder

            -- 3. Ánh sáng chớp tắt quanh khe nứt
            local light = Instance.new("PointLight")
            light.Color = th.Light
            light.Range = 18 * mult
            light.Brightness = 5
            light.Parent = voidCore

            -- 4. Tia năng lượng bắn dọc khe nứt
            local att0 = Instance.new("Attachment", voidCore)
            att0.Position = Vector3.new(0, 0, -6.5 * mult)
            local att1 = Instance.new("Attachment", voidCore)
            att1.Position = Vector3.new(0, 0, 6.5 * mult)

            local beam = Instance.new("Beam")
            beam.Attachment0 = att0
            beam.Attachment1 = att1
            beam.FaceCamera = true
            beam.Width0 = 2.4 * mult
            beam.Width1 = 2.4 * mult
            beam.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, th.Primary),
                ColorSequenceKeypoint.new(0.5, th.Secondary),
                ColorSequenceKeypoint.new(1, th.Primary)
            })
            beam.LightEmission = 1
            beam.Parent = folder

            -- 5. 6 mảnh vỡ không gian glitch xoay văng quanh khe nứt
            for i = 1, 6 do
                local shard = Instance.new("Part")
                shard.Size = Vector3.new(0.22 * mult, (0.9 + (i % 3) * 0.45) * mult, 0.35 * mult)
                shard.Anchored = true
                shard.CanCollide = false
                shard.Material = Enum.Material.Neon
                shard.Color = (i % 2 == 0) and th.Primary or th.Secondary
                local ang = (i / 6) * math.pi * 2
                local localOffset = Vector3.new(math.cos(ang) * 1.4 * mult, math.sin(ang) * 2.2 * mult, ((i % 2 == 0) and 0.6 or -0.6) * mult)
                local startCF = baseCF * CFrame.new(localOffset) * CFrame.Angles(ang, ang * 0.7, 0)
                local endCF = baseCF * CFrame.new(localOffset * 2.8) * CFrame.Angles(ang + 2.4, ang * 1.5, 1.2)
                shard.CFrame = startCF
                shard.Parent = folder

                TweenService:Create(shard, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                    CFrame = endCF,
                    Size = Vector3.new(0.05, 0.05, 0.05),
                    Transparency = 1
                }):Play()
            end

            TweenService:Create(voidCore, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                Size = Vector3.new(0.5 * mult, 9.5 * mult, 1.4 * mult)
            }):Play()
            TweenService:Create(auraRing, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                Size = Vector3.new(0.2 * mult, 12.2 * mult, 2.2 * mult),
                Transparency = 0.15
            }):Play()

            task.wait(0.14)
            TweenService:Create(voidCore, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                Size = Vector3.new(0.05, 0.05, 0.05),
                Transparency = 1
            }):Play()
            TweenService:Create(auraRing, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                Size = Vector3.new(0.05, 16 * mult, 0.1),
                Transparency = 1
            }):Play()
            TweenService:Create(light, TweenInfo.new(0.22), {Brightness = 0}):Play()
            TweenService:Create(beam, TweenInfo.new(0.22), {Width0 = 0, Width1 = 0}):Play()
        end)
    end)
end

local function createSpaceTear(position, lookVector, endPosition, stateKey)
    local theme = TearThemes[stateKey or currentDodgeState] or TearThemes.SAFE
    local pitchBoost = (stateKey == "COMBO" or stateKey == "SKILL") and 1.28 or 1.15
    playSoundLocal("rbxassetid://6042053626", 0.95, pitchBoost)
    playSoundLocal("rbxassetid://9114221580", 0.65, pitchBoost + 0.15)

    spawnTearBurst(position, lookVector, 1.0, theme)
    if endPosition then
        spawnTearBurst(endPosition, lookVector, 0.78, theme)
    end
end

-- ============ CHỐNG NGÃ & DỰ ĐOÁN QUỸ ĐẠO / BỒI ĐÒN ============
local stunKeywords = {"stun", "ragdoll", "knock", "down", "freeze", "grab", "bind", "slow", "disable", "hitstun", "nojump", "nowalk"}
local skillKeywords = {"hitbox", "projectile", "bullet", "beam", "slash", "wave", "meteor", "orb", "blast", "shock", "missile", "spear", "arrow", "skill", "atk", "punch", "kick"}

local function checkIsRagdolled(char, hum)
    if not char or not hum then return false end
    local st = hum:GetState()
    if st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.FallingDown or st == Enum.HumanoidStateType.Physics then
        return true
    end
    if hum.PlatformStand and not Config.Fly then return true end
    for attr in pairs(char:GetAttributes()) do
        local low = string.lower(attr)
        for _, kw in ipairs(stunKeywords) do
            if string.find(low, kw, 1, true) then return true end
        end
    end
    for _, child in ipairs(char:GetChildren()) do
        if child:IsA("ValueBase") or child:IsA("Folder") then
            local low = string.lower(child.Name)
            for _, kw in ipairs(stunKeywords) do
                if string.find(low, kw, 1, true) then return true end
            end
        end
    end
    return false
end

local function isMovementInputActive()
    if UIS:IsKeyDown(Enum.KeyCode.W) or UIS:IsKeyDown(Enum.KeyCode.A) or UIS:IsKeyDown(Enum.KeyCode.S) or UIS:IsKeyDown(Enum.KeyCode.D) then
        return true
    end
    if Humanoid and Humanoid.Parent and Humanoid.MoveDirection.Magnitude > 0.12 then
        return true
    end
    return false
end

local function isEnemyAimingAtMe(oRoot, targetPos, maxAngleDot)
    local toMe3D = targetPos - oRoot.Position
    local dist3D = toMe3D.Magnitude
    if dist3D < 0.2 then return true, 1 end
    local dir3D = toMe3D.Unit
    local lookDot3D = oRoot.CFrame.LookVector:Dot(dir3D)

    local flatToMe = Vector3.new(toMe3D.X, 0, toMe3D.Z)
    local flatLook = Vector3.new(oRoot.CFrame.LookVector.X, 0, oRoot.CFrame.LookVector.Z)
    local lookDotFlat = (flatToMe.Magnitude > 0.1 and flatLook.Magnitude > 0.1) and flatLook.Unit:Dot(flatToMe.Unit) or -1

    local bestDot = math.max(lookDot3D, lookDotFlat)
    return bestDot >= (maxAngleDot or Config.AimDotThresh), bestDot
end

local function segmentClosestDist(segStart, segEnd, point)
    local ab = segEnd - segStart
    local lenSq = ab:Dot(ab)
    if lenSq < 0.001 then return (point - segStart).Magnitude, 0 end
    local t = math.clamp((point - segStart):Dot(ab) / lenSq, 0, 1)
    local proj = segStart + ab * t
    return (point - proj).Magnitude, t
end

local function pickBestEnvDirection(origin, preferredDir, stepDist)
    local rayParams = RaycastParams.new()
    rayParams.FilterDescendantsInstances = Character and {Character} or {}
    rayParams.FilterType = Enum.RaycastFilterType.Exclude

    local baseAngle = math.atan2(preferredDir.X, preferredDir.Z)
    local offsets = {0, 0.45, -0.45, 0.9, -0.9, 1.35, -1.35, 1.85, -1.85, 2.4, -2.4, math.pi}
    local bestDir = preferredDir
    local bestScore = -math.huge

    for _, off in ipairs(offsets) do
        local ang = baseAngle + off
        local dir = Vector3.new(math.sin(ang), 0, math.cos(ang)).Unit
        local hitLow = workspace:Raycast(origin + Vector3.new(0, 1.5, 0), dir * stepDist, rayParams)
        local hitHigh = workspace:Raycast(origin + Vector3.new(0, 5.5, 0), dir * stepDist, rayParams)

        local clearDist = stepDist
        if hitLow then clearDist = math.min(clearDist, (hitLow.Position - origin).Magnitude) end
        if hitHigh then clearDist = math.min(clearDist, (hitHigh.Position - origin).Magnitude * 0.85) end

        local alignScore = dir:Dot(preferredDir) * (stepDist * 0.45)
        local penalty = (hitLow and 25 or 0) + (hitHigh and 10 or 0)
        local score = clearDist + alignScore - penalty
        if score > bestScore then
            bestScore = score
            bestDir = dir
        end
    end
    return bestDir
end

local function scanIncomingSkillAndCombo()
    if not Config.SkillDodge or not Root or not Root.Parent then return false, nil, false end
    local now = os.clock()
    local myPos = Root.Position
    local myVel = Root.AssemblyLinearVelocity
    local myFuturePos = myPos + Vector3.new(myVel.X, 0, myVel.Z) * (Config.PredictTime * 0.7)

    local bestDangerDir = nil
    local highestThreat = 0
    local isComboFollow = false
    local inComboWindow = (now < comboWatchUntil)
    local baseDot = Config.AimDotThresh
    local missLimit = Config.RayMissThresh

    for _, other in ipairs(Players:GetPlayers()) do
        if other ~= p and other.Character then
            local oRoot = other.Character:FindFirstChild("HumanoidRootPart")
            local oHum = other.Character:FindFirstChildOfClass("Humanoid")
            if oRoot and oHum and oHum.Health > 0 then
                local oPos = oRoot.Position
                local oVel = oRoot.AssemblyLinearVelocity
                local speed = oVel.Magnitude
                local dist = (myPos - oPos).Magnitude

                local oFuturePos = oPos + oVel * 0.32
                local pathMiss = segmentClosestDist(oPos, oFuturePos, myFuturePos)
                local futureDist = (myFuturePos - oFuturePos).Magnitude

                local aimingNow, aimDot = isEnemyAimingAtMe(oRoot, myFuturePos, inComboWindow and (baseDot - 0.1) or baseDot)
                local toFuture = (myFuturePos - oPos)
                local velDot = (speed > 1 and toFuture.Magnitude > 0.1) and oVel.Unit:Dot(toFuture.Unit) or 0

                local isApproachSkill = aimingNow and (
                    (dist < 82 and speed > 34 and (pathMiss <= missLimit or futureDist <= 14) and velDot > 0.58) or
                    (dist < 65 and speed > 58 and velDot > 0.72)
                )

                local isFollowUpStrike = inComboWindow and (
                    (oRoot == lastAttackerRoot and dist < 38 and (aimingNow or speed > 22)) or
                    (dist < 28 and aimDot >= (baseDot - 0.06) and (speed > 18 or futureDist < dist))
                )

                if isApproachSkill or isFollowUpStrike then
                    local score = speed + (aimDot * 65) + (90 - math.min(dist, 90)) + (isFollowUpStrike and 55 or 0)
                    if score > highestThreat then
                        highestThreat = score
                        isComboFollow = isFollowUpStrike
                        lastAttackerRoot = oRoot

                        local attackAxis = speed > 8 and Vector3.new(oVel.X, 0, oVel.Z) or Vector3.new(oRoot.CFrame.LookVector.X, 0, oRoot.CFrame.LookVector.Z)
                        if attackAxis.Magnitude < 0.05 then attackAxis = Vector3.new(myPos.X - oPos.X, 0, myPos.Z - oPos.Z) end
                        attackAxis = attackAxis.Unit

                        local perp = Vector3.new(-attackAxis.Z, 0, attackAxis.X)
                        local sideA = (myFuturePos + perp * 12 - oFuturePos).Magnitude
                        local sideB = (myFuturePos - perp * 12 - oFuturePos).Magnitude
                        if sideB > sideA then perp = -perp end

                        bestDangerDir = (perp * 0.88 + attackAxis * 0.42).Unit
                    end
                end
            end
        end
    end

    local overlapParams = OverlapParams.new()
    overlapParams.FilterType = Enum.RaycastFilterType.Exclude
    overlapParams.FilterDescendantsInstances = Character and {Character} or {}
    local nearParts = workspace:GetPartBoundsInRadius(myPos, 52, overlapParams)
    for _, part in ipairs(nearParts) do
        if part:IsA("BasePart") and not part.Anchored then
            local vel = part.AssemblyLinearVelocity
            local speed = vel.Magnitude
            if speed > 45 then
                local pPos = part.Position
                local pFuture = pPos + vel * 0.35
                local missDist = segmentClosestDist(pPos, pFuture, myFuturePos)
                local toMe = myFuturePos - pPos
                local dot = toMe.Magnitude > 0.2 and vel.Unit:Dot(toMe.Unit) or 0

                local nameLow = string.lower(part.Name)
                local kwMatch = false
                for _, kw in ipairs(skillKeywords) do
                    if string.find(nameLow, kw, 1, true) then kwMatch = true; break end
                end

                local hitThresh = inComboWindow and missLimit or (missLimit * 0.8)
                if dot > (baseDot - 0.06) and missDist <= hitThresh and (kwMatch or speed > 70 or inComboWindow) then
                    local score = speed + (kwMatch and 65 or 0) + (inComboWindow and 40 or 0)
                    if score > highestThreat then
                        highestThreat = score
                        isComboFollow = inComboWindow
                        local velFlat = Vector3.new(vel.X, 0, vel.Z)
                        local axis = velFlat.Magnitude > 0.1 and velFlat.Unit or Vector3.new(toMe.X, 0, toMe.Z).Unit
                        local perp = Vector3.new(-axis.Z, 0, axis.X)
                        if (myFuturePos - perp * 12 - pFuture).Magnitude > (myFuturePos + perp * 12 - pFuture).Magnitude then
                            perp = -perp
                        end
                        bestDangerDir = (perp * 0.9 + axis * 0.3).Unit
                    end
                end
            end
        end
    end

    return highestThreat > 0, bestDangerDir, isComboFollow
end

local function getNearestThreat()
    if not Root or not Root.Parent then return nil, math.huge, Vector3.zero end
    local nearest, nearestDist = nil, math.huge
    local awaySum = Vector3.zero
    for _, other in ipairs(Players:GetPlayers()) do
        if other ~= p and other.Character then
            local oRoot = other.Character:FindFirstChild("HumanoidRootPart")
            local oHum = other.Character:FindFirstChildOfClass("Humanoid")
            if oRoot and oHum and oHum.Health > 0 then
                local flat = Vector3.new(Root.Position.X - oRoot.Position.X, 0, Root.Position.Z - oRoot.Position.Z)
                local d = flat.Magnitude
                if d < nearestDist then nearest, nearestDist = oRoot, d end
                if d < Config.PredictiveRange and d > 0.05 then
                    awaySum += flat.Unit * ((Config.PredictiveRange - d) / Config.PredictiveRange)
                end
            end
        end
    end
    if awaySum.Magnitude < 0.05 and nearest then
        local f = Vector3.new(Root.Position.X - nearest.Position.X, 0, Root.Position.Z - nearest.Position.Z)
        awaySum = f.Magnitude > 0.05 and f.Unit or -Vector3.new(Root.CFrame.LookVector.X, 0, Root.CFrame.LookVector.Z)
    else
        awaySum = awaySum.Unit
    end
    return nearest, nearestDist, awaySum
end

local function executeEvade(mode, customDir, isComboFollow)
    if not Config.AutoRetreat or not Root or not Root.Parent then return end
    local now = os.clock()
    local cd = (mode == "SKILL") and (isComboFollow and 0.12 or 0.16) or ((mode == "DAMAGE") and 0.08 or 0.25)
    if now - (mode == "SKILL" and lastSkillDodgeTime or lastRetreatTime) < cd then return end
    if mode == "SKILL" then
        lastSkillDodgeTime = now
        comboWatchUntil = math.max(comboWatchUntil, now + 1.2)
    else
        lastRetreatTime = now
    end

    local threat, _, awayDir = getNearestThreat()
    local preferred = customDir or awayDir
    if not preferred or preferred.Magnitude < 0.05 then
        preferred = -Vector3.new(Root.CFrame.LookVector.X, 0, Root.CFrame.LookVector.Z)
    end

    if mode == "AFK" and threat then
        local side = Vector3.new(-preferred.Z, 0, preferred.X)
        if side:Dot(Root.CFrame.RightVector) < 0 then side = -side end
        preferred = (preferred * 0.72 + side * 0.68).Unit
    end

    local stepDist = (mode == "SKILL") and (isComboFollow and 25 or 22) or ((mode == "DAMAGE") and 18 or Config.RetreatDistance)
    local bestDir = pickBestEnvDirection(Root.Position, preferred, stepDist)
    local oldPos = Root.Position
    local endPos = oldPos + bestDir * stepDist

    local themeKey = (mode == "SKILL" and (isComboFollow and "COMBO" or "SKILL")) or (mode == "DAMAGE" and "DANGER") or (mode == "AFK" and "AFK_TELE") or "SAFE"
    Root.CFrame = CFrame.new(endPos, endPos + bestDir)
    Root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
    createSpaceTear(oldPos, bestDir, endPos, themeKey)
end

local function setupCharacter(char)
    Character = char; Humanoid = char:WaitForChild("Humanoid"); Root = char:WaitForChild("HumanoidRootPart")
    if RenderConn then RenderConn:Disconnect() end
    RenderConn = RunService.RenderStepped:Connect(function()
        if Humanoid and Humanoid.Parent and Root and Root.Parent then
            isHoldingMove = isMovementInputActive()
            if isHoldingMove then
                lastMoveTime = os.clock()
            end
        end
    end)

    if HealthConn then HealthConn:Disconnect() end
    local lastHealth = Humanoid.Health
    HealthConn = Humanoid.HealthChanged:Connect(function(newHealth)
        local dmg = lastHealth - newHealth
        lastHealth = newHealth
        if dmg > 0 then
            lastDamageTime = os.clock()
            comboWatchUntil = os.clock() + 1.2
            currentDodgeState = "DANGER"
            if Config.AutoRetreat then
                task.spawn(function() executeEvade("DAMAGE", nil, false) end)
            end
        end
    end)

    if HeartbeatConn then HeartbeatConn:Disconnect() end
    local lastCheck = 0
    HeartbeatConn = RunService.Heartbeat:Connect(function()
        if not Character or not Humanoid or not Root or not Root.Parent then return end
        isRagdolledNow = checkIsRagdolled(Character, Humanoid)

        if not Config.AutoRetreat then currentDodgeState = "SAFE"; return end
        local now = os.clock()

        if now - lastCheck >= 0.06 then
            lastCheck = now

            local hasSkillDanger, skillDir, isComboFollow = scanIncomingSkillAndCombo()
            if hasSkillDanger then
                currentDodgeState = isComboFollow and "COMBO" or "SKILL"
                executeEvade("SKILL", skillDir, isComboFollow)
                return
            end

            if now - lastDamageTime < 0.45 then
                currentDodgeState = "DANGER"
                if isRagdolledNow then executeEvade("DAMAGE", nil, false) end
                return
            end

            if isHoldingMove or (now - lastMoveTime) < Config.IdleRetreatDelay then
                local threat, dist = getNearestThreat()
                currentDodgeState = (threat and dist < Config.SafeDistance) and "FIGHT" or "SAFE"
                return
            end

            local threat, dist = getNearestThreat()
            if threat and dist <= Config.SafeDistance then
                currentDodgeState = "AFK_TELE"
                executeEvade("AFK", nil, false)
            else
                currentDodgeState = "SAFE"
            end
        end
    end)
end

if p.Character then setupCharacter(p.Character) end
track(p.CharacterAdded:Connect(setupCharacter))

-- ============ ESP & TARGET ============
local function removeESP(pl)
    if espGuis[pl] then if espGuis[pl].Gui then espGuis[pl].Gui:Destroy() end; espGuis[pl] = nil end
end
track(Players.PlayerRemoving:Connect(removeESP))
local function clearESP() for _, d in pairs(espGuis) do if d.Gui then d.Gui:Destroy() end end; espGuis = {} end

local function createESP(pl)
    local char = pl.Character; if not char then return end
    local head = char:FindFirstChild("Head"); local hum = char:FindFirstChildOfClass("Humanoid")
    if not head or not hum then return end
    local bb = Instance.new("BillboardGui", head)
    bb.Size = UDim2.new(0, 120, 0, 45); bb.StudsOffset = Vector3.new(0, 2.5, 0); bb.AlwaysOnTop = true
    local nl = Instance.new("TextLabel", bb)
    nl.Size = UDim2.new(1,0,0,16); nl.BackgroundTransparency = 1; nl.Text = pl.Name
    nl.TextColor3 = Color3.fromRGB(0,255,255); nl.Font = Enum.Font.GothamBold; nl.TextSize = 12
    local bg = Instance.new("Frame", bb)
    bg.Size = UDim2.new(1,-20,0,8); bg.Position = UDim2.new(0,10,0,18); bg.BackgroundColor3 = Color3.fromRGB(30,30,30); bg.BorderSizePixel = 0
    local fill = Instance.new("Frame", bg)
    fill.Size = UDim2.new(1,0,1,0); fill.BackgroundColor3 = Color3.fromRGB(0,255,0)
    local ht = Instance.new("TextLabel", bb)
    ht.Size = UDim2.new(1,0,0,12); ht.Position = UDim2.new(0,0,0,28); ht.BackgroundTransparency = 1
    ht.TextColor3 = Color3.fromRGB(255,255,255); ht.Font = Enum.Font.GothamBold; ht.TextSize = 10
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

-- ============ UI VIP v7.6 (KHÓA KÉO KHUNG + CAPTURE SLIDER + LƯU SCALE) ============
local g = Instance.new("ScreenGui", pg)
g.Name = "VipMenu"; g.ResetOnSpawn = false

local BASE_W, BASE_H = 290, 278
local f = Instance.new("Frame", g)
f.Size = UDim2.new(0, BASE_W, 0, BASE_H); f.Position = UDim2.new(0, 8, 0, 10)
f.BackgroundColor3 = Color3.fromRGB(12,12,22); f.BorderSizePixel = 0; f.Active = false; f.Draggable = false
Instance.new("UICorner", f).CornerRadius = UDim.new(0,12)

local uiScale = Instance.new("UIScale", f)
uiScale.Scale = savedScaleVal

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

local hd = Instance.new("Frame", f)
hd.Size = UDim2.new(1, 0, 0, 28); hd.BackgroundColor3 = Color3.fromRGB(20,20,40); hd.BorderSizePixel = 0
Instance.new("UICorner", hd).CornerRadius = UDim.new(0,12)

local title = Instance.new("TextLabel", hd)
title.Size = UDim2.new(1, -36, 1, 0); title.Position = UDim2.new(0, 8, 0, 0); title.BackgroundTransparency = 1
title.Text = "⚡ DODGE: SAFE"; title.TextColor3 = Color3.fromRGB(0, 255, 100)
title.Font = Enum.Font.GothamBold; title.TextSize = 12; title.TextXAlignment = Enum.TextXAlignment.Left

local closeBtn = Instance.new("TextButton", hd)
closeBtn.Size = UDim2.new(0, 22, 0, 22); closeBtn.Position = UDim2.new(1, -26, 0, 3)
closeBtn.BackgroundColor3 = Color3.fromRGB(180, 40, 40); closeBtn.Text = "X"; closeBtn.TextColor3 = Color3.fromRGB(255,255,255)
closeBtn.Font = Enum.Font.GothamBold; Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(1,0)

local cont = Instance.new("Frame", f)
cont.Size = UDim2.new(1, 0, 1, -28); cont.Position = UDim2.new(0, 0, 0, 28); cont.BackgroundTransparency = 1

local function mk(txt, x, y, w)
    local b = Instance.new("TextButton", cont)
    b.Size = UDim2.new(0, w, 0, 22); b.Position = UDim2.new(0, x, 0, y); b.BackgroundColor3 = Color3.fromRGB(35,35,55)
    b.Text = txt; b.TextColor3 = Color3.fromRGB(0,255,255); b.Font = Enum.Font.GothamBold; b.TextSize = 9
    Instance.new("UICorner", b).CornerRadius = UDim.new(0,6)
    local st = Instance.new("UIStroke", b); st.Thickness = 1.2; st.Color = Color3.fromRGB(0,200,255)
    return b
end

local activeSliderFn = nil
local activeSliderInput = nil
track(UIS.InputChanged:Connect(function(inp)
    if activeSliderFn and inp == activeSliderInput and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
        activeSliderFn(inp.Position.X)
    end
end))
track(UIS.InputEnded:Connect(function(inp)
    if inp == activeSliderInput or inp.UserInputType == Enum.UserInputType.MouseButton1 then
        activeSliderFn = nil
        activeSliderInput = nil
    end
end))

local function slider(label, y, min, max, init, suffix, cb)
    local suf = suffix or ""
    local lbl = Instance.new("TextLabel", cont)
    lbl.Size = UDim2.new(1, -12, 0, 13); lbl.Position = UDim2.new(0, 6, 0, y); lbl.BackgroundTransparency = 1
    lbl.Text = label .. ": " .. init .. suf; lbl.TextColor3 = Color3.fromRGB(0,255,255); lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 9; lbl.TextXAlignment = Enum.TextXAlignment.Left

    local tr = Instance.new("TextButton", cont)
    tr.Size = UDim2.new(1, -12, 0, 10); tr.Position = UDim2.new(0, 6, 0, y + 13); tr.BackgroundColor3 = Color3.fromRGB(30,30,45); tr.Text = ""
    Instance.new("UICorner", tr).CornerRadius = UDim.new(0,5)
    local fill = Instance.new("Frame", tr)
    fill.Size = UDim2.new((init-min)/(max-min), 0, 1, 0); fill.BackgroundColor3 = Color3.fromRGB(0,200,255)
    Instance.new("UICorner", fill).CornerRadius = UDim.new(0,5)
    local hd2 = Instance.new("TextButton", tr)
    hd2.Size = UDim2.new(0, 14, 0, 14); hd2.Position = UDim2.new((init-min)/(max-min), -7, 0.5, -7)
    hd2.BackgroundColor3 = Color3.fromRGB(255,255,255); hd2.Text = ""; Instance.new("UICorner", hd2).CornerRadius = UDim.new(1,0)

    local function upd(x)
        local r = math.clamp((x - tr.AbsolutePosition.X) / math.max(1, tr.AbsoluteSize.X), 0, 1)
        local v = math.floor(min + r * (max - min))
        fill.Size = UDim2.new(r, 0, 1, 0); hd2.Position = UDim2.new(r, -7, 0.5, -7)
        lbl.Text = label .. ": " .. v .. suf; cb(v)
    end
    local function beginDrag(inp)
        if activeSliderFn then return end
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            activeSliderInput = inp
            activeSliderFn = upd
            upd(inp.Position.X)
        end
    end
    tr.InputBegan:Connect(beginDrag)
    hd2.InputBegan:Connect(beginDrag)
end

local bLock        = mk("Lock On",        6,   4, 90)
local bSave        = mk("Lưu Điểm",     100,   4, 90)
local bAutoRetreat = mk("🛡️ Né: BẬT",   194,   4, 90)
local bFast        = mk("Chạy Nhanh",     6,  30, 90)
local bBack        = mk("Về Điểm",      100,  30, 90)

local lblR = Instance.new("TextLabel", cont)
lblR.Size = UDim2.new(0, 90, 0, 12); lblR.Position = UDim2.new(0, 194, 0, 30); lblR.BackgroundTransparency = 1
lblR.Text = "Phạm vi: 30"; lblR.TextColor3 = Color3.fromRGB(0,255,255); lblR.Font = Enum.Font.GothamBold; lblR.TextSize = 8; lblR.TextXAlignment = Enum.TextXAlignment.Left
local trR = Instance.new("TextButton", cont)
trR.Size = UDim2.new(0, 90, 0, 10); trR.Position = UDim2.new(0, 194, 0, 43); trR.BackgroundColor3 = Color3.fromRGB(30,30,45); trR.Text = ""
Instance.new("UICorner", trR).CornerRadius = UDim.new(0,5)
local fillR = Instance.new("Frame", trR)
fillR.Size = UDim2.new(0.333, 0, 1, 0); fillR.BackgroundColor3 = Color3.fromRGB(0,200,255); Instance.new("UICorner", fillR).CornerRadius = UDim.new(0,5)
trR.InputBegan:Connect(function(inp)
    if activeSliderFn then return end
    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
        activeSliderInput = inp
        local function upd(x)
            local r = math.clamp((x - trR.AbsolutePosition.X) / math.max(1, trR.AbsoluteSize.X), 0, 1)
            local v = math.floor(15 + r * 45); fillR.Size = UDim2.new(r, 0, 1, 0); lblR.Text = "Phạm vi: " .. v; Config.SafeDistance = v
        end
        activeSliderFn = upd
        upd(inp.Position.X)
    end
end)

slider("Tốc độ bay", 56, 20, 300, 60, "", function(v) Config.FlySpeed = v end)
slider("Tốc độ chạy", 84, 16, 200, 50, "", function(v) Config.RunSpeed = v end)

local bFly        = mk("Bay",            6, 114, 90)
local bNoclip     = mk("Xuyên Map",    100, 114, 90)
local bNoRagdoll  = mk("Không Ngã",    194, 114, 90)
local bTp         = mk("Dịch Chuyển",    6, 140, 90)
local bESP        = mk("ESP Kẻ Địch",  100, 140, 90)
local bSkillDodge = mk("🎯 Né Skill: BẬT", 194, 140, 90)
local bSound      = mk("🔊 SFX: BẬT",  194, 166, 90)

slider("⚡ Tốc ngã", 166, 20, 150, Config.FallBoostSpeed, "", function(v)
    Config.FallBoostSpeed = v
    Config.FallBoost = true
    Config.NoRagdoll = true
end)

slider("🎯 Độ nhạy góc né", 196, 50, 95, Config.AimSensitivity, "%", function(v)
    applyAimSensitivity(v)
end)

-- NÚT KÉO THU GỌN / PHÓNG TO + TỰ LƯU SCALE
local resizeBtn = Instance.new("TextButton", f)
resizeBtn.Size = UDim2.new(0, 26, 0, 26); resizeBtn.Position = UDim2.new(1, -22, 1, -22)
resizeBtn.BackgroundColor3 = Color3.fromRGB(45, 35, 70); resizeBtn.Text = "◢"
resizeBtn.TextColor3 = Color3.fromRGB(0, 255, 255); resizeBtn.Font = Enum.Font.GothamBold; resizeBtn.TextSize = 13; resizeBtn.ZIndex = 20
Instance.new("UICorner", resizeBtn).CornerRadius = UDim.new(0, 6)

local resizing = false
local resizeInput = nil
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
        pcall(function()
            if writefile then writefile(SCALE_FILE, string.format("%.3f", uiScale.Scale)) end
        end)
    end
end))

-- ============ XỬ LÝ NÚT BẤM ============
local openBtn = Instance.new("TextButton", g)
openBtn.Size = UDim2.new(0, 44, 0, 44); openBtn.Position = UDim2.new(0, 8, 0, 10)
openBtn.BackgroundColor3 = Color3.fromRGB(20,20,40); openBtn.Text = "VIP"; openBtn.TextColor3 = Color3.fromRGB(0,255,255)
openBtn.Font = Enum.Font.GothamBold; openBtn.TextSize = 11; openBtn.Visible = false; Instance.new("UICorner", openBtn).CornerRadius = UDim.new(1,0)
closeBtn.MouseButton1Click:Connect(function() f.Visible = false; openBtn.Visible = true end)
openBtn.MouseButton1Click:Connect(function() f.Visible = true; openBtn.Visible = false end)

local upBtn = Instance.new("TextButton", g)
upBtn.Size = UDim2.new(0, 50, 0, 50); upBtn.Position = UDim2.new(1, -70, 0.5, 20); upBtn.BackgroundColor3 = Color3.fromRGB(0,180,0)
upBtn.Text = "▲"; upBtn.TextColor3 = Color3.fromRGB(255,255,255); upBtn.Font = Enum.Font.GothamBold; upBtn.TextSize = 24; upBtn.Visible = false; Instance.new("UICorner", upBtn).CornerRadius = UDim.new(1,0)
local dnBtn = Instance.new("TextButton", g)
dnBtn.Size = UDim2.new(0, 50, 0, 50); dnBtn.Position = UDim2.new(1, -70, 0.5, 80); dnBtn.BackgroundColor3 = Color3.fromRGB(180,0,0)
dnBtn.Text = "▼"; dnBtn.TextColor3 = Color3.fromRGB(255,255,255); dnBtn.Font = Enum.Font.GothamBold; dnBtn.TextSize = 24; dnBtn.Visible = false; Instance.new("UICorner", dnBtn).CornerRadius = UDim.new(1,0)
upBtn.MouseButton1Down:Connect(function() upS = 1 end); upBtn.MouseButton1Up:Connect(function() upS = 0 end)
dnBtn.MouseButton1Down:Connect(function() dnS = 1 end); dnBtn.MouseButton1Up:Connect(function() dnS = 0 end)

local function set(b, on, onT, offT) b.Text = on and onT or offT; b.BackgroundColor3 = on and Color3.fromRGB(0,150,60) or Color3.fromRGB(35,35,55) end

set(bAutoRetreat, Config.AutoRetreat, "🛡️ Né: BẬT", "🛡️ Né: TẮT")
set(bSkillDodge, Config.SkillDodge, "🎯 Né Skill: BẬT", "🎯 Né Skill: TẮT")
set(bSound, Config.SoundEnabled, "🔊 SFX: BẬT", "🔇 SFX: TẮT")

bLock.MouseButton1Click:Connect(function()
    Config.Lock = not Config.Lock
    if Config.Lock then
        local t = findT()
        if t and t.Character then
            local rp = t.Character:FindFirstChild("HumanoidRootPart"); local h = t.Character:FindFirstChildOfClass("Humanoid")
            if rp and h then
                if diedConn then diedConn:Disconnect() end
                tgt = {Root = rp, Humanoid = h}
                diedConn = h.Died:Connect(function()
                    Config.Lock = false; set(bLock, false, "Lock On: BAT", "Lock On: TAT"); cam.CameraType = Enum.CameraType.Custom; tgt = nil
                end)
                set(bLock, true, "Lock On: BAT", "Lock On: TAT"); cam.CameraType = Enum.CameraType.Scriptable
            end
        else Config.Lock = false end
    else
        set(bLock, false, "Lock On: BAT", "Lock On: TAT"); if diedConn then diedConn:Disconnect() end
        tgt = nil; cam.CameraType = Enum.CameraType.Custom
    end
end)

bFly.MouseButton1Click:Connect(function()
    Config.Fly = not Config.Fly; local ch = p.Character; local h = ch and ch:FindFirstChildOfClass("Humanoid")
    if Config.Fly then
        set(bFly, true, "Bay: BAT", "Bay: TAT"); if h then h.PlatformStand = true end
        local rp = ch and ch:FindFirstChild("HumanoidRootPart")
        if rp then
            flyBV = Instance.new("BodyVelocity", rp); flyBV.MaxForce = Vector3.new(9e9, 9e9, 9e9)
            flyBG = Instance.new("BodyGyro", rp); flyBG.MaxTorque = Vector3.new(9e9, 9e9, 9e9); flyBG.P = 10000
        end
        upBtn.Visible = true; dnBtn.Visible = true
    else
        set(bFly, false, "Bay: BAT", "Bay: TAT"); if h then h.PlatformStand = false end
        if flyBV then flyBV:Destroy() flyBV = nil end; if flyBG then flyBG:Destroy() flyBG = nil end
        upBtn.Visible = false; dnBtn.Visible = false
    end
end)

bFast.MouseButton1Click:Connect(function() Config.Fast = not Config.Fast; set(bFast, Config.Fast, "Chạy Nhanh: BAT", "Chạy Nhanh: TAT") end)
bNoclip.MouseButton1Click:Connect(function() Config.Noclip = not Config.Noclip; set(bNoclip, Config.Noclip, "Xuyên Map: BAT", "Xuyên Map: TAT") end)
bNoRagdoll.MouseButton1Click:Connect(function() Config.NoRagdoll = not Config.NoRagdoll; set(bNoRagdoll, Config.NoRagdoll, "Không Ngã: BAT", "Không Ngã: TAT") end)
bAutoRetreat.MouseButton1Click:Connect(function() Config.AutoRetreat = not Config.AutoRetreat; set(bAutoRetreat, Config.AutoRetreat, "🛡️ Né: BẬT", "🛡️ Né: TẮT") end)
bSkillDodge.MouseButton1Click:Connect(function() Config.SkillDodge = not Config.SkillDodge; set(bSkillDodge, Config.SkillDodge, "🎯 Né Skill: BẬT", "🎯 Né Skill: TẮT") end)
bSound.MouseButton1Click:Connect(function() Config.SoundEnabled = not Config.SoundEnabled; set(bSound, Config.SoundEnabled, "🔊 SFX: BẬT", "🔇 SFX: TẮT") end)
bESP.MouseButton1Click:Connect(function() Config.ESP = not Config.ESP; set(bESP, Config.ESP, "ESP: BAT", "ESP: TAT"); if not Config.ESP then clearESP() end end)

bTp.MouseButton1Click:Connect(function()
    if os.clock() - lastTp < 0.1 then return end; lastTp = os.clock()
    local rp = p.Character and p.Character:FindFirstChild("HumanoidRootPart"); if not rp then return end
    local res = workspace:Raycast(cam:ViewportPointToRay(cam.ViewportSize.X/2, cam.ViewportSize.Y/2).Origin, cam:ViewportPointToRay(cam.ViewportSize.X/2, cam.ViewportSize.Y/2).Direction * 1000, RaycastParams.new())
    if res then
        local oldPos = rp.Position
        local endPos = res.Position + Vector3.new(0, 3, 0)
        rp.CFrame = CFrame.new(endPos)
        createSpaceTear(oldPos, (endPos - oldPos), endPos, currentDodgeState)
    end
end)
bSave.MouseButton1Click:Connect(function()
    local rp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
    if rp then savedPos = rp.Position; bSave.Text = "Da luu!"; task.wait(1); bSave.Text = "Lưu Điểm" end
end)
bBack.MouseButton1Click:Connect(function()
    local rp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
    if savedPos and rp then
        local oldPos = rp.Position
        local endPos = savedPos + Vector3.new(0, 3, 0)
        rp.CFrame = CFrame.new(endPos)
        createSpaceTear(oldPos, (endPos - oldPos), endPos, currentDodgeState)
    end
end)

track(RunService.RenderStepped:Connect(function()
    if currentDodgeState == "SAFE" then title.Text = "⚡ DODGE: SAFE"; title.TextColor3 = Color3.fromRGB(0, 255, 100)
    elseif currentDodgeState == "AFK_TELE" then title.Text = "⚡ DODGE: AFK TELE!"; title.TextColor3 = Color3.fromRGB(255, 200, 0)
    elseif currentDodgeState == "DANGER" then title.Text = "⚡ DODGE: DMG EVADE"; title.TextColor3 = Color3.fromRGB(255, 50, 50)
    elseif currentDodgeState == "SKILL" then title.Text = "⚡ DODGE: SKILL!"; title.TextColor3 = Color3.fromRGB(255, 80, 220)
    elseif currentDodgeState == "COMBO" then title.Text = "⚡ DODGE: 2ND HIT!"; title.TextColor3 = Color3.fromRGB(255, 120, 40)
    elseif currentDodgeState == "FIGHT" then title.Text = "⚡ DODGE: FIGHT"; title.TextColor3 = Color3.fromRGB(0, 255, 255) end

    local ch = p.Character; if not ch then return end
    local h = ch:FindFirstChildOfClass("Humanoid"); local rp = ch:FindFirstChild("HumanoidRootPart")
    if not h or not rp then return end

    if Config.NoRagdoll then
        if not Config.Fly and h.PlatformStand then h.PlatformStand = false end
        local st = h:GetState()
        if st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.FallingDown or st == Enum.HumanoidStateType.Physics then
            h:ChangeState(Enum.HumanoidStateType.GettingUp)
        end
        if not Config.Fast and h.WalkSpeed < 16 then h.WalkSpeed = 16 end
        for attr in pairs(ch:GetAttributes()) do
            for _, kw in ipairs(stunKeywords) do if string.find(string.lower(attr), kw, 1, true) then ch:SetAttribute(attr, nil) break end end
        end
        for _, child in ipairs(ch:GetChildren()) do
            if child:IsA("ValueBase") or child:IsA("Folder") then
                for _, kw in ipairs(stunKeywords) do if string.find(string.lower(child.Name), kw, 1, true) then child:Destroy() break end end
            end
        end
    end

    if Config.Noclip then for _, pt in pairs(ch:GetDescendants()) do if pt:IsA("BasePart") then pt.CanCollide = false end end end
    if rp.Position.Y < -50 then rp.CFrame = CFrame.new(0, 50, 0); rp.AssemblyLinearVelocity = Vector3.new(0,0,0) end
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
    local ch = p.Character; if not ch then return end
    local h = ch:FindFirstChildOfClass("Humanoid"); local rp = ch:FindFirstChild("HumanoidRootPart")
    if not h or not rp then return end
    if Config.Fly and flyBV and flyBG then
        h.PlatformStand = true
        local hm = Vector3.new(h.MoveDirection.X, 0, h.MoveDirection.Z)
        if hm.Magnitude > 0 then hm = hm.Unit * Config.FlySpeed end
        local u = (upS == 1 or UIS:IsKeyDown(Enum.KeyCode.Space)) and Config.FlySpeed or 0
        local d = (dnS == 1 or UIS:IsKeyDown(Enum.KeyCode.LeftControl)) and Config.FlySpeed or 0
        flyBV.Velocity = hm + Vector3.new(0, u - d, 0)
        if hm.Magnitude > 0 then flyBG.CFrame = CFrame.new(rp.Position, rp.Position + hm) end
    end

    if Config.FallBoost and isRagdolledNow then
        h.WalkSpeed = math.max(Config.FallBoostSpeed, Config.RunSpeed)
        local md = h.MoveDirection
        if md.Magnitude > 0.1 then
            rp.AssemblyLinearVelocity = Vector3.new(md.X * Config.FallBoostSpeed, rp.AssemblyLinearVelocity.Y, md.Z * Config.FallBoostSpeed)
        end
    elseif Config.Fast then
        h.WalkSpeed = Config.RunSpeed
    elseif h.WalkSpeed == Config.RunSpeed or h.WalkSpeed == Config.FallBoostSpeed then
        h.WalkSpeed = 16
    end
end))
