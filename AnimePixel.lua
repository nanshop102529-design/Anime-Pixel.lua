--[[ ============================================================
     2K | ANIME PIXEL LEGENDS — BILINGUAL HUB v2 (TH / EN)
     FIX: เกมผูกปุ่มด้วย Activated (ไม่ใช่ MouseButton1Click)
          + เกมบล็อก InvokeServer จากภายนอก -> ใช้ UI-driver แทน
     ============================================================ ]]
if getgenv().TwoK then pcall(getgenv().TwoK.Stop) end

local Players = game:GetService("Players")
local RS      = game:GetService("ReplicatedStorage")
local TS      = game:GetService("TeleportService")
local VU      = game:GetService("VirtualUser")
local Http    = game:GetService("HttpService")
local LP      = Players.LocalPlayer

local Hub = {
    Running = true,
    Flags = { Diff = "Normal", StageDelay = 3, ModeDelay = 5, SummonAmt = "1", Ch = 1, St = 1 },
    Conns = {}, Gems = 0, RepeatSet = false,
}
getgenv().TwoK = Hub

--==================== CORE HELPERS ====================
local function guiRoot() return LP:FindFirstChild("PlayerGui") end
local function hud()
    local pg = guiRoot()
    local rb = pg and pg:FindFirstChild("RollBrawl")
    return rb and rb:FindFirstChild("HUD")
end
local function hudBtn(n) local h = hud(); return h and h:FindFirstChild(n) end

-- ★ ตัวกดปุ่มที่ถูกต้อง: ยิง Activated ก่อน (เกมใช้ Activated)
local function fireBtn(b)
    if not b then return false end
    local fired = false
    for _, sig in ipairs({ "Activated", "MouseButton1Click" }) do
        local s = b[sig]
        if s then
            if getconnections then
                local ok, cs = pcall(getconnections, s)
                if ok and type(cs) == "table" then
                    for _, c in ipairs(cs) do
                        pcall(function()
                            if c.Enabled ~= false then c:Fire(); fired = true end
                        end)
                    end
                end
            end
            if not fired and firesignal then
                if pcall(firesignal, s) then fired = true end
            end
        end
        if fired then break end
    end
    return fired
end

local function isVisible(o)
    if not o then return false end
    local p, root = o, guiRoot()
    while p and p ~= root do
        if p:IsA("GuiObject") then
            local ok, v = pcall(function() return p.Visible end)
            if ok and v == false then return false end
        end
        p = p.Parent
    end
    return true
end

local function btnText(d)
    local t = d.Name
    if d:IsA("TextButton") then t = t .. " " .. d.Text end
    local l = d:FindFirstChild("Label")
    if l and l:IsA("TextLabel") then t = t .. " " .. l.Text end
    return string.lower(t)
end

local function clickByText(root, patterns, needVisible, maxClicks)
    root = root or guiRoot()
    if not root then return 0 end
    maxClicks = maxClicks or 1
    local n = 0
    for _, d in ipairs(root:GetDescendants()) do
        if n >= maxClicks then break end
        if d:IsA("GuiButton") and d.Name ~= "Close" and d.Name ~= "NavBack" then
            local t = btnText(d)
            for _, pat in ipairs(patterns) do
                if string.find(t, string.lower(pat), 1, true) then
                    if (not needVisible) or isVisible(d) then
                        if fireBtn(d) then n = n + 1 end
                    end
                    break
                end
            end
        end
    end
    return n
end

local function findMenuBtn(name)
    local h = hud()
    if not h then return nil end
    local roots = {}
    local menu = h:FindFirstChild("Menu")
    if menu then table.insert(roots, menu) end
    table.insert(roots, h)
    local low = string.lower(name)
    for _, r in ipairs(roots) do
        for _, d in ipairs(r:GetDescendants()) do
            if d:IsA("GuiButton") and d.Name ~= name then
                if string.find(btnText(d), low, 1, true) then return d end
            end
        end
    end
    return nil
end

local function openWindow(name)
    local h = hud()
    if not h then return nil end
    local w = h:FindFirstChild(name)
    if w and isVisible(w) then return w end
    local mb = findMenuBtn(name)
    if mb then fireBtn(mb); task.wait(0.35) end
    w = h:FindFirstChild(name)
    if w and not isVisible(w) then
        pcall(function() w.Visible = true end)
        task.wait(0.15)
    end
    return w
end

local function inBattle()
    local h = hud()
    if not h then return false end
    for _, n in ipairs({ "LeaveStory", "LeaveRaid", "DungeonLeave", "GiveUpElem", "GiveUpRush", "BattleAuto" }) do
        local b = h:FindFirstChild(n)
        if b and isVisible(b) then return true end
    end
    return false
