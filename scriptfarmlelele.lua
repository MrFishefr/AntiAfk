--[[
    Chasi's Macro

    GitHub loader:
      1. Replace SCRIPT_URL below with your raw GitHub URL:
         https://raw.githubusercontent.com/<user>/<repo>/main/Chasi_Macro.lua
      2. Upload THIS file to that repo (public).
      3. Run it once in the executor:
         loadstring(game:HttpGet("https://raw.githubusercontent.com/<user>/<repo>/main/Chasi_Macro.lua"))()

    After that the script re-queues itself on every teleport (queue_on_teleport),
    so no autoexec folder / loader file on the device is needed.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")

if getgenv().AA_Hub_Running_Job == game.JobId and game.JobId ~= "" then
    warn("[Chasi-DEBUG] Already injected in this server, skipping duplicate.")
    return
end
getgenv().AA_Hub_Running_Job = game.JobId

getgenv().AA_Hub_Session = (getgenv().AA_Hub_Session or 0) + 1
local CURRENT_SESSION = getgenv().AA_Hub_Session

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local Endpoints = ReplicatedStorage:WaitForChild("endpoints"):WaitForChild("client_to_server")
local ServerEvents = ReplicatedStorage:WaitForChild("endpoints"):WaitForChild("server_to_client")
local DEBUG = true
local function dbg(msg) if DEBUG then print("[Chasi-DEBUG] " .. tostring(msg)) end end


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
local MACRO_FOLDER = "Chasi Macro"
local CONFIG_FILE = "Chasi Macro/config.json"
local LEGACY_MACRO_FOLDER = "CustomMacroHub"
local LEGACY_CONFIG_FILE = "CustomMacroHub_Config.json"

if makefolder and isfolder and not isfolder(MACRO_FOLDER) then
    makefolder(MACRO_FOLDER)
end

-- миграция со старой папки CustomMacroHub (если есть)
if readfile and writefile and isfile then
    if isfile(LEGACY_CONFIG_FILE) and not isfile(CONFIG_FILE) then
        pcall(function()
            local oldData = readfile(LEGACY_CONFIG_FILE)
            if oldData and #oldData > 0 then
                writefile(CONFIG_FILE, oldData)
            end
        end)
    end
    if listfiles and isfolder and isfolder(LEGACY_MACRO_FOLDER) then
        pcall(function()
            for _, f in ipairs(listfiles(LEGACY_MACRO_FOLDER)) do
                local clean = tostring(f):gsub(string.char(92), "/")
                local n = clean:match("([^/]+%.json)$")
                if n then
                    local newPath = MACRO_FOLDER .. "/" .. n
                    if not isfile(newPath) then
                        local okR, content = pcall(readfile, f)
                        if okR and content then
                            pcall(writefile, newPath, content)
                        end
                    end
                end
            end
        end)
    end
end

local Config = {
    AutoGoldShop = false,
    AutoClaimAll = false,
    AutoSummon = false,
    SummonMode = "10x",
    SelectedBanners = {Legacy = true},
    EquippedTeamCache = {},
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
    AutoLeaveArenaDefeat = true,
    SwapToFightOnDefeat = true,
    AutoLeave = false,
    InArenaRun = false,
    Render3D = true,
    AutoExecEnabled = true,
    SelectedMacro = "",
    AutoPlayMacro = false,
    WebhookURL = "",
    SendMatchResults = false,
    SendMatchScreenshot = true,
    WebhookWins = 0,
    WebhookLosses = 0,
    WebhookGames = 0,
    MaxZoom = 128,
    AntiAFK = false,
    HideName = false,
    RemoteCommandURL = "https://raw.githubusercontent.com/MrFishefr/AntiAfk/main/remotectl.txt",
    DiscordWebhookURL = "https://discord.com/api/webhooks/1428455694905901176/QAJ3RP8dUxCTKjxDL7rP5ZV_q0ThB575Bl9AQDAdqwsscG7r4aUi3om_HjnqDlItDKKR",
    AutoUpdateScript = true,
    DiscordControlEnabled = true,

    -- Play Priority (цикл по списку режимов с собственными макросами)
    AutoPlayPriority = false,
    PriorityList = {},              -- { {mode="Misty Village (CRD)", stage="Misty Village (Day Stage)", macro="...", plays=1, matchmaking=false}, ... }
    PriorityIndex = 1,              -- текущий элемент списка
    PriorityPlaysLeft = 0,          -- осталось сыграть в текущем элементе
    PriorityLap = 0,                -- сколько полных кругов прошло

    -- макро по умолчанию для каждого режима (задаётся в Macro tab)
    MacroPerMode = {},

    -- Misty Village / Summer tabs
    AutoJoinMisty = false,
    MistyStageName = "",
    MistyMacro = "",
    MistyMatchmaking = false,
    AutoJoinSummer = false,
    SummerStageName = "",
    SummerMacro = "",
    SummerMatchmaking = false
}

local function saveConfig()
    if writefile then
        pcall(function()
            if makefolder and isfolder and not isfolder(MACRO_FOLDER) then
                makefolder(MACRO_FOLDER)
            end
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
if Config.ArenaMode == "Floor Replay" then
    Config.ArenaMode = "Fight" -- старое значение "Floor Replay" = повтор пройденного этажа (Fight)
end
-- чистим устаревший флаг автозапуска арены (например, если Auto Join Selected Arena Mode выключен)
if not Config.AutoArenaJoin and not Config.AutoNextFloor then
    Config.PendingArenaStart = false
end
getgenv().AA_PendingArenaStart = Config.PendingArenaStart
dbg("config loaded")

-- авто-сейв конфига (на случай изменений настроек вне колбэков / перед вылетом)
task.spawn(function()
    while CURRENT_SESSION == getgenv().AA_Hub_Session do
        task.wait(30)
        if CURRENT_SESSION ~= getgenv().AA_Hub_Session then break end
        saveConfig()
    end
end)

-- ==========================================
-- 0.1 GITHUB LOADER + AUTO-EXEC ON TELEPORT (единый для всех телепортов)
-- ==========================================
dbg("section 0.1: github loader")
local SCRIPT_URL = "https://raw.githubusercontent.com/MrFishefr/AntiAfk/refs/heads/main/scriptfarmlelele.lua"

-- этот код выполнится в новом job/place после телепорта
local function buildLoaderCode()
    return table.concat({
        "task.wait(1)",
        "repeat task.wait(0.5) until game:IsLoaded()",
        "task.wait(0.5)",
        "local url = " .. string.format("%q", SCRIPT_URL),
        "local ok, err = pcall(function()",
        '    loadstring(game:HttpGet(url .. "?t=" .. tostring(os.time())))()',
        "end)",
        'if not ok then warn("[Chasi Macro] reload failed: " .. tostring(err)) end',
    }, "\n")
end

local function queueAutoExec()
    if not Config.AutoExecEnabled then return false end
    if SCRIPT_URL:find("ТВОЙ_НИК") then return false end
    local qot = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
    if not qot then
        dbg("autoexec: queue_on_teleport не поддерживается экзекьютором")
        return false
    end
    local ok = pcall(qot, buildLoaderCode())
    dbg("autoexec armed: " .. tostring(ok))
    return ok
end

queueAutoExec() -- ставим в очередь при каждом запуске скрипта (в каждом job/place)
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
    MatchEnded = false,
    RecordedSteps = {},
    OnStepLogged = nil
}

local MACRO_WHITELIST = {
    spawn_unit = true,
    upgrade_unit_ingame = true,
    set_auto_upgrade = true,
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

-- Кэш арена-дефенсов: arena_stock_1/2 и arena_wall из события defense_units_changed.
-- unit_uuid меняется на каждый новый матч/спавн, поэтому макро хранит СЛОТ, а uuid берёт актуальный.
local arenaStockCache = {}
local function refreshArenaStock(payload)
    if type(payload) ~= "table" then return end
    for slotName, info in pairs(payload) do
        if type(info) == "table" then
            arenaStockCache[tostring(slotName)] = {
                uuid = tostring(info.unit_uuid or info.uuid or ""),
                item_id = tostring(info.item_id or ""),
                used = info.used,
                cap = info.item_cap
            }
        end
    end
end
task.spawn(function()
    local ev = ServerEvents:WaitForChild("defense_units_changed", 20)
    if ev then
        ev.OnClientEvent:Connect(function(...)
            local payload = ({...})[1]
            refreshArenaStock(payload)
        end)
    end
    -- повторно запрашиваем магазин арены, чтобы получить свежие слоты (в лобби или перед матчем)
    task.spawn(function()
        task.wait(5)
        pcall(function()
            local shop = Endpoints:FindFirstChild("get_arena_shop")
            if shop then refreshArenaStock(shop:InvokeServer()) end
        end)
    end)
end)

-- По uuid дефенса находим слот арены (arena_stock_1 и т.п.)
local function arenaSlotForUuid(uuid)
    if type(uuid) ~= "string" then return nil end
    for slot, info in pairs(arenaStockCache) do
        if info and info.uuid == uuid then return slot end
    end
    return nil
end

-- Актуальный uuid для слота (на момент проигрывания)
local function arenaUuidForSlot(slot)
    local info = arenaStockCache[tostring(slot)]
    return info and info.uuid or nil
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
                    -- Для spawn_unit в арене: unit_uuid меняется каждый матч, поэтому вместо uuid сохраняем слот
                    local stepExtra = nil
                    if rName == "spawn_unit" and type(args[1]) == "string" and args[1]:match("^{") then
                        local slot = arenaSlotForUuid(args[1])
                        if slot then
                            stepExtra = { arenaSlot = slot }
                        end
                    end
                    local step = {
                        remote = rName,
                        cost = cost,
                        args = sArgs
                    }
                    if stepExtra then
                        step.arenaSlot = stepExtra.arenaSlot
                    end
                    table.insert(MacroState.RecordedSteps, step)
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
    Folder = "Chasi Macro",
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
local TabEvents   = Window:Tab({Title = "Heaven Stadium",   Icon = "trophy"})
local TabMisty    = Window:Tab({Title = "Misty Village", Icon = "landmark"})
local TabSummer   = Window:Tab({Title = "Summer Event", Icon = "sun"})
local TabPriority = Window:Tab({Title = "Play Priority", Icon = "list-ordered"})
local TabGame     = Window:Tab({Title = "Game",     Icon = "gamepad-2"})
local TabMacro    = Window:Tab({Title = "Macro",    Icon = "cpu"})
local TabWebhook  = Window:Tab({Title = "Webhook",  Icon = "webhook"})
local TabMisc     = Window:Tab({Title = "Misc",     Icon = "sliders"})
local TabSettings = Window:Tab({Title = "Settings", Icon = "settings"})

-- Перезапуск хаба из GitHub-исходника (используется remote-командой "reload" и авто-апдейтом)
local reloadInProgress = false
local function reloadHubFromGit()
    if reloadInProgress then return end
    reloadInProgress = true
    notify("Reload", "Reloading hub from GitHub...", "refresh-cw", 3)
    pcall(function() saveConfig() end)
    task.wait(0.3)
    getgenv().AA_Hub_Session = (getgenv().AA_Hub_Session or 0) + 1
    getgenv().AA_Hub_Running_Job = nil
    task.wait(0.3)
    local ok, body = pcall(function()
        return HttpService:GetAsync(SCRIPT_URL .. "?t=" .. tostring(os.time()), true)
    end)
    if ok and type(body) == "string" and #body > 100 then
        dbg("reload: fetched " .. #body .. " bytes, executing fresh copy")
        pcall(function() Window:Destroy() end)
        local fn, err = loadstring(body)
        if fn then
            local res, e2 = pcall(fn)
            if not res then dbg("reload exec error: " .. tostring(e2)) end
        else
            dbg("reload loadstring error: " .. tostring(err))
            reloadInProgress = false
        end
    else
        dbg("reload: failed to fetch, keeping current instance")
        reloadInProgress = false
    end
end

-- Проверка: изменился ли скрипт на GitHub. Если да — перезагружаемся.
-- Вызывается из авто-апдейт-цикла (раз в 60с) и после конца матча в арене.
local function checkHubUpdate()
    if not Config.AutoUpdateScript or reloadInProgress then return end
    local ok, body = pcall(function()
        return HttpService:GetAsync(SCRIPT_URL .. "?t=" .. tostring(os.time()), true)
    end)
    if not ok or type(body) ~= "string" or #body < 100 then return end
    local sig = tostring(#body) .. ":" .. (body:sub(#body - 60))
    local lastSig = getgenv().AA_HubSourceSig
    if type(lastSig) ~= "string" or lastSig == "" then
        getgenv().AA_HubSourceSig = sig -- первая проверка = база
        return
    end
    if sig ~= lastSig then
        dbg("auto-update: new hub version detected (" .. #body .. " bytes)")
        notify("Remote", "New hub version found on GitHub - updating...", "refresh-cw", 5)
        getgenv().AA_HubSourceSig = sig
        task.spawn(function() task.wait(1.0) reloadHubFromGit() end)
    end
end

-- вызов проверки через N секунд (используется после game_finished)
local function scheduleHubUpdateCheck(delaySec)
    task.spawn(function()
        task.wait(delaySec or 5)
        if CURRENT_SESSION ~= getgenv().AA_Hub_Session then return end
        checkHubUpdate()
    end)
end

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

local ArenaFloorPara
local function updateArenaFloorDisplay()
    if ArenaFloorPara and ArenaFloorPara.SetDesc then
        local maxFloor = tonumber(Config.ArenaFloor) or 1
        pcall(function()
            ArenaFloorPara:SetDesc("Floor: " .. tostring(maxFloor) .. " (auto: current / max available) • Fight/Training floor: " .. tostring(math.max(1, maxFloor - 1)))
        end)
    end
end

local function setArenaFloorDetected(n, source)
    n = tonumber(n)
    if not n or n < 1 then return end
    if Config.ArenaFloor ~= n then
        Config.ArenaFloor = n
        saveConfig()
        updateArenaFloorDisplay()
        dbg("arena floor detected (" .. tostring(source) .. "): " .. tostring(n))
    end
end

-- Активный скан максимального открытого этажа игрока.
-- Работает даже из лобби (PlaceId 8304191830): get_arena_floor_modifiers() возвращает
-- массив [1..N], где N = макс этаж (подтверждено дампами: у игрока с max 5 -> 5 записей, с max 6 -> 6).
local function scanArenaFloor(rescan)
    if not Endpoints then return end
    -- 1) основной источник: get_arena_floor_modifiers
    local ok1, res1 = safeInvoke("get_arena_floor_modifiers")
    if ok1 and type(res1) == "table" then
        local maxId = 0
        for k, v in pairs(res1) do
            local n = tonumber(k)
            if n and n > maxId then maxId = n end
        end
        if maxId > 1 then
            setArenaFloorDetected(maxId, "scan:get_arena_floor_modifiers")
            return maxId
        end
    end
    -- 2) фолбэк: рекурсивный обход get_arena_tv_board / get_arena_auto
    local function findFloorKey(tbl, depth)
        depth = depth or 0
        if type(tbl) ~= "table" or depth > 4 then return nil end
        for _, k in ipairs({"f", "floor", "max_floor", "best_floor", "current_floor", "floor_max", "highest_floor", "floor_count"}) do
            local v = tbl[k]
            if type(v) == "number" and v > 0 then return v end
        end
        for _, v in pairs(tbl) do
            if type(v) == "table" then
                local r = findFloorKey(v, depth + 1)
                if r then return r end
            end
        end
        return nil
    end
    for _, name in ipairs({ "get_arena_tv_board", "get_arena_auto", "get_arena_saved_boost" }) do
        local okS, rS = safeInvoke(name)
        if okS and type(rS) == "table" then
            local f = findFloorKey(rS)
            if f then
                setArenaFloorDetected(f, "scan:" .. name)
                return f
            end
        end
    end
    return nil
end

local function getArenaPortalArgs()
    local mode = "climb"
    local floorNum = tonumber(Config.ArenaFloor) or 1
    if Config.ArenaMode == "Survival" then
        mode = "survival"
    elseif Config.ArenaMode == "Training" then
        -- Training = повтор пройденного этажа (max_available - 1)
        mode = "training"
        floorNum = math.max(1, floorNum - 1)
    elseif Config.ArenaMode == "Fight" then
        -- Fight = бой на пройденном этаже (max_available - 1), replay перезапускает тот же этаж
        mode = "fight"
        floorNum = math.max(1, floorNum - 1)
    end -- "Floor Climb" -> climb с max доступным этажом
    return {
        mode = mode,
        floor = floorNum,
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
-- autoStart=true — после перехода в арене автоматически открыть портал (для Auto Join Selected Arena Mode).
local function enterArenaLobby(autoStart)
    local now = tick()
    if getgenv().AA_LastArenaEnter and (now - getgenv().AA_LastArenaEnter) < 15 then
        return false
    end
    getgenv().AA_LastArenaEnter = now
    setArenaPending(autoStart and true or false)
    dbg("arena_lobby_enter(1, false) -> teleport to arena job (autoStart=" .. tostring(autoStart) .. ")")
    safeInvoke("arena_lobby_enter", 1, false)
    return true
end

local function teleportToHeavensStadium()
    notify("Heaven's Stadium", "Opening portal to Heaven's Stadium...", "trophy", 3)
    task.spawn(function()
        local loc = getArenaLocation()
        dbg("teleportToHeavensStadium: loc=" .. tostring(loc))
        if loc == "arena" then
            notify("Heaven's Stadium", "You are already in Heaven's Stadium", "navigation", 3)
        elseif loc == "lobby" then
            -- только телепорт в арену, без авто-открытия портала/старта матча
            enterArenaLobby(false)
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

local ArenaModeDropdown
ArenaModeDropdown = SecArena:Dropdown({
    Title = "Arena Mode",
    Values = {"Floor Climb", "Fight", "Training", "Survival"},
    Value = (Config.ArenaMode == "Fight" or Config.ArenaMode == "Training" or Config.ArenaMode == "Survival") and Config.ArenaMode or "Floor Climb",
    Callback = function(val)
        Config.ArenaMode = parseDropVal(val)
        saveConfig()
    end
})

-- Свап режима хард-кодом (держит UI-дропдаун в актуальном состоянии)
local function setArenaModeUI(mode)
    Config.ArenaMode = mode
    saveConfig()
    pcall(function()
        if ArenaModeDropdown and ArenaModeDropdown.Select then
            ArenaModeDropdown:Select(mode)
        end
    end)
    notify("Arena Mode", "Switched to " .. tostring(mode), "shuffle", 3)
end

ArenaFloorPara = SecArena:Paragraph({
    Title = "Current Floor (auto, not editable)",
    Desc = "Floor: " .. tostring(Config.ArenaFloor or 1) .. " (auto: current / max available floor)"
})

SecArena:Button({
    Title = "Rescan Arena Floor",
    Desc = "Rebuilds max floor from get_arena_floor_modifiers (fixes floor=1 after config reset)",
    Icon = "search",
    Callback = function()
        local f = scanArenaFloor(true)
        if f then
            notify("Heaven's Stadium", "Max floor scanned: " .. tostring(f), "check-circle", 3)
        else
            notify("Heaven's Stadium", "Scan failed — make sure you're in a Heaven's Stadium lobby/job", "triangle-alert", 4)
        end
    end
})

-- Авто-определение текущего/максимального доступного этажа игрока (вписывать вручную нельзя).
-- Подписываемся на сердца события + активно сканим (работает даже из лобби благодаря get_arena_floor_modifiers),
-- чтобы после сброса config.json (ArenaFloor=1) этаж восстанавливался автоматически.
task.spawn(function()
    local changedEv = ServerEvents:WaitForChild("heavens_arena_changed", 20)
    if changedEv then
        changedEv.OnClientEvent:Connect(function(data)
            if type(data) ~= "table" then return end
            local f = tonumber(data.f) or tonumber(data.floor) or tonumber(data.b)
            if f then setArenaFloorDetected(f, "heavens_arena_changed") end
        end)
    end

    -- первый активный скан через несколько секунд после старта (из лобби тоже работает)
    local function rescanUntilGood()
        local attempts = 0
        while CURRENT_SESSION == getgenv().AA_Hub_Session and attempts < 12 do
            attempts = attempts + 1
            local f = scanArenaFloor(true)
            if f or ((tonumber(Config.ArenaFloor) or 1) > 1) then
                -- этаж уже известен/найден
                dbg("arena floor ok: " .. tostring(Config.ArenaFloor) .. " (attempt " .. attempts .. ")")
                return
            end
            task.wait(5)
        end
    end
    task.spawn(rescanUntilGood)

    -- периодический скан каждые 60с, пока этаж не определится (после сброса конфига)
    task.spawn(function()
        task.wait(60)
        while CURRENT_SESSION == getgenv().AA_Hub_Session do
            if (tonumber(Config.ArenaFloor) or 1) <= 1 then
                scanArenaFloor(true)
            end
            task.wait(120)
        end
    end)
end)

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

SecArena:Toggle({
    Title = "Auto Leave on Defeat",
    Desc = "If you lose once in arena (Floor Climb/Fight) - automatically leave to Heaven's Stadium lobby",
    Icon = "log-out",
    Value = Config.AutoLeaveArenaDefeat,
    Callback = function(v)
        Config.AutoLeaveArenaDefeat = v
        saveConfig()
    end
})

SecArena:Toggle({
    Title = "Swap to Fight on Defeat",
    Desc = "After a Floor Climb loss -> switch Arena Mode to Fight (replays max-1 floor)",
    Icon = "shuffle",
    Value = Config.SwapToFightOnDefeat,
    Callback = function(v)
        Config.SwapToFightOnDefeat = v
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
-- 7.5 MISTY VILLAGE + SUMMER EVENT + PLAY PRIORITY
-- ==========================================
dbg("section 7.5: misty village / summer / play priority")

-- Общий запуск этапа джойнером (mode = ключ RAW_JOINER_DB, stageName - отображаемое имя)
local function startJoinerStage(mode, stageId, stageName, useMM, macroName)
    Config.JoinMode = mode
    Config.JoinMapId = stageId
    Config.JoinMapName = stageName
    Config.AutoMatchmaking = toboolean(useMM)
    if macroName and macroName ~= "" and macroName ~= "None" then
        Config.SelectedMacro = macroName
        if not Config.AutoPlayMacro then
            Config.AutoPlayMacro = true
        end
    elseif type(Config.MacroPerMode) == "table" and Config.MacroPerMode[mode] and Config.MacroPerMode[mode] ~= "" then
        Config.SelectedMacro = Config.MacroPerMode[mode]
    end
    saveConfig()
    if game.PlaceId == 8304191830 then
        Config.AutoJoin = true
        saveConfig()
        task.spawn(runJoinStep)
    else
        -- не лобби: значит уже в катке или в арена-лобби, просто ждём
        dbg("startJoinerStage: not in main lobby (place=" .. tostring(game.PlaceId) .. ")")
    end
end

local function toboolean(v)
    if v == true or v == false then return v end
    return v == "true" or v == "yes" or v == 1 or v == "1" or v == "On"
end

local function getAllMacrosToArray()
    local arr = {"None"}
    for _, m in ipairs(getMacros()) do arr[#arr + 1] = m end
    return arr
end

-- ---------- 7.5.1 MISTY VILLAGE ----------
local SecMisty = TabMisty:Section({Title = "Misty Village (Swordsmith Village)", Opened = true})
local mistyStages = RAW_JOINER_DB["Misty Village (CRD)"] or {}
local mistyStageNames = {}
for _, st in ipairs(mistyStages) do mistyStageNames[#mistyStageNames + 1] = st.name end

SecMisty:Paragraph({
    Title = "Misty Village",
    Desc = "Day / Night / Blood Moon stages + Misty Tower. Earns Stadium Tickets. Launches from the main lobby.",
})

SecMisty:Dropdown({
    Title = "Misty Stage",
    Values = mistyStageNames,
    Value = Config.MistyStageName or mistyStageNames[1] or "",
    Callback = function(val)
        Config.MistyStageName = parseDropVal(val)
        saveConfig()
    end
})

SecMisty:Dropdown({
    Title = "Misty Macro",
    Values = getAllMacrosToArray(),
    Value = Config.MistyMacro or "None",
    Callback = function(val)
        Config.MistyMacro = parseDropVal(val)
        if type(Config.MacroPerMode) == "table" then
            Config.MacroPerMode["Misty Village (CRD)"] = Config.MistyMacro
        end
        saveConfig()
    end
})

SecMisty:Toggle({
    Title = "Auto Matchmaking (Misty)",
    Desc = "On = matchmaking, Off = solo",
    Icon = "users",
    Value = toboolean(Config.MistyMatchmaking),
    Callback = function(v)
        Config.MistyMatchmaking = v
        saveConfig()
    end
})

SecMisty:Button({
    Title = "Start Misty Village",
    Icon = "landmark",
    Callback = function()
        local stName = Config.MistyStageName or mistyStageNames[1]
        local stId = getStageIdByName("Misty Village (CRD)", stName)
        notify("Misty Village", "Starting " .. tostring(stName) .. "...", "landmark", 3)
        startJoinerStage("Misty Village (CRD)", stId, stName, Config.MistyMatchmaking, Config.MistyMacro)
    end
})

SecMisty:Toggle({
    Title = "Auto Join Misty Village",
    Desc = "Re-queues Misty Village from lobby on loop",
    Icon = "repeat",
    Value = Config.AutoJoinMisty,
    Callback = function(v)
        Config.AutoJoinMisty = v
        saveConfig()
        if v then
            Config.JoinMode = "Misty Village (CRD)"
            if not Config.JoinMapId or not RAW_JOINER_DB[Config.JoinMode] then
                local st = (RAW_JOINER_DB["Misty Village (CRD)"] or {})[1]
                if st then
                    Config.JoinMapId = st.id
                    Config.JoinMapName = st.name
                end
            end
            Config.AutoJoin = true
            saveConfig()
            task.spawn(runJoinStep)
        end
    end
})

-- ---------- 7.5.2 SUMMER EVENT ----------
local SecSummer = TabSummer:Section({Title = "Summer Event (Summer Hunt)", Opened = true})
local summerStages = {}
for _, st in ipairs(RAW_JOINER_DB["Special Events"] or {}) do
    if st.id:find("summer") then summerStages[#summerStages + 1] = st end
end
local summerStageNames = {}
for _, st in ipairs(summerStages) do summerStageNames[#summerStageNames + 1] = st.name end
if #summerStageNames == 0 then summerStageNames[1] = "Summer Event: Summer Hunt" end

SecSummer:Paragraph({
    Title = "Summer Event",
    Desc = "Summer Hunt + Portal. Launches from the main lobby. Earns Pearls & Tickets.",
})

SecSummer:Dropdown({
    Title = "Summer Stage",
    Values = summerStageNames,
    Value = Config.SummerStageName or summerStageNames[1] or "",
    Callback = function(val)
        Config.SummerStageName = parseDropVal(val)
        saveConfig()
    end
})

SecSummer:Dropdown({
    Title = "Summer Macro",
    Values = getAllMacrosToArray(),
    Value = Config.SummerMacro or "None",
    Callback = function(val)
        Config.SummerMacro = parseDropVal(val)
        if type(Config.MacroPerMode) == "table" then
            Config.MacroPerMode["Special Events"] = Config.SummerMacro
        end
        saveConfig()
    end
})

SecSummer:Toggle({
    Title = "Auto Matchmaking (Summer)",
    Desc = "On = matchmaking, Off = solo",
    Icon = "users",
    Value = toboolean(Config.SummerMatchmaking),
    Callback = function(v)
        Config.SummerMatchmaking = v
        saveConfig()
    end
})

SecSummer:Button({
    Title = "Start Summer Event",
    Icon = "sun",
    Callback = function()
        local stName = Config.SummerStageName or summerStageNames[1]
        local stId = getStageIdByName("Special Events", stName)
        notify("Summer Event", "Starting " .. tostring(stName) .. "...", "sun", 3)
        startJoinerStage("Special Events", stId, stName, Config.SummerMatchmaking, Config.SummerMacro)
    end
})

SecSummer:Toggle({
    Title = "Auto Join Summer Event",
    Desc = "Re-queues Summer Event from lobby on loop",
    Icon = "repeat",
    Value = Config.AutoJoinSummer,
    Callback = function(v)
        Config.AutoJoinSummer = v
        saveConfig()
        if v then
            local st = (summerStages or {})[1] or {id = "summer2_event", name = "Summer Event: Summer Hunt"}
            Config.JoinMode = "Special Events"
            Config.JoinMapId = st.id
            Config.JoinMapName = st.name
            Config.AutoJoin = true
            saveConfig()
            task.spawn(runJoinStep)
        end
    end
})

-- ---------- 7.5.3 PLAY PRIORITY ----------
local SecPriority = TabPriority:Section({Title = "Auto Play Priority (Loop)", Opened = true})

local PriorityState = {
    running = false,
    token = 0,
    currentIdx = 1,
    playsLeft = 0
}

local priorityStatusPara
local function priorityStatusText()
    local list = Config.PriorityList or {}
    local cur = list[PriorityState.currentIdx] or list[Config.PriorityIndex] or list[1]
    local label = cur and (tostring(cur.stage or cur.mode or "?") .. (cur.macro and cur.macro ~= "" and (" [" .. cur.macro .. "]") or "")) or "(empty list)"
    return string.format("List: %d | Now: %s | Plays left: %s | Lap: %s",
        #list, label, tostring(PriorityState.playsLeft), tostring(Config.PriorityLap or 0))
end
local function updatePriorityStatus()
    if priorityStatusPara and priorityStatusPara.SetDesc then
        pcall(function() priorityStatusPara:SetDesc(priorityStatusText()) end)
    end
end

SecPriority:Paragraph({
    Title = "How it works",
    Desc = "Add modes below (each with its own macro / plays / matchmaking). When enabled, the script plays each mode N matches, then moves to the next, then wraps to the first forever.",
})

local SecPriorityList = TabPriority:Section({Title = "Priority List", Opened = true})

local function priorityListDesc()
    local list = Config.PriorityList or {}
    if #list == 0 then return "(empty — add modes below)" end
    local parts = {}
    for i, e in ipairs(list) do
        parts[#parts + 1] = string.format("%d. %s x%s (%s)%s", i, tostring(e.stage or "?"), tostring(e.plays or 1),
            toboolean(e.matchmaking) and "MM" or "solo", (e.macro and e.macro ~= "" and (" [" .. e.macro .. "]") or ""))
    end
    return table.concat(parts, " | ")
end

local priorityListPara
SecPriorityList:Paragraph({
    Title = "Current Priority List",
    Desc = priorityListDesc(),
})
priorityListPara = SecPriorityList:Paragraph({Title = " ", Desc = " "})

local function refreshPriorityListUI()
    if priorityListPara and priorityListPara.SetDesc then
        pcall(function() priorityListPara:SetDesc(priorityListDesc()) end)
    end
    updatePriorityStatus()
end

local function priorityAddEntry(mode, stageName, macro, plays, mm)
    if type(Config.PriorityList) ~= "table" then Config.PriorityList = {} end
    local stId = getStageIdByName(mode, stageName)
    Config.PriorityList[#Config.PriorityList + 1] = {
        mode = mode,
        stage = stageName,
        stageId = stId,
        macro = macro or "",
        plays = tonumber(plays) or 1,
        matchmaking = toboolean(mm)
    }
    saveConfig()
    refreshPriorityListUI()
end

local function priorityRemoveLast()
    local list = Config.PriorityList or {}
    if #list > 0 then
        table.remove(list, #list)
        saveConfig()
        refreshPriorityListUI()
    end
end

-- формат строки для добавления: "Режим | Этап | Макро | Кол-во | MM(1/0)"
local priorityAddInput
SecPriorityList:Input({
    Title = "Add entry (format)",
    Placeholder = 'Misty Village (CRD) | Misty Village (Day Stage) | MyMacro | 3 | 0',
    Callback = function(val)
        local okData = tostring(val)
        local modeName, stageName, macroName, playsStr, mmStr = okData:match("^%s*(.-)%s*|%s*(.-)%s*|%s*(.-)%s*|%s*(%d+)%s*|%s*(%d+)%s*$")
        local mode = modeName or (RAW_JOINER_DB and next(RAW_JOINER_DB) and (function() for k in pairs(RAW_JOINER_DB) do return k end end)() or "Story")
        local stage = stageName or (mode and (RAW_JOINER_DB[mode] or {})[1] and (RAW_JOINER_DB[mode])[1].name or "Misty Village (Day Stage)")
        if not stageName then
            -- упрощённый формат: "Этап | Макро | Кол-во" для текущего режима джойнера
            local s2, m2, p2, mm2 = okData:match("^%s*(.-)%s*|%s*(.-)%s*|%s*(%d+)%s*|%s*(%d+)%s*$")
            if s2 then
                stage = s2; macroName = m2; playsStr = p2; mmStr = mm2
                mode = Config.JoinMode or "Story"
            else
                notify("Play Priority", "Invalid format. Use: Mode | Stage | Macro | Plays | MM(0/1)", "triangle-alert", 5)
                return
            end
        end
        priorityAddEntry(mode, stage, macroName or "None", tonumber(playsStr) or 1, mmStr and mmStr ~= "0" and mmStr ~= "false")
        notify("Play Priority", "Added: " .. tostring(stage), "check-circle", 3)
    end
})

SecPriorityList:Button({
    Title = "Add Current Joiner Mode",
    Desc = "Adds whatever is selected in Joiner tab (Story/Misty/Summer) with its macro",
    Icon = "plus",
    Callback = function()
        local m = Config.JoinMode or "Story"
        local stName = Config.JoinMapName or Config.JoinMapId or "Planet Greenie (Namek)"
        local defMacro = (type(Config.MacroPerMode) == "table" and Config.MacroPerMode[m]) or Config.MistyMacro or Config.SummerMacro or Config.SelectedMacro
        priorityAddEntry(m, stName, defMacro or "None", 1, Config.AutoMatchmaking)
        notify("Play Priority", "Added current joiner mode.", "check-circle", 3)
    end
})

SecPriorityList:Button({
    Title = "Remove Last Entry",
    Icon = "minus",
    Callback = function()
        priorityRemoveLast()
    end
})

SecPriorityList:Button({
    Title = "Clear List",
    Icon = "trash-2",
    Callback = function()
        Config.PriorityList = {}
        Config.PriorityIndex = 1
        Config.PriorityLap = 0
        saveConfig()
        refreshPriorityListUI()
        notify("Play Priority", "List cleared.", "trash-2", 3)
    end
})

-- Loop: скажем PriorityManager в фоне обрабатывает лист независимо от UI
local priorityLoopRunning = false
local function priorityStop()
    priorityLoopRunning = false
    PriorityState.token = PriorityState.token + 1
    Config.AutoPlayPriority = false
    saveConfig()
    updatePriorityStatus()
end

local function priorityStart()
    local list = Config.PriorityList or {}
    if #list == 0 then
        notify("Play Priority", "Priority list is empty!", "triangle-alert", 4)
        return false
    end
    priorityLoopRunning = true
    PriorityState.token = PriorityState.token + 1
    local myToken = PriorityState.token
    Config.AutoPlayPriority = true
    if type(Config.PriorityIndex) ~= "number" or Config.PriorityIndex < 1 or Config.PriorityIndex > #list then
        Config.PriorityIndex = 1
    end
    PriorityState.currentIdx = Config.PriorityIndex or 1
    PriorityState.playsLeft = 0
    saveConfig()
    updatePriorityStatus()

    task.spawn(function()
        while priorityLoopRunning and myToken == PriorityState.token and CURRENT_SESSION == getgenv().AA_Hub_Session do
            local listNow = Config.PriorityList or {}
            if #listNow == 0 then
                priorityStop()
                return
            end
            -- цикл: если индекс вышел за пределы — вернуться к первому (бесконечно по кругу)
            if PriorityState.currentIdx > #listNow then
                PriorityState.currentIdx = 1
                Config.PriorityIndex = 1
                Config.PriorityLap = (tonumber(Config.PriorityLap) or 0) + 1
                saveConfig()
                updatePriorityStatus()
            end
            local entry = listNow[PriorityState.currentIdx]
            if not entry then
                priorityStop()
                return
            end
            -- устанавливаем конфиг джойнера на этот режим
            Config.PriorityIndex = PriorityState.currentIdx
            Config.JoinMode = entry.mode or "Story"
            Config.JoinMapId = entry.stageId or getStageIdByName(entry.mode, entry.stage) or "namek"
            Config.JoinMapName = entry.stage or "?"
            local useMM = toboolean(entry.matchmaking)
            Config.AutoMatchmaking = useMM
            if entry.macro and entry.macro ~= "" and entry.macro ~= "None" then
                Config.SelectedMacro = entry.macro
            elseif type(Config.MacroPerMode) == "table" and Config.MacroPerMode[entry.mode] then
                Config.SelectedMacro = Config.MacroPerMode[entry.mode]
            end
            Config.AutoJoin = true
            Config.AutoPlayMacro = Config.SelectedMacro and Config.SelectedMacro ~= "" and Config.SelectedMacro ~= "None"
            saveConfig()
            if PriorityState.playsLeft <= 0 then
                PriorityState.playsLeft = tonumber(entry.plays) or 1
                saveConfig()
                updatePriorityStatus()
            end
            notify("Play Priority", string.format("Now: %s (%d/%d) plays left %d", tostring(entry.stage), PriorityState.currentIdx, #listNow, PriorityState.playsLeft), "list-ordered", 4)
            dbg("priority -> mode=" .. tostring(entry.mode) .. " stage=" .. tostring(entry.stage) .. " playsLeft=" .. tostring(PriorityState.playsLeft))

            -- ждём нахождения в лобби и запускаем джойнер
            local startedMatch = false
            local idleTicks = 0
            while priorityLoopRunning and myToken == PriorityState.token and CURRENT_SESSION == getgenv().AA_Hub_Session do
                task.wait(2)
                if not priorityLoopRunning or myToken ~= PriorityState.token then break end
                if game.PlaceId == 8304191830 then
                    if not joinInProgress then
                        task.spawn(runJoinStep)
                    end
                else
                    -- уже не в мейн-лобби = матч/арена идёт; ждём game_finished чтобы уменьшить playsLeft
                    startedMatch = true
                    idleTicks = 0
                end
                -- если долго ничего (упал в лобби без матча) — 60 тиков * 2с = 2 мин профильтровать
                idleTicks = idleTicks + 1
                if startedMatch and idleTicks > 600 then
                    dbg("priority: match stuck, re-queuing from lobby")
                    startedMatch = false
                    idleTicks = 0
                end
                if PriorityState.playsLeft <= 0 then
                    break
                end
            end
            if not priorityLoopRunning or myToken ~= PriorityState.token then break end
            -- переходим к следующему режиму
            PriorityState.currentIdx = PriorityState.currentIdx + 1
            Config.PriorityIndex = PriorityState.currentIdx
            saveConfig()
            updatePriorityStatus()
        end
        -- конец цикла
        priorityLoopRunning = false
        Config.AutoPlayPriority = false
        saveConfig()
        updatePriorityStatus()
        dbg("play priority loop finished")
    end)
    return true
end

-- перехват конца матча: уменьшаем playsLeft текущего элемента приоритета
local function priorityOnMatchEnd()
    if Config.AutoPlayPriority and priorityLoopRunning and Config.PriorityList and #(Config.PriorityList or {}) > 0 then
        PriorityState.playsLeft = (tonumber(PriorityState.playsLeft) or 0) - 1
        if PriorityState.playsLeft <= 0 then
            dbg("priority: entry finished plays, moving to next")
        end
        saveConfig()
        updatePriorityStatus()
    end
end

local SecPriorityControl = TabPriority:Section({Title = "Control", Opened = true})

SecPriorityControl:Toggle({
    Title = "Auto Play Priority",
    Desc = "Enables the infinite priority loop",
    Icon = "toggle-right",
    Value = Config.AutoPlayPriority,
    Callback = function(v)
        if v then
            local ok = priorityStart()
            if not ok then
                task.defer(function()
                    pcall(function()
                        if PlayToggle and PlayToggle.Set then PlayToggle:Set(false) end
                    end)
                end)
            end
        else
            priorityStop()
        end
    end
})

priorityStatusPara = SecPriorityControl:Paragraph({
    Title = "Priority Status",
    Desc = priorityStatusText(),
})

SecPriorityControl:Button({
    Title = "Force Next Mode",
    Desc = "Skips the current mode and moves to the next",
    Icon = "skip-forward",
    Callback = function()
        PriorityState.playsLeft = 0
        if Config.AutoPlayPriority then
            pcall(function() Endpoints["set_game_finished_vote"]:InvokeServer("leave") end)
            pcall(function() Endpoints["teleport_back_to_lobby"]:InvokeServer() end)
        end
        updatePriorityStatus()
    end
})

refreshPriorityListUI()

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

-- ==========================================
-- 9.0 IMPORT / EXPORT / EQUIP MACRO UNITS
-- ==========================================
dbg("section 9.0: import/export/equip macro units")

local EXPORT_FOLDER = "Chasi Macro/exports"
if makefolder and isfolder and not isfolder(EXPORT_FOLDER) then
    pcall(function() makefolder(EXPORT_FOLDER) end)
end

-- Экспорт выбранного макроса: копия файла в Chasi Macro/exports/<name>.json + читаемый текст в workspace
local function exportMacro(name)
    name = tostring(name or "")
    if readfile and writefile and name ~= "" and name ~= "None" then
        local clean = tostring(name):gsub(string.char(92), "/"):match("([^/]+)$") or name
        local srcPath = MACRO_FOLDER .. "/" .. clean .. ".json"
        if isfile and isfile(srcPath) then
            local ok, body = pcall(readfile, srcPath)
            if ok and body and body ~= "" then
                pcall(function()
                    if makefolder and not isfolder(EXPORT_FOLDER) then makefolder(EXPORT_FOLDER) end
                    writefile(EXPORT_FOLDER .. "/" .. clean .. ".json", body)
                end)
                notify("Macro Export", "Exported '" .. clean .. "' to exports folder", "package", 3)
                return true, EXPORT_FOLDER .. "/" .. clean .. ".json"
            else
                notify("Macro Export", "Cannot read source macro!", "triangle-alert", 3)
            end
        else
            notify("Macro Export", "Macro file not found: " .. tostring(srcPath), "triangle-alert", 3)
        end
    elseif name == "" or name == "None" then
        notify("Macro Export", "Select a macro to export first!", "triangle-alert", 3)
    end
    return false
end

-- Импорт: читает JSON из exports-папки (минимальную валидацию) и сохраняет как новый макрос
local function importMacro(name)
    name = tostring(name or "")
    if readfile and writefile then
        local clean = tostring(name):gsub(string.char(92), "/"):match("([^/]+)$") or name
        local candidates = {
            EXPORT_FOLDER .. "/" .. clean .. ".json",
            MACRO_FOLDER .. "/" .. clean .. ".json",
            clean:match("%.json$") and clean or (clean .. ".json")
        }
        for _, path in ipairs(candidates) do
            if isfile and isfile(path) then
                local ok, body = pcall(readfile, path)
                if ok and body and #body > 2 then
                    local okDec, data = pcall(HttpService.JSONDecode, HttpService, body)
                    if okDec and type(data) == "table" then
                        local targetName = clean:match("([^/]+)%.json$") or clean
                        pcall(function() writefile(MACRO_FOLDER .. "/" .. targetName .. ".json", body) end)
                        if MacroDropdown and MacroDropdown.Refresh then
                            pcall(function() MacroDropdown:Refresh(getMacros()) end)
                        end
                        notify("Macro Import", "Imported '" .. targetName .. "'", "file-down", 3)
                        return true, targetName
                    else
                        notify("Macro Import", "Invalid JSON in " .. tostring(path), "triangle-alert", 3)
                        return false
                    end
                end
            end
        end
        notify("Macro Import", "No macro file found at " .. tostring(clean), "triangle-alert", 3)
    end
    return false
end

-- Собираем uuid юнитов, используемых макросом (шаги spawn_unit с perm uuid этого игрока)
local function collectMacroUnitUuids(steps)
    local uuids = {}
    local seen = {}
    for _, st in ipairs(steps or {}) do
        if st and st.remote == "spawn_unit" and type(st.args) == "table" then
            local a1 = st.args[1]
            if type(a1) == "string" and a1:match("^{") then
                if not seen[a1] then seen[a1] = true; uuids[#uuids + 1] = a1 end
            end
        end
    end
    return uuids
end

-- Экипировка юнитов, используемых макросом: ищем карточку в PlayerTeam по uuid и кликаем Equip.
-- Fallback: ремоут equip_unit(uuid). Работает из лобби.
local function equipMacroUnits(macroName)
    macroName = tostring(macroName or "")
    if macroName == "" or macroName == "None" then
        notify("Macro", "Select a macro to equip units from!", "triangle-alert", 3)
        return false
    end
    local steps = loadMacro(macroName)
    local uuids = collectMacroUnitUuids(steps)
    if #uuids == 0 then
        notify("Macro", "No unit spawns found in this macro", "triangle-alert", 3)
        return false
    end
    notify("Macro", "Equipping " .. tostring(#uuids) .. " unit(s) from '" .. macroName .. "'...", "swords", 4)

    local equippedCount = 0
    local function clickEquipForUuid(targetUuid)
        -- вариант 1: ремоут equip_unit(uuid) пробуем несколько сигнатур в pcall
        local eq = Endpoints:FindFirstChild("equip_unit")
        if eq then
            for _, args in ipairs({
                { targetUuid },
                { targetUuid, false },
                { targetUuid, true }
            }) do
                local okRes, res = pcall(function() return eq:InvokeServer(unpack(args)) end)
                if okRes and res ~= nil and res ~= false then
                    equippedCount = equippedCount + 1
                    dbg("equip via remote: " .. targetUuid .. " -> " .. tostring(res))
                    return true
                end
            end
        end
        -- вариант 2: поиск карточки в PlayerTeam GUI с этим uuid
        for _, btn in ipairs(PlayerGui:GetDescendants()) do
            pcall(function()
                local found = false
                for _, n in ipairs({ "unit_uuid", "uuid", "UnitUUID", "_unit_uuid" }) do
                    local attr = btn:GetAttribute(n)
                    if attr == targetUuid then found = true break end
                end
                if not found and btn:FindFirstChild("unit_uuid") then
                    local v = btn:FindFirstChild("unit_uuid")
                    if v and v.Value == targetUuid then found = true end
                end
                if found and btn:IsA("GuiButton") then
                    triggerButton(btn)
                    equippedCount = equippedCount + 1
                end
            end)
        end
        return false
    end

    for i, uuid in ipairs(uuids) do
        pcall(function() clickEquipForUuid(uuid) end)
        task.wait(0.4)
    end
    notify("Macro", "Equip done: " .. tostring(equippedCount) .. "/" .. tostring(#uuids) .. " units handled", equippedCount > 0 and "check-circle" or "triangle-alert", 4)
    return equippedCount > 0
end

SecMacro:Button({
    Title = "Export Selected Macro",
    Desc = "Copies the selected macro .json into 'Chasi Macro/exports'",
    Icon = "package",
    Callback = function()
        exportMacro(Config.SelectedMacro)
    end
})

SecMacro:Button({
    Title = "Import Macro",
    Desc = "Loads <name>.json from 'Chasi Macro/exports' (or .json path) as a new macro",
    Icon = "file-down",
    Callback = function()
        local okImp = false
        -- пробуем импортировать из exports если там ровно один новый файл
        if listfiles and isfolder and isfolder(EXPORT_FOLDER) then
            local files = listfiles(EXPORT_FOLDER)
            if #files == 1 then
                local f = tostring(files[1]):gsub(string.char(92), "/"):match("([^/]+)$")
                okImp = importMacro(f)
            elseif #files == 0 then
                notify("Macro Import", "No .json files in exports folder", "triangle-alert", 3)
            else
                notify("Macro Import", "Multiple files in exports — rename one, or type name in Import field", "triangle-alert", 4)
            end
        else
            notify("Macro Import", "exports folder not readable — put a .json there manually", "triangle-alert", 3)
        end
        if not okImp then
            notify("Macro Import", "Open 'Chasi Macro/exports' and drop a macro .json to import it", "info", 4)
        end
    end
})

local importNameInput
SecMacro:Input({
    Title = "Import by name (.json in exports)",
    Placeholder = "my_macro.json",
    Callback = function(txt)
        importMacro(tostring(txt))
    end
})

SecMacro:Button({
    Title = "Equip Macro Units",
    Desc = "Equips the units used by the selected macro (uuid cards / equip_unit remote)",
    Icon = "swords",
    Callback = function()
        task.spawn(function() equipMacroUnits(Config.SelectedMacro) end)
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

local MacroPlayToken = 0

-- Бесконечное воспроизведение: каждый матч заново проходит шаги макроса.
local function beginMacroPlayback()
    if MacroState.IsPlaying then return true end
    if Config.SelectedMacro == "" or Config.SelectedMacro == "None" then
        return false, "Select a macro first!"
    end
    local firstSteps = loadMacro(Config.SelectedMacro)
    if #firstSteps == 0 then
        return false, "Selected macro is empty!"
    end
    MacroState.IsPlaying = true
    MacroState.MatchEnded = false
    MacroPlayToken = MacroPlayToken + 1
    local myToken = MacroPlayToken

    task.spawn(function()
        while MacroState.IsPlaying and CURRENT_SESSION == getgenv().AA_Hub_Session and myToken == MacroPlayToken do
            local steps = loadMacro(Config.SelectedMacro)
            if #steps == 0 then
                setMacroStatus("Macro is empty — playback stopped.")
                break
            end
            MacroState.MatchEnded = false

            for i, st in ipairs(steps) do
                if not MacroState.IsPlaying or MacroState.MatchEnded or CURRENT_SESSION ~= getgenv().AA_Hub_Session or myToken ~= MacroPlayToken then break end
                local reqCost = tonumber(st.cost) or 0
                if reqCost > 0 then
                    setMacroStatus(string.format("[Step %d/%d] Waiting for %d¥ -> %s", i, #steps, reqCost, st.remote))
                    while MacroState.IsPlaying and not MacroState.MatchEnded and CURRENT_SESSION == getgenv().AA_Hub_Session and myToken == MacroPlayToken and getCurrentYen() < reqCost do
                        task.wait(0.25)
                    end
                end
                if not MacroState.IsPlaying or MacroState.MatchEnded or CURRENT_SESSION ~= getgenv().AA_Hub_Session or myToken ~= MacroPlayToken then break end
                setMacroStatus(string.format("[EXEC %d/%d] %s", i, #steps, st.remote))
                local rem = Endpoints:FindFirstChild(st.remote)
                if rem then
                    local realArgs = deserializeVal(st.args)
                    -- Dynamics: для spawn_unit в арене подставляем актуальный uuid (меняется каждый матч)
                    if st.remote == "spawn_unit" and st.arenaSlot then
                        local freshUuid = arenaUuidForSlot(st.arenaSlot)
                        if freshUuid and type(realArgs[1]) == "string" then
                            local oldUuid = realArgs[1]
                            realArgs[1] = freshUuid
                            if oldUuid ~= freshUuid then
                                dbg("macro: swapped arena uuid " .. tostring(st.arenaSlot) .. " " .. oldUuid .. " -> " .. freshUuid)
                            end
                        end
                    end
                    pcall(function() rem:InvokeServer(unpack(realArgs)) end)
                end
                task.wait(0.35)
            end

            if not MacroState.IsPlaying or CURRENT_SESSION ~= getgenv().AA_Hub_Session or myToken ~= MacroPlayToken then break end

            if not MacroState.MatchEnded then
                setMacroStatus("All steps done. Waiting for match end...")
                while MacroState.IsPlaying and not MacroState.MatchEnded and CURRENT_SESSION == getgenv().AA_Hub_Session and myToken == MacroPlayToken do
                    task.wait(0.5)
                end
            end
            if not MacroState.IsPlaying or CURRENT_SESSION ~= getgenv().AA_Hub_Session or myToken ~= MacroPlayToken then break end

            setMacroStatus("Match ended. Waiting for next match...")
            while MacroState.IsPlaying and MacroState.MatchEnded and CURRENT_SESSION == getgenv().AA_Hub_Session and myToken == MacroPlayToken do
                task.wait(0.5)
            end
            if not MacroState.IsPlaying or CURRENT_SESSION ~= getgenv().AA_Hub_Session or myToken ~= MacroPlayToken then break end
            setMacroStatus("New match detected -> playing macro again")
            task.wait(1.0)
        end

        if myToken == MacroPlayToken then
            MacroState.IsPlaying = false
            MacroState.MatchEnded = false
        end
    end)
    return true
end

PlayToggle = SecMacro:Toggle({
    Title = "Play Macro (Money-Based)",
    Desc = "Infinite loop: runs the macro again every match; waits for Yen before each step",
    Icon = "play",
    Value = Config.AutoPlayMacro,
    Callback = function(v)
        if v then
            Config.AutoPlayMacro = true
            saveConfig()
            local ok, err = beginMacroPlayback()
            if not ok then
                Config.AutoPlayMacro = false
                saveConfig()
                notify("Macro", err or "Cannot start macro", "triangle-alert", 3)
                task.defer(function()
                    pcall(function()
                        if PlayToggle and PlayToggle.Set then PlayToggle:Set(false) end
                    end)
                end)
            end
        else
            MacroState.IsPlaying = false
            MacroState.MatchEnded = false
            MacroPlayToken = MacroPlayToken + 1
            Config.AutoPlayMacro = false
            saveConfig()
            setMacroStatus("Playback stopped.")
        end
    end
})

-- Авто-возобновление после загрузки/телепорта: если Play включён, макрос сам стартует в матче.
-- Раньше тут был одноразовый запуск через 2с c проверкой PlaceId ~= 8304191830, но арена-лобби
-- тоже имеет PlaceId 8304191830 — поэтому после телепорта во флуры макрос молча не стартовал,
-- пока не переключить тогл. Теперь страж-цикл каждые 3с сам запускает макрос в матче.
task.spawn(function()
    task.wait(3)
    while CURRENT_SESSION == getgenv().AA_Hub_Session do
        task.wait(3)
        if Config.AutoPlayMacro and not MacroState.IsPlaying and not MacroState.IsRecording then
            -- стартуем только в боевом месте (Не в основных лобби 8304191830)
            if game.PlaceId ~= 8304191830 then
                local ok, err = beginMacroPlayback()
                if ok then
                    dbg("macro auto-resumed in match place " .. tostring(game.PlaceId))
                else
                    dbg("macro auto-resume failed: " .. tostring(err))
                end
            end
        end
    end
end)

-- Новый матч (rematch/replay) — снимаем флаг MatchEnded, чтобы цикл макроса запустился заново
task.spawn(function()
    for _, evName in ipairs({"match_rematch_ready", "replay_started"}) do
        local ev = ServerEvents:WaitForChild(evName, 20)
        if ev then
            ev.OnClientEvent:Connect(function()
                if CURRENT_SESSION ~= getgenv().AA_Hub_Session then return end
                if MacroState.MatchEnded then
                    MacroState.MatchEnded = false
                    dbg("macro: new match started (" .. evName .. ")")
                end
            end)
        end
    end
end)


-- ==========================================
-- 9.1 ТЕКУЩАЯ КОМАНДА (6 VIEWPORT ВО ВКЛАДКЕ MACRO)
-- ==========================================
dbg("section 9.1: team viewports")
local SecTeam = TabMacro:Section({Title = "Current Team Equipped:", Opened = true})
-- WindUI считает секцию раскрываемой только после добавления элемента через :Paragraph/:Button и т.п.,
-- поэтому создаём временный Paragraph, добавляем вьюпорты в Content и удаляем его.
local teamDummyPara = SecTeam:Paragraph({Title = " ", Desc = ""})

local teamViewports = {}
local lastTeamSig = ""

do
    local content = SecTeam.ElementFrame.Outline.Content
    local holder = Instance.new("Frame")
    holder.Name = "TeamViewports"
    holder.LayoutOrder = 9999
    holder.Size = UDim2.new(1, 0, 0, 252)
    holder.BackgroundTransparency = 1
    holder.Parent = content

    for i = 1, 6 do
        local col = (i - 1) % 3
        local row = math.floor((i - 1) / 3)
        local cell = Instance.new("Frame")
        cell.Name = "SlotCell" .. tostring(i)
        cell.Size = UDim2.new(1 / 3, -6, 0, 120)
        cell.Position = UDim2.new(col / 3, col * 6 + 3, 0, row * 126 + 2)
        cell.BackgroundTransparency = 1
        cell.Parent = holder

        local vp = Instance.new("ViewportFrame")
        vp.Name = "Viewport"
        vp.Size = UDim2.fromOffset(86, 86)
        vp.AnchorPoint = Vector2.new(0.5, 0)
        vp.Position = UDim2.new(0.5, 0, 0, 0)
        vp.BackgroundColor3 = Color3.fromRGB(26, 26, 32)
        vp.BackgroundTransparency = 0
        vp.BorderSizePixel = 0
        vp.Ambient = Color3.fromRGB(175, 175, 175)
        vp.LightColor = Color3.fromRGB(255, 255, 255)
        vp.LightDirection = Vector3.new(-1, -1, -1)
        vp.Parent = cell

        local vpCorner = Instance.new("UICorner")
        vpCorner.CornerRadius = UDim.new(0, 8)
        vpCorner.Parent = vp

        local vpStroke = Instance.new("UIStroke")
        vpStroke.Thickness = 1
        vpStroke.Color = Color3.fromRGB(70, 70, 85)
        vpStroke.Parent = vp

        local cam = Instance.new("Camera")
        cam.FieldOfView = 32
        cam.Parent = vp
        vp.CurrentCamera = cam

        local nameLbl = Instance.new("TextLabel")
        nameLbl.Name = "UnitName"
        nameLbl.Size = UDim2.new(1, 0, 0, 16)
        nameLbl.Position = UDim2.new(0, 0, 1, -30)
        nameLbl.BackgroundTransparency = 1
        nameLbl.Font = Enum.Font.GothamBold
        nameLbl.TextSize = 11
        nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
        nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
        nameLbl.Text = "Empty"
        nameLbl.Parent = cell

        local lvlLbl = Instance.new("TextLabel")
        lvlLbl.Name = "UnitLevel"
        lvlLbl.Size = UDim2.new(1, 0, 0, 14)
        lvlLbl.Position = UDim2.new(0, 0, 1, -15)
        lvlLbl.BackgroundTransparency = 1
        lvlLbl.Font = Enum.Font.Gotham
        lvlLbl.TextSize = 10
        lvlLbl.TextColor3 = Color3.fromRGB(170, 170, 185)
        lvlLbl.Text = ""
        lvlLbl.Parent = cell

        teamViewports[i] = { cell = cell, vp = vp, cam = cam, nameLbl = nameLbl, lvlLbl = lvlLbl }
    end

    if teamDummyPara and teamDummyPara.ParagraphFrame then
        pcall(function() teamDummyPara.ParagraphFrame:Destroy() end)
    end
    SecTeam.Expandable = true
    local okOpen, errOpen = pcall(function() SecTeam:Open(true) end)
    dbg("team section open: " .. tostring(okOpen) .. " " .. tostring(errOpen))
end

local function renderTeamViewports()
    local sg = PlayerGui:FindFirstChild("spawn_units")
    local lives = sg and sg:FindFirstChild("Lives")
    local frame = lives and lives:FindFirstChild("Frame")
    local unitsF = frame and frame:FindFirstChild("Units")

    local sigParts = {}
    for i = 1, 6 do
        local slot = unitsF and unitsF:FindFirstChild(tostring(i))
        local nameLbl = slot and slot:FindFirstChild("name")
        local okU, uuid = pcall(function() return slot and slot:GetAttribute("_equipped_frame_unit_uuid") end)
        table.insert(sigParts, tostring(i) .. ":" .. tostring(okU and uuid or nil) .. ":" .. tostring(nameLbl and nameLbl.Text))
    end
    local sig = table.concat(sigParts, "|")
    if sig == lastTeamSig then return end
    lastTeamSig = sig

    for i = 1, 6 do
        local tv = teamViewports[i]
        if tv then
            local slot = unitsF and unitsF:FindFirstChild(tostring(i))
            local nameLbl = slot and slot:FindFirstChild("name")
            local mainF = slot and slot:FindFirstChild("Main")
            local lvlLbl = mainF and mainF:FindFirstChild("Level")
            local nm = (nameLbl and nameLbl:IsA("TextLabel") and nameLbl.Text ~= "") and nameLbl.Text or "Empty"
            tv.nameLbl.Text = tostring(nm)
            tv.lvlLbl.Text = (lvlLbl and lvlLbl:IsA("TextLabel") and lvlLbl.Text ~= "") and ("Lv. " .. tostring(lvlLbl.Text)) or ""

            for _, ch in ipairs(tv.vp:GetChildren()) do
                if not ch:IsA("Camera") then ch:Destroy() end
            end

            local view = mainF and mainF:FindFirstChild("View")
            local wm = view and view:FindFirstChild("WorldModel")
            if wm then
                local okC, clone = pcall(function() return wm:Clone() end)
                if okC and clone then
                    clone.Parent = tv.vp
                    local minP = Vector3.new(math.huge, math.huge, math.huge)
                    local maxP = Vector3.new(-math.huge, -math.huge, -math.huge)
                    local found = false
                    for _, d in ipairs(clone:GetDescendants()) do
                        if d:IsA("BasePart") and d.Transparency < 1 then
                            found = true
                            local cf = d.CFrame
                            local p = cf.Position
                            local s = d.Size * 0.5
                            local rx = cf.RightVector * s.X
                            local uy = cf.UpVector * s.Y
                            local bz = cf.LookVector * s.Z
                            for _, ax in ipairs({-1, 1}) do
                                for _, ay in ipairs({-1, 1}) do
                                    for _, az in ipairs({-1, 1}) do
                                        local c = p + rx * ax + uy * ay + bz * az
                                        if c.X < minP.X then minP = Vector3.new(c.X, minP.Y, minP.Z) end
                                        if c.Y < minP.Y then minP = Vector3.new(minP.X, c.Y, minP.Z) end
                                        if c.Z < minP.Z then minP = Vector3.new(minP.X, minP.Y, c.Z) end
                                        if c.X > maxP.X then maxP = Vector3.new(c.X, maxP.Y, maxP.Z) end
                                        if c.Y > maxP.Y then maxP = Vector3.new(maxP.X, c.Y, maxP.Z) end
                                        if c.Z > maxP.Z then maxP = Vector3.new(maxP.X, maxP.Y, c.Z) end
                                    end
                                end
                            end
                        end
                    end
                    if found then
                        local center = (minP + maxP) * 0.5
                        local size = maxP - minP
                        local radius = math.max(size.X, size.Y, size.Z) * 0.5
                        if radius <= 0 then radius = 1 end
                        local fov = math.rad(tv.cam.FieldOfView)
                        local dist = (radius / math.tan(fov * 0.5)) * 1.08
                        local eye = center + Vector3.new(0, size.Y * 0.08, -dist)
                        tv.cam.CFrame = CFrame.lookAt(eye, center)
                    end
                end
            end
        end
    end
end

task.spawn(function()
    task.wait(1)
    while CURRENT_SESSION == getgenv().AA_Hub_Session do
        pcall(renderTeamViewports)
        task.wait(1.5)
    end
end)


-- ==========================================
-- 10. ВКЛАДКА WEBHOOK (СКРИНШОТ ЭКРАНА + КАСТОМНЫЕ ЭМОДЗИ)
-- ==========================================
dbg("section 10: Webhook tab")
local function captureMatchScreenshot()
    local baseName = "aa_match_result_" .. tostring(os.time())
    local tempName = baseName .. ".png"

    -- Актуальные методы скриншотов (2024-2025):
    --  * Solara / Xeno / Nihon / Calamari / Electron: глобальная screenshot() -> PNG-байты прямо в return (часто в getgenv)
    --  * Wave / Fusion: метод движка (wave.screenshot() / fusion.screenshot())
    --  * Synapse / Fluxus(legacy): (syn|fluxus).screenshot("name.png") -> пишет файл, возвращает путь или байты
    --  * Генерируем список кандидатов на лету: глобалы + getgenv + поля движков.
    local candidateSet = {}
    local function reg(fn, tag)
        if type(fn) == "function" then candidateSet[fn] = tostring(tag or "?") end
    end
    local engineGlobals = {
        "screenshot", "capturescreenshot", "takescreenshot", "captureScreenshot", "takeScreenshot",
        "CaptureScreenshot", "captureScreen", "getScreenshot", "printscreen", "ScreenShot"
    }
    for _, n in ipairs(engineGlobals) do
        reg(getgenv()[n], "getgenv." .. n)
        reg(_G[n], "global." .. n)
    end
    -- методы на известных объектах экзекьюторов
    for _, eng in ipairs({ syn, fluxus, krnl, solara, wave, xeno, nihon, calamari, electron, delta, swift, vape, hydra }) do
        if eng then
            for _, n in ipairs(engineGlobals) do
                reg(eng[n], "engine." .. n)
            end
        end
    end
    -- движки, лежащие в getgenv (Solara кладёт туда движок под своим именем)
    for _, name in ipairs({ "syn", "fluxus", "krnl", "solara", "wave", "xeno", "nihon", "calamari", "electron", "delta", "swift" }) do
        local eng = getgenv()[name] or _G[name]
        if eng and eng ~= game then
            for _, n in ipairs(engineGlobals) do
                reg(eng[n], "getgenv." .. name .. "." .. n)
            end
        end
    end

    local candidates = {}
    for fn, tag in pairs(candidateSet) do
        candidates[#candidates + 1] = { fn = fn, tag = tag }
    end
    -- известные прямые кандидаты на случай, если detection выше их не нашёл
    for _, fn in ipairs({ capturescreenshot, takescreenshot, captureScreenshot, screenshot, takeScreenshot, CaptureScreenshot, captureScreen, getScreenshot, printscreen }) do
        reg(fn, "direct")
    end
    for fn in pairs(candidateSet) do
        local exists = false
        for _, c in ipairs(candidates) do if c.fn == fn then exists = true break end end
        if not exists then candidates[#candidates + 1] = { fn = fn, tag = "direct" } end
    end

    local function readFileSafe(path)
        if readfile and isfile then
            local okF, exists = pcall(isfile, path)
            if okF and exists then
                local ok, bytes = pcall(readfile, path)
                if ok and bytes and #bytes > 100 then
                    return bytes
                end
            end
        end
        return nil
    end
    local function readTemp()
        local b = readFileSafe(tempName)
        if b then
            if delfile then pcall(delfile, tempName) end
            return b
        end
        return nil
    end
    local function waitTemp(sec)
        local waited = 0
        while waited < sec do
            local b = readTemp()
            if b then return b end
            task.wait(0.1)
            waited = waited + 0.1
        end
        return readTemp()
    end
    local function listAll()
        local out = {}
        if listfiles and isfolder then
            pcall(function()
                for _, f in ipairs(listfiles("")) do
                    table.insert(out, tostring(f))
                end
            end)
        end
        return out
    end
    local function findNewImageFile(before)
        local beforeSet = {}
        for _, p in ipairs(before) do beforeSet[p] = true end
        for _, p in ipairs(listAll()) do
            if not beforeSet[p] then
                local low = p:lower()
                if low:find("%.png$") or low:find("%.jpg$") or low:find("%.jpeg$") or low:find("screenshot") then
                    local b = readFileSafe(p)
                    if b then
                        dbg("screenshot: found new file " .. tostring(p) .. " (" .. tostring(#b) .. " bytes)")
                        return b
                    end
                end
            end
        end
        return nil
    end

    -- Перебираем все кандидаты: с именем файла, без, с таблицей {Name=...}
    for _, cand in ipairs(candidates) do
        local fn = cand.fn
        local beforeList = listAll()
        local attempts = {
            { "name", function() return fn(tempName) end },
            { "none", function() return fn() end },
            { "table", function() return fn({ Name = tempName, FileName = tempName }) end },
            { "named2", function() return fn(baseName) end }
        }
        local got = nil
        for _, at in ipairs(attempts) do
            if not got then
                local ok, res = pcall(at[2])
                dbg("screenshot: [" .. tostring(cand.tag) .. ":" .. at[1] .. "] -> ok=" .. tostring(ok) .. " type=" .. typeof(res))
                got = waitTemp(0.8) -- файл, записанный движком
                if not got and ok then
                    if type(res) == "string" and #res > 100 then
                        got = res
                    elseif type(res) == "table" then
                        if type(res.Content) == "string" and #res.Content > 100 then got = res.Content
                        elseif type(res.data) == "string" and #res.data > 100 then got = res.data end
                    end
                end
                if not got and ok and type(res) == "string" then
                    local bytes = readFileSafe(res)
                    if bytes then got = bytes end
                end
                if not got then
                    got = findNewImageFile(beforeList)
                end
                if got then
                    dbg("screenshot: captured via [" .. tostring(cand.tag) .. ":" .. at[1] .. "], " .. tostring(#got) .. " bytes")
                    return got
                end
            end
        end
    end
    dbg("screenshot: FAILED — no capture function or empty result. engine detected: syn=" .. tostring(syn ~= nil)
        .. " fluxus=" .. tostring(fluxus ~= nil)
        .. " solara=" .. tostring(solara ~= nil)
        .. " wave=" .. tostring(wave ~= nil)
        .. " xeno=" .. tostring(xeno ~= nil)
        .. " getgenv.screenshot=" .. tostring(getgenv().screenshot ~= nil)
        .. " _G.screenshot=" .. tostring(_G.screenshot ~= nil))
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
                -- оверхед AA: TextLabel "Level" = "51", TextLabel "LevelText" = "Lvl"
                if d.Name == "Level" and s:match("^%s*%d+%s*$") then
                    return tonumber(s), "overhead Level label"
                end
                if s:find("lv%.?%s*%d") or s:find("lvl") or s:find("level") then
                    local n = parseLevelText(t)
                    if n then return n, "billboard text '" .. t .. "'" end
                end
            end
        end
    end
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
    local level, xp, rebirth, intoXp, needXp = nil, nil, nil, nil, nil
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

    -- Формула уровня AA (проверена по дампу: lvl 50 -> 299/443 при xp 13431.67; lvl 51 -> 183/450 при xp 13758.33):
    --   нужно XP на переход L -> L+1: 100 + 7 * (L - 1)
    --   суммарно до уровня N: 100*(N-1) + 7*(N-1)*(N-2)/2
    if xp then
        local lvl = 1
        local remaining = xp
        local req = 100
        while remaining >= req and lvl < 100000 do
            remaining = remaining - req
            lvl = lvl + 1
            req = req + 7
        end
        level, intoXp, needXp = lvl, remaining, req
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
    return level, xp, rebirth, intoXp, needXp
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

-- Экипированная команда (6 слотов hotbar) читается из PlayerGui.spawn_units.Lives.Frame.Units.<slot>:
--   name (TextLabel) = имя юнита, Main.Level = уровень, Cost.text = цена,
--   атрибут _equipped_frame_unit_uuid = UUID юнита (он же уходит в spawn_unit("{uuid}", CFrame)).
-- get_player_team() в лобби возвращает nil, поэтому он не используется.
local function readHotbarTeam()
    local out = {}
    local sg = PlayerGui:FindFirstChild("spawn_units")
    local lives = sg and sg:FindFirstChild("Lives")
    local frame = lives and lives:FindFirstChild("Frame")
    local units = frame and frame:FindFirstChild("Units")
    if not units then return out end
    for _, slot in ipairs(units:GetChildren()) do
        local slotNum = tonumber(slot.Name)
        if slotNum then
            local nameLbl = slot:FindFirstChild("name")
            local mainF = slot:FindFirstChild("Main")
            local lvlLbl = mainF and mainF:FindFirstChild("Level")
            local costF = slot:FindFirstChild("Cost")
            local costLbl = costF and costF:FindFirstChild("text")
            local display = (nameLbl and nameLbl:IsA("TextLabel") and nameLbl.Text) or nil
            local lvl = (lvlLbl and lvlLbl:IsA("TextLabel") and lvlLbl.Text) or nil
            local cost = (costLbl and costLbl:IsA("TextLabel") and costLbl.Text) or nil
            local okA, uuid = pcall(function() return slot:GetAttribute("_equipped_frame_unit_uuid") end)
            uuid = okA and uuid or nil
            if (display and display ~= "") or uuid then
                table.insert(out, {
                    slot = slotNum,
                    name = (display and display ~= "") and display or "?",
                    level = lvl,
                    cost = cost,
                    uuid = uuid
                })
            end
        end
    end
    table.sort(out, function(a, b) return (a.slot or 0) < (b.slot or 0) end)
    return out
end

local function teamCacheEquals(a, b)
    local okA, ja = pcall(function() return HttpService:JSONEncode(a or {}) end)
    local okB, jb = pcall(function() return HttpService:JSONEncode(b or {}) end)
    return okA and okB and ja == jb
end

local function updateTeamCache(forceLog)
    local team = readHotbarTeam()
    if #team > 0 and not teamCacheEquals(team, Config.EquippedTeamCache) then
        Config.EquippedTeamCache = team
        saveConfig()
        local okJ, js = pcall(function() return HttpService:JSONEncode(team) end)
        dbg("equipped team updated: " .. (okJ and tostring(js) or "?"))
    elseif forceLog then
        dbg("hotbar team read: " .. tostring(#team) .. " slots")
    end
    return team
end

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
    local tickets  = fmtInt(statVal("_resourceArenaTickets"))
    if tickets == "0" or tickets == nil then
        -- arena_ticket может лежать в инвентаре (ValueBase counter) — ищем по игроку
        local tk = statVal("arena_ticket")
        tickets = (type(tk) == "number" and fmtInt(tk)) or "0"
    end
    local allRes = {}
    if st then
        for _, ch in ipairs(st:GetChildren()) do
            if ch.Name:match("^_resource") and ch:IsA("ValueBase") then
                local okV, vv = pcall(function() return ch.Value end)
                if okV and type(vv) == "number" then
                    allRes[#allRes + 1] = tostring(ch.Name:gsub("^_resource", "")) .. ": " .. fmtInt(vv)
                end
            end
        end
    end

    local E = {
        USER    = "👤",
        GEMS    = "💎",
        GOLD    = "🪙",
        TROPHY  = "🏆",
        CANDY   = "🍬",
        PEARL   = "🦪",
        WIN     = "🏆",
        LOSE    = "💀",
        WAVE    = "🌊",
        DMG     = "🔥",
        UNIT    = "⭐"
    }

    -- Экипированные юниты: напрямую из hotbar (spawn_units), иначе из кэша конфига (лобби)
    local teamList = readHotbarTeam()
    if #teamList > 0 then
        if not teamCacheEquals(teamList, Config.EquippedTeamCache) then
            Config.EquippedTeamCache = teamList
            saveConfig()
        end
    elseif type(Config.EquippedTeamCache) == "table" then
        teamList = Config.EquippedTeamCache
    end

    local unitsLines = {}
    for _, entry in ipairs(teamList or {}) do
        if type(entry) == "table" then
            local line = E.UNIT .. " " .. tostring(entry.name or "?")
            if entry.level and tostring(entry.level) ~= "" then
                line = line .. " (Lv. " .. tostring(entry.level) .. ")"
            end
            if entry.cost and tostring(entry.cost) ~= "" then
                line = line .. " • " .. tostring(entry.cost) .. "¥"
            end
            table.insert(unitsLines, line)
        elseif type(entry) == "string" then
            table.insert(unitsLines, E.UNIT .. " " .. entry)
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
    local lvl, xp, rebirth, intoXp, needXp = getPlayerLevelInfo()
    local lvlStr = lvl and fmtInt(lvl) or "n/a"
    if intoXp and needXp then
        lvlStr = lvlStr .. " (" .. tostring(math.floor(intoXp)) .. " / " .. tostring(math.floor(needXp)) .. " XP)"
    end
    local playerText = E.USER .. " " .. LocalPlayer.Name .. " (@" .. LocalPlayer.DisplayName .. ")\n"
        .. "Level: " .. lvlStr
        .. ((rebirth and rebirth > 0) and (" | Rebirth: " .. fmtInt(rebirth)) or "") .. "\n"
        .. "XP: " .. (xp and fmtInt(xp) or "?") .. " total\n"
        .. "Winrate: " .. string.format("%.1f%%", winrate) .. " (" .. tostring(wins) .. "W / " .. tostring(losses) .. "L / " .. tostring(totalGames) .. " games)\n"
        .. "Balance: " .. E.GEMS .. " " .. gems .. " | " .. E.GOLD .. " " .. gold .. " | " .. E.TROPHY .. " " .. trophies
        .. "\n" .. E.CANDY .. " " .. candies .. " | " .. E.PEARL .. " " .. pearls .. " | Legacy: " .. legacy
        .. "\n🎟️ Tickets: " .. tostring(tickets)
        .. (#allRes > 0 and ("\nResources: " .. table.concat(allRes, " • ") or "") or "")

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
            local boundary = "----ChasiMacroBoundary" .. tostring(math.random(100000, 999999))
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
            local res = httpRequest({
                Url = Config.WebhookURL,
                Method = "POST",
                Headers = {["Content-Type"] = "multipart/form-data; boundary=" .. boundary},
                Body = table.concat(bodyParts)
            })
            dbg("webhook multipart: status=" .. tostring(res and res.StatusCode) .. " body=" .. tostring(res and res.Body and tostring(res.Body):sub(1, 200)))
            if not res then
                local res2 = httpRequest({
                    Url = Config.WebhookURL,
                    Method = "POST",
                    Headers = {["Content-Type"] = "application/json"},
                    Body = payloadJson
                })
                dbg("webhook fallback json: status=" .. tostring(res2 and res2.StatusCode))
            end
        else
            local res = httpRequest({
                Url = Config.WebhookURL,
                Method = "POST",
                Headers = {["Content-Type"] = "application/json"},
                Body = payloadJson
            })
            dbg("webhook json: status=" .. tostring(res and res.StatusCode) .. " body=" .. tostring(res and res.Body and tostring(res.Body):sub(0, 200)))
        end
    end)
    return imgBytes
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
        local testImg = sendMatchWebhook({victory = true, wave = 50, title = "TEST"}, true)
        if testImg then
            notify("Webhook", "Test embed + screenshot sent!", "sparkles", 3)
        else
            notify("Webhook", "Test embed sent WITHOUT screenshot (see console [Chasi-DEBUG] screenshot)", "triangle-alert", 5)
        end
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

local antiAfkRunning = false
local function startAntiAfkMovement()
    if antiAfkRunning then return end
    antiAfkRunning = true
    task.spawn(function()
        local VIM = game:GetService("VirtualInputManager")
        local GuiService = game:GetService("GuiService")
        local keys = { Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D }
        local mx, my = 300, 200
        local scr = Vector2.new(1280, 720)
        local ticks = 0
        -- нажатие клавиши (несколько вариантов сигнатуры, чтобы работало на любом экзекьюторе)
        local function tapKey(kc, down)
            pcall(function() VIM:SendKeyEvent(kc, down, false, game) end)
            pcall(function() VIM:SendKeyEvent(kc, down, game) end)
            pcall(function() VIM:SendKeyEvent(down, kc, false, game) end)
        end
        while Config.AntiAFK and CURRENT_SESSION == getgenv().AA_Hub_Session do
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local root = hum and hum.Parent and hum.Parent:FindFirstChild("HumanoidRootPart")
            if hum and hum.Health > 0 and root then
                ticks = ticks + 1
                local before = root.Position
                -- 1) реальная клавиша движения (сбрасывает серверный idle-таймер)
                local k = keys[math.random(1, #keys)]
                tapKey(k, true)
                task.wait(0.05 + math.random() * 0.1)
                tapKey(k, false)
                -- 2) ходьба через Humanoid в случайном направлении
                local ang = math.random() * math.pi * 2
                pcall(function() hum:Move(Vector3.new(math.cos(ang), 0, math.sin(ang)), false) end)
                task.wait(0.12 + math.random() * 0.2)
                pcall(function() hum:Move(Vector3.zero, false) end)
                -- 3) прыжок — и клавишей Space, и напрямую
                if math.random() < 0.8 then
                    pcall(function() hum.Jump = true end)
                    pcall(function() if hum.Sit then hum.Sit = false end end)
                    tapKey(Enum.KeyCode.Space, true)
                    task.wait(0.07)
                    tapKey(Enum.KeyCode.Space, false)
                end
                -- 4) шевелим мышью (против кика за полную неактивность)
                mx = math.clamp(mx + math.random(-60, 60), 1, scr.X - 1)
                my = math.clamp(my + math.random(-40, 40), 1, scr.Y - 1)
                pcall(function() VIM:SendMouseMoveEvent(mx, my, game) end)
                task.wait(0.08 + math.random() * 0.2)
                -- если за цикл вообще не сдвинулись — тупо прыгаем чаще
                if math.random() < 0.35 and (root.Position - before).Magnitude < 1 then
                    pcall(function() hum.Jump = true end)
                    task.wait(0.1)
                end
                if ticks % 40 == 0 then
                    dbg("anti-afk tick " .. tostring(ticks) .. " (pos " .. tostring(math.round(root.Position.X)) .. ", " .. tostring(math.round(root.Position.Z)) .. ")")
                end
            else
                task.wait(0.4)
            end
        end
        antiAfkRunning = false
    end)
end

SecMisc:Toggle({
    Title = "Anti-AFK (Chaotic Walk & Jump)",
    Desc = "Real keypresses (WASD + Space) + Humanoid move + mouse wiggle — prevents AFK kick in any lobby/match",
    Icon = "activity",
    Value = Config.AntiAFK,
    Callback = function(v)
        Config.AntiAFK = v
        saveConfig()
        if v then startAntiAfkMovement() end
    end
})
if Config.AntiAFK then
    task.delay(1, startAntiAfkMovement)
end

SecMisc:Toggle({
    Title = "Hide Player Name",
    Desc = "Hides overhead nameplates & billboards",
    Icon = "eye-off",
    Value = Config.HideName,
    Callback = function(v) Config.HideName = v; saveConfig() end
})

-- forward-объявления для remote-контроля (секция 13 ниже, а кнопки Settings выше)
local notifyDiscord
local remoteCmdLast = ""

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

SecSettings:Paragraph({
    Title = "Remote Control (GitHub command file)",
    Desc = "Set Config.RemoteCommandURL (raw .txt on GitHub) and Config.DiscordWebhookURL in config.json OR in the Config table at the top of the .lua, then enable \"Remote Control\" toggle. Commands (last line of the file): status | start | stop | next | leave | reload | mode <Floor Climb/Fight/Training/Survival> | floor <N> | hordes on/off | arena on/off | team | cfg <key> <value> | help"
})

local RemoteCtrlToggle, RemoteUpdateToggle
RemoteCtrlToggle = SecSettings:Toggle({
    Title = "Remote Control (Command File)",
    Desc = "Reads commands from Config.RemoteCommandURL every 8s and replies to Discord webhook",
    Icon = "radio",
    Value = Config.DiscordControlEnabled,
    Callback = function(v)
        Config.DiscordControlEnabled = v
        saveConfig()
    end
})
RemoteUpdateToggle = SecSettings:Toggle({
    Title = "Auto-Update from GitHub",
    Desc = "Checks SCRIPT_URL every 60s and auto-reloads the hub when the file changes",
    Icon = "download",
    Value = Config.AutoUpdateScript,
    Callback = function(v)
        Config.AutoUpdateScript = v
        saveConfig()
    end
})
SecSettings:Button({
    Title = "Reload Hub from GitHub",
    Icon = "refresh-cw",
    Callback = function()
        reloadHubFromGit()
    end
})
SecSettings:Button({
    Title = "Test Discord Webhook",
    Icon = "webhook",
    Callback = function()
        local ok = notifyDiscord("Chasi Macro: webhook test OK ✅")
        notify("Webhook", ok and "Test message sent!" or "Webhook failed - check Config.DiscordWebhookURL", ok and "check-circle" or "triangle-alert", 4)
    end
})

-- ==========================================
-- 12. ФОНОВЫЕ ЦИКЛЫ (SUMMON, JOINER, HORDES, VOTE, ENDGAME)
-- ==========================================
dbg("section 12: background loops")

-- Кэшируем экипированную команду из hotbar-интерфейса spawn_units (чтобы вебхук в матче её точно знал)
task.spawn(function()
    task.wait(2)
    if CURRENT_SESSION == getgenv().AA_Hub_Session then
        pcall(updateTeamCache, true)
    end
end)
task.spawn(function()
    while task.wait(10) do
        if CURRENT_SESSION ~= getgenv().AA_Hub_Session then break end
        if game.PlaceId == 8304191830 then
            pcall(updateTeamCache)
        end
    end
end)

-- Обновляем кэш команды по событиям сервера (экипировка/снятие/реордер/override)
task.spawn(function()
    for _, evName in ipairs({"unit_equipped", "unit_unequipped", "equipped_units_reordered", "override_equipped_units", "loadout_slot_changed"}) do
        local ev = ServerEvents:WaitForChild(evName, 10)
        if ev then
            ev.OnClientEvent:Connect(function(...)
                if CURRENT_SESSION ~= getgenv().AA_Hub_Session then return end
                dbg("team event: " .. evName)
                task.delay(0.5, function()
                    pcall(updateTeamCache, true)
                end)
            end)
        end
    end
end)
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
            -- если Auto Join Selected Arena Mode выключен и нет pending — ничего не запускаем в арене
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
                    enterArenaLobby(true)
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
    while task.wait(2) do
        if CURRENT_SESSION ~= getgenv().AA_Hub_Session then break end
        local char = LocalPlayer.Character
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
            -- не останавливаем макрос: помечаем конец матча, после старта следующего макрос пойдёт по шагам заново
            MacroState.MatchEnded = true
            dbg("macro: match ended, waiting for next match")
        end

        -- Play Priority: при активном приоритете матч всегда завершаем выходом в лобби,
        -- чтобы циклический лист перешёл дальше (или на тот же режим пока playsLeft > 0)
        local priorityActive = Config.AutoPlayPriority and priorityLoopRunning
        if priorityActive then
            priorityOnMatchEnd()
            notify("Play Priority", "Match ended, returning to lobby for priority loop...", "list-ordered", 4)
            task.spawn(function()
                task.wait(0.8)
                pcall(function() Endpoints["set_game_finished_vote"]:InvokeServer("leave") end)
                task.wait(0.4)
                if game.PlaceId ~= 8304191830 then
                    pcall(function() Endpoints["teleport_back_to_lobby"]:InvokeServer() end)
                end
                for _ = 1, 6 do
                    task.wait(1.0)
                    if game.PlaceId == 8304191830 then break end
                    pcall(function() Endpoints["teleport_back_to_lobby"]:InvokeServer() end)
                end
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
            or titleStr:lower():find("fight") ~= nil
            or titleStr:lower():find("training") ~= nil
            or ((Config.InArenaRun or getgenv().AA_InArenaRun) and game.PlaceId ~= 8304191830)
        -- replay в арене: в Climb — следующий этаж, в Fight/Training — тот же этаж.
        -- Если сервер replay не даёт (например, после луза) — возвращает false, тогда выходим в лобби.

        local function leaveAndRepeatArena()
            -- выход в лобби: авто-цикл заново откроет портал на нужный этаж
            setArenaPending(true)
            task.wait(0.4)
            pcall(function() Endpoints["set_game_finished_vote"]:InvokeServer("leave") end)
            task.wait(0.4)
            pcall(function() Endpoints["teleport_back_to_lobby"]:InvokeServer() end)
            for _, obj in ipairs(PlayerGui:GetDescendants()) do
                if obj:IsA("TextButton") and obj.Visible then
                    local t = obj.Text:lower()
                    if t:find("return") or t:find("leave") then
                        triggerButton(obj)
                    end
                end
            end
        end

        if isArenaMatch then
            -- arena_stats.floor = актуальный max доступный этаж ПОСЛЕ матча:
            --   победа в Climb: floor_from=2, floor=3 (открыт следующий)
            --   победа в Fight/Training: floor_from==floor (этаж НЕ растёт; match_floor = floor-1)
            --   поражение в Fight: floor_from=6, floor=5 (опускает max на 1)
            local floorFrom = tonumber(arenaStats and arenaStats.floor_from) or tonumber(arenaStats and arenaStats.match_floor) or tonumber(Config.ArenaFloor) or 1
            local floorAfter = tonumber(arenaStats and arenaStats.floor)
            -- Победа: только Climb-подъём повышает max (floor > floor_from). Fight/Training победу не трогаем,
            -- иначе сервер (иногда возвращающий floor == match_floor) сдвигает Config.ArenaFloor на этаж вниз,
            -- и следующий Fight откроется на (новый max-1) вместо прежнего.
            local newFloor
            if isWin then
                if floorAfter and floorFrom and floorAfter > floorFrom then
                    newFloor = floorAfter
                else
                    newFloor = floorFrom -- победа без роста (Fight/Training): max не меняем
                end
            else
                newFloor = floorAfter or floorFrom -- поражение: max опускается на 1 (или остаётся)
            end
            if Config.ArenaFloor ~= newFloor then
                Config.ArenaFloor = newFloor
                saveConfig()
                updateArenaFloorDisplay()
                dbg("arena floor set after match: " .. tostring(newFloor) .. " (win=" .. tostring(isWin) .. " from=" .. tostring(floorFrom) .. " after=" .. tostring(floorAfter) .. ")")
            end
        end

        -- Автолив в лобби Heaven's Stadium при поражении в арене (1 луз = выходим в лобби)
        local arenaDefeatAutoLeave = isArenaMatch and (not isWin) and Config.AutoLeaveArenaDefeat
        local isClimbTitle = titleStr:lower():find("climb") ~= nil or (arenaStats and arenaStats.floor_from ~= nil and (arenaStats.floor_from or 0) > (arenaStats.floor or 0))
        if arenaDefeatAutoLeave then
            if Config.AutoNextFloor or Config.AutoReplay then
                setArenaPending(true) -- после возврата в лобби авто-цикл заново откроет портал с новым этажом
            end
            notify("Arena", "Defeat! Floor dropped to " .. tostring(Config.ArenaFloor) .. " — leaving to Heaven's Stadium lobby...", "log-out", 4)
            -- Свап режима: после луза в Floor Climb переключаемся на Fight
            -- (Fight играется на max-1, а после поражения этаж и так опущен — реплеи там стабильнее). 
            local switchedMode = false
            if Config.ArenaMode == "Floor Climb" and Config.SwapToFightOnDefeat then
                setArenaModeUI("Fight")
                switchedMode = true
            end
            task.spawn(function()
                task.wait(0.8)
                pcall(function() Endpoints["set_game_finished_vote"]:InvokeServer("leave") end)
                task.wait(0.5)
                if game.PlaceId ~= 8304191830 then
                    pcall(function() Endpoints["teleport_back_to_lobby"]:InvokeServer() end)
                end
                for _ = 1, 6 do
                    task.wait(1.0)
                    if game.PlaceId == 8304191830 then break end
                    pcall(function() Endpoints["teleport_back_to_lobby"]:InvokeServer() end)
                end
                if switchedMode and (Config.AutoNextFloor or Config.AutoReplay) then
                    -- возвращаемся в арену уже в Fight-режиме
                    task.wait(1.5)
                    if game.PlaceId == 8304191830 then
                        setArenaPending(true)
                        task.spawn(function() startArenaMode() end)
                    end
                end
            end)
        end

        if Config.AutoNextFloor and isArenaMatch then
            if isWin then
                notify("Auto Next Floor", "Floor finished! Replay -> next/same floor...", "chevrons-up", 4)
                local okV, resV = pcall(function()
                    return Endpoints["set_game_finished_vote"]:InvokeServer("replay")
                end)
                dbg("arena next floor vote: " .. tostring(okV) .. " / " .. tostring(resV))
                if not okV or resV == false then
                    leaveAndRepeatArena()
                end
            else
                -- Поражение: replay недоступен (сервер отвечает false и сам возвращает в лобби через ~7с).
                -- Max доступный этаж уже опущен на 1 (arena_stats.floor).
                if not arenaDefeatAutoLeave then
                    notify("Auto Next Floor", "Defeat! Floor dropped to " .. tostring(Config.ArenaFloor) .. " - returning to lobby...", "skull", 4)
                    setArenaPending(true)
                end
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
            if isArenaMatch then
                if isWin then
                    notify("Auto Replay", "Replay -> next/same floor...", "rotate-ccw", 4)
                    local okV, resV = pcall(function()
                        return Endpoints["set_game_finished_vote"]:InvokeServer("replay")
                    end)
                    dbg("arena auto replay vote: " .. tostring(okV) .. " / " .. tostring(resV))
                    if not okV or resV == false then
                        leaveAndRepeatArena()
                    end
                else
                    if not arenaDefeatAutoLeave then
                        notify("Auto Replay", "Defeat! Floor dropped to " .. tostring(Config.ArenaFloor) .. " - returning to lobby...", "skull", 4)
                        setArenaPending(true)
                    end
                end
            else
                notify("Match Finished", "Auto Replay triggered", "rotate-ccw", 3)
                pcall(function() Endpoints["set_game_finished_vote"]:InvokeServer("replay") end)
                task.wait(0.4)
                pcall(function() Endpoints["request_auto_restart"]:InvokeServer() end)
                for _, obj in ipairs(PlayerGui:GetDescendants()) do
                    if obj:IsA("TextButton") and obj.Visible and obj.Text:lower():find("replay") then
                        triggerButton(obj)
                    end
                end
            end
        elseif Config.AutoLeave and not arenaDefeatAutoLeave then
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

        -- после каждого матча проверяем, не вышла ли новая версия хаба на GitHub (арена = без телепорта)
        scheduleHubUpdateCheck(5)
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

-- ==========================================
-- 13. REMOTE CONTROL через командный файл на GitHub + AUTO-UPDATE
--     Настройка (в Настройках или в config.json):
--       Config.RemoteCommandURL = "https://raw.githubusercontent.com/MrFishefr/AntiAfk/main/remotectl.txt"
--       Config.DiscordWebhookURL = "https://discord.com/api/webhooks/..."
--     Команды пишутся в remotectl.txt (последняя строка = команда), с телефона в браузере:
--       status | start | stop | next | leave | reload
--       mode <Floor Climb|Fight|Training|Survival> | floor <N>
--       hordes on|off | arena on|off | team | cfg <ключ> <значение> | help
-- ==========================================
dbg("section 13: remote control")

notifyDiscord = function(text)
    local wh = Config.DiscordWebhookURL or ""
    if wh == "" then return false end
    local ok = pcall(function()
        HttpService:PostAsync(wh .. "?wait=1", HttpService:JSONEncode({
            content = tostring(text),
            username = "Chasi Macro"
        }), Enum.HttpContentType.ApplicationJson)
    end)
    return ok
end

local function readRemoteCommandFile()
    local url = Config.RemoteCommandURL or ""
    if url == "" then return "" end
    local ok, body = pcall(function()
        return HttpService:GetAsync(url, true)
    end)
    if not ok or type(body) ~= "string" then return "" end
    -- последняя непустая строка = активная команда
    local last = ""
    for line in body:gmatch("[^\r\n]+") do
        local t = line:match("^%s*(.-)%s*$") or ""
        if t ~= "" then last = t end
    end
    return last
end

local function removeRemoteCommand()
    -- команды однонаправленные (файл правим вручную) — помогает лишь повторный запуск той же команды
end

local function runRemoteCommand(cmd)
    cmd = (cmd or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if cmd == "" or cmd == remoteCmdLast then return end
    remoteCmdLast = cmd
    dbg("remote command: " .. cmd)
    local lower = string.lower(cmd)
    local reply = ""

    if lower == "help" then
        reply = "Commands: status, start, stop, next, leave, reload, mode X, floor N, hordes on/off, arena on/off, priority on/off, team, cfg key value"
    elseif lower == "status" then
        local mode = Config.ArenaMode or "Floor Climb"
        local floor = tostring(Config.ArenaFloor or 1)
        local mp = MacroState.IsPlaying and "PLAYING" or "idle"
        local mr = MacroState.IsRecording and "recording" or "not recording"
        local sess = game.PlaceId ~= 8304191830 and "IN MATCH" or "in lobby"
        reply = string.format("**Chasi Macro**\nSession: %s\nArena: %s / floor %s\nMacro: %s (%s)\nWins: %s | Losses: %s\nHordes: %s | AntiAFK: %s\nPlace: %s\nServer: %s",
            sess, mode, floor, mp, mr, Config.WebhookWins or 0, Config.WebhookLosses or 0,
            Config.AutoUseHordes or "On", Config.AntiAFK and "on" or "off",
            tostring(game.PlaceId), tostring(game.JobId):sub(1, 8))
    elseif lower == "start" or lower == "play" then
        local ok, err = beginMacroPlayback()
        reply = ok and "Macro started (infinite loop)." or ("Macro error: " .. tostring(err))
        if ok then notify("Remote", "Macro started from remote!", "play", 3) end
    elseif lower == "stop" or lower == "pause" then
        MacroState.IsPlaying = false
        MacroState.MatchEnded = false
        pcall(function() if PlayToggle and PlayToggle.Set then PlayToggle:Set(false) end end)
        setMacroStatus("Playback stopped remotely.")
        reply = "Macro stopped."
        notify("Remote", "Macro stopped from remote.", "stop", 3)
        saveConfig()
    elseif lower == "next" then
        Config.AutoNextFloor = true
        saveConfig()
        reply = "Auto Next Floor enabled. Waiting next match end..."
        notify("Remote", "Auto Next Floor enabled from remote.", "chevrons-up", 3)
    elseif lower == "leave" then
        reply = "Leaving to lobby..."
        pcall(function() Endpoints["set_game_finished_vote"]:InvokeServer("leave") end)
        task.wait(0.4)
        pcall(function() Endpoints["teleport_back_to_lobby"]:InvokeServer() end)
    elseif lower == "reload" then
        reply = "Reloading hub from GitHub..."
        notify("Remote", "Reloading hub from GitHub...", "refresh-cw", 3)
        task.spawn(function() task.wait(0.5) reloadHubFromGit() end)
    elseif lower:match("^mode%s+(.+)$") then
        local m = lower:match("^mode%s+(.+)$")
        local fixed = {
            ["floor climb"] = "Floor Climb", climb = "Floor Climb",
            ["fight"] = "Fight", fight = "Fight",
            ["training"] = "Training", training = "Training",
            ["survival"] = "Survival", survival = "Survival"
        }
        local mapped = fixed[m] or m
        if mapped == "Floor Climb" or mapped == "Fight" or mapped == "Training" or mapped == "Survival" then
            Config.ArenaMode = mapped
            saveConfig()
            reply = "Arena mode set to " .. mapped
        else
            reply = "Unknown mode: " .. m
        end
    elseif lower:match("^floor%s+(%d+)$") then
        local n = tonumber(lower:match("^floor%s+(%d+)$"))
        setArenaFloorDetected(n, "remote")
        reply = "Arena floor set to " .. tostring(n)
    elseif lower == "hordes on" then
        Config.AutoUseHordes = "On"; saveConfig()
        reply = "Hordes: On (skip hordes = Yes)"
    elseif lower == "hordes off" then
        Config.AutoUseHordes = "Off"; saveConfig()
        reply = "Hordes: Off (never skip = No)"
    elseif lower == "arena on" then
        Config.AutoArenaJoin = true; saveConfig()
        reply = "Arena auto-join enabled, re-entering..."
        setArenaPending(true)
    elseif lower == "arena off" then
        Config.AutoArenaJoin = false; Config.PendingArenaStart = false; saveConfig()
        reply = "Arena auto-join disabled."
    elseif lower == "priority on" then
        local okP = priorityStart()
        reply = okP and "Play Priority started." or "Play Priority: list is empty!"
        saveConfig()
        updatePriorityStatus()
    elseif lower == "priority off" then
        priorityStop()
        Config.AutoPlayPriority = false
        saveConfig()
        reply = "Play Priority stopped."
    elseif lower == "priority" or lower == "priority status" then
        reply = priorityStatusText()
    elseif lower:match("^priority add%s+(.+)$") then
        -- Формат: priority add Mode | stage | macro | plays | MM(0/1)
        local spec = cmd:match("^priority add%s+(.+)$")
        local m1, s1, mk, p1, mm1 = spec:match("^%s*(.-)%s*|%s*(.-)%s*|%s*(.-)%s*|%s*(%d+)%s*|%s*(%d+)%s*$")
        local modeName = m1 or Config.JoinMode or "Misty Village (CRD)"
        local stageName = s1 or (RAW_JOINER_DB[modeName] and RAW_JOINER_DB[modeName][1] and RAW_JOINER_DB[modeName][1].name) or "Misty Village (Day Stage)"
        priorityAddEntry(modeName, stageName, mk or "None", tonumber(p1) or 1, mm1 and mm1 ~= "0" and mm1 ~= "false")
        reply = "Priority added: " .. tostring(stageName) .. " x" .. tostring(p1 or 1)
        refreshPriorityListUI()
    elseif lower == "team" then
        pcall(updateTeamCache, true)
        local t = Config.EquippedTeamCache or {}
        local names = {}
        for i = 1, 6 do if t[i] then names[#names + 1] = tostring(t[i].name or t[i] or i) end end
        reply = "Team: " .. (#names > 0 and table.concat(names, ", ") or "(not equipped)")
    elseif lower:match("^cfg%s+(%S+)%s+(.+)$") then
        local k, v = cmd:match("^cfg%s+(%S+)%s+(.+)$")
        local old = Config[k]
        -- примитивная конвертация (число/true/false)
        local vv = v
        if v == "true" then vv = true
        elseif v == "false" then vv = false
        elseif tonumber(v) then vv = tonumber(v)
        end
        pcall(function()
            Config[k] = vv
        end)
        saveConfig()
        reply = "Config[" .. k .. "] = " .. tostring(vv) .. " (was: " .. tostring(old) .. ")"
    else
        reply = "Unknown command: " .. cmd .. " (try: help)"
    end

    if reply and reply ~= "" then
        notify("Remote", reply, "message-circle", 5)
        notifyDiscord(reply)
    end
end

task.spawn(function()
    task.wait(5)
    while CURRENT_SESSION == getgenv().AA_Hub_Session do
        if Config.DiscordControlEnabled then
            local cmd = readRemoteCommandFile()
            if cmd ~= "" then
                runRemoteCommand(cmd)
            end
        end
        task.wait(8)
    end
end)

-- AUTO-UPDATE: если файл на GitHub изменился — перезапускаем скрипт сам
task.spawn(function()
    task.wait(8)
    while CURRENT_SESSION == getgenv().AA_Hub_Session do
        checkHubUpdate()
        task.wait(60)
    end
end)

dbg("script fully loaded")

