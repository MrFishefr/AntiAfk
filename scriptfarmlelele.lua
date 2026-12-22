--[[
    Chasi's Macro

    GitHub loader:
      1. Replace SCRIPT_URL below with your raw GitHub URL:
         https://raw.githubusercontent.com/<user>/<repo>/main/AA_Hub.lua
      2. Upload THIS file to that repo (public).
      3. Run it once in the executor:
         loadstring(game:HttpGet("https://raw.githubusercontent.com/<user>/<repo>/main/AA_Hub.lua"))()

    After that the script re-queues itself on every teleport (queue_on_teleport),
    so no autoexec folder / loader file on the device is needed.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")

if getgenv().AA_Hub_Running_Job == game.JobId and game.JobId ~= "" then
    warn("[AA-DEBUG] Already injected in this server, skipping duplicate.")
    return
end
getgenv().AA_Hub_Running_Job = game.JobId
-- предыдущий queue_on_teleport уже сработал (мы в новом job) — разрешаем поставить его заново
getgenv().AA_Hub_TeleportQueued = false

getgenv().AA_Hub_Session = (getgenv().AA_Hub_Session or 0) + 1
local CURRENT_SESSION = getgenv().AA_Hub_Session

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local Endpoints = ReplicatedStorage:WaitForChild("endpoints"):WaitForChild("client_to_server")
local ServerEvents = ReplicatedStorage:WaitForChild("endpoints"):WaitForChild("server_to_client")
local DEBUG = true
local function dbg(msg) if DEBUG then print("[AA-DEBUG] " .. tostring(msg)) end end


-- ==========================================
-- 0. ЗАГРУЗКА WINDUI (FOOTAGESUS) + LUCIDE ICONS
-- ==========================================
local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()
dbg("WindUI loaded")


local function notify(title, msg, iconName, duration)
    pcall(function()
        WindUI:Notify({
            Title = tostring(title),
            Content = tostring(msg),
            Icon = iconName or "sparkles",
            Duration = duration or 4
        })
    end)
end

-- ==========================================
-- 1. ГЛОБАЛЬНЫЙ АНТИСПАМ-ШЛЮЗ
-- ==========================================
dbg("section 1: anti-spam")
local lastGlobalInvoke = 0
local invokeLock = false

local function safeInvoke(remoteName, ...)
    local rem = Endpoints:FindFirstChild(remoteName)
    if not rem then return false, nil end

    while invokeLock and CURRENT_SESSION == getgenv().AA_Hub_Session do
        task.wait(0.1)
    end
    if CURRENT_SESSION ~= getgenv().AA_Hub_Session then return false, nil end

    invokeLock = true
    local elapsed = tick() - lastGlobalInvoke
    if elapsed < 2.2 then
        task.wait(2.2 - elapsed)
    end
    lastGlobalInvoke = tick()
    local args = {...}
    local ok, res = pcall(function()
        return rem:InvokeServer(unpack(args))
    end)
    invokeLock = false
    return ok, res
end

-- ==========================================
-- 2. КОНФИГ, АВТОСЕЙВ И УТИЛИТЫ
-- ==========================================
local MACRO_FOLDER = "CustomMacroHub"
local CONFIG_FILE = "CustomMacroHub_Config.json"

if makefolder and isfolder and not isfolder(MACRO_FOLDER) then
    makefolder(MACRO_FOLDER)
end

local Config = {
    AutoGoldShop = false,
    AutoClaimAll = false,
    AutoSummon = false,
    SummonMode = "10x",
    SelectedBanners = {Legacy = true},
    AutoJoin = false,
    JoinMode = "Story",
    JoinMapId = "namek",
    JoinMapName = "Planet Greenie (Namek)",
    JoinAct = "Act 1",
    JoinDifficulty = "Normal",
    AutoMatchmaking = false,
    AutoSolveCaptcha = true,
    ArenaMode = "Floor Climb",
    ArenaFloor = 1,
    ArenaDifficulty = "Normal",
    PendingArenaStart = false,
    AutoArenaJoin = false,
    AutoUseHordes = "On",
    AutoVoteStart = false,
    AutoReplay = false,
    AutoNext = false,
    AutoNextFloor = false,
    AutoLeave = false,
    InArenaRun = false,
    Render3D = true,
    AutoExecEnabled = true,
    SelectedMacro = "",
    WebhookURL = "",
    SendMatchResults = false,
    SendMatchScreenshot = true,
    WebhookWins = 0,
    WebhookLosses = 0,
    WebhookGames = 0,
    MaxZoom = 128,
    AntiAFK = false,
    HideName = false
}

local function saveConfig()
    if writefile then
        pcall(function()
            writefile(CONFIG_FILE, HttpService:JSONEncode(Config))
        end)
    end
end

local function loadConfig()
    if readfile and isfile and isfile(CONFIG_FILE) then
        local ok, data = pcall(function()
            return HttpService:JSONDecode(readfile(CONFIG_FILE))
        end)
        if ok and type(data) == "table" then
            for k, v in pairs(data) do
                if Config[k] ~= nil then
                    Config[k] = v
                end
            end
        end
    end
end

function parseDropVal(val)
    if type(val) == "table" then
        return tostring(val.Title or val.Value or val[1] or "")
    end
    return tostring(val or "")
end

loadConfig()
if Config.AutoUseHordes ~= "On" and Config.AutoUseHordes ~= "Off" then
    Config.AutoUseHordes = "On" -- старое значение "Ask" больше не используется
end
dbg("config loaded")

-- ==========================================
-- 0.1 GITHUB LOADER + AUTO-EXEC ON TELEPORT
-- ==========================================
dbg("section 0.1: github loader")
local SCRIPT_URL = "https://raw.githubusercontent.com/MrFishefr/AntiAfk/refs/heads/main/scriptfarmlelele.lua"

-- этот код выполнится в новом месте после телепорта
local function buildLoaderCode()
    return table.concat({
        "task.wait(1)",
        "repeat task.wait(0.5) until game:IsLoaded()",
        "local ok, err = pcall(function()",
        '    loadstring(game:HttpGet("' .. SCRIPT_URL .. '"))()',
        "end)",
        'if not ok then warn("[AA Hub] reload failed: " .. tostring(err)) end',
    }, "\n")
end

local function queueAutoExec()
    if not Config.AutoExecEnabled then return end
    if getgenv().AA_Hub_TeleportQueued then return end
    if SCRIPT_URL:find("ТВОЙ_НИК") then return end
    local qot = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
    if qot then
        getgenv().AA_Hub_TeleportQueued = true
        pcall(qot, buildLoaderCode())
    end
end

queueAutoExec() -- ставим в очередь при каждом запуске (важно!)
dbg("autoexec queued")

local function httpRequest(options)
    local req = request or http_request or (syn and syn.request) or (http and http.request)
    if req then
        local ok, res = pcall(function() return req(options) end)
        if ok and res then return res end
    end
    if options.Method == "GET" then
        local ok2, body = pcall(function() return game:HttpGet(options.Url) end)
        if ok2 and body then return {Body = body, StatusCode = 200} end
    end
    return nil
end

local function triggerButton(btn)
    if not btn or not btn:IsA("GuiButton") then return end
    if getconnections then
        for _, conn in ipairs(getconnections(btn.MouseButton1Click)) do pcall(function() conn:Fire() end) end
        for _, conn in ipairs(getconnections(btn.Activated)) do pcall(function() conn:Fire() end) end
        for _, conn in ipairs(getconnections(btn.MouseButton1Down)) do pcall(function() conn:Fire() end) end
        for _, conn in ipairs(getconnections(btn.MouseButton1Up)) do pcall(function() conn:Fire() end) end
    elseif firesignal then
        pcall(function() firesignal(btn.MouseButton1Click) end)
        pcall(function() firesignal(btn.Activated) end)
    end
end

local function getBeebomCodes()
    local fallback = {
        "HEAVENSSTADIUM", "MATCHMAKINGFIX1226", "SORRY4SHUTDOWN",
        "NIGHTMAREAREA", "SWORDSMITH", "2MILLIONFAVES",
        "CELESTIALCOMPASSU21", "SUMMERCOMEBACK", "AACOMEBACK"
    }
    local res = httpRequest({Url = "https://beebom.com/anime-adventures-codes/", Method = "GET"})
    if not res or not res.Body then return fallback end
    local codes, seen = {}, {}
    local section = res.Body:match("All Working Anime Adventures Codes(.-)Expired") or res.Body
    for rawCode in section:gmatch("<[sS][tT][rR][oO][nN][gG]>%s*([A-Z0-9_]+)%s*</[sS][tT][rR][oO][nN][gG]>") do
        if #rawCode >= 4 and #rawCode <= 30 and not seen[rawCode] then
            seen[rawCode] = true
            table.insert(codes, rawCode)
        end
    end
    return (#codes > 0) and codes or fallback
end

-- ==========================================
-- 3. MONEY-BASED MACRO ENGINE
-- ==========================================
dbg("section 3: macro engine")
local MacroState = {
    IsRecording = false,
    IsPlaying = false,
    RecordedSteps = {},
    OnStepLogged = nil
}

local MACRO_WHITELIST = {
    spawn_unit = true,
    upgrade_unit_ingame = true,
    sell_unit_ingame = true,
    change_priority = true,
    upgrade_worker = true,
    use_ingame_spell = true,
    delete_ingame_temporary_unit = true,
    delete_ingame_spell = true,
    use_active_attack = true,
    use_custom_unit_control = true,
    select_roguelike_option = true,
    focus_roguelike_option = true,
    request_place_arena_wall = true,
    request_delete_arena_wall = true,
    arena_move_unit = true,
    use_arena_heal = true,
    use_arena_charm_active = true,
    vote_wave_skip = true,
    vote_skip_horde = true,
    vote_start = true
}

local function getCurrentYen()
    local stats = LocalPlayer:FindFirstChild("_stats")
    local res = stats and stats:FindFirstChild("resource")
    if res and typeof(res.Value) == "number" then
        return res.Value
    end
    return 999999999
end

local function serializeVal(val, depth)
    depth = depth or 0
    if depth > 4 then return nil end
    local t = typeof(val)
    if t == "CFrame" then
        return {__t = "CFrame", c = {val:GetComponents()}}
    elseif t == "Vector3" then
        return {__t = "Vector3", x = val.X, y = val.Y, z = val.Z}
    elseif t == "Vector2" then
        return {__t = "Vector2", x = val.X, y = val.Y}
    elseif t == "EnumItem" then
        return {__t = "EnumItem", enum = tostring(val.EnumType), name = val.Name}
    elseif t == "Instance" then
        local pos = nil
        pcall(function()
            if val:IsA("Model") then
                local p = val:GetPivot().Position
                pos = {x = p.X, y = p.Y, z = p.Z}
            elseif val:IsA("BasePart") then
                pos = {x = val.Position.X, y = val.Position.Y, z = val.Position.Z}
            end
        end)
        return {__t = "Instance", name = val.Name, pos = pos}
    elseif t == "table" then
        local out = {}
        for k, v in pairs(val) do
            out[tostring(k)] = serializeVal(v, depth + 1)
        end
        return out
    elseif t == "string" or t == "number" or t == "boolean" then
        return val
    end
    return tostring(val)
end

local function findInstance(data)
    local best, bestDist = nil, 14
    local tPos = data.pos and Vector3.new(data.pos.x, data.pos.y, data.pos.z) or nil

    local function scanContainer(container)
        if not container then return end
        for _, obj in ipairs(container:GetDescendants()) do
            if obj.Name == data.name and (obj:IsA("Model") or obj:IsA("BasePart")) then
                if not tPos then
                    best = obj
                    return
                end
                local ok, oPos = pcall(function()
                    return obj:IsA("Model") and obj:GetPivot().Position or obj.Position
                end)
                if ok and oPos then
                    local dist = (oPos - tPos).Magnitude
                    if dist < bestDist then
                        bestDist = dist
                        best = obj
                    end
                end
            end
        end
    end

    scanContainer(workspace:FindFirstChild("_UNITS"))
    if not best then
        scanContainer(workspace)
    end
    return best
end


local function deserializeVal(val)
    if type(val) == "table" then
        if val.__t == "CFrame" then
            return CFrame.new(unpack(val.c))
        elseif val.__t == "Vector3" then
            return Vector3.new(val.x, val.y, val.z)
        elseif val.__t == "Vector2" then
            return Vector2.new(val.x, val.y)
        elseif val.__t == "EnumItem" then
            local ok, enumItem = pcall(function() return Enum[val.enum][val.name] end)
            return ok and enumItem or nil
        elseif val.__t == "Instance" then
            return findInstance(val)
        else
            local out = {}
            for k, v in pairs(val) do
                out[tonumber(k) or k] = deserializeVal(v)
            end
            return out
        end
    end
    return val
end

local BACKSLASH_PAT = string.char(92)

local function getMacros()
    local res = {}
    if listfiles and isfolder and isfolder(MACRO_FOLDER) then
        for _, f in ipairs(listfiles(MACRO_FOLDER)) do
            local cleanPath = tostring(f):gsub(BACKSLASH_PAT, "/")
            local n = cleanPath:match("([^/]+)%.json$")
            if n then table.insert(res, n) end
        end
    end
    return res
end

local function saveMacro(name, steps)
    if writefile and name and name ~= "" then
        local cleanName = tostring(name):gsub(BACKSLASH_PAT, "/"):match("([^/]+)$") or name
        pcall(function()
            writefile(MACRO_FOLDER .. "/" .. cleanName .. ".json", HttpService:JSONEncode(steps or {}))
        end)
    end
end

local function loadMacro(name)
    if readfile and isfile and name and name ~= "" then
        local cleanName = tostring(name):gsub(BACKSLASH_PAT, "/"):match("([^/]+)$") or name
        local path = MACRO_FOLDER .. "/" .. cleanName .. ".json"
        if isfile(path) then
            local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
            if ok and type(data) == "table" then return data end
        end
    end
    return {}
end

if hookmetamethod and getnamecallmethod and checkcaller then
    local oldNamecall
    oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
        local method = getnamecallmethod()
        if MacroState.IsRecording and not checkcaller() and method == "InvokeServer" then
            if typeof(self) == "Instance" and self.Parent == Endpoints and MACRO_WHITELIST[self.Name] then
                local args = {...}
                local rName = self.Name
                local yenBefore = getCurrentYen()
                task.spawn(function()
                    task.wait(0.25)
                    if not MacroState.IsRecording then return end -- NEW: не пишем шаг после остановки записи
                    local yenAfter = getCurrentYen()
                    local cost = math.max(0, yenBefore - yenAfter)
                    local sArgs = {}
                    for i, v in ipairs(args) do
                        local okS, sv = pcall(serializeVal, v)
                        sArgs[i] = okS and sv or tostring(v)
                    end
                    table.insert(MacroState.RecordedSteps, {
                        remote = rName,
                        cost = cost,
                        args = sArgs
                    })
                    local stepNum = #MacroState.RecordedSteps
                    if MacroState.OnStepLogged then
                        pcall(function()
                            MacroState.OnStepLogged(stepNum, rName, cost)
                        end)
                    end
                end)
            end
        end
        return oldNamecall(self, ...)
    end)
end

-- ==========================================
-- 4. ОКНО WINDUI И ВКЛАДКИ С LUCIDE ICONS
-- ==========================================
dbg("section 4: UI window")
local Window = WindUI:CreateWindow({
    Title = "Chasi's Macro",
    Icon = "sparkles",
    Author = "Anime Adventures",
    Folder = "NousigiAAHub",
    Size = UDim2.fromOffset(600, 440),
    Transparent = true,
    Theme = "Dark",
    SideBarWidth = 165,
    HasOutline = true
})

pcall(function()
    Window:EditOpenButton({ Enabled = false })
end)
task.delay(0.12, function()
    pcall(function() Window:Close() end)
end)

-- Создаём кастомный перетаскиваемый кружок снизу слева
local UserInputService = game:GetService("UserInputService")
local ToggleGui = Instance.new("ScreenGui")
ToggleGui.Name = "ChasiMacroFloatingToggle"
ToggleGui.ResetOnSpawn = false
ToggleGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function()
    if protectgui then protectgui(ToggleGui) elseif syn and syn.protect_gui then syn.protect_gui(ToggleGui) end
end)
ToggleGui.Parent = (gethui and gethui()) or CoreGui

local CircleBtn = Instance.new("ImageButton")
CircleBtn.Name = "FloatingCircle"
CircleBtn.Size = UDim2.fromOffset(46, 46)
CircleBtn.Position = UDim2.new(0, 24, 1, -74) -- снизу слева
CircleBtn.BackgroundColor3 = Color3.fromRGB(24, 24, 28)
CircleBtn.BorderSizePixel = 0
CircleBtn.AutoButtonColor = false
CircleBtn.Image = ""
CircleBtn.Parent = ToggleGui

local Corner = Instance.new("UICorner")
Corner.CornerRadius = UDim.new(1, 0) -- идеальный круг
Corner.Parent = CircleBtn

local Stroke = Instance.new("UIStroke")
Stroke.Thickness = 2
Stroke.Color = Color3.fromRGB(255, 255, 255)
Stroke.Parent = CircleBtn

local Grad = Instance.new("UIGradient")
Grad.Color = ColorSequence.new(Color3.fromHex("40c9ff"), Color3.fromHex("e81cff"))
Grad.Rotation = 45
Grad.Parent = Stroke

local InnerLabel = Instance.new("TextLabel")
InnerLabel.Size = UDim2.fromScale(1, 1)
InnerLabel.BackgroundTransparency = 1
InnerLabel.Text = "CM"
InnerLabel.Font = Enum.Font.GothamBold
InnerLabel.TextSize = 15
InnerLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
InnerLabel.Parent = CircleBtn

-- Логика перетаскивания + открытие/закрытие по клику без случайного срабатывания при драге
local dragging, dragStart, startPos, moved = false, nil, nil, false

CircleBtn.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        moved = false
        dragStart = input.Position
        startPos = CircleBtn.Position
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        if delta.Magnitude > 5 then
            moved = true
        end
        CircleBtn.Position = UDim2.new(
            startPos.X.Scale,
            startPos.X.Offset + delta.X,
            startPos.Y.Scale,
            startPos.Y.Offset + delta.Y
        )
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        if dragging then
            dragging = false
            if not moved then
                pcall(function() Window:Toggle() end)
            end
        end
    end
end)