end

--==================== SAVE DATA (getgc) ====================
local function getSave()
    if not getgc then return nil end
    local ok, gc = pcall(getgc, true)
    if not ok or type(gc) ~= "table" then return nil end
    for _, v in ipairs(gc) do
        if type(v) == "table" and type(rawget(v, "gems")) == "number" and rawget(v, "story") ~= nil then
            return v
        end
    end
    return nil
end

local function bestStage()
    local d = getSave()
    if not d or type(d.story) ~= "table" then return Hub.Flags.Ch, Hub.Flags.St end
    local best = 0
    for i, v in ipairs(d.story) do
        if type(v) == "number" and v > 0 and i > best then best = i end
    end
    if best > 0 then
        return math.floor((best - 1) / 5) + 1, ((best - 1) % 5) + 1
    end
    return Hub.Flags.Ch, Hub.Flags.St
end

--==================== STORY NAVIGATION ====================
local function storyPanel()
    local s = hudBtn("Story")
    return s and s:FindFirstChild("panel")
end

local function openStory()
    local s = hudBtn("Story")
    if not s then return nil end
    local p = s:FindFirstChild("panel")
    if p and not isVisible(p) then
        local mb = findMenuBtn("Story")
        if mb then fireBtn(mb) else fireBtn(s) end
        task.wait(0.35)
    end
    if p and not isVisible(p) then pcall(function() s.Visible = true end); task.wait(0.15) end
    return p
end

local function setDifficulty(panel, name)
    if not panel then return false end
    local ribbon = panel:FindFirstChild("ribbon")
    local lbl = ribbon and ribbon:FindFirstChild("Label")
    if lbl and string.find(string.upper(lbl.Text), string.upper(name), 1, true) then return true end
    if ribbon and ribbon:IsA("GuiButton") then fireBtn(ribbon); task.wait(0.3) end
    local target
    for _, d in ipairs(guiRoot():GetDescendants()) do
        if d:IsA("GuiButton") and isVisible(d) then
            if string.find(btnText(d), string.lower(name), 1, true) then target = d break end
        end
    end
    if target then fireBtn(target); task.wait(0.3) end
    if lbl then return string.find(string.upper(lbl.Text), string.upper(name), 1, true) ~= nil end
    return false
end

local function selectChapter(panel, ch)
    local sc = panel and panel:FindFirstChild("Chapters")
    if not sc then return false end
    for _, c in ipairs(sc:GetChildren()) do
        if c:IsA("GuiButton") then
            local lbl = c:FindFirstChild("Label")
            if lbl and lbl:IsA("TextLabel") then
                local n = tonumber(string.match(lbl.Text, "(%d+)"))
                if n == ch then fireBtn(c); task.wait(0.3); return true end
            end
        end
    end
    return false
end

local function selectStage(panel, ch, st)
    local want = tostring(ch) .. "-" .. tostring(st)
    for _, c in ipairs(panel:GetChildren()) do
        if c:IsA("GuiButton") and c.Name == "card" then
            local lbl = c:FindFirstChild("Label")
            if lbl and lbl:IsA("TextLabel") and lbl.Text == want then
                fireBtn(c); task.wait(0.3); return true
            end
        end
    end
    return false
end

local function clickStageRun(panel)
    for _, c in ipairs(panel:GetChildren()) do
        if c.Name == "well" then
            local r = c:FindFirstChild("StageRun")
            if r then fireBtn(r); return true end
        end
    end
    return false
end

local function handleResult()
    local h = hud()
    if not h then return false end
    local sr = h:FindFirstChild("StoryResult")
    if sr and isVisible(sr) then
        clickByText(sr, { "claim", "next", "continue", "collect", "ok", "again" }, true, 2)
        return true
    end
    return false
end

--==================== OTHER MODES ====================
local MODE_BTN = {
    Dungeon = "Dungeon", Infinite = "PauseInfinite", Raid = "Raid",
    BossRush = "BossRush", ElemRush = "ElemRush", WorldBoss = "WorldBossTimer", Dummy = "PvpDummy",
}

