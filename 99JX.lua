-- 基础服务定义
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

local function GetCamera()
    return Workspace.CurrentCamera
end

-- 安全加载 UI 库
local UI_Library_URL = "https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"
local Library
do
    local ok, src = pcall(function()
        return game:HttpGet(UI_Library_URL)
    end)
    if not ok or type(src) ~= "string" or src == "" then
        warn("[99Nights] WindUI 下载失败")
        return
    end
    local ok2, res = pcall(function()
        return loadstring(src)()
    end)
    if not ok2 or not res then
        warn("[99Nights] WindUI 加载失败: " .. tostring(res))
        return
    end
    Library = res
end

-- 创建窗口（无背景图、无蓝边框）
local Window = Library:CreateWindow({
    ["Folder"] = "MyTestHub",
    ["Title"] = "森林中的99夜",
    ["Author"] = "作者：无解",
    ["Icon"] = "rbxassetid://7734068321",
    HideSearchBar = false,
    User = {
        Enabled = true,
        Anonymous = false,
        Callback = function()
            local player = game.Players.LocalPlayer
            print("用户名: " .. player.Name)
            print("显示名: " .. player.DisplayName)
            print("用户ID: " .. player.UserId)
        end
    }
})

local function FindMainContainer()
    local container = nil
    if Window and Window.UIElements then
        container = Window.UIElements.Main or Window.UIElements.MainContainer
    end
    if not container then
        local root = game:GetService("CoreGui")
        local folder = root:FindFirstChild("MyTestHub") or root
        for _, v in ipairs(folder:GetDescendants()) do
            if v:IsA("Frame") and (v.Name == "Main" or v.Name == "MainFrame" or v.Name == "Window") then
                container = v
                break
            end
        end
    end
    return container
end

-- 兼容提示
local function Notify(text, duration)
    local ok = pcall(function()
        Window:Notify({
            Title = "提示",
            Content = text,
            Duration = duration or 2
        })
    end)
    if not ok then
        print("[99Nights] " .. tostring(text))
    end
end

-------------------------------------------------------------------------
-- 左侧栏 Tab
-------------------------------------------------------------------------
local Tab_Function = Window:Tab({ ["Locked"] = false, ["Title"] = " 功能" })
local Tab_Teleport = Window:Tab({ ["Locked"] = false, ["Title"] = " 传送" })
local Tab_Collect  = Window:Tab({ ["Locked"] = false, ["Title"] = " 收集" })