-- Уведомление при успешном инжекте
notify("Chasi's Macro", "Script Ready!", "sparkles", 4)

local TabLobby    = Window:Tab({Title = "Lobby",    Icon = "home"})
local TabJoiner   = Window:Tab({Title = "Joiner",   Icon = "play"})
local TabEvents   = Window:Tab({Title = "Events",   Icon = "trophy"})
local TabGame     = Window:Tab({Title = "Game",     Icon = "gamepad-2"})
local TabMacro    = Window:Tab({Title = "Macro",    Icon = "cpu"})
local TabWebhook  = Window:Tab({Title = "Webhook",  Icon = "webhook"})
local TabMisc     = Window:Tab({Title = "Misc",     Icon = "sliders"})
local TabSettings = Window:Tab({Title = "Settings", Icon = "settings"})

-- ==========================================
-- 5. ВКЛАДКА LOBBY
-- ==========================================
dbg("section 5: Lobby tab")
local SecLobbyAuto = TabLobby:Section({Title = "Automation", Opened = true})

SecLobbyAuto:Toggle({
    Title = "Auto Buy Food (Gold Shop)",
    Desc = "Instantly buys all available food for gold",
    Icon = "shopping-bag",
    Value = Config.AutoGoldShop,
    Callback = function(v)
        Config.AutoGoldShop = v
        saveConfig()
    end
})

SecLobbyAuto:Toggle({
    Title = "Auto Claim Quests & BattlePass",
    Desc = "Claims all completed quests & BP rewards",
    Icon = "gift",
    Value = Config.AutoClaimAll,
    Callback = function(v)
        Config.AutoClaimAll = v
        saveConfig()
    end
})