local function startMode(key)
    local h = hud()
    if not h then return end
    if key == "Infinite" then
        local paused = h:FindFirstChild("InfinitePaused")
        if paused and isVisible(paused) then
            local pb = h:FindFirstChild("PauseInfinite")
            if pb then fireBtn(pb) end
        end
        return
    end
    local btnName = MODE_BTN[key]
    if not btnName then return end
    local w = openWindow(btnName)
    task.wait(0.3)
    if key == "Dungeon" then
        clickByText(w or guiRoot(), { "solo" }, true, 1)
        task.wait(0.3)
    end
    local pats = { "start", "fight", "play", "enter", "begin", "battle", "ready", "challenge" }
    if clickByText(w or guiRoot(), pats, true, 1) == 0 then
        clickByText(guiRoot(), pats, true, 1)
    end
end

--==================== REWARDS / SUMMON / HERO ====================
local function claimAll()
    for _, wname in ipairs({ "Daily", "Quests", "Codes" }) do
        local w = openWindow(wname)
        task.wait(0.25)
        clickByText(w or guiRoot(), { "claim", "collect", "receive", "redeem" }, true, 3)
        task.wait(0.2)
        local cl = w and w:FindFirstChild("Close")
        if cl then fireBtn(cl); task.wait(0.15) end
    end
end

local function doSummon()
    local w = openWindow("Summon")
    task.wait(0.3)
    local pats = (Hub.Flags.SummonAmt == "50") and { "x50", "50", "x10", "multi" } or { "x1", "roll", "summon" }
    if clickByText(w or guiRoot(), pats, true, 1) == 0 then
        local r = hudBtn("Roll")
        if r then fireBtn(r) end
    end
end

local function doTeam()
    local w = openWindow("Team")
    task.wait(0.3)
    clickByText(w or guiRoot(), { "best", "auto", "equip" }, true, 1)
end

local function doUpgrade()
    local w = openWindow("Team")
    task.wait(0.3)
    clickByText(w or guiRoot(), { "upgrade", "level up", "max", "level" }, true, 1)
end

--==================== CONFIG ====================
local CFG = "2K_APL_config.json"
local function saveConfig()
    if not writefile then return end
    local ok, enc = pcall(function() return Http:JSONEncode(Hub.Flags) end)
    if ok then pcall(writefile, CFG, enc) end
end
local function loadConfig()
    if not (isfile and readfile) then return end
    local ok, exists = pcall(isfile, CFG)
    if not ok or not exists then return end
    local ok2, data = pcall(function() return Http:JSONDecode(readfile(CFG)) end)
    if ok2 and type(data) == "table" then
        for k, v in pairs(data) do Hub.Flags[k] = v end
    end
end
local function rejoin()
    pcall(function() TS:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP) end)
end

--==================== UI ====================
local UI = loadstring(game:HttpGet("https://ai.zeinstore.xyz/prism.luau"))()
Hub.UI = UI
UI:SetTitle("2K | Anime Pixel Legends")

function Hub.Stop()
    Hub.Running = false
    for _, c in ipairs(Hub.Conns) do pcall(function() c:Disconnect() end) end
    pcall(function() UI:Destroy() end)
end

-- ---------- 1. STAGE ----------
local T1 = UI:Tab("STAGE / ด่าน")
local S1 = T1:Section("AUTO STAGE / เล่นด่านอัตโนมัติ")
S1:Toggle({ Name = "Auto Play All Waves / เล่นทุกเวฟ", Desc = "เริ่มด่าน + เปิด AUTO: REPEAT ของเกม", Default = false,
    Callback = function(v) Hub.Flags.AutoStage = v; Hub.RepeatSet = false end })
S1:Dropdown({ Name = "Chapter / บท (1-13)", Options = { "1","2","3","4","5","6","7","8","9","10","11","12","13" }, Default = "1",
    Callback = function(v) Hub.Flags.Ch = tonumber(v) or 1 end })
S1:Dropdown({ Name = "Stage / ด่าน (1-5)", Options = { "1","2","3","4","5" }, Default = "1",
    Callback = function(v) Hub.Flags.St = tonumber(v) or 1 end })
S1:Dropdown({ Name = "Difficulty / ความยาก", Options = { "Normal","Hard","Nightmare","Abyss" }, Default = "Normal",
    Callback = function(v) Hub.Flags.Diff = v end })
S1:Toggle({ Name = "Auto Next Stage / ไปด่านถัดไป", Default = false,
    Callback = function(v) Hub.Flags.AutoNext = v end })
S1:Toggle({ Name = "Auto Play All Stages / เล่นทุกด่าน", Default = false,
    Callback = function(v) Hub.Flags.AutoNext = v; Hub.Flags.AutoStage = v; Hub.RepeatSet = false end })
S1:Slider({ Name = "Stage Delay (s) / หน่วงเวลา", Min = 1, Max = 20, Step = 1, Default = 3,
    Callback = function(v) Hub.Flags.StageDelay = v end })