-- ============================================================
-- 核心逻辑
-- ============================================================
do
    local CONFIG = {
        LOG_KEYWORDS     = { "log" },
        CARROT_KEYWORDS  = { "carrot" },
        BERRY_KEYWORDS   = { "berry" },
        MEDICAL_KEYWORDS = { "bandage", "medkit" },
        RAWMEAT_KEYWORDS = { "morsel", "steak", "ribs", "mackerel", "salmon" },
        FUEL_KEYWORDS = {
            "log", "chair", "biofuel", "coal", "fuel canister", "oil barrel",
            "cultist king corpse", "alien corpse", "elite alien corpse",
            "wolf corpse", "alpha wolf corpse", "bear corpse",
            "super log", "purple fur tufts"
        },
        SCRAP_NAMES = {
            tyre = true,
            ["sheet metal"] = true,
            ["broken fan"] = true,
            bolt = true,
            ["old radio"] = true
        },
        KILL_RADIUS = 35,
        GATHER_ROUNDS = 6,
        GATHER_INTERVAL = 0.08,
        MAX_ITEM_SIZE = 25,
        CHOP_RANGE = 500,
    }

    local function getCharacter()
        local char = LocalPlayer.Character
        return char, char and char:FindFirstChild("HumanoidRootPart")
    end

    local function exactMatch(name, list)
        local low = string.lower(tostring(name or ""))
        for _, kw in ipairs(list) do
            if low == string.lower(kw) then return true end
        end
        return false
    end

    local function isPlayerObj(obj)
        local char = LocalPlayer.Character
        if char and (obj == char or obj:IsDescendantOf(char)) then return true end
        if Players:GetPlayerFromCharacter(obj) ~= nil then return true end
        local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
        if bp and (obj == bp or obj:IsDescendantOf(bp)) then return true end
        return false
    end

    local function getPart(obj)
        if not obj or not obj.Parent then return nil end
        if obj:IsA("BasePart") then return obj end
        if obj:IsA("Model") then
            return obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
        end
        return nil
    end

    local function triggerPickup(obj, part, root)
        if not part then return end
        pcall(function() part.CanTouch = true end)
        if type(firetouchinterest) == "function" then
            pcall(function() firetouchinterest(root, part, true) end)
            pcall(function() firetouchinterest(root, part, false) end)
        end
        if type(fireproximityprompt) == "function" then
            for _, d in ipairs(obj:GetDescendants()) do
                if d:IsA("ProximityPrompt") then
                    pcall(function() fireproximityprompt(d) end)
                end
            end
        end
        if type(fireclickdetector) == "function" then
            for _, d in ipairs(obj:GetDescendants()) do
                if d:IsA("ClickDetector") then
                    pcall(function() fireclickdetector(d) end)
                end
            end
        end
    end

    -- ============================================================
    -- 功能：无限血 / 无限耐力 / 杀戮光环
    -- ============================================================
    Tab_Function:Button({
        ["Title"] = "无限血",
        ["Callback"] = function()
            pcall(function()
                local damageRemote = ReplicatedStorage:WaitForChild("RemoteEvents"):WaitForChild("DamagePlayer")
                damageRemote:FireServer(-math.huge)
                Notify("无限血已激活", 2)
            end)
        end
    })

    local infStaminaConn = nil
    Tab_Function:Toggle({
        ["Title"] = "无限耐力",
        ["Callback"] = function(Enabled)
            if Enabled then
                local char = getCharacter()
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if hum then
                    if infStaminaConn then infStaminaConn:Disconnect() end
                    hum.WalkSpeed = 20
                    infStaminaConn = hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
                        if hum.WalkSpeed ~= 20 then
                            hum.WalkSpeed = 20
                        end
                    end)
                    Notify("无限耐力已激活", 2)
                end
            else
                if infStaminaConn then
                    infStaminaConn:Disconnect()
                    infStaminaConn = nil
                end
            end
        end
    })

    local killAuraEnabled = false
    Tab_Function:Toggle({
        ["Title"] = "杀戮光环",
        ["Callback"] = function(Value)
            killAuraEnabled = Value
            if not Value then return end

            task.spawn(function()
                while killAuraEnabled do
                    local char, root = getCharacter()
                    if char and root then
                        local currentTool = nil
                        for _, item in ipairs(char:GetChildren()) do
                            if item:IsA("Tool") then
                                currentTool = item
                                break
                            end
                        end
                        if not currentTool and LocalPlayer:FindFirstChild("Backpack") then
                            for _, item in ipairs(LocalPlayer.Backpack:GetChildren()) do
                                if item:IsA("Tool") then
                                    currentTool = item
                                    break
                                end
                            end
                        end

                        if currentTool then
                            local charsFolder = Workspace:FindFirstChild("Characters")
                            if charsFolder then
                                for _, enemy in ipairs(charsFolder:GetChildren()) do
                                    if enemy:IsA("Model") and enemy ~= char then
                                        local eRoot = enemy:FindFirstChild("HumanoidRootPart")
                                        local eHum = enemy:FindFirstChildOfClass("Humanoid")
                                        if eRoot and (not eHum or eHum.Health > 0) then
                                            local dist = (root.Position - eRoot.Position).Magnitude
                                            if dist <= CONFIG.KILL_RADIUS then
                                                pcall(function()
                                                    ReplicatedStorage:WaitForChild("RemoteEvents"):WaitForChild("ToolDamageObject"):InvokeServer(enemy, currentTool, true, root.CFrame)
                                                end)
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                    task.wait(0)
                end
            end)
        end
    })

    -- ============================================================
    -- 功能：砍树范围 / 自动砍树 / 自动救所有小孩
    -- ============================================================
    Tab_Function:Input({
        ["Title"] = "砍树范围 [500最佳]",
        ["Placeholder"] = "默认 500",
        ["Value"] = tostring(CONFIG.CHOP_RANGE),
        ["Callback"] = function(Value)
            local n = tonumber(Value)
            if n and n > 0 then CONFIG.CHOP_RANGE = n end
        end
    })

    local ActiveAutoChopTree = false
    Tab_Function:Toggle({
        ["Title"] = "自动砍树",
        ["Callback"] = function(Value)
            ActiveAutoChopTree = Value
            if not Value then return end

            task.spawn(function()
                while ActiveAutoChopTree do
                    local char, hrp = getCharacter()
                    if char and hrp then
                        local weapon = nil

                        -- 先找玩家 Inventory
                        local inv = LocalPlayer:FindFirstChild("Inventory")
                        if inv then
                            for _, item in ipairs(inv:GetChildren()) do
                                if item:IsA("Tool") then
                                    weapon = item
                                    break
                                end
                            end
                            if not weapon then
                                weapon = inv:FindFirstChild("Old Axe")
                                    or inv:FindFirstChild("Good Axe")
                                    or inv:FindFirstChild("Strong Axe")
                                    or inv:FindFirstChild("Chainsaw")
                            end
                        end

                        -- 兜底从 Backpack / Character 找斧子
                        if not weapon then
                            local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
                            if bp then
                                for _, item in ipairs(bp:GetChildren()) do
                                    if item:IsA("Tool") then weapon = item; break end
                                end
                            end
                        end
                        if not weapon then
                            for _, item in ipairs(char:GetChildren()) do
                                if item:IsA("Tool") then weapon = item; break end
                            end
                        end

                        if weapon then
                            local foliage = Workspace:FindFirstChild("Map") and Workspace.Map:FindFirstChild("Foliage")
                            if foliage then
                                local treeNames = { ["Small Tree"] = true, ["TreeBig1"] = true, ["TreeBig2"] = true }
                                for _, tree in ipairs(foliage:GetChildren()) do
                                    if tree:IsA("Model") and treeNames[tree.Name] and tree.PrimaryPart then
                                        local distance = (tree.PrimaryPart.Position - hrp.Position).Magnitude
                                        if distance <= CONFIG.CHOP_RANGE then
                                            pcall(function()
                                                ReplicatedStorage.RemoteEvents.ToolDamageObject:InvokeServer(tree, weapon, 999, hrp.CFrame)
                                            end)
                                        end
                                    end
                                end
                            end
                        end
                    end
                    task.wait(0.1)
                end
            end)
        end
    })

    local teleportingEnabled = false
    Tab_Function:Toggle({
        ["Title"] = "自动救所有小孩",
        ["Callback"] = function(Value)
            teleportingEnabled = Value
            if not Value then return end

            task.spawn(function()
                while teleportingEnabled do
                    local char = getCharacter()
                    if char then
                        for _, kid in ipairs(Workspace:GetDescendants()) do
                            if not teleportingEnabled then break end
                            if kid:IsA("Model") and string.lower(kid.Name):find("kid", 1, true) then
                                pcall(function()
                                    char:PivotTo(kid:GetPivot())
                                end)
                                task.wait(20)
                            end
                        end
                    end
                    task.wait(1)
                end
            end)
        end
    })

    -- ============================================================
    -- 传送：最近宝箱 / 营火 / 要塞 / 安全区 / 商人
    -- ============================================================
    Tab_Teleport:Button({
        ["Title"] = "传送到最近宝箱",
        ["Callback"] = function()
            local char, hrp = getCharacter()
            if not hrp then return end
            local nearestDist, targetPart
            for _, obj in ipairs(Workspace:GetDescendants()) do
                if obj:IsA("Model") and string.find(obj.Name, "Item Chest", 1, true) then
                    local part = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")
                    if part then
                        local dist = (hrp.Position - part.Position).Magnitude
                        if not nearestDist or dist < nearestDist then
                            nearestDist = dist
                            targetPart = part
                        end
                    end
                end
            end
            if targetPart then
                hrp.CFrame = targetPart.CFrame + Vector3.new(0, 6, 0)
                Notify("已传送到最近宝箱", 2)
            else
                Notify("未找到宝箱", 2)
            end
        end
    })

    Tab_Teleport:Button({
        ["Title"] = "传送到营火",
        ["Callback"] = function()
            local _, hrp = getCharacter()
            if hrp then
                hrp.CFrame = CFrame.new(0.431, 15.776, -1.886)
            end
        end
    })

    Tab_Teleport:Button({
        ["Title"] = "传送到要塞",
        ["Callback"] = function()
            local _, hrp = getCharacter()
            if not hrp then return end
            pcall(function()
                local doorModel = Workspace.Map.Landmarks.Stronghold.Functional.EntryDoors.DoorRight.Model
                if doorModel then
                    local children = doorModel:GetChildren()
                    local destination = children[5]
                    if destination and destination:IsA("BasePart") then
                        hrp.CFrame = destination.CFrame + Vector3.new(0, 5, 0)
                    end
                end
            end)
        end
    })

    Tab_Teleport:Button({
        ["Title"] = "传送到安全区",
        ["Callback"] = function()
            local _, hrp = getCharacter()
            if not hrp then return end
            if not Workspace:FindFirstChild("SafeZonePart") then
                local part = Instance.new("Part")
                part.Name = "SafeZonePart"
                part.Size = Vector3.new(30, 3, 30)
                part.Position = Vector3.new(0, 350, 0)
                part.Anchored = true
                part.Parent = Workspace
            end
            hrp.CFrame = CFrame.new(0, 360, 0)
        end
    })

    Tab_Teleport:Button({
        ["Title"] = "传送到商人",
        ["Callback"] = function()
            local _, hrp = getCharacter()
            if hrp then
                hrp.CFrame = CFrame.new(-37.08, 3.98, -16.33)
            end
        end
    })

    -- ============================================================
    -- 收集：自动传送木头 / 自动传送废料
    -- ============================================================
    local bringLogsEnabled = false
    Tab_Collect:Toggle({
        ["Title"] = "自动传送木头",
        ["Callback"] = function(Value)
            bringLogsEnabled = Value
            if not Value then return end
            task.spawn(function()
                while bringLogsEnabled do
                    local _, root = getCharacter()
                    if root then
                        local itemsFolder = Workspace:FindFirstChild("Items")
                        if itemsFolder then
                            for _, item in ipairs(itemsFolder:GetChildren()) do
                                if item:IsA("Model") and string.lower(item.Name):find("log", 1, true) then
                                    local main = item:FindFirstChildWhichIsA("BasePart")
                                    if main then
                                        main.CFrame = root.CFrame * CFrame.new(math.random(-5, 5), 0, math.random(-5, 5))
                                    end
                                end
                            end
                        end
                    end
                    task.wait()
                end
            end)
        end
    })

    local bringScrapEnabled = false
    Tab_Collect:Toggle({
        ["Title"] = "自动传送所有废料",
        ["Callback"] = function(Value)
            bringScrapEnabled = Value
            if not Value then return end
            task.spawn(function()
                while bringScrapEnabled do
                    local _, root = getCharacter()
                    if root then
                        local itemsFolder = Workspace:FindFirstChild("Items")
                        if itemsFolder then
                            for _, item in ipairs(itemsFolder:GetChildren()) do
                                if item:IsA("Model") then
                                    local itemName = string.lower(item.Name)
                                    for scrapName in pairs(CONFIG.SCRAP_NAMES) do
                                        if itemName:find(scrapName, 1, true) then
                                            local main = item:FindFirstChildWhichIsA("BasePart")
                                            if main then
                                                main.CFrame = root.CFrame * CFrame.new(math.random(-5, 5), 0, math.random(-5, 5))
                                            end
                                            break
                                        end
                                    end
                                end
                            end
                        end
                    end
                    task.wait()
                end
            end)
        end
    })

    -- ============================================================
    -- 收集：一次性拉取（胡萝卜/浆果/医疗/生肉/燃烧品）
    -- ============================================================
    local collecting = false

    local function pullItems(namesList, label)
        if collecting then return end
        collecting = true

        local _, root = getCharacter()
        if not root then collecting = false; return end

        local targets = {}
        local seenModels = {}

        for _, obj in ipairs(Workspace:GetDescendants()) do
            if (obj:IsA("BasePart") or obj:IsA("Model")) and not isPlayerObj(obj) then
                local skip = false
                if obj:IsA("BasePart") then
                    local m = obj:FindFirstAncestorOfClass("Model")
                    if m and seenModels[m] then skip = true end
                end

                if not skip and exactMatch(obj.Name, namesList) then
                    local part = getPart(obj)
                    if part then
                        local s = part.Size
                        if s.X <= CONFIG.MAX_ITEM_SIZE and s.Y <= CONFIG.MAX_ITEM_SIZE and s.Z <= CONFIG.MAX_ITEM_SIZE then
                            table.insert(targets, { obj = obj, part = part })
                            if obj:IsA("Model") then
                                seenModels[obj] = true
                            else
                                local m = obj:FindFirstAncestorOfClass("Model")
                                if m then seenModels[m] = true end
                            end
                        end
                    end
                end
            end
        end

        if #targets == 0 then
            Notify("没找到: " .. label, 2)
            collecting = false
            return
        end

        local count = 0
        for i, item in ipairs(targets) do
            local _, r = getCharacter()
            if not r then break end

            local angle = (i - 1) * (math.pi * 2 / math.max(#targets, 1))
            local radius = 2.5 + (i % 3) * 1.2
            local destCF = CFrame.new(r.Position + Vector3.new(math.cos(angle) * radius, 1, math.sin(angle) * radius))

            local obj, part = item.obj, item.part
            if obj and obj.Parent and part and part.Parent then
                pcall(function()
                    if obj:IsA("Model") then
                        for _, d in ipairs(obj:GetDescendants()) do
                            if d:IsA("BasePart") then
                                d.Anchored = false
                                d.CanCollide = false
                                d.AssemblyLinearVelocity = Vector3.zero
                                d.Velocity = Vector3.zero
                            end
                        end
                        obj:PivotTo(destCF)
                    else
                        part.Anchored = false
                        part.CanCollide = false
                        part.CFrame = destCF
                        part.AssemblyLinearVelocity = Vector3.zero
                        part.Velocity = Vector3.zero
                    end
                end)

                triggerPickup(obj, part, r)
                count = count + 1
            end

            if i % 8 == 0 then task.wait() end
        end

        task.wait(0.08)
        local _, r = getCharacter()
        if r then
            for _, item in ipairs(targets) do
                if item.obj and item.obj.Parent and item.part and item.part.Parent then
                    triggerPickup(item.obj, item.part, r)
                end
            end
        end

        Notify(label .. " 已拉到脚下 (" .. count .. ")", 2)
        collecting = false
    end

    Tab_Collect:Button({
        ["Title"] = "收集全部胡萝卜",
        ["Callback"] = function() pullItems(CONFIG.CARROT_KEYWORDS, "胡萝卜") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集全部浆果",
        ["Callback"] = function() pullItems(CONFIG.BERRY_KEYWORDS, "浆果") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有医疗用品",
        ["Callback"] = function() pullItems(CONFIG.MEDICAL_KEYWORDS, "医疗用品") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有生肉",
        ["Callback"] = function() pullItems(CONFIG.RAWMEAT_KEYWORDS, "生肉") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有燃烧品",
        ["Callback"] = function() pullItems(CONFIG.FUEL_KEYWORDS, "燃烧品") end
    })
end
