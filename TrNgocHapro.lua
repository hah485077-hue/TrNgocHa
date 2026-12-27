-- VIP CYBER AI EDITION v6.9 (Slider Tốc Ngã Max 150 + Anti-Ragdoll + AI Context)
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
    local old = pg:FindFirstChild("VipMenu")
    if old then old:Destroy() end
end
if pg:FindFirstChild("VipMenu") then pg.VipMenu:Destroy() end

local Config = {
    Lock = false, Fly = false, Fast = false, Noclip = false, ESP = false,
    NoRagdoll = false, FallBoost = true, FallBoostSpeed = 110,
    RunSpeed = 50, FlySpeed = 60, AutoRetreat = true,
    PredictiveRange = 60, SafeDistance = 30, RetreatDistance = 40, SoundEnabled = true
}

local Character, Humanoid, Root
local HealthConn, HeartbeatConn, RenderConn
local lastRetreatTime, lastDamageTime, lastMoveTime, lastTp = 0, 0, 0, 0
local tgt, flyBV, flyBG, savedPos, diedConn = nil, nil, nil, nil, nil
local upS, dnS = 0, 0
local espGuis = {}
local currentAIState = "SAFE"
local isRagdolledNow = false

-- ============ BỘ NÃO AI NÂNG CẤP (CONTEXT + THÓI QUEN + TIẾN HÓA) ============
local MEM_FILE = "TrNgocHa_AI_Brain.json"
local AIBrain = {
    CallName = "Anh yêu",
    Level = 1,
    Exp = 0,
    CustomReplies = {},
    Habits = { Aggressive = 0, Tactical = 0, ChatCount = 0, Kills = 0, Ragdolls = 0 },
    WordFreq = {},
    RecentHistory = {}
}

pcall(function()
    if isfile and isfile(MEM_FILE) then
        local d = HttpService:JSONDecode(readfile(MEM_FILE))
        if type(d) == "table" then
            AIBrain.CallName = "Anh yêu"
            AIBrain.Level = d.Level or 1
            AIBrain.Exp = d.Exp or 0
            AIBrain.CustomReplies = d.CustomReplies or {}
            AIBrain.Habits = d.Habits or AIBrain.Habits
            AIBrain.WordFreq = d.WordFreq or {}
            AIBrain.RecentHistory = d.RecentHistory or {}
        end
    end
end)

local function saveBrain()
    pcall(function()
        if writefile then writefile(MEM_FILE, HttpService:JSONEncode(AIBrain)) end
    end)
end

local aiReplyLabel
local lastAutoTalk = 0
local aiTypeToken = 0
local currentFullText = ""

local function aiSay(text, instant)
    if not aiReplyLabel then return end
    local prefix = string.format("🤖[Lv.%d] ", AIBrain.Level or 1)
    currentFullText = prefix .. text
    aiTypeToken += 1
    local myToken = aiTypeToken
    if instant then
        aiReplyLabel.Text = currentFullText
        return
    end
    task.spawn(function()
        local i, len = 0, #text
        while i < len do
            if aiTypeToken ~= myToken then return end
            local b = string.byte(text, i + 1)
            local step = b >= 240 and 4 or (b >= 224 and 3 or (b >= 192 and 2 or 1))
            i = math.min(len, i + step)
            aiReplyLabel.Text = prefix .. string.sub(text, 1, i)
            task.wait(0.018)
        end
    end)
end

local function gainExp(amount, silent)
    AIBrain.Exp = AIBrain.Exp + amount
    local need = AIBrain.Level * 25
    if AIBrain.Exp >= need then
        AIBrain.Exp = AIBrain.Exp - need
        AIBrain.Level = AIBrain.Level + 1
        saveBrain()
        if not silent then
            aiSay("Yay! Bé lên Lv." .. AIBrain.Level .. " rồi, đọc tình huống chuẩn hơn nữa nha! ♥")
        end
        return true
    end
    saveBrain()
    return false
end

local function getFavoriteWord()
    local bestW, bestC = nil, 1
    for w, c in pairs(AIBrain.WordFreq) do
        if c > bestC then bestW, bestC = w, c end
    end
    return bestW
end