S1:Toggle({ Name = "Auto Farm Best Stage / ฟาร์มด่านสูงสุด", Default = false,
    Callback = function(v) Hub.Flags.BestStage = v; if v then Hub.Flags.AutoStage = true end end })
S1:Button({ Name = "Start Now / เริ่มด่านเลย", Callback = function()
    local p = openStory()
    if p then
        if Hub.Flags.Diff then setDifficulty(p, Hub.Flags.Diff) end
        selectChapter(p, Hub.Flags.Ch)
        selectStage(p, Hub.Flags.Ch, Hub.Flags.St)
        clickStageRun(p)
    end
end })

-- ---------- 2. OTHER MODES ----------
local T2 = UI:Tab("MODES / โหมดอื่น")
local S2 = T2:Section("AUTO MODES / เล่นโหมดอัตโนมัติ")
local function modeToggle(label, key)
    S2:Toggle({ Name = label, Default = false, Callback = function(v)
        if v then Hub.Flags.Mode = key elseif Hub.Flags.Mode == key then Hub.Flags.Mode = nil end
    end })
end
modeToggle("Auto Play Dungeon (Solo) / ดันเจี้ยนเดี่ยว", "Dungeon")
modeToggle("Auto Play Infinite / อินฟินิตี้", "Infinite")
modeToggle("Auto Play Raids / เรด", "Raid")
modeToggle("Auto Play Boss Rush / บอสรัช", "BossRush")
modeToggle("Auto Play Elemental Rush / เอเลเมนทัลรัช", "ElemRush")
modeToggle("Auto Play World Boss / เวิลด์บอส", "WorldBoss")
modeToggle("Auto Play DPS Dummy / ตุ๊กตา DPS", "Dummy")
S2:Slider({ Name = "Mode Delay (s) / หน่วงโหมด", Min = 1, Max = 30, Step = 1, Default = 5,
    Callback = function(v) Hub.Flags.ModeDelay = v end })
S2:Toggle({ Name = "Auto Farm Boss / ฟาร์มบอส", Default = false, Callback = function(v)
    Hub.Flags.BossFarm = v
    if v then Hub.Flags.St = 5; Hub.Flags.AutoStage = true; Hub.RepeatSet = false end
end })
S2:Toggle({ Name = "Auto Retry Battle / เล่นซ้ำเมื่อจบ", Default = false,
    Callback = function(v) Hub.Flags.AutoRetry = v end })
S2:Toggle({ Name = "Auto Exit After Victory / ออกหลังชนะ", Default = false,
    Callback = function(v) Hub.Flags.AutoExit = v end })

-- ---------- 3. AUTO FARM ----------
local T3 = UI:Tab("FARM / ฟาร์ม")
local S3 = T3:Section("AUTO FARM / เก็บของ")
S3:Toggle({ Name = "Auto Farm Gems / ฟาร์มเพชร", Default = false, Callback = function(v)
    Hub.Flags.AutoStage = v; Hub.Flags.ClaimAll = v; Hub.RepeatSet = false
end })
S3:Toggle({ Name = "Auto Collect Items / เก็บไอเทม", Default = false,
    Callback = function(v) Hub.Flags.Collect = v end })
S3:Toggle({ Name = "Auto Farm Best Stage / ฟาร์มด่านสูงสุด", Default = false,
    Callback = function(v) Hub.Flags.BestStage = v; if v then Hub.Flags.AutoStage = true end end })
S3:Button({ Name = "Show Gems Earned / ดูเพชรที่ได้", Callback = function()
    local d = getSave()
    if d and type(d.gems) == "number" then
        Hub.Gems = d.gems
        UI:Notify({ Title = "GEMS / เพชร", Text = "Total: " .. tostring(d.gems), Duration = 5 })
    else
        UI:Notify({ Title = "GEMS / เพชร", Text = "รอ sync ข้อมูล", Duration = 4 })
    end
end })

-- ---------- 5. HERO ----------
local T4 = UI:Tab("HERO / ฮีโร่")
local S4 = T4:Section("HERO MANAGEMENT / จัดการฮีโร่")
S4:Toggle({ Name = "Auto Equip Best Team / ใส่ทีมที่ดีที่สุด", Default = false,
    Callback = function(v) Hub.Flags.AutoTeam = v end })
S4:Toggle({ Name = "Auto Upgrade Heroes / อัปเกรดฮีโร่", Default = false,
    Callback = function(v) Hub.Flags.AutoUpgrade = v end })