SecLobbyAuto:Button({
    Title = "Redeem Live Codes (Beebom)",
    Desc = "Fetches and redeems all active codes from Beebom",
    Icon = "ticket",
    Callback = function()
        notify("Promo Codes", "Fetching active codes from Beebom...", "ticket", 3)
        task.spawn(function()
            local codes = getBeebomCodes()
            for _, c in ipairs(codes) do
                safeInvoke("redeem_code", c)
            end
            notify("Promo Codes", "Redeemed " .. #codes .. " codes!", "check-circle", 4)
        end)
    end
})

local SecSummon = TabLobby:Section({Title = "Summon", Opened = true})
local BannerList = {"Legacy", "EventClover", "Summer2026", "MistyVillage", "Halloween2026"}

local initialSelectedBanners = {}
for bName, isOn in pairs(Config.SelectedBanners) do
    if isOn and type(bName) == "string" then
        table.insert(initialSelectedBanners, bName)
    end
end

local BannerDropdown = SecSummon:Dropdown({
    Title = "Select Banners",
    Values = BannerList,
    Value = initialSelectedBanners,
    Multi = true,
    AllowNone = true,
    Callback = function(selectedList)
        local map = {}
        if type(selectedList) == "table" then
            for _, item in ipairs(selectedList) do
                local name = parseDropVal(item)
                if name ~= "" then
                    map[name] = true
                end
            end
        end
        Config.SelectedBanners = map
        saveConfig()
    end
})

task.spawn(function()
    local summonGui = PlayerGui:FindFirstChild("SummonGUI") or PlayerGui:WaitForChild("SummonGUI", 10)
    local bFrames = summonGui and summonGui:FindFirstChild("BannerFrames")
    if bFrames then
        local seen = {}
        local added = false
        for _, b in ipairs(BannerList) do seen[b] = true end
        for _, child in ipairs(bFrames:GetChildren()) do
            if child:IsA("GuiObject") and not child:IsA("UIComponent") and not seen[child.Name] then
                seen[child.Name] = true
                table.insert(BannerList, child.Name)
                added = true
            end
        end
        if added and BannerDropdown and BannerDropdown.Refresh then
            BannerDropdown:Refresh(BannerList)
        end
    end
end)

SecSummon:Dropdown({
    Title = "Summon Mode",
    Values = {"10x", "1x"},
    Value = parseDropVal(Config.SummonMode),
    Callback = function(val)
        Config.SummonMode = parseDropVal(val)
        saveConfig()
    end
})

SecSummon:Toggle({
    Title = "Auto Summon",
    Desc = "Summons selected banners until currency runs out",
    Icon = "sparkles",
    Value = Config.AutoSummon,
    Callback = function(v)
        Config.AutoSummon = v
        saveConfig()
    end
})

-- ==========================================
-- 6. ВКЛАДКА JOINER (БЕЗ HEAVEN'S STADIUM)
-- ==========================================
dbg("section 6: Joiner tab")
local RAW_JOINER_DB = {
    ["Story"] = {
        {id = "namek", name = "Planet Greenie (Namek)"},
        {id = "aot", name = "Walled City (AOT)"},
        {id = "demonslayer", name = "Snowy Town (Demon Slayer)"},
        {id = "naruto", name = "Sand Village (Naruto)"},
        {id = "marineford", name = "Navy Bay (Marineford)"},
        {id = "tokyoghoul", name = "Fiend City (Tokyo Ghoul)"},
        {id = "hueco", name = "Spirit World (Bleach)"},
        {id = "hxhant", name = "Ant Kingdom (HXH)"},
        {id = "magnolia", name = "Magic Town (Fairy Tail)"},
        {id = "jjk", name = "Haunted Academy (JJK)"},
        {id = "clover", name = "Magic Hills (Clover)"},
        {id = "jojo", name = "Space Center (JoJo)"},
        {id = "opm", name = "Alien Spaceship (OPM)"},
        {id = "7ds", name = "Fabled Kingdom (7DS)"},
        {id = "sao", name = "Virtual Dungeon (SAO)"},
        {id = "mha", name = "Ruined City (MHA)"},
        {id = "dressrosa", name = "Puppet Island (Dressrosa)"},
        {id = "berserk", name = "Snowy Kingdom (Berserk)"},
        {id = "overlord", name = "Dungeon Throne (Overlord)"},
        {id = "fate", name = "Mountain Temple (Fate)"},
        {id = "amegakure", name = "Rain Village (Amegakure)"},
        {id = "shibuya", name = "Shibuya District (Shibuya)"}
    },
    ["Infinite"] = {
        {id = "namek_infinite", name = "Planet Greenie [Infinite]"},
        {id = "aot_infinite", name = "Walled City [Infinite]"},
        {id = "demonslayer_infinite", name = "Snowy Town [Infinite]"},
        {id = "naruto_infinite", name = "Sand Village [Infinite]"},
        {id = "marineford_infinite", name = "Navy Bay [Infinite]"},
        {id = "tokyoghoul_infinite", name = "Fiend City [Infinite]"},
        {id = "hueco_infinite", name = "Spirit World [Infinite]"},
        {id = "hxhant_infinite", name = "Ant Kingdom [Infinite]"},
        {id = "magnolia_infinite", name = "Magic Town [Infinite]"},
        {id = "jjk_infinite", name = "Haunted Academy [Infinite]"},
        {id = "clover_infinite", name = "Magic Hills [Infinite]"},
        {id = "jojo_infinite", name = "Space Center [Infinite]"},
        {id = "opm_infinite", name = "Alien Spaceship [Infinite]"},
        {id = "7ds_infinite", name = "Fabled Kingdom [Infinite]"},
        {id = "sao_infinite", name = "Virtual Dungeon [Infinite]"},
        {id = "mha_infinite", name = "Ruined City [Infinite]"},
        {id = "dressrosa_infinite", name = "Puppet Island [Infinite]"},
        {id = "berserk_infinite", name = "Snowy Kingdom [Infinite]"},
        {id = "overlord_infinite", name = "Dungeon Throne [Infinite]"},
        {id = "fate_infinite", name = "Mountain Temple [Infinite]"},
        {id = "amegakure_infinite", name = "Rain Village [Infinite]"},
        {id = "shibuya_infinite", name = "Shibuya District [Infinite]"}
    },
    ["Misty Village (CRD)"] = {
        {id = "swordsmith_day", name = "Misty Village (Day Stage)"},
        {id = "swordsmith_night", name = "Misty Village (Night Stage)"},
        {id = "swordsmith_blood_moon", name = "Misty Village (Blood Moon)"},
        {id = "event_tower_swordsmith", name = "Misty Tower (Event Tower)"}
    },
    ["Special Events"] = {
        {id = "halloween_event", name = "Halloween: Horror Vessel"},
        {id = "halloween2_event", name = "Halloween 2: Nightmare Hunt"},
        {id = "summer2_event", name = "Summer Event: Summer Hunt"},
        {id = "summer2_portal_final", name = "Summer Portal: Explosion Mage"},
        {id = "christmas_event", name = "Christmas: Holiday Hunt"},
        {id = "april2_event", name = "April Event: Fool's Hunt"}
    },
    ["Raids & Legend"] = {
        {id = "naruto_raid_1", name = "Raid: Midnight Attack (Naruto)"},
        {id = "aot_raid_1", name = "Raid: Extinction (AOT)"},
        {id = "demonslayer_raid_1", name = "Raid: Demonic Invasion"},
        {id = "fairytail_raid", name = "Raid: Heavenly Invasion"},
        {id = "west_city_raid", name = "Raid: Cyborg Attack"},
        {id = "jjk_raid", name = "Raid: Haunted Procession"},
        {id = "bleach_yamamoto_raid", name = "Raid: The Fire (Yamamoto)"},
        {id = "tournament_raid_1", name = "Raid: Universal Tournament"},
        {id = "marineford_sengoku", name = "Raid: The Buddha"},
        {id = "hxh_feitan", name = "Raid: The Spider"}
    },
    ["Towers & Dungeons"] = {
        {id = "dungeon_default", name = "Dungeon Mode (Auto Enter)"},
        {id = "infinite_tower", name = "Infinite Tower (Main)"}
    }
}

if not RAW_JOINER_DB[Config.JoinMode] then
    Config.JoinMode = "Story"
    Config.JoinMapId = "namek"
    Config.JoinMapName = "Planet Greenie (Namek)"
end

local function getStageNamesForMode(mode)
    local out = {}
    for _, st in ipairs(RAW_JOINER_DB[mode] or {}) do
        table.insert(out, st.name)
    end
    return out
end

local function getStageIdByName(mode, stageName)
    for _, st in ipairs(RAW_JOINER_DB[mode] or {}) do
        if st.name == stageName then return st.id end
    end
    local first = (RAW_JOINER_DB[mode] or {})[1]
    return first and first.id or "namek"
end

local SecJoiner = TabJoiner:Section({Title = "Stage & Pod Joiner", Opened = true})
local runJoinStep

SecJoiner:Toggle({
    Title = "Auto Join Selected Mode",
    Desc = "Joins pod & starts selected stage directly",
    Icon = "play",
    Value = Config.AutoJoin,
    Callback = function(v)
        Config.AutoJoin = v
        saveConfig()
        if v and runJoinStep and game.PlaceId == 8304191830 then
            task.spawn(runJoinStep)
        end
    end
})

local StageDropdown

SecJoiner:Dropdown({
    Title = "Mode",
    Values = {"Story", "Infinite", "Misty Village (CRD)", "Special Events", "Raids & Legend", "Towers & Dungeons"},
    Value = parseDropVal(Config.JoinMode),
    Callback = function(val)
        local modeStr = parseDropVal(val)
        Config.JoinMode = modeStr
        local stages = RAW_JOINER_DB[modeStr]
        if stages and stages[1] then
            Config.JoinMapId = stages[1].id
            Config.JoinMapName = stages[1].name
            if StageDropdown then
                if StageDropdown.Refresh then
                    StageDropdown:Refresh(getStageNamesForMode(modeStr))
                end
                if StageDropdown.Select then
StageDropdown:Select(stages[1].name)
end
end
end
saveConfig()
end
})
StageDropdown = SecJoiner:Dropdown({
Title = "Stage / Event",
Values = getStageNamesForMode(Config.JoinMode),
Value = parseDropVal(Config.JoinMapName),
Callback = function(val)
local stageStr = parseDropVal(val)
Config.JoinMapName = stageStr
Config.JoinMapId = getStageIdByName(Config.JoinMode, stageStr)
saveConfig()
end
})
SecJoiner:Dropdown({
Title = "Act (Story Only)",
Values = {"Act 1", "Act 2", "Act 3", "Act 4", "Act 5", "Act 6"},
Value = parseDropVal(Config.JoinAct),
Callback = function(val)
Config.JoinAct = parseDropVal(val)
saveConfig()
end
})
SecJoiner:Dropdown({
Title = "Difficulty (Story Only)",
Values = {"Normal", "Hard"},
Value = parseDropVal(Config.JoinDifficulty),
Callback = function(val)
Config.JoinDifficulty = parseDropVal(val)
saveConfig()
end
})
SecJoiner:Toggle({
Title = "Auto Matchmaking",
Desc = "Use public matchmaking instead of solo pod",
Icon = "users",
Value = Config.AutoMatchmaking,
Callback = function(v)
Config.AutoMatchmaking = v
saveConfig()
end
})
SecJoiner:Toggle({
Title = "Auto Solve Matchmaking Captcha",
Desc = "Auto-reads digits and submits MM captcha",
Icon = "shield-check",
Value = Config.AutoSolveCaptcha,
Callback = function(v)
Config.AutoSolveCaptcha = v
saveConfig()
end
})
-- ==========================================
-- 7. ВКЛАДКА EVENTS (HEAVEN'S STADIUM)
-- ==========================================
dbg("section 7: Events tab")
local SecArena = TabEvents:Section({Title = "Heaven's Stadium", Opened = true})

-- Лобби и Heaven's Stadium — один PlaceId (8304191830), но РАЗНЫЕ JobId.
-- При переходе через arena_lobby_enter сервер телепортирует в другой job,
-- поэтому определяем локацию по высоте персонажа: мейн-лобби ~Y 192, арена-лобби ~Y 645.
local function getArenaLocation()
    if game.PlaceId ~= 8304191830 then return "match" end
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end
    if hrp.Position.Y > 450 then return "arena" else return "lobby" end
end

local function setArenaPending(v)
    getgenv().AA_PendingArenaStart = v
    Config.PendingArenaStart = v
    saveConfig()
end

local function getArenaPortalArgs()
    return {
        mode = (Config.ArenaMode == "Survival") and "survival" or "climb",
        floor = tonumber(Config.ArenaFloor) or 1,
        difficulty = Config.ArenaDifficulty or "Normal"
    }
end

local function startArenaMode()
    local args = getArenaPortalArgs()
    dbg("open_arena_portal " .. HttpService:JSONEncode(args))
    local ok, res = safeInvoke("open_arena_portal", args)
    dbg("open_arena_portal -> " .. tostring(ok) .. " / " .. tostring(res))
    if not ok or res == false then return false end
    task.wait(0.5)
    local ok2, res2 = safeInvoke("request_start_game", "_lobbytemplateportal1")
    dbg("request_start_game -> " .. tostring(ok2) .. " / " .. tostring(res2))
    if ok2 and res2 ~= false then
        Config.InArenaRun = true
        getgenv().AA_InArenaRun = true
        saveConfig()
        return true
    end
    return false
end

-- Переход из мейн-лобби в job Heaven's Stadium (сервер телепортирует в новый job).
-- После телепорта скрипт перезапустится через queue_on_teleport и увидит PendingArenaStart.
local function enterArenaLobby()
    local now = tick()
    if getgenv().AA_LastArenaEnter and (now - getgenv().AA_LastArenaEnter) < 15 then
        return false
    end
    getgenv().AA_LastArenaEnter = now
    setArenaPending(true)
    dbg("arena_lobby_enter(1, false) -> teleport to arena job")
    safeInvoke("arena_lobby_enter", 1, false)
    return true
end

local function teleportToHeavensStadium()
    notify("Heaven's Stadium", "Opening portal to Heaven's Stadium...", "trophy", 3)
    task.spawn(function()
        local loc = getArenaLocation()
        dbg("teleportToHeavensStadium: loc=" .. tostring(loc))
        if loc == "arena" then
            setArenaPending(true)
            if startArenaMode() then
                setArenaPending(false)
            end
        elseif loc == "lobby" then
            enterArenaLobby()
        end
    end)
end

SecArena:Button({
    Title = "Teleport to Heaven's Stadium",
    Desc = "Opens Heaven's Stadium portal and teleports you to the Arena lobby",
    Icon = "navigation",
    Callback = function()
        teleportToHeavensStadium()
    end
})

SecArena:Dropdown({
    Title = "Arena Mode",
    Values = {"Floor Climb", "Survival"},
    Value = parseDropVal(Config.ArenaMode),
    Callback = function(val)
        Config.ArenaMode = parseDropVal(val)
        saveConfig()
    end
})

SecArena:Input({
    Title = "Floor (Floor Climb)",
    Placeholder = "1",
    Icon = "layers",
    Value = tostring(Config.ArenaFloor or 1),
    Callback = function(txt)
        local n = tonumber(tostring(txt):match("%d+"))
        Config.ArenaFloor = n and math.max(1, n) or 1
        saveConfig()
    end
})

SecArena:Dropdown({
    Title = "Arena Difficulty",
    Values = {"Normal", "Hard"},
    Value = parseDropVal(Config.ArenaDifficulty),
    Callback = function(val)
        Config.ArenaDifficulty = parseDropVal(val)
        saveConfig()
    end
})

SecArena:Toggle({
    Title = "Auto Join Selected Arena Mode",
    Desc = "Automatically queues selected Heaven's Stadium mode",
    Icon = "swords",
    Value = Config.AutoArenaJoin,
    Callback = function(v)
        Config.AutoArenaJoin = v
        if not v then setArenaPending(false) end
        saveConfig()
    end
})

SecArena:Toggle({
    Title = "Auto Next Floor",
    Desc = "After match end votes 'replay' -> game starts next Floor Climb floor in the same match (defeat = retry)",
    Icon = "chevrons-up",
    Value = Config.AutoNextFloor,
    Callback = function(v)
        Config.AutoNextFloor = v
        saveConfig()
    end
})

-- Игровые настройки хордов (из дампов): toggle_setting("auto_skip_horde", bool) / toggle_setting("never_skip_horde", bool)
-- Три состояния хордов в игре: Ask / Yes / No
--   Yes (On):  auto_skip_horde = true,  never_skip_horde = false -> скипает хорды
--   No  (Off): auto_skip_horde = false, never_skip_horde = true  -> никогда не скипает хорды
--   Ask:       auto_skip_horde = false, never_skip_horde = false -> не используется
local hordeSettingsAppliedMode = nil
local function applyHordeSettings(mode)
    local isYes = (mode == "On")
    local isNo = (mode == "Off")
    pcall(function() Endpoints["toggle_setting"]:InvokeServer("auto_skip_horde", isYes) end)
    pcall(function() Endpoints["toggle_setting"]:InvokeServer("never_skip_horde", isNo) end)
    dbg("horde settings applied: mode=" .. tostring(mode) .. " auto_skip_horde=" .. tostring(isYes) .. " never_skip_horde=" .. tostring(isNo))
end

SecArena:Dropdown({
    Title = "Auto Use Hordes",
    Desc = "On = Yes (skip hordes) | Off = No (never skip hordes)",
    Values = {"On", "Off"},
    Value = (Config.AutoUseHordes == "Off") and "Off" or "On",
    Callback = function(val)
        local modeStr = parseDropVal(val)
        if modeStr ~= "On" and modeStr ~= "Off" then modeStr = "On" end
        Config.AutoUseHordes = modeStr
        saveConfig()
        hordeSettingsAppliedMode = nil
        if game.PlaceId ~= 8304191830 then
            applyHordeSettings(modeStr)
            hordeSettingsAppliedMode = modeStr
        end
        notify("Auto Use Hordes", modeStr == "On" and "Yes: skip hordes" or "No: never skip hordes", "flame", 2.5)
    end
})

SecArena:Button({
    Title = "Claim Arena Boosts & Rewards",
    Desc = "Claims Heaven's Stadium floor & survival rewards",
    Icon = "award",
    Callback = function()
        task.spawn(function()
            safeInvoke("claim_arena_boosts")
            safeInvoke("claim_arena_survival_rewards")
            notify("Heaven's Stadium", "Claimed Arena Boosts & Rewards!", "check-circle", 3)
        end)
    end
})

-- ==========================================
-- 8. ВКЛАДКА GAME
-- ==========================================
dbg("section 8: Game tab")


 
local SecGame = TabGame:Section({Title = "Match Automation & Optimization", Opened = true})


SecGame:Toggle({
    Title = "Auto Vote Start",
    Desc = "Votes to start match & skips initial countdown",
    Icon = "fast-forward",
    Value = Config.AutoVoteStart,
    Callback = function(v) Config.AutoVoteStart = v; saveConfig() end
})

SecGame:Toggle({
    Title = "Auto Replay",
    Desc = "Auto votes replay when match ends",
    Icon = "rotate-ccw",
    Value = Config.AutoReplay,
    Callback = function(v) Config.AutoReplay = v; saveConfig() end
})

SecGame:Toggle({
    Title = "Auto Next",
    Desc = "After victory votes 'next_story' -> next act/stage in the same match",
    Icon = "skip-forward",
    Value = Config.AutoNext,
    Callback = function(v) Config.AutoNext = v; saveConfig() end
})

SecGame:Toggle({
    Title = "Auto Leave to Lobby",
    Desc = "Teleports back to lobby when match ends",
    Icon = "log-out",
    Value = Config.AutoLeave,
    Callback = function(v) Config.AutoLeave = v; saveConfig() end
})

SecGame:Toggle({
    Title = "3D Rendering",
    Desc = "Disable 3D world render to save GPU/CPU",
    Icon = "monitor",
    Value = Config.Render3D,
    Callback = function(v)
        Config.Render3D = v
        RunService:Set3dRenderingEnabled(v)
        saveConfig()
    end
})

SecGame:Toggle({
    Title = "Auto-Execute (Queue on Teleport)",
    Desc = "Auto-reloads script on teleport",
    Icon = "repeat",
    Value = Config.AutoExecEnabled,
    Callback = function(v)
        Config.AutoExecEnabled = v
        saveConfig()
        if v then queueAutoExec() end
    end
})

SecGame:Button({
    Title = "FPS Boost (Destroy VFX & Textures)",
    Desc = "Clears particles, decals, shadows & animations",
    Icon = "zap",
    Callback = function()
        local lighting = game:GetService("Lighting")
        lighting.GlobalShadows = false
        lighting.FogEnd = 9e9
        for _, v in ipairs(lighting:GetChildren()) do
            if v:IsA("PostEffect") then v.Enabled = false end
        end
        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj:IsA("BasePart") then
                obj.Material = Enum.Material.Plastic
                obj.Reflectance = 0
                obj.CastShadow = false
            elseif obj:IsA("Decal") or obj:IsA("Texture") then
                obj:Destroy()
            elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles") or obj:IsA("Beam") or obj:IsA("Explosion") or obj:IsA("Highlight") then
                obj:Destroy()
            elseif obj:IsA("Animator") then
                for _, track in ipairs(obj:GetPlayingAnimationTracks()) do
                    pcall(function() track:Stop() end)
                end
            end
        end
        notify("FPS Boost", "VFX, Textures & Animations cleared!", "zap", 3)
    end
})

-- ==========================================
-- 9. ВКЛАДКА MACRO
-- ==========================================
dbg("section 9: Macro tab v2")
local SecMacro = TabMacro:Section({Title = "Money-Based Macro System", Opened = true})
local MacroDropdown

SecMacro:Input({
    Title = "Create New Macro File",
    Placeholder = "Enter macro name & press Enter...",
    Icon = "file-plus",
    Callback = function(txt)
        local clean = tostring(txt):gsub("[^%w_%-]", "")
        if clean ~= "" then
            saveMacro(clean, {})
            Config.SelectedMacro = clean
            saveConfig()
            if MacroDropdown then
                if MacroDropdown.Refresh then
                    MacroDropdown:Refresh(getMacros())
                end
                if MacroDropdown.Select then
                    MacroDropdown:Select(clean)
                end
            end
            notify("Macro Created", "Saved '" .. clean .. ".json'", "sparkles", 3)
        end
    end
})

local initialMacroList = getMacros()
if #initialMacroList == 0 then initialMacroList = {"None"} end

MacroDropdown = SecMacro:Dropdown({
    Title = "Select Macro",
    Values = initialMacroList,
    Value = (Config.SelectedMacro ~= "" and parseDropVal(Config.SelectedMacro)) or initialMacroList[1],
    Callback = function(val)
        local macroStr = parseDropVal(val)
        Config.SelectedMacro = (macroStr == "None") and "" or macroStr
        saveConfig()
    end
})

local MacroStatusPara = SecMacro:Paragraph({
    Title = "Macro Activity Log",
    Desc = "Ready (Money-based execution)."
})

local function setMacroStatus(text)
    pcall(function()
        if MacroStatusPara and MacroStatusPara.SetDesc then
            MacroStatusPara:SetDesc(text)
        end
    end)
end

MacroState.OnStepLogged = function(idx, rName, cost)
    setMacroStatus(string.format("[REC #%d] %s (Cost: %d¥)", idx, rName, cost))
end

-- NEW: единая остановка записи (ручная, по концу матча или по телепорту)
local function stopRecording(reason)
    if not MacroState.IsRecording then return false end
    MacroState.IsRecording = false
    if Config.SelectedMacro and Config.SelectedMacro ~= "" then
        saveMacro(Config.SelectedMacro, MacroState.RecordedSteps)
    end
    local msg = string.format("Saved %d steps (%s) -> %s",
        #MacroState.RecordedSteps, tostring(reason or "manual"), tostring(Config.SelectedMacro))
    setMacroStatus(msg)
    notify("Macro Saved", msg, "sparkles", 3)
    return true
end

local RecordToggle
local PlayToggle

RecordToggle = SecMacro:Toggle({
    Title = "Record Macro",
    Desc = "Records unit placements, upgrades & Yen cost",
    Icon = "sparkles",
    Value = false,
    Callback = function(v)
        if v then
            if Config.SelectedMacro == "" or Config.SelectedMacro == "None" then
                notify("Macro", "Create or select a macro first!", "triangle-alert", 3)
                pcall(function()
                    if RecordToggle and RecordToggle.Set then RecordToggle:Set(false) end
                end)
                return
            end
            MacroState.RecordedSteps = {}
            MacroState.IsRecording = true
            setMacroStatus("Recording -> " .. tostring(Config.SelectedMacro))
        else
            stopRecording("manual")
        end
    end
})

PlayToggle = SecMacro:Toggle({
    Title = "Play Macro (Money-Based)",
    Desc = "Waits for required Yen before executing each step",
    Icon = "play",
    Value = false,
    Callback = function(v)
        if v then
            if Config.SelectedMacro == "" or Config.SelectedMacro == "None" then
                notify("Macro", "Select a macro first!", "triangle-alert", 3)
                pcall(function()
                    if PlayToggle and PlayToggle.Set then PlayToggle:Set(false) end
                end)
                return
            end
            local steps = loadMacro(Config.SelectedMacro)
            if #steps == 0 then
                notify("Macro", "Selected macro is empty!", "triangle-alert", 3)
                pcall(function()
                    if PlayToggle and PlayToggle.Set then PlayToggle:Set(false) end
                end)
                return
            end
            MacroState.IsPlaying = true
            task.spawn(function()
                for i, st in ipairs(steps) do
                    if not MacroState.IsPlaying or CURRENT_SESSION ~= getgenv().AA_Hub_Session then break end
                    local reqCost = tonumber(st.cost) or 0
                    if reqCost > 0 then
                        setMacroStatus(string.format("[Step %d/%d] Waiting for %d¥ -> %s", i, #steps, reqCost, st.remote))
                        while MacroState.IsPlaying and CURRENT_SESSION == getgenv().AA_Hub_Session and getCurrentYen() < reqCost do
                            task.wait(0.25)
                        end
                    end
                    if not MacroState.IsPlaying or CURRENT_SESSION ~= getgenv().AA_Hub_Session then break end
                    setMacroStatus(string.format("[EXEC %d/%d] %s", i, #steps, st.remote))
                    local rem = Endpoints:FindFirstChild(st.remote)
                    if rem then
                        local realArgs = deserializeVal(st.args)
                        pcall(function() rem:InvokeServer(unpack(realArgs)) end)
                    end
                    task.wait(0.35)
                end
                MacroState.IsPlaying = false
                setMacroStatus("Finished all macro steps.")
                pcall(function()
                    if PlayToggle and PlayToggle.Set then PlayToggle:Set(false) end
                end)
            end)
        else
            MacroState.IsPlaying = false
            setMacroStatus("Playback stopped.")
        end
    end
})


-- ==========================================
-- 10. ВКЛАДКА WEBHOOK (СКРИНШОТ ЭКРАНА + КАСТОМНЫЕ ЭМОДЗИ)
-- ==========================================
dbg("section 10: Webhook tab")
local function captureMatchScreenshot()
    local tempName = "aa_match_result_" .. tostring(os.time()) .. ".png"
    local capFn = capturescreenshot or takescreenshot or (syn and syn.screenshot)
    if capFn then
        pcall(function() capFn(tempName) end)
        task.wait(0.45)
        if readfile and isfile and isfile(tempName) then
            local ok, bytes = pcall(readfile, tempName)
            if delfile then pcall(delfile, tempName) end
            if ok and bytes and #bytes > 100 then
                return bytes
            end
        end
    end
    return nil
end

local function fmtInt(n)
    n = tonumber(n) or 0
    local s = tostring(math.floor(n + 0.5))
    local k
    repeat
        s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
    until k == 0
    return s
end

local function isUnder(obj, ancestor)
    local cur = obj
    while cur do
        if cur == ancestor then return true end
        cur = cur.Parent
    end
    return false
end

local function parseLevelText(txt)
    if type(txt) ~= "string" or txt == "" then return nil end
    local s = txt:lower()
    local n = s:match("lv%.?%s*(%d+)") or s:match("lvl%.?%s*(%d+)") or s:match("level%s*[:%.]?%s*(%d+)")
    if n then return tonumber(n) end
    local only = s:match("^%s*(%d+)%s*$")
    if only then return tonumber(only) end
    return nil
end

-- Уровень игрока: в _stats его нет (base_level — это уровень базы, rebirth_level — ребёрсы),
-- поэтому ищем в оверхед-GUI над головой (BillboardGui на персонаже / в PlayerGui с Adornee на персонаже)
-- и в атрибутах/ValueBase персонажа. Вызывать можно даже если BillboardGui.Enabled = false.
local function scanOverheadLevel()
    local char = LocalPlayer.Character
    if char then
        for _, attr in ipairs({"Level", "level", "PlayerLevel", "player_level", "Lvl", "lvl"}) do
            local v = char:GetAttribute(attr)
            if type(v) == "number" and v > 0 then return v, "char attr " .. attr end
        end
        for _, d in ipairs(char:GetDescendants()) do
            if d:IsA("ValueBase") then
                local nm = d.Name:lower()
                if nm == "level" or nm == "player_level" or nm == "lvl" then
                    local v = tonumber(d.Value)
                    if v and v > 0 then return v, "char value " .. d.Name end
                end
            end
        end
    end

    local candidates, seen = {}, {}
    local function addGui(bg, tag)
        if bg and bg:IsA("BillboardGui") and not seen[bg] then
            seen[bg] = true
            local adornee = bg.Adornee
            if tag == "PlayerGui" then
                if char and adornee and isUnder(adornee, char) then
                    table.insert(candidates, bg)
                end
            elseif tag == "char" or isUnder(bg, char) then
                table.insert(candidates, bg)
            end
        end
    end
    if char then
        for _, d in ipairs(char:GetDescendants()) do addGui(d, "char") end
    end
    for _, d in ipairs(PlayerGui:GetDescendants()) do
        if d:IsA("BillboardGui") then addGui(d, "PlayerGui") end
    end

    local fallbackNum = nil
    for _, bg in ipairs(candidates) do
        for k, v in pairs(bg:GetAttributes()) do
            local kl = tostring(k):lower()
            if type(v) == "number" and v > 0 and (kl:find("level") or kl == "lvl") then
                return v, "billboard attr " .. tostring(k)
            end
        end
        for _, d in ipairs(bg:GetDescendants()) do
            if d:IsA("ValueBase") then
                local nm = d.Name:lower()
                if nm == "level" or nm == "player_level" or nm == "lvl" then
                    local v = tonumber(d.Value)
                    if v and v > 0 then return v, "billboard value " .. d.Name end
                end
            elseif d:IsA("TextLabel") or d:IsA("TextButton") then
                local t = tostring(d.Text or "")
                local s = t:lower()
                if s:find("lv%.?%s*%d") or s:find("lvl") or s:find("level") then
                    local n = parseLevelText(t)
                    if n then return n, "billboard text '" .. t .. "'" end
                elseif not fallbackNum then
                    local only = s:match("^%s*(%d+)%s*$")
                    if only and #only <= 4 then fallbackNum = tonumber(only) end
                end
            end
        end
    end
    if fallbackNum then return fallbackNum, "billboard numeric label" end
    return nil
end

local function dumpBillboardsForDebug()
    if not DEBUG then return end
    local char = LocalPlayer.Character
    local count = 0
    local function dump(root, tag)
        if not root then return end
        for _, d in ipairs(root:GetDescendants()) do
            if d:IsA("BillboardGui") then
                count = count + 1
                dbg("[level-scan] " .. tag .. " BillboardGui: " .. d:GetFullName() .. " enabled=" .. tostring(d.Enabled))
                for _, sub in ipairs(d:GetDescendants()) do
                    if sub:IsA("TextLabel") or sub:IsA("TextButton") then
                        dbg("[level-scan]   text: " .. tostring(sub.Name) .. " = '" .. tostring(sub.Text) .. "'")
                    elseif sub:IsA("ValueBase") then
                        dbg("[level-scan]   value: " .. tostring(sub.Name) .. " = " .. tostring(sub.Value))
                    end
                end
            end
        end
    end
    dump(char, "char")
    dump(PlayerGui, "PlayerGui")
    if count == 0 then dbg("[level-scan] no BillboardGui found") end
end

local function getPlayerLevelInfo()
    local st = LocalPlayer:FindFirstChild("_stats")
    local level, xp, rebirth = nil, nil, nil
    if st then
        local xpVal = st:FindFirstChild("player_xp")
        if xpVal then xp = tonumber(xpVal.Value) end
        local rbVal = st:FindFirstChild("rebirth_level")
        if rbVal then rebirth = tonumber(rbVal.Value) end
        for _, nm in ipairs({"player_level", "level", "lvl", "account_level", "player_lvl", "Level"}) do
            local v = st:FindFirstChild(nm)
            if v and tonumber(v.Value) then level = tonumber(v.Value) break end
        end
    end
    if not level then
        level = getgenv().AA_PlayerLevel
    end
    if not level then
        for _, attr in ipairs({"level", "Level", "player_level", "PlayerLevel", "lvl"}) do
            local v = LocalPlayer:GetAttribute(attr)
            if type(v) == "number" and v > 0 then level = v break end
        end
    end
    if not level then
        local ok, ov, src = pcall(scanOverheadLevel)
        if ok and ov then
            level = tonumber(ov)
            dbg("player level detected from " .. tostring(src) .. ": " .. tostring(level))
        end
    end
    if level then
        getgenv().AA_PlayerLevel = tonumber(level)
    end
    return level, xp, rebirth
end

-- Кэшируем уровень с оверхед-GUI сразу при загрузке (пока бустер FPS / Hide Name его не отключили)
task.spawn(function()
    task.wait(1)
    pcall(function()
        local lvl, src = scanOverheadLevel()
        if lvl then
            getgenv().AA_PlayerLevel = tonumber(lvl)
            dbg("overhead player level: " .. tostring(lvl) .. " (" .. tostring(src) .. ")")
        end
    end)
    if DEBUG then
        task.wait(1)
        pcall(dumpBillboardsForDebug)
    end
end)

local function sendMatchWebhook(resultData, isTest)
    if not Config.WebhookURL or Config.WebhookURL == "" then return end

    local isWin = type(resultData) == "table" and (resultData.victory == true or (type(resultData.stats) == "table" and resultData.stats.victory == true))

    -- Винрейт считается только по реальным матчам, отправленным в вебхук
    if not isTest then
        Config.WebhookGames = (tonumber(Config.WebhookGames) or 0) + 1
        if isWin then
            Config.WebhookWins = (tonumber(Config.WebhookWins) or 0) + 1
        else
            Config.WebhookLosses = (tonumber(Config.WebhookLosses) or 0) + 1
        end
        saveConfig()
    end
    local totalGames = tonumber(Config.WebhookGames) or 0
    local wins = tonumber(Config.WebhookWins) or 0
    local losses = tonumber(Config.WebhookLosses) or 0
    local winrate = (totalGames > 0) and (wins / totalGames * 100) or 0

    local st = LocalPlayer:FindFirstChild("_stats")
    local function statVal(name)
        local v = st and st:FindFirstChild(name)
        return v and v.Value or nil
    end
    local gems     = fmtInt(statVal("gem_amount"))
    local gold     = fmtInt(statVal("gold_amount"))
    local candies  = fmtInt(statVal("_resourceHalloweenCandies"))
    local pearls   = fmtInt(statVal("_resourceSummerPearls"))
    local legacy   = fmtInt(statVal("_resourceGemsLegacy"))
    local trophies = fmtInt(statVal("trophies"))

    local E = {
        USER    = "<:user_badge:1320000000000000001>",
        GEMS    = "<a:aa_gems:1320000000000000002>",
        GOLD    = "<a:aa_gold:1320000000000000003>",
        TROPHY  = "<a:aa_trophy:1320000000000000004>",
        CANDY   = "<:aa_candy:1320000000000000005>",
        PEARL   = "<:aa_pearl:1320000000000000006>",
        WIN     = "<a:crown_win:1320000000000000007>",
        LOSE    = "<:skull_defeat:1320000000000000008>",
        WAVE    = "<:wave_icon:1320000000000000009>",
        DMG     = "<a:fire_dmg:1320000000000000010>",
        UNIT    = "<:star_unit:1320000000000000011>"
    }

    -- Экипированные юниты
    local unitsLines = {}
    local spawnGui = PlayerGui:FindFirstChild("spawn_units")
    local uFolder = spawnGui and spawnGui:FindFirstChild("Lives") and spawnGui["Lives"]:FindFirstChild("Frame") and spawnGui["Lives"]["Frame"]:FindFirstChild("Units")
    if uFolder then
        for _, slot in ipairs(uFolder:GetChildren()) do
            local uVal = slot:FindFirstChild("unit")
            if uVal and uVal.Value ~= nil then
                table.insert(unitsLines, E.UNIT .. " " .. tostring(uVal.Value))
            end
        end
    end
    local unitsText = (#unitsLines > 0) and table.concat(unitsLines, "\n") or E.UNIT .. " No equipped units data"

    -- Данные матча
    local stats = (type(resultData) == "table" and type(resultData.stats) == "table") and resultData.stats or {}
    local arenaStats = (type(resultData) == "table" and type(resultData.arena_stats) == "table") and resultData.arena_stats or nil
    local modeTitle = (type(resultData) == "table" and (resultData.title or resultData.name or resultData.level_name)) or "Unknown"
    local wavesDone = stats.waves_completed or (type(resultData) == "table" and resultData.wave)
    local numWaves = stats.num_waves
    local waveStr = (wavesDone and numWaves) and (tostring(wavesDone) .. " / " .. tostring(numWaves)) or tostring(wavesDone or "?")
    local timeTaken = tonumber(stats.time_taken)
    local timeStr = timeTaken and string.format("%02d:%02d", math.floor(timeTaken / 60), math.floor(timeTaken % 60)) or "?"
    local dmgVal = tonumber(stats.damage_dealt) or tonumber(statVal("damage_dealt")) or 0
    local killsVal = tonumber(stats.kills) or tonumber(statVal("kills")) or 0
    local floorLine = ""
    if arenaStats then
        local ff = tonumber(arenaStats.floor_from) or tonumber(arenaStats.match_floor)
        local fn = tonumber(arenaStats.floor)
        if ff then
            floorLine = "\nFloor: " .. tostring(ff) .. ((isWin and fn) and (" -> " .. tostring(fn)) or "")
        end
    end

    -- Награды за матч (валюта / предметы)
    local rewardLines = {}
    local rr = (type(resultData) == "table" and type(resultData.resource_reward) == "table") and resultData.resource_reward or {}
    local currencyNames = { GemsLegacy = "Legacy Gems", HalloweenCandies = "Candies", SummerPearls = "Pearls" }
    for k, v in pairs(rr) do
        local amt = tonumber(v) or 0
        if amt > 0 then
            table.insert(rewardLines, "• " .. (currencyNames[k] or tostring(k)) .. ": +" .. fmtInt(amt))
        end
    end
    local gemReward = tonumber(type(resultData) == "table" and resultData.gem_reward) or 0
    if gemReward > 0 then table.insert(rewardLines, "• Gems: +" .. fmtInt(gemReward)) end
    local goldReward = tonumber(type(resultData) == "table" and resultData.gold_reward) or 0
    if goldReward > 0 then table.insert(rewardLines, "• Gold: +" .. fmtInt(goldReward)) end
    local xpReward = tonumber(type(resultData) == "table" and resultData.xp_reward) or 0
    if xpReward > 0 then table.insert(rewardLines, "• XP: +" .. fmtInt(xpReward)) end

    local itemParts = {}
    if type(resultData) == "table" and type(resultData.new_items) == "table" then
        for _, it in ipairs(resultData.new_items) do
            if type(it) == "table" and it.item_id then
                table.insert(itemParts, tostring(it.item_id) .. " x" .. tostring(it.amount or 1))
            end
        end
    end
    local unitParts = {}
    if type(resultData) == "table" and type(resultData.new_units) == "table" then
        for _, un in ipairs(resultData.new_units) do
            if type(un) == "table" then
                table.insert(unitParts, tostring(un.unit_id or un.name or un.id or "unit") .. (un.shiny and " (shiny)" or ""))
            elseif type(un) == "string" then
                table.insert(unitParts, un)
            end
        end
    end

    local rewardText = (#rewardLines > 0) and table.concat(rewardLines, "\n") or "No currency rewards"
    if #itemParts > 0 then rewardText = rewardText .. "\nItems: " .. table.concat(itemParts, ", ") end
    if #unitParts > 0 then rewardText = rewardText .. "\nUnits: " .. table.concat(unitParts, ", ") end
    if #rewardText > 1000 then rewardText = rewardText:sub(1, 1000) .. "..." end

    -- Игрок: имя, уровень, XP, винрейт
    local lvl, xp, rebirth = getPlayerLevelInfo()
    local lvlStr = lvl and fmtInt(lvl) or "n/a"
    local playerText = E.USER .. " " .. LocalPlayer.Name .. " (@" .. LocalPlayer.DisplayName .. ")\n"
        .. "Level: " .. lvlStr
        .. ((rebirth and rebirth > 0) and (" | Rebirth: " .. fmtInt(rebirth)) or "") .. "\n"
        .. "XP: " .. (xp and fmtInt(xp) or "?") .. "\n"
        .. "Winrate: " .. string.format("%.1f%%", winrate) .. " (" .. tostring(wins) .. "W / " .. tostring(losses) .. "L / " .. tostring(totalGames) .. " games)\n"
        .. "Balance: " .. E.GEMS .. " " .. gems .. " | " .. E.GOLD .. " " .. gold .. " | " .. E.TROPHY .. " " .. trophies
        .. "\n" .. E.CANDY .. " " .. candies .. " | " .. E.PEARL .. " " .. pearls .. " | Legacy: " .. legacy

    local resText = (isWin and (E.WIN .. " VICTORY") or (E.LOSE .. " DEFEAT"))
        .. "\nMode: " .. tostring(modeTitle) .. floorLine
        .. "\n" .. E.WAVE .. " Waves: " .. waveStr
        .. "\nTime: " .. timeStr
        .. "\n" .. E.DMG .. " Damage dealt: " .. fmtInt(dmgVal)
        .. "\nKills: " .. fmtInt(killsVal)

    local imgBytes = Config.SendMatchScreenshot and captureMatchScreenshot() or nil

    local embedObj = {
        title = "Anime Adventures • Match Summary",
        description = (isWin and "🏆 Victory" or "💀 Defeat") .. " | " .. tostring(modeTitle) .. " | " .. LocalPlayer.Name,
        color = isWin and 3718904 or 15548997,
        fields = {
            {
                name = "Match Result",
                value = resText,
                inline = true
            },
            {
                name = "Rewards (this match)",
                value = rewardText,
                inline = true
            },
            {
                name = "Player",
                value = playerText,
                inline = true
            },
            {
                name = "Equipped Team",
                value = unitsText,
                inline = false
            }
        },
        footer = {text = "Chasi's Macro • " .. os.date("%H:%M:%S") .. " • Winrate " .. string.format("%.1f%%", winrate)}
    }
    if imgBytes then
        embedObj.image = {url = "attachment://match.png"}
    end

    local payloadJson = HttpService:JSONEncode({
        username = "Chasi's Macro",
        embeds = {embedObj}
    })

    task.spawn(function()
        if imgBytes then
            local boundary = "----NousigiBoundary" .. tostring(math.random(100000, 999999))
            local bodyParts = {
                "--" .. boundary .. "\r\n",
                'Content-Disposition: form-data; name="payload_json"\r\n',
                "Content-Type: application/json\r\n\r\n",
                payloadJson .. "\r\n",
                "--" .. boundary .. "\r\n",
                'Content-Disposition: form-data; name="files[0]"; filename="match.png"\r\n',
                "Content-Type: image/png\r\n\r\n",
                imgBytes .. "\r\n",
                "--" .. boundary .. "--\r\n"
            }
            httpRequest({
                Url = Config.WebhookURL,
                Method = "POST",
                Headers = {["Content-Type"] = "multipart/form-data; boundary=" .. boundary},
                Body = table.concat(bodyParts)
            })
        else
            httpRequest({
                Url = Config.WebhookURL,
                Method = "POST",
                Headers = {["Content-Type"] = "application/json"},
                Body = payloadJson
            })
        end
    end)
end

local SecWebhook = TabWebhook:Section({
    Title = "Discord Webhook & Screenshot",
    Opened = true
})

SecWebhook:Input({
    Title = "Discord Webhook URL",
    Placeholder = "https://discord.com/api/webhooks/{webhook.id}/{webhook.token}",
    Value = Config.WebhookURL or "",
    Callback = function(txt)
        Config.WebhookURL = tostring(txt):gsub("^%s*(.-)%s*$", "%1")
        saveConfig()
    end
})

SecWebhook:Toggle({
    Title = "Send Match Results",
    Desc = "Sends match summary embed when game finishes",
    Icon = "sparkles",
    Value = Config.SendMatchResults or false,
    Callback = function(v)
        Config.SendMatchResults = v
        saveConfig()
    end
})

SecWebhook:Toggle({
    Title = "Attach Screen Capture",
    Desc = "Takes a screenshot of the victory/defeat screen and attaches it",
    Icon = "image",
    Value = Config.SendMatchScreenshot or false,
    Callback = function(v)
        Config.SendMatchScreenshot = v
        saveConfig()
    end
})

SecWebhook:Button({
    Title = "Test Webhook (With Screenshot)",
    Desc = "Sends a test embed with current screen capture",
    Icon = "check",
    Callback = function()
        if not Config.WebhookURL or Config.WebhookURL == "" then
            notify("Webhook", "Enter Discord Webhook URL first!", "triangle-alert", 3)
            return
        end
        sendMatchWebhook({victory = true, wave = 50, title = "TEST"}, true)
        notify("Webhook", "Test embed + screenshot sent!", "sparkles", 3)
    end
})
-- ==========================================
-- 11. ВКЛАДКА MISC & SETTINGS
-- ==========================================
dbg("section 11: Misc/Settings")
local SecMisc = TabMisc:Section({Title = "Player & Utility", Opened = true})
LocalPlayer.CameraMaxZoomDistance = Config.MaxZoom

SecMisc:Slider({
    Title = "Max Camera Zoom Distance",
    Step = 10,
    Value = {Min = 20, Max = 1000, Default = Config.MaxZoom},
    Callback = function(val)
        Config.MaxZoom = val
        LocalPlayer.CameraMaxZoomDistance = val
        saveConfig()
    end
})

SecMisc:Toggle({
    Title = "Anti-AFK (Physical Walk)",
    Desc = "Continuously walks slightly to prevent AFK kick",
    Icon = "activity",
    Value = Config.AntiAFK,
    Callback = function(v) Config.AntiAFK = v; saveConfig() end
})

SecMisc:Toggle({
    Title = "Hide Player Name",
    Desc = "Hides overhead nameplates & billboards",
    Icon = "eye-off",
    Value = Config.HideName,
    Callback = function(v) Config.HideName = v; saveConfig() end
})

local SecSettings = TabSettings:Section({Title = "Configuration & UI", Opened = true})

SecSettings:Button({
    Title = "Save Configuration",
    Icon = "save",
    Callback = function()
        saveConfig()
        notify("Settings", "Configuration saved!", "check-circle", 2.5)
    end
})

SecSettings:Button({
    Title = "Load Configuration",
    Icon = "folder-open",
    Callback = function()
        loadConfig()
        LocalPlayer.CameraMaxZoomDistance = Config.MaxZoom
        notify("Settings", "Configuration loaded!", "check-circle", 2.5)
    end
})

SecSettings:Button({
    Title = "Destroy / Unload Script",
    Icon = "power",
    Callback = function()
        getgenv().AA_Hub_Session = (getgenv().AA_Hub_Session or 0) + 1
        pcall(function() RunService:Set3dRenderingEnabled(true) end)
        pcall(function() LocalPlayer.CameraMaxZoomDistance = 128 end)
        pcall(function() Window:Destroy() end)
    end
})

-- ==========================================
-- 12. ФОНОВЫЕ ЦИКЛЫ (SUMMON, JOINER, HORDES, VOTE, ENDGAME)
-- ==========================================
dbg("section 12: background loops")
task.spawn(function()
    local hatchEv = ServerEvents:WaitForChild("units_hatched_through_banner", 15)
    if hatchEv then
        hatchEv.OnClientEvent:Connect(function(list)
            if CURRENT_SESSION ~= getgenv().AA_Hub_Session or type(list) ~= "table" then return end
            for _, u in ipairs(list) do
                if type(u) == "table" then
                    local name = tostring(u.unit_id or u.name or u.id or "Unit")
                    local shiny = (u.shiny == true or u.is_shiny == true)
                    local statsStr = ""
                    if type(u.stats) == "table" then
                        local sp = {}
                        for k, v in pairs(u.stats) do table.insert(sp, tostring(k):upper() .. ":" .. tostring(v)) end
                        if #sp > 0 then statsStr = " | " .. table.concat(sp, " ") end
                    end
                    notify(shiny and "Summoned [SHINY]" or "Summoned Unit", name .. statsStr, "sparkles", 4)
                end
            end
        end)
    end
end)

task.spawn(function()
    while task.wait(3) do
        if CURRENT_SESSION ~= getgenv().AA_Hub_Session then break end
        if Config.AutoGoldShop and game.PlaceId == 8304191830 then
            local ok, shop = safeInvoke("request_current_gold_shop")
            if ok and type(shop) == "table" and Config.AutoGoldShop then
                for itemId, info in pairs(shop) do
                    if not Config.AutoGoldShop then break end
                    if type(info) == "table" and not info.sold_out then
                        local qty = math.max(1, (tonumber(info.stock or info.limit or 1) or 1) - (tonumber(info.bought or 0) or 0))
                        for _ = 1, qty do
                            if not Config.AutoGoldShop then break end
                            safeInvoke("buy_gold_shop_item", itemId)
                        end
                    end
                end
            end
        end
    end
end)

task.spawn(function()
    while task.wait(3) do
        if CURRENT_SESSION ~= getgenv().AA_Hub_Session then break end
        if Config.AutoClaimAll and game.PlaceId == 8304191830 then
            for _, obj in ipairs(PlayerGui:GetDescendants()) do
                if not Config.AutoClaimAll then break end
                if obj:IsA("TextButton") and obj.Visible then
                    local t = obj.Text:lower()
                    if t == "claim" or t == "claim all" then
                        triggerButton(obj)
                        task.wait(0.35)
                    end
                end
            end
        end
    end
end)

local outOfCurrencyCooldown = {}
task.spawn(function()
    while task.wait(2) do
        if CURRENT_SESSION ~= getgenv().AA_Hub_Session then break end
        if Config.AutoSummon and game.PlaceId == 8304191830 then
            local active = {}
            for b, on in pairs(Config.SelectedBanners) do
                if on then table.insert(active, b) end
            end
            local arg2 = (Config.SummonMode == "10x") and "gems10" or "gems"
            local anySuccess = false
            for _, bName in ipairs(active) do
                if not Config.AutoSummon then break end
                if not outOfCurrencyCooldown[bName] or (tick() - outOfCurrencyCooldown[bName] > 15) then
                    local ok, res = safeInvoke("buy_from_banner", bName, arg2)
                    if ok and res ~= false and res ~= nil then
                        anySuccess = true
                        outOfCurrencyCooldown[bName] = nil
                    else
                        outOfCurrencyCooldown[bName] = tick()
                        notify("Summon (" .. bName .. ")", "Not enough currency!", "alert-triangle", 3)
                    end
                end
            end
            if not anySuccess then task.wait(3) end
        end
    end
end)

local function findRealStoryPortal()
    local lobbies = workspace:FindFirstChild("_LOBBIES")
    local folder = lobbies and lobbies:FindFirstChild("Story")
    if not folder then return nil, false end
    local bestEmpty = nil
    for _, portal in ipairs(folder:GetChildren()) do
        local owner = portal:FindFirstChild("Owner")
        if owner and (owner.Value == LocalPlayer or tostring(owner.Value) == LocalPlayer.Name) then
            return portal, true
        end
        if not bestEmpty then
            local hasEmpty = false
            for _, d in ipairs(portal:GetDescendants()) do
                if d:IsA("TextLabel") and d.Text:lower():find("empty") then
                    hasEmpty = true
                    break
                end
            end
            if hasEmpty or (owner and owner.Value == nil) then
                bestEmpty = portal
            end
        end
    end
    return bestEmpty or folder:GetChildren()[1], false
end

local function clickPlayHereIfShown()
    for _, lbl in ipairs(PlayerGui:GetDescendants()) do
        if lbl:IsA("TextLabel") and lbl.Visible and lbl.Text:lower():find("play here") then
            local cur = lbl.Parent
            for _ = 1, 3 do
                if not cur then break end
                if cur:IsA("GuiButton") then triggerButton(cur); return true end
                local b = cur:FindFirstChildWhichIsA("GuiButton", true)
                if b and b.Visible then triggerButton(b); return true end
                cur = cur.Parent
            end
        end
    end
    return false
end

local joinInProgress = false
local lastJoinAttempt = 0
local lastArenaAttempt = 0

runJoinStep = function()
    if joinInProgress or not Config.AutoJoin or game.PlaceId ~= 8304191830 then return end
    joinInProgress = true
    lastJoinAttempt = tick()

    if Config.InArenaRun or getgenv().AA_InArenaRun then
        Config.InArenaRun = false
        getgenv().AA_InArenaRun = false
        saveConfig()
    end

    local mode = Config.JoinMode
    local targetLevelId = Config.JoinMapId
    local isStory = (mode == "Story")
    if isStory then
        local actNum = Config.JoinAct:match("(%d+)") or "1"
        targetLevelId = string.format("%s_level_%s", Config.JoinMapId, actNum)
    end
    local diffArg = isStory and Config.JoinDifficulty or "Normal"

    if Config.AutoMatchmaking then
        safeInvoke("request_matchmaking", targetLevelId, false)
    else
        if mode == "Towers & Dungeons" then
            if targetLevelId == "dungeon_default" then
                safeInvoke("dungeon_start")
            else
                safeInvoke("request_start_infinite_tower")
            end
        elseif targetLevelId == "event_tower_swordsmith" then
            safeInvoke("open_infinite_tower_portal", targetLevelId)
        else
            local portal, inside = findRealStoryPortal()
            local pName = portal and portal.Name or "_lobbytemplateportal1"
            if portal and not inside then
                local char = LocalPlayer.Character
                local hrp = char and char:FindFirstChild("HumanoidRootPart")
                local okP, cf = pcall(function() return portal:GetPivot() end)
                if hrp and okP and cf then
                    hrp.CFrame = cf + Vector3.new(0, 2, 0)
                end
                safeInvoke("request_join_lobby", pName)
            end
            local okL, resL = safeInvoke("request_lock_level", pName, targetLevelId, true, diffArg)
            if okL and resL ~= false then
                safeInvoke("request_start_game", pName)
                task.wait(0.5)
                clickPlayHereIfShown()
            end
        end
    end
    joinInProgress = false
end

task.spawn(function()
    while task.wait(1.5) do
        if CURRENT_SESSION ~= getgenv().AA_Hub_Session then break end
        if game.PlaceId == 8304191830 and not joinInProgress then
            if Config.AutoSolveCaptcha then
                for _, obj in ipairs(PlayerGui:GetDescendants()) do
                    if obj:IsA("TextLabel") and obj.Visible and obj.Text:lower():find("captcha") then
                        local digits = obj.Text:match("(%d%d%d+)")
                        if digits and obj.Parent then
                            local box = obj.Parent:FindFirstChildOfClass("TextBox")
                            if box then box.Text = digits end
                            for _, b in ipairs(obj.Parent:GetDescendants()) do
                                if b:IsA("TextButton") then triggerButton(b) end
                            end
                        end
                    end
                end
            end
            if Config.AutoJoin and (tick() - lastJoinAttempt >= 7) then
                runJoinStep()
            end
            local arenaLoc = getArenaLocation()
            local arenaWanted = Config.AutoArenaJoin or getgenv().AA_PendingArenaStart or Config.PendingArenaStart
            if arenaLoc == "arena" and Config.AutoNextFloor then arenaWanted = true end
            if arenaWanted and arenaLoc and (tick() - lastArenaAttempt >= 7) then
                if arenaLoc == "arena" then
                    lastArenaAttempt = tick()
                    dbg("auto arena start: " .. tostring(Config.ArenaMode) .. " floor " .. tostring(Config.ArenaFloor))
                    if startArenaMode() then
                        setArenaPending(false)
                    end
                elseif arenaLoc == "lobby" then
                    lastArenaAttempt = tick()
                    dbg("auto arena: entering arena job...")
                    enterArenaLobby()
                end
            end
        end
    end
end)

local lastHordeCheck = 0

local function findHordePrompt()
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("TextLabel") and obj.Visible then
            local t = obj.Text:lower()
            if t:find("horde") and (t:find("use") or t:find("summon") or t:find("activate") or t:find("spawn") or t:find("?")) then
                local yesBtn, noBtn = nil, nil
                local root = obj.Parent
                for _ = 1, 3 do
                    if not root then break end
                    for _, b in ipairs(root:GetDescendants()) do
                        if b:IsA("GuiButton") and b.Visible then
                            local bt = b:IsA("TextButton") and b.Text:lower() or ""
                            for _, sub in ipairs(b:GetDescendants()) do
                                if sub:IsA("TextLabel") then bt = bt .. " " .. sub.Text:lower() end
                            end
                            if bt:find("yes") or bt:find("use") or bt:find("accept") or bt:find("confirm") then
                                yesBtn = b
                            elseif bt:find("no") or bt:find("skip") or bt:find("decline") or bt:find("cancel") then
                                noBtn = b
                            end
                        end
                    end
                    if yesBtn or noBtn then break end
                    root = root.Parent
                end
                return true, yesBtn, noBtn
            end
        end
    end
    return false, nil, nil
end

local function doHordeChoice(useHorde, yesBtn, noBtn)
    -- vote_skip_horde(true) = скипнуть хорд (No), vote_skip_horde(false) = не скипать (Yes / Use)
    if useHorde then
        if yesBtn then triggerButton(yesBtn) return end
        pcall(function() Endpoints["vote_skip_horde"]:InvokeServer(false) end)
    else
        if noBtn then triggerButton(noBtn) return end
        pcall(function() Endpoints["vote_skip_horde"]:InvokeServer(true) end)
    end
end

task.spawn(function()
    while task.wait(1) do
        if CURRENT_SESSION ~= getgenv().AA_Hub_Session then break end
        if game.PlaceId ~= 8304191830 then
            -- один раз на матч/смену режима выставляем игровые настройки хордов через toggle_setting
            local hordeMode = Config.AutoUseHordes
            if (hordeMode == "On" or hordeMode == "Off") and hordeSettingsAppliedMode ~= hordeMode then
                applyHordeSettings(hordeMode)
                hordeSettingsAppliedMode = hordeMode
                lastHordeCheck = 0
            end
            if (tick() - lastHordeCheck > 2.5) then
                local hordeDetected, yesBtn, noBtn = findHordePrompt()
                if hordeDetected then
                    lastHordeCheck = tick()
                    if Config.AutoUseHordes == "On" then
                        -- On = Yes: скипать хорды
                        doHordeChoice(false, yesBtn, noBtn)
                        notify("Hordes", "Horde skipped (Yes).", "shield", 2.5)
                    else
                        -- Off = No: никогда не скипать хорды
                        doHordeChoice(true, yesBtn, noBtn)
                        notify("Hordes", "Horde NOT skipped (No).", "flame", 2.5)
                    end
                end
            end
        end
    end
end)

task.spawn(function()
    while task.wait(1.2) do
        if CURRENT_SESSION ~= getgenv().AA_Hub_Session then break end
        if Config.AutoVoteStart and game.PlaceId ~= 8304191830 then
            pcall(function() Endpoints["vote_start"]:InvokeServer() end)
            for _, obj in ipairs(PlayerGui:GetDescendants()) do
                if obj:IsA("TextButton") and obj.Visible then
                    local t = obj.Text:lower():gsub("^%s*(.-)%s*$", "%1")
                    if t == "start" or t == "vote start" or t == "yes" or t:find("start match") then
                        triggerButton(obj)
                    end
                end
            end
        end
    end
end)

task.spawn(function()
    local dir = 1
    while task.wait(2) do
        if CURRENT_SESSION ~= getgenv().AA_Hub_Session then break end
        local char = LocalPlayer.Character
        if Config.AntiAFK and char then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum then
                dir = -dir
                hum:Move(Vector3.new(dir, 0, 0), true)
                task.wait(0.3)
                hum:Move(Vector3.new(0, 0, 0), true)
            end
        end
        if Config.HideName and char then
            for _, d in ipairs(char:GetDescendants()) do
                if d:IsA("BillboardGui") then d.Enabled = false end
            end
        end
    end
end)

task.spawn(function()
    local finishEv = ServerEvents:WaitForChild("game_finished", 15)
    if not finishEv then return end

    finishEv.OnClientEvent:Connect(function(resultData)
        if CURRENT_SESSION ~= getgenv().AA_Hub_Session then return end

        -- авто-стоп записи или воспроизведения макроса по результату матча
        if MacroState.IsRecording then
            local isWin = type(resultData) == "table" and resultData.victory == true
            stopRecording(isWin and "victory" or "defeat")
        end
        if MacroState.IsPlaying then
            MacroState.IsPlaying = false
            pcall(function()
                if PlayToggle and PlayToggle.Set then PlayToggle:Set(false) end
            end)
        end

        task.wait(1.2)
        if Config.SendMatchResults then
            sendMatchWebhook(resultData)
        end
        task.wait(0.6)
        local isWin = type(resultData) == "table" and resultData.victory == true
        local arenaStats = type(resultData) == "table" and resultData.arena_stats or nil
        local titleStr = (type(resultData) == "table" and tostring(resultData.title or "")) or ""
        local isArenaMatch = (type(arenaStats) == "table" and (arenaStats.floor_from ~= nil or arenaStats.floor ~= nil))
            or titleStr:lower():find("climb") ~= nil
            or ((Config.InArenaRun or getgenv().AA_InArenaRun) and game.PlaceId ~= 8304191830)

        if isArenaMatch then
            -- Сервер сам присылает этажи в arena_stats: floor_from — пройденный, floor — следующий.
            local floorFrom = tonumber(arenaStats and arenaStats.floor_from) or tonumber(arenaStats and arenaStats.match_floor) or tonumber(Config.ArenaFloor) or 1
            local floorNext = tonumber(arenaStats and arenaStats.floor) or (floorFrom + 1)
            local newFloor = isWin and floorNext or floorFrom
            if Config.ArenaFloor ~= newFloor then
                Config.ArenaFloor = newFloor
                saveConfig()
            end
        end

        if Config.AutoNextFloor and isArenaMatch then
            -- Floor Climb: set_game_finished_vote("replay") запускает СЛЕДУЮЩИЙ этаж в этом же матче
            -- (match_rematch_started -> _heavens_arena_floor = floor+1). В лобби уходить не нужно.
            if isWin then
                notify("Auto Next Floor", "Floor cleared! Starting Floor " .. tostring(Config.ArenaFloor), "chevrons-up", 4)
            else
                notify("Auto Next Floor", "Defeat - retrying Floor " .. tostring(Config.ArenaFloor), "rotate-ccw", 4)
            end
            local okV, resV = pcall(function()
                return Endpoints["set_game_finished_vote"]:InvokeServer("replay")
            end)
            dbg("arena next floor vote: " .. tostring(okV) .. " / " .. tostring(resV))
            if not okV or resV == false then
                -- fallback: выйти в лобби, авто-цикл заново откроет портал на нужный этаж
                setArenaPending(true)
                task.wait(0.4)
                pcall(function() Endpoints["set_game_finished_vote"]:InvokeServer("leave") end)
                task.wait(0.4)
                pcall(function() Endpoints["teleport_back_to_lobby"]:InvokeServer() end)
            end
        elseif Config.AutoNext and not isArenaMatch then
            -- Обычные (story/raid) матчи: "next_story" -> следующий акт/этап через match_rematch_started
            if isWin then
                notify("Match Finished", "Auto Next triggered", "skip-forward", 3)
                local okN, resN = pcall(function()
                    return Endpoints["set_game_finished_vote"]:InvokeServer("next_story")
                end)
                dbg("auto next vote next_story: " .. tostring(okN) .. " / " .. tostring(resN))
                if not okN or resN == false then
                    if Config.AutoReplay then
                        pcall(function() Endpoints["set_game_finished_vote"]:InvokeServer("replay") end)
                    elseif Config.AutoLeave then
                        pcall(function() Endpoints["set_game_finished_vote"]:InvokeServer("leave") end)
                        task.wait(0.4)
                        pcall(function() Endpoints["teleport_back_to_lobby"]:InvokeServer() end)
                    end
                end
            elseif Config.AutoReplay then
                notify("Match Finished", "Auto Replay triggered", "rotate-ccw", 3)
                pcall(function() Endpoints["set_game_finished_vote"]:InvokeServer("replay") end)
            elseif Config.AutoLeave then
                notify("Match Finished", "Returning to Lobby...", "log-out", 3)
                pcall(function() Endpoints["set_game_finished_vote"]:InvokeServer("leave") end)
                task.wait(0.4)
                pcall(function() Endpoints["teleport_back_to_lobby"]:InvokeServer() end)
            end
        elseif Config.AutoReplay then
            notify("Match Finished", "Auto Replay triggered", "rotate-ccw", 3)
            pcall(function() Endpoints["set_game_finished_vote"]:InvokeServer("replay") end)
            task.wait(0.4)
            pcall(function() Endpoints["request_auto_restart"]:InvokeServer() end)
            for _, obj in ipairs(PlayerGui:GetDescendants()) do
                if obj:IsA("TextButton") and obj.Visible and obj.Text:lower():find("replay") then
                    triggerButton(obj)
                end
            end
        elseif Config.AutoLeave then
            notify("Match Finished", "Returning to Lobby...", "log-out", 3)
            pcall(function() Endpoints["set_game_finished_vote"]:InvokeServer("leave") end)
            task.wait(0.4)
            pcall(function() Endpoints["teleport_back_to_lobby"]:InvokeServer() end)
            for _, obj in ipairs(PlayerGui:GetDescendants()) do
                if obj:IsA("TextButton") and obj.Visible and (obj.Text:lower():find("return") or obj.Text:lower():find("leave")) then
                    triggerButton(obj)
                end
            end
        end
    end)
end)

LocalPlayer.OnTeleport:Connect(function()
    -- NEW: не теряем записанные шаги при телепорте
    if MacroState.IsRecording then
        stopRecording("teleport")
    end
    saveConfig()
    queueAutoExec()
end)

task.delay(0.15, function()
    pcall(function()
        Window:SelectTab(1)
    end)
end)

dbg("script fully loaded")