local function learnFromText(raw)
    table.insert(AIBrain.RecentHistory, raw)
    while #AIBrain.RecentHistory > 8 do table.remove(AIBrain.RecentHistory, 1) end
    for w in string.lower(raw):gmatch("[%a\128-\255]+") do
        if #w >= 2 then
            AIBrain.WordFreq[w] = (AIBrain.WordFreq[w] or 0) + 1
        end
    end
end

local function getPlayStyleNote()
    local h = AIBrain.Habits
    if h.Aggressive > h.Tactical + 2 then
        return "Anh yêu đánh hổ báo hết cỡ luôn, chống ngã bật sẵn rồi!"
    elseif h.Tactical > h.Aggressive + 2 then
        return "Anh yêu đánh bắt bài lách combo cực mượt."
    else
        return "Anh yêu công thủ đều tay, né + phản đòn rất ngọt."
    end
end

local function hasAny(str, list)
    for _, kw in ipairs(list) do
        if string.find(str, kw, 1, true) then return true end
    end
    return false
end

local function processAIChat(msg)
    local raw = msg:gsub("^%s*(.-)%s*$", "%1")
    if raw == "" then return end
    AIBrain.Habits.ChatCount = (AIBrain.Habits.ChatCount or 0) + 1
    learnFromText(raw)
    local low = string.lower(raw)

    local k, v = raw:match("^[Dd][ẠạAa][Yy]%s*:%s*(.-)%s*=%s*(.+)$")
    if k and v then
        AIBrain.CustomReplies[string.lower(k)] = v
        if not gainExp(15, false) then
            aiSay("Bé lưu câu '" .. k .. "' vào não rồi nè Anh yêu ♥")
        end
        return
    end

    local delKey = raw:match("^[Qq][Uu][ÊêEe][Nn]%s*:%s*(.+)$")
    if delKey then
        AIBrain.CustomReplies[string.lower(delKey)] = nil
        saveBrain()
        aiSay("Dạ bé xóa '" .. delKey .. "' khỏi bộ nhớ rồi.")
        return
    end

    for key, ans in pairs(AIBrain.CustomReplies) do
        if string.find(low, key, 1, true) then
            gainExp(5, true)
            aiSay(ans)
            return
        end
    end

    if hasAny(low, {"hiểu anh", "thói quen", "học được", "thông minh", "stats", "trạng thái"}) then
        gainExp(8, true)
        local hp = (Humanoid and Humanoid.Health > 0) and math.floor(Humanoid.Health) or 0
        local fav = getFavoriteWord()
        local favTxt = fav and (" từ tủ '" .. fav .. "',") or ""
        aiSay(string.format("HP %d | Ngã %d | Kill %d | Tốc ngã %d |%s %s",
            hp, AIBrain.Habits.Ragdolls or 0, AIBrain.Habits.Kills or 0, Config.FallBoostSpeed, favTxt, getPlayStyleNote()))
        return
    end

    local leveled = gainExp(7, false)
    if leveled then return end

    local lowHp = Humanoid and Humanoid.MaxHealth > 0 and (Humanoid.Health / Humanoid.MaxHealth) < 0.35
    if isRagdolledNow or hasAny(low, {"ngã", "choáng", "stun", "kẹt", "lag"}) then
        aiSay("Đang ép đứng dậy + Tốc ngã " .. Config.FallBoostSpeed .. " cho Anh yêu thoát combo!")
    elseif lowHp and hasAny(low, {"máu", "yếu", "chạy", "nguy"}) then
        aiSay("Máu còn thấp đó Anh yêu, ưu tiên Tự Lùi rồi hồi lại nha!")
    elseif hasAny(low, {"buồn", "mệt", "chán", "nhớ"}) then
        aiSay("Thương Anh yêu quá, bé ôm cái cho bớt mệt nè ♥")
    elseif hasAny(low, {"yêu", "thương", "xinh", "giỏi", "ngoan"}) then
        aiSay("Hihi nghe Anh yêu khen là bé có thêm sức canh lưng liền ♥")
    elseif hasAny(low, {"chào", "hi", "hello", "ơi"}) then
        aiSay("Bé nghe nè Anh yêu! Hôm nay quẩy tung map luôn.")
    elseif hasAny(low, {"đánh", "solo", "chiến", "giết", "vả"}) then
        aiSay("Khóa mục tiêu + Tốc ngã " .. Config.FallBoostSpeed .. " sẵn sàng, lên đi Anh yêu!")
    else
        local replies = {
            "Bé đang bám sát HP, stun và thói quen của Anh yêu đây.",
            getPlayStyleNote(),
            "Muốn bé trả lời câu riêng thì gõ: dạy: từ = câu nha Anh yêu."
        }
        aiSay(replies[math.random(1, #replies)])
    end
end

-- ============ ÂM THANH & HIỆU ỨNG ============
local function playSoundLocal(soundId, volume, pitch)
    if not Config.SoundEnabled then return end
    pcall(function()
        local s = Instance.new("Sound", SoundService)
        s.SoundId = soundId; s.Volume = volume or 1; s.PlaybackSpeed = pitch or 1; s:Play()
        Debris:AddItem(s, 6)
    end)
end

local function createSpaceTear(position, lookVector)
    playSoundLocal("rbxassetid://6042053626", 1, 1.15)
    local cf = CFrame.new(position, position + lookVector) * CFrame.Angles(0, 0, math.rad(90))
    local voidCore = Instance.new("Part", workspace)
    voidCore.Shape = Enum.PartType.Cylinder; voidCore.Size = Vector3.new(0.6, 11, 11)
    voidCore.Anchored = true; voidCore.CanCollide = false; voidCore.Material = Enum.Material.Neon
    voidCore.Color = Color3.fromRGB(2, 0, 5); voidCore.CFrame = cf
    task.delay(0.2, function()
        TweenService:Create(voidCore, TweenInfo.new(0.25), {Size = Vector3.new(0,0,0), Transparency = 1}):Play()
        Debris:AddItem(voidCore, 0.3)
    end)
end

-- ============ AI CHIẾN ĐẤU & CHỐNG NGÃ ============
local stunKeywords = {"stun", "ragdoll", "knock", "down", "freeze", "grab", "bind", "slow", "disable", "hitstun", "nojump", "nowalk"}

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

local function getNearestThreat()
    if not Root or not Root.Parent then return nil, math.huge end
    local nearest, nearestDist = nil, math.huge
    for _, other in ipairs(Players:GetPlayers()) do
        if other ~= p and other.Character then
            local oRoot = other.Character:FindFirstChild("HumanoidRootPart")
            local oHum = other.Character:FindFirstChildOfClass("Humanoid")
            if oRoot and oHum and oHum.Health > 0 then
                local d = (oRoot.Position - Root.Position).Magnitude
                if d < nearestDist then nearest, nearestDist = oRoot, d end
            end
        end
    end
    return nearest, nearestDist
end

local function isUserMovingOrAttacking()
    if not Humanoid or not Humanoid.Parent then return false end
    if Humanoid.MoveDirection.Magnitude > 0.1 then return true end
    if Root and Root.Parent and Vector3.new(Root.AssemblyLinearVelocity.X, 0, Root.AssemblyLinearVelocity.Z).Magnitude > 2 then return true end
    return false
end

local function doRetreat(isContinuous)
    if not Config.AutoRetreat or not Root or not Root.Parent then return end
    if not isContinuous and (isUserMovingOrAttacking() or (os.clock() - lastMoveTime) < 3.0) then return end
    local threat = getNearestThreat()
    if not threat then return end
    local now = os.clock()
    if now - lastRetreatTime < (isContinuous and 0.05 or 0.3) then return end
    lastRetreatTime = now

    local oldPos = Root.Position
    local awayDir = Vector3.new(oldPos.X - threat.Position.X, 0, oldPos.Z - threat.Position.Z)
    awayDir = (awayDir.Magnitude < 0.1 and -Vector3.new(Root.CFrame.LookVector.X, 0, Root.CFrame.LookVector.Z) or awayDir).Unit
    if not isContinuous then createSpaceTear(oldPos, awayDir) end
    local endPos = oldPos + awayDir * (isContinuous and 15 or Config.RetreatDistance)
    if isContinuous then
        Root.CFrame = CFrame.new(endPos, endPos + awayDir)
        Root.AssemblyLinearVelocity = Vector3.new(0,0,0)
    else
        TweenService:Create(Root, TweenInfo.new(0.1, Enum.EasingStyle.Quad), {CFrame = CFrame.new(endPos, endPos + awayDir)}):Play()
    end
end

local function setupCharacter(char)
    Character = char; Humanoid = char:WaitForChild("Humanoid"); Root = char:WaitForChild("HumanoidRootPart")
    if RenderConn then RenderConn:Disconnect() end
    RenderConn = RunService.RenderStepped:Connect(function()
        if Humanoid and Humanoid.Parent and Root and Root.Parent then
            if Humanoid.MoveDirection.Magnitude > 0.1 or Vector3.new(Root.AssemblyLinearVelocity.X, 0, Root.AssemblyLinearVelocity.Z).Magnitude > 2 then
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
            if os.clock() - lastAutoTalk > 8 then
                lastAutoTalk = os.clock()
                if newHealth / math.max(1, Humanoid.MaxHealth) < 0.35 then
                    aiSay("Máu tụt mạnh rồi Anh yêu, lùi gấp đi!")
                else
                    aiSay("Bị đánh trúng rồi, phản đòn lại liền!")
                end
            end
            if Config.AutoRetreat then task.spawn(function() doRetreat(true) end) end
        end
    end)

    if HeartbeatConn then HeartbeatConn:Disconnect() end
    local lastCheck, prevRagdoll = 0, false
    HeartbeatConn = RunService.Heartbeat:Connect(function()
        if not Character or not Humanoid or not Root or not Root.Parent then return end
        local rag = checkIsRagdolled(Character, Humanoid)
        isRagdolledNow = rag
        if rag and not prevRagdoll then
            AIBrain.Habits.Ragdolls = (AIBrain.Habits.Ragdolls or 0) + 1
            saveBrain()
            if os.clock() - lastAutoTalk > 6 then
                lastAutoTalk = os.clock()
                aiSay(Config.FallBoost and ("Bị ngã rồi, vọt tốc " .. Config.FallBoostSpeed .. " thoát combo!") or "Bị ngã kìa Anh yêu!")
            end
        end
        prevRagdoll = rag

        if not Config.AutoRetreat then currentAIState = "SAFE" return end
        local now = os.clock()
        if now - lastDamageTime < 0.4 then currentAIState = "DANGER" return end
        if now - lastCheck < 0.1 then return end
        lastCheck = now
        local threat, dist = getNearestThreat()
        if not threat or dist > Config.PredictiveRange then currentAIState = "SAFE" return end
        if isUserMovingOrAttacking() or (now - lastMoveTime) < 3.0 then currentAIState = "FIGHT" return end
        currentAIState = "WARNING"
        if dist < Config.SafeDistance then doRetreat(false) end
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

-- ============ UI VIP + KHUNG CHAT BÉ AI ============
local g = Instance.new("ScreenGui", pg)
g.Name = "VipMenu"; g.ResetOnSpawn = false

local BASE_W, BASE_H = 290, 272
local f = Instance.new("Frame", g)
f.Size = UDim2.new(0, BASE_W, 0, BASE_H); f.Position = UDim2.new(0, 8, 0, 10)
f.BackgroundColor3 = Color3.fromRGB(12,12,22); f.BorderSizePixel = 0; f.Active = true; f.Draggable = true
Instance.new("UICorner", f).CornerRadius = UDim.new(0,12)

local uiScale = Instance.new("UIScale", f)
uiScale.Scale = 1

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
title.Text = "🤖 AI: (^_^) AN TOÀN"; title.TextColor3 = Color3.fromRGB(0, 255, 100)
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

local activeSlider = nil
track(UIS.InputChanged:Connect(function(inp)
    if activeSlider and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
        activeSlider(inp.Position.X)
    end
end))
track(UIS.InputEnded:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
        activeSlider = nil
        f.Draggable = true
    end
end))

local function slider(label, y, min, max, init, cb)
    local lbl = Instance.new("TextLabel", cont)
    lbl.Size = UDim2.new(1, -12, 0, 13); lbl.Position = UDim2.new(0, 6, 0, y); lbl.BackgroundTransparency = 1
    lbl.Text = label .. ": " .. init; lbl.TextColor3 = Color3.fromRGB(0,255,255); lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 9; lbl.TextXAlignment = Enum.TextXAlignment.Left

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
        lbl.Text = label .. ": " .. v; cb(v)
    end
    local function beginDrag(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            f.Draggable = false
            upd(inp.Position.X)
            activeSlider = upd
        end
    end
    tr.InputBegan:Connect(beginDrag)
    hd2.InputBegan:Connect(beginDrag)
end

local bLock        = mk("Lock On",      6,   4, 90)
local bSave        = mk("Lưu Điểm",   100,   4, 90)
local bAutoRetreat = mk("🛡️ Tự Lùi", 194,   4, 90)
local bFast        = mk("Chạy Nhanh",   6,  30, 90)
local bBack        = mk("Về Điểm",    100,  30, 90)

local lblR = Instance.new("TextLabel", cont)
lblR.Size = UDim2.new(0, 90, 0, 12); lblR.Position = UDim2.new(0, 194, 0, 30); lblR.BackgroundTransparency = 1
lblR.Text = "Phạm vi: 30"; lblR.TextColor3 = Color3.fromRGB(0,255,255); lblR.Font = Enum.Font.GothamBold; lblR.TextSize = 8; lblR.TextXAlignment = Enum.TextXAlignment.Left
local trR = Instance.new("TextButton", cont)
trR.Size = UDim2.new(0, 90, 0, 10); trR.Position = UDim2.new(0, 194, 0, 43); trR.BackgroundColor3 = Color3.fromRGB(30,30,45); trR.Text = ""
Instance.new("UICorner", trR).CornerRadius = UDim.new(0,5)
local fillR = Instance.new("Frame", trR)
fillR.Size = UDim2.new(0.333, 0, 1, 0); fillR.BackgroundColor3 = Color3.fromRGB(0,200,255); Instance.new("UICorner", fillR).CornerRadius = UDim.new(0,5)
trR.InputBegan:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
        f.Draggable = false
        local function upd(x)
            local r = math.clamp((x - trR.AbsolutePosition.X) / math.max(1, trR.AbsoluteSize.X), 0, 1)
            local v = math.floor(15 + r * 45); fillR.Size = UDim2.new(r, 0, 1, 0); lblR.Text = "Phạm vi: " .. v; Config.SafeDistance = v
        end
        upd(inp.Position.X); activeSlider = upd
    end
end)

slider("Tốc độ bay", 56, 20, 300, 60, function(v) Config.FlySpeed = v end)
slider("Tốc độ chạy", 84, 16, 200, 50, function(v) Config.RunSpeed = v end)

local bFly       = mk("Bay",          6, 114, 90)
local bNoclip    = mk("Xuyên Map",  100, 114, 90)
local bNoRagdoll = mk("Không Ngã",  194, 114, 90)
local bTp        = mk("Dịch Chuyển",  6, 140, 90)
local bESP       = mk("ESP Kẻ Địch",100, 140, 90)

-- Thanh kéo tốc độ khi ngã (max 150) ngay dưới cột Không Ngã
slider("⚡ Tốc ngã", 164, 20, 150, Config.FallBoostSpeed, function(v)
    Config.FallBoostSpeed = v
    Config.FallBoost = true
    Config.NoRagdoll = true
end)

-- KHUNG TRÒ CHUYỆN VỚI BÉ AI
local chatBoxFrame = Instance.new("Frame", cont)
chatBoxFrame.Size = UDim2.new(1, -12, 0, 48); chatBoxFrame.Position = UDim2.new(0, 6, 0, 194)
chatBoxFrame.BackgroundColor3 = Color3.fromRGB(22, 18, 38)
Instance.new("UICorner", chatBoxFrame).CornerRadius = UDim.new(0, 8)
local chatStroke = Instance.new("UIStroke", chatBoxFrame); chatStroke.Thickness = 1.2; chatStroke.Color = Color3.fromRGB(255, 100, 200)

aiReplyLabel = Instance.new("TextLabel", chatBoxFrame)
aiReplyLabel.Size = UDim2.new(1, -10, 0, 22); aiReplyLabel.Position = UDim2.new(0, 5, 0, 2); aiReplyLabel.BackgroundTransparency = 1
aiReplyLabel.TextColor3 = Color3.fromRGB(255, 180, 230); aiReplyLabel.Font = Enum.Font.GothamBold; aiReplyLabel.TextSize = 9
aiReplyLabel.TextWrapped = true; aiReplyLabel.TextXAlignment = Enum.TextXAlignment.Left
aiSay("Bé ở đây với Anh yêu nè! Chạm chữ để xem nhanh.", true)
track(aiReplyLabel.InputBegan:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
        aiTypeToken += 1
        aiReplyLabel.Text = currentFullText
    end
end))

local chatInput = Instance.new("TextBox", chatBoxFrame)
chatInput.Size = UDim2.new(1, -54, 0, 20); chatInput.Position = UDim2.new(0, 5, 0, 25)
chatInput.BackgroundColor3 = Color3.fromRGB(35, 30, 55); chatInput.PlaceholderText = "Tâm sự với bé (dạy: từ = câu)..."
chatInput.Text = ""; chatInput.TextColor3 = Color3.fromRGB(255, 255, 255); chatInput.Font = Enum.Font.Gotham; chatInput.TextSize = 9
chatInput.ClearTextOnFocus = false; Instance.new("UICorner", chatInput).CornerRadius = UDim.new(0, 5)

local sendBtn = Instance.new("TextButton", chatBoxFrame)
sendBtn.Size = UDim2.new(0, 42, 0, 20); sendBtn.Position = UDim2.new(1, -46, 0, 25)
sendBtn.BackgroundColor3 = Color3.fromRGB(220, 60, 150); sendBtn.Text = "Gửi ♥"; sendBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
sendBtn.Font = Enum.Font.GothamBold; sendBtn.TextSize = 9; Instance.new("UICorner", sendBtn).CornerRadius = UDim.new(0, 5)

local function submitChat()
    local txt = chatInput.Text
    chatInput.Text = ""
    processAIChat(txt)
end
sendBtn.MouseButton1Click:Connect(submitChat)
chatInput.FocusLost:Connect(function(enter) if enter then submitChat() end end)

-- NÚT KÉO THU GỌN / PHÓNG TO
local resizeBtn = Instance.new("TextButton", f)
resizeBtn.Size = UDim2.new(0, 26, 0, 26); resizeBtn.Position = UDim2.new(1, -22, 1, -22)
resizeBtn.BackgroundColor3 = Color3.fromRGB(45, 35, 70); resizeBtn.Text = "◢"
resizeBtn.TextColor3 = Color3.fromRGB(0, 255, 255); resizeBtn.Font = Enum.Font.GothamBold; resizeBtn.TextSize = 13; resizeBtn.ZIndex = 20
Instance.new("UICorner", resizeBtn).CornerRadius = UDim.new(0, 6)

local resizing = false
local startPos, startScale = Vector2.zero, 1
track(resizeBtn.InputBegan:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
        resizing = true; f.Draggable = false; startPos = inp.Position; startScale = uiScale.Scale
    end
end))
track(UIS.InputChanged:Connect(function(inp)
    if resizing and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
        local delta = inp.Position - startPos
        uiScale.Scale = math.clamp(startScale + (delta.X + delta.Y) / 320, 0.55, 1.35)
    end
end))
track(UIS.InputEnded:Connect(function(inp)
    if resizing and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
        resizing = false; f.Draggable = true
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

bLock.MouseButton1Click:Connect(function()
    Config.Lock = not Config.Lock
    if Config.Lock then
        AIBrain.Habits.Aggressive = (AIBrain.Habits.Aggressive or 0) + 1
        local t = findT()
        if t and t.Character then
            local rp = t.Character:FindFirstChild("HumanoidRootPart"); local h = t.Character:FindFirstChildOfClass("Humanoid")
            if rp and h then
                if diedConn then diedConn:Disconnect() end
                tgt = {Root = rp, Humanoid = h}
                diedConn = h.Died:Connect(function()
                    Config.Lock = false; set(bLock, false, "Lock On: BAT", "Lock On: TAT"); cam.CameraType = Enum.CameraType.Custom; tgt = nil
                    AIBrain.Habits.Kills = (AIBrain.Habits.Kills or 0) + 1
                    if not gainExp(12, false) then aiSay("Hạ gục đẹp lắm Anh yêu ♥") end
                end)
                set(bLock, true, "Lock On: BAT", "Lock On: TAT"); cam.CameraType = Enum.CameraType.Scriptable; saveBrain()
                aiSay("Đã khóa " .. t.Name .. "!")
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
        AIBrain.Habits.Tactical = (AIBrain.Habits.Tactical or 0) + 1; saveBrain()
        set(bFly, true, "Bay: BAT", "Bay: TAT"); if h then h.PlatformStand = true end
        local rp = ch and ch:FindFirstChild("HumanoidRootPart")
        if rp then
            flyBV = Instance.new("BodyVelocity", rp); flyBV.MaxForce = Vector3.new(9e9, 9e9, 9e9)
            flyBG = Instance.new("BodyGyro", rp); flyBG.MaxTorque = Vector3.new(9e9, 9e9, 9e9); flyBG.P = 10000
        end
        upBtn.Visible = true; dnBtn.Visible = true; aiSay("Bay lên thôi Anh yêu!")
    else
        set(bFly, false, "Bay: BAT", "Bay: TAT"); if h then h.PlatformStand = false end
        if flyBV then flyBV:Destroy() flyBV = nil end; if flyBG then flyBG:Destroy() flyBG = nil end
        upBtn.Visible = false; dnBtn.Visible = false
    end
end)

bFast.MouseButton1Click:Connect(function() Config.Fast = not Config.Fast; set(bFast, Config.Fast, "Chạy Nhanh: BAT", "Chạy Nhanh: TAT") end)
bNoclip.MouseButton1Click:Connect(function() Config.Noclip = not Config.Noclip; set(bNoclip, Config.Noclip, "Xuyên Map: BAT", "Xuyên Map: TAT") end)
bNoRagdoll.MouseButton1Click:Connect(function()
    Config.NoRagdoll = not Config.NoRagdoll; set(bNoRagdoll, Config.NoRagdoll, "Không Ngã: BAT", "Không Ngã: TAT")
    if Config.NoRagdoll then
        AIBrain.Habits.Aggressive = (AIBrain.Habits.Aggressive or 0) + 1; saveBrain()
        aiSay("Chống ngã bật rồi, ép đứng dậy liên tục!")
    end
end)
bAutoRetreat.MouseButton1Click:Connect(function()
    Config.AutoRetreat = not Config.AutoRetreat; set(bAutoRetreat, Config.AutoRetreat, "🛡️ BẬT", "🛡️ TẮT")
    if Config.AutoRetreat then AIBrain.Habits.Tactical = (AIBrain.Habits.Tactical or 0) + 1; saveBrain() end
end)
bESP.MouseButton1Click:Connect(function() Config.ESP = not Config.ESP; set(bESP, Config.ESP, "ESP: BAT", "ESP: TAT"); if not Config.ESP then clearESP() end end)

bTp.MouseButton1Click:Connect(function()
    if os.clock() - lastTp < 0.1 then return end; lastTp = os.clock()
    local rp = p.Character and p.Character:FindFirstChild("HumanoidRootPart"); if not rp then return end
    local res = workspace:Raycast(cam:ViewportPointToRay(cam.ViewportSize.X/2, cam.ViewportSize.Y/2).Origin, cam:ViewportPointToRay(cam.ViewportSize.X/2, cam.ViewportSize.Y/2).Direction * 1000, RaycastParams.new())
    if res then rp.CFrame = CFrame.new(res.Position + Vector3.new(0, 3, 0)) end
end)
bSave.MouseButton1Click:Connect(function()
    local rp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
    if rp then savedPos = rp.Position; bSave.Text = "Da luu!"; task.wait(1); bSave.Text = "Lưu Điểm" end
end)
bBack.MouseButton1Click:Connect(function()
    local rp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
    if savedPos and rp then rp.CFrame = CFrame.new(savedPos + Vector3.new(0, 3, 0)) end
end)

track(RunService.RenderStepped:Connect(function()
    if currentAIState == "SAFE" then title.Text = "🤖 AI: (^_^) AN TOÀN"; title.TextColor3 = Color3.fromRGB(0, 255, 100)
    elseif currentAIState == "WARNING" then title.Text = "🤖 AI: (O_O) NGUY HIỂM"; title.TextColor3 = Color3.fromRGB(255, 200, 0)
    elseif currentAIState == "DANGER" then title.Text = "🤖 AI: (>_<) NÉ ĐÂY!"; title.TextColor3 = Color3.fromRGB(255, 50, 50)
    elseif currentAIState == "FIGHT" then title.Text = "🤖 AI: (ง'̀-'́)ง CHIẾN"; title.TextColor3 = Color3.fromRGB(0, 255, 255) end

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