-- ---------- 6. SUMMON ----------
local T5 = UI:Tab("SUMMON / สุ่ม")
local S5 = T5:Section("SUMMON SYSTEM / ระบบสุ่ม")
S5:Toggle({ Name = "Auto Summon Heroes / สุ่มฮีโร่อัตโนมัติ", Default = false,
    Callback = function(v) Hub.Flags.AutoSummon = v end })
S5:Dropdown({ Name = "Summon Amount / จำนวน", Options = { "1", "50" }, Default = "1",
    Callback = function(v) Hub.Flags.SummonAmt = v end })

-- ---------- 7. REWARDS ----------
local T6 = UI:Tab("REWARDS / รางวัล")
local S6 = T6:Section("REWARDS SYSTEM / เก็บรางวัล")
S6:Toggle({ Name = "Auto Claim All Rewards / เก็บรางวัลทั้งหมด", Default = false,
    Callback = function(v) Hub.Flags.ClaimAll = v end })
S6:Toggle({ Name = "Auto Claim Daily Rewards / เก็บรายวัน", Default = false,
    Callback = function(v) Hub.Flags.ClaimDaily = v end })
S6:Toggle({ Name = "Auto Claim All Missions / เก็บภารกิจ", Default = false,
    Callback = function(v) Hub.Flags.ClaimQuest = v end })
S6:Toggle({ Name = "Auto Claim Event Rewards / เก็บรางวัลอีเวนต์", Default = false,
    Callback = function(v) Hub.Flags.ClaimEvent = v end })

-- ---------- 8. CONFIG ----------
local T7 = UI:Tab("CONFIG / ตั้งค่า")
local S7 = T7:Section("CONFIGURATION / บันทึกค่า")
S7:Button({ Name = "Save Config / บันทึก", Callback = function()
    saveConfig(); UI:Notify({ Title = "CONFIG", Text = "Saved / บันทึกแล้ว", Duration = 3 }) end })
S7:Button({ Name = "Load Config / โหลด", Callback = function()
    loadConfig(); UI:Notify({ Title = "CONFIG", Text = "Loaded / โหลดแล้ว", Duration = 3 }) end })
S7:Toggle({ Name = "Auto Save Config / เซฟอัตโนมัติ", Default = true, Callback = function(v) Hub.Flags.AutoSave = v end })
S7:Toggle({ Name = "Auto Load Config on Start / โหลดตอนเริ่ม", Default = true, Callback = function(v) Hub.Flags.AutoLoad = v end })
S7:Toggle({ Name = "Auto Rejoin Server / รีจอยอัตโนมัติ", Default = false, Callback = function(v) Hub.Flags.AutoRejoin = v end })
S7:Button({ Name = "Rejoin Now / รีจอยเลย", Callback = function() rejoin() end })
S7:Button({ Name = "Diagnostics / ตรวจระบบ", Callback = function()
    local h = hud()
    local lines = {}
    table.insert(lines, "HUD: " .. tostring(h ~= nil))
    local sp = storyPanel()
    table.insert(lines, "Story panel: " .. tostring(sp ~= nil) .. " vis=" .. tostring(sp and isVisible(sp)))
    local st = h and h:FindFirstChild("Story")
    if st then
        local ok, cs = pcall(getconnections, st.Activated)
        table.insert(lines, "Story.Activated conns: " .. tostring(ok and type(cs) == "table" and #cs or "?"))
    end
    local d = getSave()
    table.insert(lines, "Save: " .. tostring(d ~= nil) .. " gems=" .. tostring(d and d.gems))
    local bc, bs = bestStage()
    table.insert(lines, "Best stage: " .. bc .. "-" .. bs)
    UI:Notify({ Title = "DIAG", Text = table.concat(lines, "\n"), Duration = 8 })
end })

--==================== LOOPS ====================
-- 1) STAGE LOOP
task.spawn(function()
    while Hub.Running do
        pcall(function()
            if Hub.Flags.AutoStage then
                local h = hud()
                if h then
                    if handleResult() then return end
                    if Hub.Flags.AutoExit then
                        local lv = h:FindFirstChild("LeaveStory")
                        if lv and isVisible(lv) then fireBtn(lv) end
                    end
                    if not inBattle() then
                        local ch, st = Hub.Flags.Ch, Hub.Flags.St
                        if Hub.Flags.BestStage then ch, st = bestStage() end
                        local p = openStory()
                        if p then
                            if Hub.Flags.Diff then setDifficulty(p, Hub.Flags.Diff) end
                            selectChapter(p, ch)
                            selectStage(p, ch, st)
                            clickStageRun(p)
                            if not Hub.RepeatSet then
                         
