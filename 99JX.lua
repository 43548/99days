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
-- 核心逻辑
-- ============================================================
do
    local CONFIG = {
        -- 砍树光环
        CHOP_RADIUS = 45,
        TREE_KEYWORDS = {
            "tree", "pine", "fir", "spruce", "oak", "birch", "trunk", "stump",
            "树", "松", "杉", "桦", "橡", "树干", "树桩"
        },
        TREE_BLACKLIST = {
            "camp", "campfire", "tent", "shelter", "base", "cabin", "hut",
            "wall", "floor", "roof", "plank", "crate", "chest", "bed", "fire",
            "drop", "pickup", "item", "inventory", "icon", "ui", "gui",
            "player", "character", "snow", "rock", "ice", "carrot", "meat",
            "营地", "帐篷", "木屋", "墙", "地板", "屋顶", "木板", "箱子", "床", "火", "胡萝卜", "肉"
        },
        AXE_KEYWORDS = { "axe", "hatchet", "chopper", "saw", "斧", "砍" },

        -- 杀戮光环
        KILL_RADIUS = 45,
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

        -- 传送到篝火（打分版）
        CAMPFIRE_KEYWORDS = {
            "campfire", "camp_fire", "camp fire", "fireplace", "bonfire", "firepit", "fire_pit",
            "hearth", "flame", "fire", "camp", "warm",
            "篝火", "火堆", "营火", "火焰", "火", "营地", "取暖", "烤火"
        },
        CAMPFIRE_BLACKLIST = {
            "tree", "pine", "fir", "spruce", "trunk", "branch", "leaf", "leaves",
            "rock", "wolf", "bear", "boar", "deer", "animal", "monster", "enemy",
            "player", "character", "ui", "gui", "icon", "shop",
            "wood", "log", "plank", "stick", "charcoal", "ember", "torch", "furnace",
            "树", "石头", "狼", "熊", "动物", "怪物", "商店", "木头", "原木", "木柴", "炭", "火炬", "熔炉"
        },

        -- 收集：木头（纯原木/木料）
        WOOD_KEYWORDS = {
            "wood", "woodlog", "wood_log", "log", "timber", "lumber",
            "木头", "原木", "木料"
        },
        WOOD_BLACKLIST = {
            "tree", "pine", "fir", "spruce", "trunk", "branch", "leaf", "leaves",
            "campfire", "camp_fire", "fire", "fireplace", "bonfire", "firepit",
            "burn", "burning", "burnt", "charcoal", "ember", "torch", "furnace", "stove",
            "wall", "floor", "roof", "foundation", "fence", "gate", "cabin", "house", "hut", "tent", "shelter",
            "axe", "hatchet", "tool", "shovel", "pickaxe", "weapon",
            "player", "character", "ui", "gui", "icon", "shop",
            "树", "树干", "树枝", "树叶", "火", "篝火", "营火", "燃烧", "炭", "火炬", "熔炉",
            "墙", "地板", "屋顶", "栅栏", "门", "木屋", "帐篷", "庇护所", "斧", "铲", "工具", "商店"
        },

        -- 收集：胡萝卜
        CARROT_KEYWORDS = {
            "carrot", "carrots", "veg", "vegetable",
            "胡萝卜", "萝卜"
        },
        CARROT_BLACKLIST = {
            "player", "character", "ui", "gui", "icon", "shop", "seed", "bag",
            "种子", "袋", "商店"
        },

        -- 收集：生肉
        MEAT_KEYWORDS = {
            "rawmeat", "raw_meat", "raw meat", "meat", "venison", "steak", "beef", "pork", "flesh",
            "生肉", "肉", "鹿肉", "牛肉", "猪肉"
        },
        MEAT_BLACKLIST = {
            "cooked", "cook", "grill", "plate", "player", "character", "ui", "gui", "icon", "shop",
            "熟", "烤", "盘", "商店"
        },

        -- 收集：绷带 / 医疗包
        BANDAGE_KEYWORDS = {
            "bandage", "bandages", "bandaid", "medkit", "med_kit", "med kit",
            "medical", "firstaid", "first_aid", "first aid", "healthpack", "heal",
            "绷带", "医疗包", "急救包", "药包", "血包", "回血"
        },
        BANDAGE_BLACKLIST = {
            "player", "character", "ui", "gui", "icon", "shop", "spawn", "bed", "campfire",
            "tree", "rock", "wall", "door", "商店", "树", "石头", "墙", "门", "床", "篝火"
        },

        -- 收集：浆果
        BERRY_KEYWORDS = {
            "berry", "berries", "blueberry", "redberry", "raspberry", "blackberry",
            "strawberry", "cranberry", "lingonberry", "huckleberry", "fruit",
            "浆果", "莓果", "莓", "蓝莓", "红莓", "草莓", "黑莓", "树莓", "野果"
        },
        BERRY_BLACKLIST = {
            "tree", "pine", "fir", "spruce", "trunk", "branch", "leaf", "leaves",
            "bush", "shrub", "seed", "bag", "player", "character", "ui", "gui", "icon", "shop",
            "树", "树干", "树枝", "树叶", "灌木", "种子", "袋", "商店"
        },

        -- 收集：可回收的铁（Sheet Metal / Bolt / Scrap）
        SCRAP_KEYWORDS = {
            "sheet metal", "sheetmetal", "sheet_metal", "metal sheet", "metal",
            "bolt", "bolts", "scrap", "scrap metal", "iron", "iron plate", "plate",
            "mesh", "wire", "grate", "junk", "radio", "can",
            "铁板", "铁皮", "螺丝", "螺栓", "铁网", "铁丝网", "废铁", "金属", "铁", "废料"
        },
        SCRAP_BLACKLIST = {
            "tree", "pine", "fir", "spruce", "trunk", "branch", "leaf", "leaves",
            "campfire", "fire", "furnace", "grinder", "workbench", "bench", "crafting",
            "wall", "floor", "roof", "foundation", "fence", "gate", "cabin", "house", "hut", "shed", "garage",
            "door", "window", "bed", "chair", "table", "shelf", "chest", "crate",
            "player", "character", "ui", "gui", "icon", "shop",
            "树", "树干", "树枝", "树叶", "篝火", "火", "熔炉", "研磨机", "工作台",
            "墙", "地板", "屋顶", "栅栏", "门", "窗", "床", "椅子", "桌子", "架子", "箱子", "木屋", "棚屋", "车库", "商店"
        },

        -- 收集：燃烧物 / 燃料（汽油、煤炭、木板、原木、椅子、生物燃料）
        FUEL_KEYWORDS = {
            "gasoline", "gas", "fuel", "fuelcan", "fuel_can", "fuel can", "canister", "jerrycan",
            "coal", "charcoal", "oil", "oilbarrel", "oil_barrel", "barrel",
            "wood", "log", "plank", "board", "timber", "lumber", "chair",
            "biofuel", "poop", "sapling",
            "汽油", "燃料", "油桶", "油罐", "煤炭", "煤", "木炭", "石油",
            "木板", "木板条", "木材", "原木", "木柴", "椅子", "生物燃料", "粪便", "树苗"
        },
        FUEL_BLACKLIST = {
            "tree", "pine", "fir", "spruce", "trunk", "branch", "leaf", "leaves",
            "campfire", "camp_fire", "fireplace", "bonfire", "firepit", "fire",
            "furnace", "stove", "grinder", "workbench", "bench", "crafting",
            "wall", "floor", "roof", "foundation", "fence", "gate", "cabin", "house", "hut", "shed", "garage",
            "door", "window", "bed", "table", "shelf", "chest", "crate",
            "player", "character", "ui", "gui", "icon", "shop",
            "树", "树干", "树枝", "树叶", "篝火", "火", "火炉", "熔炉", "研磨机", "工作台",
            "墙", "地板", "屋顶", "栅栏", "门", "窗", "床", "桌子", "架子", "箱子", "木屋", "棚屋", "车库", "商店"
        },

        AURA_INTERVAL = 0.12,
        APPROACH_DIST = 5,
        TELEPORT_Y_OFFSET = 3,
        MAX_CAMPFIRE_DISTANCE = 3000,
        GATHER_ROUNDS = 6,
        GATHER_INTERVAL = 0.08,
        MAX_ITEM_SIZE = 14,          -- 普通掉落物上限
        MAX_SCRAP_SIZE = 20,         -- 铁板尺寸可能偏大，放宽一点
        MAX_FUEL_SIZE = 18,          -- 油桶/煤炭块尺寸放宽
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
    -- 1. 砍树光环（范围可调）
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
        end)
        return okTag
    end

    local function chopLoop()
        while chopping do
            local char, root = getCharacter()
            if not char or not root then
                task.wait(0.15)
            else
                local tool = equipTool(char, CONFIG.AXE_KEYWORDS)
                local trees = collectNearbyByKeywords(root.Position, CONFIG.CHOP_RADIUS, CONFIG.TREE_KEYWORDS, CONFIG.TREE_BLACKLIST, isTreeObject)

                if #trees > 0 then
                    local target = trees[1]
                    if target.obj and target.obj.Parent then
                        if target.dist > CONFIG.APPROACH_DIST then
                            approachTarget(target.part, root)
                        end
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
    -- 2. 杀戮光环（范围可调）
    -- ============================================================
    local killing = false
    local killThread = nil

    local function isEnemyObject(obj)
        if isPlayerCharacter(obj) then return false end
        if not (obj:IsA("BasePart") or obj:IsA("Model")) then return false end
        local ownText = getSelfAndParentNames(obj)
        if hasKeyword(ownText, CONFIG.KILL_BLACKLIST) then return false end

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
                local targets = collectNearbyByKeywords(root.Position, CONFIG.KILL_RADIUS, CONFIG.KILL_KEYWORDS, CONFIG.KILL_BLACKLIST, isEnemyObject)

                if #targets > 0 then
                    local target = targets[1]
                    if target.obj and target.obj.Parent then
                        if target.dist > CONFIG.APPROACH_DIST then
                            approachTarget(target.part, root)
                        end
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
    -- 3. 传送到篝火（打分版）
    -- ============================================================
    local function getTargetPosition(obj)
        if not obj or not obj.Parent then return nil end
        if obj:IsA("BasePart") then return obj.Position end
        if obj:IsA("Model") then
            local ok, cf = pcall(function() return obj:GetPivot() end)
            if ok and cf then return cf.Position end
            local part = obj:FindFirstChildWhichIsA("BasePart", true)
            if part then return part.Position end
        end
        return nil
    end

    local function scoreCampfire(obj, origin)
        if isPlayerCharacter(obj) then return -1 end
        if not (obj:IsA("BasePart") or obj:IsA("Model")) then return -1 end

        local ownText = getSelfAndParentNames(obj)
        if hasKeyword(ownText, CONFIG.CAMPFIRE_BLACKLIST) then return -1 end

        local promptText = getPromptText(obj)
        local childText = obj:IsA("Model") and getDescendantNames(obj, 12) or ""
        local combined = ownText .. " " .. promptText .. " " .. childText

        if not hasKeyword(combined, CONFIG.CAMPFIRE_KEYWORDS) then return -1 end

        local score = 0

        if hasKeyword(ownText, {
            "campfire", "camp_fire", "camp fire", "bonfire", "firepit", "fire_pit",
            "篝火", "火堆", "营火"
        }) then
            score = score + 200
        end

        if hasKeyword(ownText, {
            "fireplace", "hearth", "flame", "fire", "camp", "warm",
            "火焰", "火", "营地", "取暖"
        }) then
            score = score + 100
        end

        if hasKeyword(promptText, {
            "warm", "sit", "rest", "sleep", "cook", "roast", "use",
            "取暖", "烤火", "休息", "做饭", "使用"
        }) then
            score = score + 120
        end

        if hasKeyword(childText, { "fire", "flame", "smoke", "火", "焰" }) then
            score = score + 80
        end

        local fxCount = 0
        for _, d in ipairs(obj:GetDescendants()) do
            if d:IsA("Fire") or d:IsA("Smoke") or d:IsA("PointLight") or d:IsA("SpotLight") then
                fxCount = fxCount + 1
                if fxCount >= 3 then break end
            end
        end
        if fxCount > 0 then score = score + 100 end

        local pos = getTargetPosition(obj)
        if pos and origin then
            local dist = (pos - origin).Magnitude
            if dist > CONFIG.MAX_CAMPFIRE_DISTANCE then
                return -1
            end
            score = score + math.max(0, 100 - dist / 30)
        end

        return score
    end

    local function teleportToCampfire()
        local _, root = getCharacter()
        if not root then
            warn("[99Nights] 角色未就绪")
            return false
        end

        local origin = root.Position
        local bestObj, bestScore, bestDist = nil, 0, math.huge

        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("BasePart") or obj:IsA("Model") then
                local score = scoreCampfire(obj, origin)
                if score > 0 then
                    local pos = getTargetPosition(obj)
                    if pos then
                        local d = (pos - origin).Magnitude
                        if score > bestScore or (score == bestScore and d < bestDist) then
                            bestObj, bestScore, bestDist = obj, score, d
                        end
                    end
                end
            end
        end

        if not bestObj then
            local found = {}
            for _, obj in ipairs(Workspace:GetDescendants()) do
                if (obj:IsA("BasePart") or obj:IsA("Model")) and not isPlayerCharacter(obj) then
                    local text = getSelfAndParentNames(obj)
                    if string.find(text, "fire", 1, true)
                        or string.find(text, "camp", 1, true)
                        or string.find(text, "火", 1, true) then
                        table.insert(found, obj:GetFullName())
                        if #found >= 15 then break end
                    end
                end
            end
            warn("[99Nights] 未找到篝火。候选对象: " .. (#found > 0 and table.concat(found, " | ") or "无"))
            return false
        end

        local pos = getTargetPosition(bestObj)
        if not pos then return false end
        local dest = pos + Vector3.new(0, CONFIG.TELEPORT_Y_OFFSET, 0)

        task.spawn(function()
            local endTime = os.clock() + 0.15
            while os.clock() < endTime do
                local _, r = getCharacter()
                if r then
                    pcall(function()
                        r.Anchored = false
                        r.AssemblyLinearVelocity = Vector3.zero
                        r.Velocity = Vector3.zero
                        r.RotVelocity = Vector3.zero
                        r.CFrame = CFrame.new(dest)
                    end)
                end
                RunService.Heartbeat:Wait()
            end
        end)

        local part = getTargetPart(bestObj)
        if part then
            triggerInteractions(bestObj, part, root)
        end

        print(string.format("[99Nights] 已传送到篝火 (%s)，分数 %d，距离 %.1f studs", bestObj:GetFullName(), bestScore, bestDist))
        return true
    end

    -- ============================================================
    -- 4. 收集物品通用逻辑
    -- ============================================================
    local function isPickupCandidate(obj, part, includeKws, excludeKws, strictWood, sizeLimit)
        if isPlayerCharacter(obj) then return false end

        local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
        if backpack and (obj == backpack or obj:IsDescendantOf(backpack)) then return false end

        local ownText = getSelfAndParentNames(obj)
        if hasKeyword(ownText, excludeKws) then return false end

        local hasFireFx = part:FindFirstChildWhichIsA("Fire", true)
            or part:FindFirstChildWhichIsA("Smoke", true)
        if hasFireFx then return false end

        local limit = sizeLimit or CONFIG.MAX_ITEM_SIZE
        local size = part.Size
        if size.X > limit or size.Y > limit or size.Z > limit then
            return false
        end

        if strictWood then
            if part.Anchored then return false end
            if not hasKeyword(ownText, includeKws) then
                if obj:IsA("Model") then
                    local childText = getDescendantNames(obj, 8)
                    if hasKeyword(childText, excludeKws) or not hasKeyword(childText, includeKws) then
                        return false
                    end
                else
                    return false
                end
            end
            return true
        end

        local matched = hasKeyword(ownText, includeKws)
        if not matched and obj:IsA("Model") then
            local childText = getDescendantNames(obj, 10)
            if not hasKeyword(childText, excludeKws) and hasKeyword(childText, includeKws) then
                matched = true
            end
        end
        return matched
    end

    local function gatherItems(includeKws, excludeKws, label, strictWood, sizeLimit)
        local _, root = getCharacter()
        if not root then
            warn("[99Nights] 角色未就绪")
            return 0
        end

        local totalTouched = 0

        for round = 1, CONFIG.GATHER_ROUNDS do
            local targets = {}
            local seenModels = {}

            for _, obj in ipairs(Workspace:GetDescendants()) do
                if obj:IsA("BasePart") or obj:IsA("Model") then
                    local skip = false
                    if obj:IsA("BasePart") then
                        local model = obj:FindFirstAncestorOfClass("Model")
                        if model and seenModels[model] then skip = true end
                    end

                    if not skip then
                        local part = getTargetPart(obj)
                        if part and isPickupCandidate(obj, part, includeKws, excludeKws, strictWood, sizeLimit)                         if part and isPickupCandidate(obj, part, includeKws, excludeKws, strictWood, sizeLimit) then
                            table.insert(targets, { obj = obj, part = part })
                            if obj:IsA("Model") then
                                seenModels[obj] = true
                            else
                                local model = obj:FindFirstAncestorOfClass("Model")
                                if model then seenModels[model] = true end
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
                    local spread = Vector3.new(((i % 5) - 2) * 1.5, 0, (math.floor(i / 5) % 3) * 1.5)
                    local destCF = CFrame.new(root.Position + offset + spread)

                    pcall(function()
                        if obj:IsA("Model") then
                            obj:PivotTo(destCF)
                        else
                            if part.Anchored then part.Anchored = false end
                            part.CFrame = destCF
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
    Tab_Function:Input({
        ["Title"] = "砍树范围",
        ["Desc"] = "输入数字设置砍树光环半径",
        ["Placeholder"] = "默认 45",
        ["Value"] = tostring(CONFIG.CHOP_RADIUS),
        ["Callback"] = function(Value)
            local n = tonumber(Value)
            if n and n > 0 then CONFIG.CHOP_RADIUS = n end
        end
    })

    Tab_Function:Toggle({
        ["Title"] = "砍树光环",
        ["Desc"] = "在设定范围内自动砍树",
        ["Callback"] = function(Enabled)
            if Enabled then startChop() else stopChop() end
        end
    })

    Tab_Function:Input({
        ["Title"] = "杀戮范围",
        ["Desc"] = "输入数字设置杀戮光环半径",
        ["Placeholder"] = "默认 45",
        ["Value"] = tostring(CONFIG.KILL_RADIUS),
        ["Callback"] = function(Value)
            local n = tonumber(Value)
            if n and n > 0 then CONFIG.KILL_RADIUS = n end
        end
    })

    Tab_Function:Toggle({
        ["Title"] = "杀戮光环",
        ["Desc"] = "在设定范围内自动攻击动物/怪物",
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
        ["Desc"] = "只收集散落的原木/木料，不含燃烧物和树",
        ["Callback"] = function()
            gatherItems(CONFIG.WOOD_KEYWORDS, CONFIG.WOOD_BLACKLIST, "木头", true)
        end
    })

    Tab_Collect:Button({
        ["Title"] = "收集全部胡萝卜",
        ["Desc"] = "把全场胡萝卜拉到脚下",
        ["Callback"] = function()
            gatherItems(CONFIG.CARROT_KEYWORDS, CONFIG.CARROT_BLACKLIST, "胡萝卜", false)
        end
    })

    Tab_Collect:Button({
        ["Title"] = "收集全部生肉",
        ["Desc"] = "把全场生肉拉到脚下",
        ["Callback"] = function()
            gatherItems(CONFIG.MEAT_KEYWORDS, CONFIG.MEAT_BLACKLIST, "生肉", false)
        end
    })

    Tab_Collect:Button({
        ["Title"] = "传送所有绷带医疗包",
        ["Desc"] = "把全场绷带/医疗包拉到脚下",
        ["Callback"] = function()
            gatherItems(CONFIG.BANDAGE_KEYWORDS, CONFIG.BANDAGE_BLACKLIST, "绷带医疗包", false)
        end
    })

    Tab_Collect:Button({
        ["Title"] = "传送所有浆果",
        ["Desc"] = "把全场浆果拉到脚下",
        ["Callback"] = function()
            gatherItems(CONFIG.BERRY_KEYWORDS, CONFIG.BERRY_BLACKLIST, "浆果", false)
        end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有可回收的铁",
        ["Desc"] = "收集铁板(Sheet Metal)、螺丝(Bolt)、废铁等",
        ["Callback"] = function()
            gatherItems(CONFIG.SCRAP_KEYWORDS, CONFIG.SCRAP_BLACKLIST, "可回收的铁", false, CONFIG.MAX_SCRAP_SIZE)
        end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有燃烧物",
        ["Desc"] = "收集汽油、煤炭、木板、原木、椅子等燃料",
        ["Callback"] = function()
            gatherItems(CONFIG.FUEL_KEYWORDS, CONFIG.FUEL_BLACKLIST, "燃烧物", false, CONFIG.MAX_FUEL_SIZE)
        end
    })
    end
