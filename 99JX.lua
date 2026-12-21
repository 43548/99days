-- 基础服务定义
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local function GetCamera() return Workspace.CurrentCamera end

-- 安全加载 WindUI
local UI_Library_URL = "https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"
local Library
do
    local ok, src = pcall(function() return game:HttpGet(UI_Library_URL) end)
    if not ok or type(src) ~= "string" or src == "" then
        warn("[99Nights] WindUI 下载失败")
        return
    end
    local ok2, res = pcall(function() return loadstring(src)() end)
    if not ok2 or not res then
        warn("[99Nights] WindUI 加载失败: " .. tostring(res))
        return
    end
    Library = res
end

-- 创建窗口（无背景图、无蓝色边框）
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

-- 左侧栏 Tab
local Tab_Function = Window:Tab({ ["Locked"] = false, ["Title"] = " 功能" })
local Tab_Teleport = Window:Tab({ ["Locked"] = false, ["Title"] = " 传送" })
local Tab_Collect  = Window:Tab({ ["Locked"] = false, ["Title"] = " 收集" })

do
    local CONFIG = {
        CHOP_RADIUS = 45,
        KILL_RADIUS = 45,
        AURA_INTERVAL = 0.12,
        APPROACH_DIST = 5,
        TELEPORT_Y_OFFSET = 3,
        GATHER_ROUNDS = 6,
        GATHER_INTERVAL = 0.08,
        MAX_ITEM_SIZE = 25,

        -- 收集关键词
        LOG_KEYWORDS     = { "log" },
        CARROT_KEYWORDS  = { "carrot" },
        BERRY_KEYWORDS   = { "berry" },
        MEDICAL_KEYWORDS = { "bandage", "medkit" },

        RAWMEAT_KEYWORDS = {
            "morsel", "steak", "ribs", "mackerel", "salmon"
        },

        IRON_KEYWORDS = {
            "bolt", "sheet metal", "broken fan", "old radio", "broken microwave",
            "tyre", "metal chair", "old car engine", "washing machine",
            "cultist experiment", "cultist prototype", "ufo junk", "ufo component", "scrap"
        },

        FUEL_KEYWORDS = {
            "log", "chair", "biofuel", "coal", "fuel canister", "oil barrel",
            "cultist king corpse", "alien corpse", "elite alien corpse",
            "wolf corpse", "alpha wolf corpse", "bear corpse",
            "super log", "purple fur tufts"
        },

        TREE_KEYWORDS = { "tree", "pine", "fir", "spruce" },
        KILL_KEYWORDS = { "wolf", "bear", "boar", "deer", "moose", "cougar", "fox", "animal", "monster", "enemy", "npc", "boss" },
    }

    local function getCharacter()
        local char = LocalPlayer.Character
        return char, char and char:FindFirstChild("HumanoidRootPart")
    end

    local function hasKeyword(text, kws)
        local low = string.lower(tostring(text or ""))
        for _, kw in ipairs(kws) do
            if string.find(low, string.lower(kw), 1, true) then return true end
        end
        return false
    end

    local function getCombinedName(obj)
        local t = { string.lower(obj.Name) }
        if obj:IsA("Model") then
            local n = 0
            for _, d in ipairs(obj:GetDescendants()) do
                if d:IsA("BasePart") and d.Name ~= "" then
                    table.insert(t, string.lower(d.Name))
                    n = n + 1
                    if n >= 8 then break end
                end
            end
        end
        return table.concat(t, " ")
    end

    local function isPlayerCharacter(obj)
        local char = LocalPlayer.Character
        if char and (obj == char or obj:IsDescendantOf(char)) then return true end
        if Players:GetPlayerFromCharacter(obj) ~= nil then return true end
        local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
        if backpack and (obj == backpack or obj:IsDescendantOf(backpack)) then return true end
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
            if part.CanTouch == false then part.CanTouch = true end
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

    local function getTool(char)
        local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
        local equipped = char and char:FindFirstChildOfClass("Tool")
        if equipped then return equipped end
        if backpack then
            for _, t in ipairs(backpack:GetChildren()) do
                if t:IsA("Tool") then return t end
            end
        end
        return nil
    end

    local function equipTool(char)
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local tool = getTool(char)
        if tool and hum and tool.Parent ~= char then
            pcall(function() hum:EquipTool(tool) end)
        end
        return tool
    end

    local function approachTarget(part, root)
        local pos = part.Position
        local dir = pos - root.Position
        local flat = Vector3.new(dir.X, 0, dir.Z)
        if flat.Magnitude < 0.1 then flat = Vector3.new(0, 0, 1) end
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

    local function collectNearby(origin, radius, kws, predicate)
        local out = {}
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if (obj:IsA("BasePart") or obj:IsA("Model")) and not isPlayerCharacter(obj) then
                if hasKeyword(obj.Name, kws) and (not predicate or predicate(obj)) then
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
        table.sort(out, function(a, b) return a.dist < b.dist end)
        return out
    end

    -- 砍树光环
    local chopping, chopThread = false, nil
    local function chopLoop()
        while chopping do
            local char, root = getCharacter()
            if not char or not root then
                task.wait(0.15)
            else
                local tool = equipTool(char)
                local trees = collectNearby(root.Position, CONFIG.CHOP_RADIUS, CONFIG.TREE_KEYWORDS)
                if #trees > 0 then
                    local target = trees[1]
                    if target.dist > CONFIG.APPROACH_DIST then
                        approachTarget(target.part, root)
                    end
                    pcall(function()
                        root.CFrame = CFrame.lookAt(root.Position, Vector3.new(target.part.Position.X, root.Position.Y, target.part.Position.Z))
                    end)
                    triggerInteractions(target.obj, target.part, root)
                    if tool then pcall(function() tool:Activate() end) end
                end
                task.wait(CONFIG.AURA_INTERVAL)
            end
        end
    end

    -- 杀戮光环
    local killing, killThread = false, nil
    local function isEnemy(obj)
        if isPlayerCharacter(obj) then return false end
        if obj:IsA("Model") then
            local hum = obj:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then return true end
        end
        return hasKeyword(obj.Name, CONFIG.KILL_KEYWORDS)
    end

    local function killLoop()
        while killing do
            local char, root = getCharacter()
            if not char or not root then
                task.wait(0.15)
            else
                local tool = equipTool(char)
                local targets = collectNearby(root.Position, CONFIG.KILL_RADIUS, CONFIG.KILL_KEYWORDS, isEnemy)
                if #targets > 0 then
                    local target = targets[1]
                    if target.dist > CONFIG.APPROACH_DIST then
                        approachTarget(target.part, root)
                    end
                    pcall(function()
                        root.CFrame = CFrame.lookAt(root.Position, Vector3.new(target.part.Position.X, root.Position.Y, target.part.Position.Z))
                    end)
                    triggerInteractions(target.obj, target.part, root)
                    if tool then pcall(function() tool:Activate() end) end
                end
                task.wait(CONFIG.AURA_INTERVAL)
            end
        end
    end

    -- 传送到篝火：只找名字含 campfire 的对象
    local function teleportToCampfire()
        local _, root = getCharacter()
        if not root then
            warn("[99Nights] 角色未就绪")
            return
        end

        local origin = root.Position
        local bestObj, bestDist = nil, math.huge

        for _, obj in ipairs(Workspace:GetDescendants()) do
            if (obj:IsA("BasePart") or obj:IsA("Model")) and not isPlayerCharacter(obj) then
                if string.find(string.lower(obj.Name), "campfire", 1, true) then
                    local part = getTargetPart(obj)
                    if part then
                        local d = (part.Position - origin).Magnitude
                        if d < bestDist then
                            bestObj, bestDist = obj, d
                        end
                    end
                end
            end
        end

        if not bestObj then
            warn("[99Nights] 未找到 Campfire")
            return
        end

        local part = getTargetPart(bestObj)
        local dest = part.Position + Vector3.new(0, CONFIG.TELEPORT_Y_OFFSET, 0)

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

        triggerInteractions(bestObj, part, root)
        print(string.format("[99Nights] 已传送到 Campfire (%s)", bestObj:GetFullName()))
    end

    -- 收集物品
    local function gatherItems(kws, label)
        local _, root = getCharacter()
        if not root then
            warn("[99Nights] 角色未就绪")
            return 0
        end

        local total = 0
        for _ = 1, CONFIG.GATHER_ROUNDS do
            local targets = {}
            local seenModels = {}

            for _, obj in ipairs(Workspace:GetDescendants()) do
                if (obj:IsA("BasePart") or obj:IsA("Model")) and not isPlayerCharacter(obj) then
                    local skip = false
                    if obj:IsA("BasePart") then
                        local model = obj:FindFirstAncestorOfClass("Model")
                        if model and seenModels[model] then skip = true end
                    end

                    if not skip then
                        local part = getTargetPart(obj)
                        if part and hasKeyword(getCombinedName(obj), kws) then
                            local s = part.Size
                            if s.X <= CONFIG.MAX_ITEM_SIZE and s.Y <= CONFIG.MAX_ITEM_SIZE and s.Z <= CONFIG.MAX_ITEM_SIZE then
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
                    total = total + 1
                end
            end

            task.wait(CONFIG.GATHER_INTERVAL)
        end

        print(string.format("[99Nights] %s 收集完成，触发 %d 次", label, total))
        return total
    end

    -- UI：功能
    Tab_Function:Input({
        ["Title"] = "砍树范围",
        ["Placeholder"] = "默认 45",
        ["Value"] = tostring(CONFIG.CHOP_RADIUS),
        ["Callback"] = function(v)
            local n = tonumber(v)
            if n and n > 0 then CONFIG.CHOP_RADIUS = n end
        end
    })

    Tab_Function:Toggle({
        ["Title"] = "砍树光环",
        ["Callback"] = function(on)
            if on then
                if not chopping then
                    chopping = true
                    chopThread = task.spawn(chopLoop)
                end
            else
                chopping = false
                if chopThread then task.cancel(chopThread); chopThread = nil end
            end
        end
    })

    Tab_Function:Input({
        ["Title"] = "杀戮范围",
        ["Placeholder"] = "默认 45",
        ["Value"] = tostring(CONFIG.KILL_RADIUS),
        ["Callback"] = function(v)
            local n = tonumber(v)
            if n and n > 0 then CONFIG.KILL_RADIUS = n end
        end
    })

    Tab_Function:Toggle({
        ["Title"] = "杀戮光环",
        ["Callback"] = function(on)
            if on then
                if not killing then
                    killing = true
                    killThread = task.spawn(killLoop)
                end
            else
                killing = false
                if killThread then task.cancel(killThread); killThread = nil end
            end
        end
    })

    -- UI：传送
    Tab_Teleport:Button({
        ["Title"] = "传送到篝火",
        ["Callback"] = function()
            teleportToCampfire()
        end
    })

    -- UI：收集
    Tab_Collect:Button({
        ["Title"] = "收集全部木头",
        ["Callback"] = function() gatherItems(CONFIG.LOG_KEYWORDS, "木头(Log)") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集全部胡萝卜",
        ["Callback"] = function() gatherItems(CONFIG.CARROT_KEYWORDS, "胡萝卜(Carrot)") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集全部浆果",
        ["Callback"] = function() gatherItems(CONFIG.BERRY_KEYWORDS, "浆果(Berry)") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有医疗用品",
        ["Callback"] = function() gatherItems(CONFIG.MEDICAL_KEYWORDS, "医疗用品") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有生肉",
        ["Callback"] = function() gatherItems(CONFIG.RAWMEAT_KEYWORDS, "生肉") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有铁",
        ["Callback"] = function() gatherItems(CONFIG.IRON_KEYWORDS, "铁/废料") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有燃烧品",
        ["Callback"] = function() gatherItems(CONFIG.FUEL_KEYWORDS, "燃烧品") end
    })
end
