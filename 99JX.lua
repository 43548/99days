-- 基础服务定义
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local CollectionService = game:GetService("CollectionService")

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
        warn("[99Nights] WindUI 下载失败，请检查网络或链接")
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

-- ============================================================
-- 创建窗口
-- ============================================================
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

-------------------------------------------------------------------------
-- 左侧栏 Tab 定义
-------------------------------------------------------------------------
local Tab_Function = Window:Tab({
    ["Locked"] = false,
    ["Title"] = " 功能",
})

local Tab_Teleport = Window:Tab({
    ["Locked"] = false,
    ["Title"] = " 传送",
})

local Tab_Collect = Window:Tab({
    ["Locked"] = false,
    ["Title"] = " 收集",
})

-- ============================================================
-- 核心逻辑：砍树光环 / 杀戮光环 / 传送到篝火 / 收集
-- ============================================================
do
    local CONFIG = {
        -- 砍树光环
        TREE_KEYWORDS = {
            "tree", "pine", "fir", "spruce", "oak", "birch", "trunk", "stump", "log",
            "树", "松", "杉", "桦", "橡", "树干", "树桩", "原木"
        },
        TREE_BLACKLIST = {
            "camp", "campfire", "tent", "shelter", "base", "cabin", "hut",
            "wall", "floor", "roof", "plank", "crate", "chest", "bed", "fire",
            "drop", "pickup", "item", "inventory", "icon", "ui", "gui",
            "player", "character", "snow", "rock", "ice", "carrot", "meat",
            "营地", "帐篷", "木屋", "墙", "地板", "屋顶", "木板", "箱子", "床", "火", "胡萝卜", "肉"
        },
        AXE_KEYWORDS = { "axe", "hatchet", "chopper", "saw", "斧", "砍" },

        -- 杀戮光环（怪物 / 动物 / 敌人）
        KILL_KEYWORDS = {
            "wolf", "bear", "boar", "deer", "moose", "cougar", "fox", "animal", "mob",
            "monster", "enemy", "zombie", "creature", "npc", "boss", "stalker",
            "狼", "熊", "野猪", "鹿", "动物", "怪物", "敌人", "僵尸", "首领"
        },
        KILL_BLACKLIST = {
            "tree", "rock", "campfire", "tent", "house", "cabin", "hut", "bed",
            "carrot", "wood", "log", "meat", "fish", "item", "drop", "shop", "icon", "ui", "gui",
            "树", "石头", "篝火", "帐篷", "木屋", "床", "胡萝卜", "木头", "肉", "鱼", "商店"
        },
        WEAPON_KEYWORDS = {
            "knife", "sword", "bat", "club", "spear", "gun", "rifle", "pistol", "bow", "axe", "machete", "weapon",
            "刀", "剑", "棒", "矛", "枪", "弓", "斧", "武器"
        },

        -- 传送到篝火
        CAMPFIRE_KEYWORDS = {
            "campfire", "camp_fire", "fire", "fireplace", "bonfire", "firepit", "camp",
            "篝火", "火堆", "营火", "火"
        },
        CAMPFIRE_BLACKLIST = {
            "tree", "rock", "wolf", "bear", "player", "character", "ui", "gui", "icon",
            "树", "石头", "狼", "熊"
        },

        -- 收集物品
        WOOD_KEYWORDS = {
            "wood", "log", "plank", "stick", "branch", "timber", "lumber", "firewood", "fuel", "burn", "burning",
            "木", "木头", "原木", "木柴", "柴", "木板", "树枝", "木材", "燃烧"
        },
        WOOD_BLACKLIST = {
            "tree", "pine", "fir", "spruce", "trunk", "leaf", "leaves",
            "axe", "hatchet", "tool", "shovel", "pickaxe",
            "player", "character", "ui", "gui", "icon", "shop",
            "树", "斧", "铲", "工具", "商店"
        },
        CARROT_KEYWORDS = {
            "carrot", "carrots", "veg", "vegetable",
            "胡萝卜", "萝卜"
        },
        CARROT_BLACKLIST = {
            "player", "character", "ui", "gui", "icon", "shop", "seed", "bag",
            "种子", "袋", "商店"
        },
        MEAT_KEYWORDS = {
            "rawmeat", "raw_meat", "raw meat", "meat", "venison", "steak", "beef", "pork", "flesh", "food",
            "生肉", "肉", "鹿肉", "牛肉", "猪肉", "食物"
        },
        MEAT_BLACKLIST = {
            "cooked", "cook", "grill", "plate", "player", "character", "ui", "gui", "icon", "shop",
            "熟", "烤", "盘", "商店"
        },

        AURA_RADIUS = 45,          -- studs，光环搜索半径
        AURA_INTERVAL = 0.12,      -- 秒，光环循环间隔
        AUTO_APPROACH = true,      -- 光环内没目标时自动靠近最近的一个
        APPROACH_DIST = 5,         -- studs，靠近目标的停靠距离
        TELEPORT_Y_OFFSET = 3,     -- studs，传送到篝火的抬高
        MAX_CAMPFIRE_DISTANCE = 3000, -- studs，篝火搜索范围
        GATHER_ROUNDS = 8,         -- 收集循环轮数
        GATHER_INTERVAL = 0.06,    -- 秒，每轮间隔
    }

    local function getCharacter()
        local char = LocalPlayer.Character
        return char, char and char:FindFirstChild("HumanoidRootPart")
    end

    local function getSelfAndParentNames(obj)
        local t = {}
        local cur = obj
        for _ = 1, 4 do
            if not cur then break end
            if cur.Name and cur.Name ~= "" then
                table.insert(t, string.lower(cur.Name))
            end
            cur = cur.Parent
        end
        return table.concat(t, " ")
    end

    local function getDescendantNames(obj, limit)
        local t = {}
        local n = 0
        for _, d in ipairs(obj:GetDescendants()) do
            if d.Name and d.Name ~= "" and (d:IsA("BasePart") or d:IsA("StringValue") or d:IsA("TextLabel")) then
                table.insert(t, string.lower(d.Name))
                n = n + 1
                if n >= (limit or 15) then break end
            end
        end
        return table.concat(t, " ")
    end

    local function getPromptText(obj)
        local t = {}
        local list = obj:IsA("ProximityPrompt") and { obj } or obj:GetDescendants()
        local n = 0
        for _, d in ipairs(list) do
            if d:IsA("ProximityPrompt") then
                table.insert(t, string.lower((d.ActionText or "") .. " " .. (d.ObjectText or "")))
                n = n + 1
                if n >= 10 then break end
            end
        end
        return table.concat(t, " ")
    end

    local function hasKeyword(text, kws)
        for _, kw in ipairs(kws) do
            if string.find(text, string.lower(kw), 1, true) then
                return true
            end
        end
        return false
    end

    local function isPlayerCharacter(obj)
        local char = LocalPlayer.Character
        if char and (obj == char or obj:IsDescendantOf(char)) then return true end
        if Players:GetPlayerFromCharacter(obj) ~= nil then return true end
        return false
    end

    local function getTargetPart(obj)
        if not obj or not obj.Parent then return nil end
        if obj:IsA("BasePart") then return obj end
        if obj:IsA("Model") then
            return obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
        end
        return nil
    end

    local function triggerInteractions(container, part, root)
        pcall(function()
            if part.CanTouch == false then
                part.CanTouch = true
            end
        end)

        if type(firetouchinterest) == "function" then
            pcall(function() firetouchinterest(root, part, true) end)
            pcall(function() firetouchinterest(root, part, false) end)
            pcall(function() firetouchinterest(root, part, 0) end)
            pcall(function() firetouchinterest(root, part, 1) end)
        end

        if type(fireproximityprompt) == "function" then
            local list = container:IsA("ProximityPrompt") and { container } or container:GetDescendants()
            for _, d in ipairs(list) do
                if d:IsA("ProximityPrompt") then
                    pcall(function() fireproximityprompt(d) end)
                end
            end
        end

        if type(fireclickdetector) == "function" then
            local list = container:IsA("ClickDetector") and { container } or container:GetDescendants()
            for _, d in ipairs(list) do
                if d:IsA("ClickDetector") then
                    pcall(function() fireclickdetector(d) end)
                end
            end
        end
    end

    local function getToolByKeywords(kws)
        local char = LocalPlayer.Character
        local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
        if not char then return nil end

        local equipped = char:FindFirstChildOfClass("Tool")
        if equipped and hasKeyword(string.lower(equipped.Name), kws) then
            return equipped
        end

        if backpack then
            for _, tool in ipairs(backpack:GetChildren()) do
                if tool:IsA("Tool") and hasKeyword(string.lower(tool.Name), kws) then
                    return tool
                end
            end
        end

        -- 兜底：任意可用工具
        if equipped then return equipped end
        if backpack then
            for _, tool in ipairs(backpack:GetChildren()) do
                if tool:IsA("Tool") then return tool end
            end
        end
        return nil
    end

    local function equipTool(char, kws)
        local hum = char:FindFirstChildOfClass("Humanoid")
        local tool = getToolByKeywords(kws)
        if not tool or not hum then return nil end
        if tool.Parent ~= char then
            pcall(function() hum:EquipTool(tool) end)
        end
        return tool
    end

    local function approachTarget(part, root)
        local pos = part.Position
        local dir = pos - root.Position
        local flat = Vector3.new(dir.X, 0, dir.Z)
        if flat.Magnitude < 0.1 then
            flat = Vector3.new(0, 0, 1)
        end
        flat = flat.Unit

        local dest = pos - flat * CONFIG.APPROACH_DIST + Vector3.new(0, 2, 0)
        pcall(function()
            root.Anchored = false
            root.AssemblyLinearVelocity = Vector3.zero
            root.Velocity = Vector3.zero
            root.RotVelocity = Vector3.zero
            root.CFrame = CFrame.lookAt(dest, Vector3.new(pos.X, dest.Y, pos.Z))
        end)
    end

    local function collectNearbyByKeywords(origin, radius, includeKws, excludeKws, predicate)
        local out = {}
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if (obj:IsA("BasePart") or obj:IsA("Model")) and not isPlayerCharacter(obj) then
                local ownText = getSelfAndParentNames(obj)
                if not hasKeyword(ownText, excludeKws) then
                    local matched = hasKeyword(ownText, includeKws)
                    if not matched and obj:IsA("Model") then
                        local childText = getDescendantNames(obj, 10)
                        if not hasKeyword(childText, excludeKws) and hasKeyword(childText, includeKws) then
                            matched = true
                        end
                    end
                    if matched and (not predicate or predicate(obj)) then
                        local part = getTargetPart(obj)
                        if part then
                            local d = origin and (part.Position - origin).Magnitude or 0
                            if not radius or d <= radius then
                                table.insert(out, { obj = obj, part = part, dist = d })
                            end
                        end
                    end
                end
            end
        end
        table.sort(out, function(a, b) return a.dist < b.dist end)
        return out
    end

    -- ============================================================
    -- 1. 砍树光环
    -- ============================================================
    local chopping = false
    local chopThread = nil

    local function isTreeObject(obj)
        if isPlayerCharacter(obj) then return false end
        if not (obj:IsA("BasePart") or obj:IsA("Model")) then return false end

        local ownText = getSelfAndParentNames(obj)
        if hasKeyword(ownText, CONFIG.TREE_BLACKLIST) then return false end
        if hasKeyword(ownText, CONFIG.TREE_KEYWORDS) then return true end

        local okTag = pcall(function()
            return CollectionService:HasTag(obj, "Tree")
                or CollectionService:HasTag(obj, "TreePart")
                or CollectionService:HasTag(obj, "Wood")
        end)
        if okTag then return true end

        return false
    end

    local function chopLoop()
        while chopping do
            local char, root = getCharacter()
            if not char or not root then
                task.wait(0.15)
            else
                local tool = equipTool(char, CONFIG.AXE_KEYWORDS)
                local trees = collectNearbyByKeywords(root.Position, CONFIG.AURA_RADIUS, CONFIG.TREE_KEYWORDS, CONFIG.TREE_BLACKLIST, isTreeObject)

                if #trees == 0 and CONFIG.AUTO_APPROACH then
                    trees = collectNearbyByKeywords(root.Position, nil, CONFIG.TREE_KEYWORDS, CONFIG.TREE_BLACKLIST, isTreeObject)
                    if #trees > 0 then
                        approachTarget(trees[1].part, root)
                        task.wait(0.06)
                        trees = collectNearbyByKeywords(root.Position, CONFIG.AURA_RADIUS, CONFIG.TREE_KEYWORDS, CONFIG.TREE_BLACKLIST, isTreeObject)
                    end
                end

                if #trees > 0 then
                    local target = trees[1]
                    if target.obj and target.obj.Parent then
                        local pos = target.part.Position
                        pcall(function()
                            root.CFrame = CFrame.lookAt(root.Position, Vector3.new(pos.X, root.Position.Y, pos.Z))
                        end)
                        triggerInteractions(target.obj, target.part, root)
                        if tool then pcall(function() tool:Activate() end) end
                    end
                end

                task.wait(CONFIG.AURA_INTERVAL)
            end
        end
    end

    local function startChop()
        if chopping then return end
        chopping = true
        chopThread = task.spawn(chopLoop)
    end

    local function stopChop()
        chopping = false
        if chopThread then
            task.cancel(chopThread)
            chopThread = nil
        end
    end

    -- ============================================================
    -- 2. 杀戮光环
    -- ============================================================
    local killing = false
    local killThread = nil

    local function isEnemyObject(obj)
        if isPlayerCharacter(obj) then return false end
        if not (obj:IsA("BasePart") or obj:IsA("Model")) then return false end

        local ownText = getSelfAndParentNames(obj)
        if hasKeyword(ownText, CONFIG.KILL_BLACKLIST) then return false end

        -- 有 Humanoid 且不属于玩家，或名字命中怪物关键词
        if obj:IsA("Model") then
            local hum = obj:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then return true end
        end

        if hasKeyword(ownText, CONFIG.KILL_KEYWORDS) then return true end

        if obj:IsA("Model") then
            local childText = getDescendantNames(obj, 10)
            if not hasKeyword(childText, CONFIG.KILL_BLACKLIST) and hasKeyword(childText, CONFIG.KILL_KEYWORDS) then
                return true
            end
        end

        return false
    end

    local function killLoop()
        while killing do
            local char, root = getCharacter()
            if not char or not root then
                task.wait(0.15)
            else
                local tool = equipTool(char, CONFIG.WEAPON_KEYWORDS)
                local targets = collectNearbyByKeywords(root.Position, CONFIG.AURA_RADIUS, CONFIG.KILL_KEYWORDS, CONFIG.KILL_BLACKLIST, isEnemyObject)

                if #targets == 0 and CONFIG.AUTO_APPROACH then
                    targets = collectNearbyByKeywords(root.Position, nil, CONFIG.KILL_KEYWORDS, CONFIG.KILL_BLACKLIST, isEnemyObject)
                    if #targets > 0 then
                        approachTarget(targets[1].part, root)
                        task.wait(0.06)
                        targets = collectNearbyByKeywords(root.Position, CONFIG.AURA_RADIUS, CONFIG.KILL_KEYWORDS, CONFIG.KILL_BLACKLIST, isEnemyObject)
                    end
                end

                if #targets > 0 then
                    local target = targets[1]
                    if target.obj and target.obj.Parent then
                        local pos = target.part.Position
                        pcall(function()
                            root.CFrame = CFrame.lookAt(root.Position, Vector3.new(pos.X, root.Position.Y, pos.Z))
                        end)
                        triggerInteractions(target.obj, target.part, root)
                        if tool then pcall(function() tool:Activate() end) end
                    end
                end

                task.wait(CONFIG.AURA_INTERVAL)
            end
        end
    end

    local function startKill()
        if killing then return end
        killing = true
        killThread = task.spawn(killLoop)
    end

    local function stopKill()
        killing = false
        if killThread then
            task.cancel(killThread)
            killThread = nil
        end
    end

    -- ============================================================
    -- 3. 传送到篝火
    -- ============================================================
    local function teleportToCampfire()
        local _, root = getCharacter()
        if not root then
            warn("[99Nights] 角色未就绪")
            return false
        end

        local origin = root.Position
        local bestObj, bestDist = nil, math.huge

        for _, obj in ipairs(Workspace:GetDescendants()) do
            if (obj:IsA("BasePart") or obj:IsA("Model")) and not isPlayerCharacter(obj) then
                local ownText = getSelfAndParentNames(obj)
                if not hasKeyword(ownText, CONFIG.CAMPFIRE_BLACKLIST) then
                    local promptText = getPromptText(obj)
                    local combined = ownText .. " " .. promptText
                    if hasKeyword(combined, CONFIG.CAMPFIRE_KEYWORDS) then
                        local part = getTargetPart(obj)
                        if part then
                            local d = (part.Position - origin).Magnitude
                            if d <= CONFIG.MAX_CAMPFIRE_DISTANCE and d < bestDist then
                                bestObj, bestDist = obj, d
                            end
                        end
                    end
                end
            end
        end

        if not bestObj then
            warn("[99Nights] 未找到篝火，检查 CONFIG.CAMPFIRE_KEYWORDS")
            return false
        end

        local part = getTargetPart(bestObj)
        if not part then return false end

        pcall(function()
            root.Anchored = false
            root.AssemblyLinearVelocity = Vector3.zero
            root.Velocity = Vector3.zero
            root.RotVelocity = Vector3.zero
            root.CFrame = CFrame.new(part.Position + Vector3.new(0, CONFIG.TELEPORT_Y_OFFSET, 0))
        end)

        triggerInteractions(bestObj, part, root)
        print(string.format("[99Nights] 已传送到篝火 (%s)，距离 %.1f studs", bestObj:GetFullName(), bestDist))
        return true
    end

    -- ============================================================
    -- 4. 收集物品通用逻辑
    -- ============================================================
    local function gatherItems(includeKws, excludeKws, label)
        local _, root = getCharacter()
        if not root then
            warn("[99Nights] 角色未就绪")
            return 0
        end

        local totalTouched = 0

        for round = 1, CONFIG.GATHER_ROUNDS do
            local targets = {}
            for _, obj in ipairs(Workspace:GetDescendants()) do
                if (obj:IsA("BasePart") or obj:IsA("Model")) and not isPlayerCharacter(obj) then
                    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
                    local inBackpack = backpack and (obj == backpack or obj:IsDescendantOf(backpack))
                    if not inBackpack then
                        local ownText = getSelfAndParentNames(obj)
                        if not hasKeyword(ownText, excludeKws) then
                            local matched = hasKeyword(ownText, includeKws)
                            if not matched and obj:IsA("Model") then
                                local childText = getDescendantNames(obj, 10)
                                if not hasKeyword(childText, excludeKws) and hasKeyword(childText, includeKws) then
                                    matched = true
                                end
                            end
                            if matched then
                                local part = getTargetPart(obj)
                                if part then
                                    table.insert(targets, { obj = obj, part = part })
                                end
                            end
                        end
                    end
                end
            end

            if #targets == 0 then break end

            for i, item in ipairs(targets) do
                local obj, part = item.obj, item.part
                if obj and obj.Parent and part and part.Parent then
                    local offset = Vector3.new(0, 1.5, 0)
                    local spread = Vector3.new(((i % 5) - 2) * 1.2, 0, (math.floor(i / 5) % 3) * 1.2)
                    local dest = root.Position + offset + spread

                    pcall(function()
                        if part.Anchored then part.Anchored = false end
                        part.CFrame = CFrame.new(dest)
                        if part:IsA("BasePart") then
                            part.AssemblyLinearVelocity = Vector3.zero
                            part.Velocity = Vector3.zero
                        end
                    end)

                    triggerInteractions(obj, part, root)
                    totalTouched = totalTouched + 1
                end
            end

            task.wait(CONFIG.GATHER_INTERVAL)
        end

        print(string.format("[99Nights] %s 收集完成，触发 %d 次", label, totalTouched))
        return totalTouched
    end

    -- ============================================================
    -- UI 绑定
    -- ============================================================
    -- 功能
    Tab_Function:Toggle({
        ["Title"] = "砍树光环",
        ["Desc"] = "自动装备斧头并砍伐附近的树",
        ["Callback"] = function(Enabled)
            if Enabled then startChop() else stopChop() end
        end
    })

    Tab_Function:Toggle({
        ["Title"] = "杀戮光环",
        ["Desc"] = "自动攻击附近的动物/怪物",
        ["Callback"] = function(Enabled)
            if Enabled then startKill() else stopKill() end
        end
    })

    -- 传送
    Tab_Teleport:Button({
        ["Title"] = "传送到篝火",
        ["Desc"] = "瞬移到最近的篝火",
        ["Callback"] = function()
            teleportToCampfire()
        end
    })

    -- 收集
    Tab_Collect:Button({
        ["Title"] = "收集全部木头",
        ["Desc"] = "把全场木头/原木拉到脚下",
        ["Callback"] = function()
            gatherItems(CONFIG.WOOD_KEYWORDS, CONFIG.WOOD_BLACKLIST, "木头")
        end
    })

    Tab_Collect:Button({
        ["Title"] = "收集全部胡萝卜",
        ["Desc"] = "把全场胡萝卜拉到脚下",
        ["Callback"] = function()
            gatherItems(CONFIG.CARROT_KEYWORDS, CONFIG.CARROT_BLACKLIST, "胡萝卜")
        end
    })

    Tab_Collect:Button({
        ["Title"] = "收集全部生肉",
        ["Desc"] = "把全场生肉拉到脚下",
        ["Callback"] = function()
            gatherItems(CONFIG.MEAT_KEYWORDS, CONFIG.MEAT_BLACKLIST, "生肉")
        end
    })
end
