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

-- 创建窗口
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
        MAX_LOG_SIZE = 12,
        MAX_ITEM_SIZE = 25,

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

    local function hasExactWord(text, kws)
        local low = string.lower(tostring(text or ""))
        for _, kw in ipairs(kws) do
            local k = string.lower(kw)
            if low == k then return true end
            if low:find("%f[%w]" .. k .. "%f[%W]") then return true end
            if low:find("%f[%w]" .. k .. "$") then return true end
            if low:find("^" .. k .. "%f[%W]") then return true end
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

    local function getObjectCenter(obj)
        if not obj or not obj.Parent then return nil end
        if obj:IsA("BasePart") then return obj.Position end
        if obj:IsA("Model") then
            local ok, cf = pcall(function() return obj:GetBoundingBox() end)
            if ok and cf then return cf.Position end
            local ok2, pivot = pcall(function() return obj:GetPivot() end)
            if ok2 and pivot then return pivot.Position end
            local part = obj:FindFirstChildWhichIsA("BasePart", true)
            if part then return part.Position end
        end
        return nil
    end

    -- 收集木头时排除篝火/建筑/场景火源
    local function isPartOfCampfireOrStructure(obj)
        local cur = obj
        for _ = 1, 6 do
            if not cur or cur == Workspace then break end
            local n = string.lower(cur.Name)
            if n:find("campfire", 1, true)
                or n:find("camp_fire", 1, true)
                or n:find("camp fire", 1, true)
                or n:find("bonfire", 1, true)
                or n:find("firepit", 1, true)
                or n:find("fire_pit", 1, true)
                or n:find("fireplace", 1, true)
                or n:find("torch", 1, true)
                or n:find("furnace", 1, true)
                or n:find("stove", 1, true)
                or n:find("wall", 1, true)
                or n:find("floor", 1, true)
                or n:find("roof", 1, true)
                or n:find("house", 1, true)
                or n:find("cabin", 1, true)
                or n:find("hut", 1, true)
                or n:find("shelter", 1, true) then
                return true
            end
            if cur:IsA("Model") or cur:IsA("Folder") then
                if cur:FindFirstChildWhichIsA("Fire", true)
                    or cur:FindFirstChildWhichIsA("Smoke", true)
                    or cur:FindFirstChildWhichIsA("PointLight", true) then
                    return true
                end
            end
            cur = cur.Parent
        end
        return false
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
                local trees = collectNearby(root.Position, CONFIG.CHOP_RADIUS, CONFIG.TREE_KEYWORDS, function(obj)
                    local n = string.lower(obj.Name)
                    return not n:find("log", 1, true) and not isPartOfCampfireOrStructure(obj)
                end)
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
        if isPartOfCampfireOrStructure(obj) then return false end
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

    -- 获取篝火火焰中心
    local function getCampfireCenter(obj)
        local fire = obj:FindFirstChildWhichIsA("Fire", true)
        if fire and fire.Parent and fire.Parent:IsA("BasePart") then
            return fire.Parent.Position
        end
        for _, d in ipairs(obj:GetDescendants()) do
            if d:IsA("BasePart") then
                local n = string.lower(d.Name)
                if n:find("fire", 1, true) or n:find("flame", 1, true) then
                    return d.Position
                end
            end
        end
        return getObjectCenter(obj)
    end

    -- 判断篝火候选并打分
    local function campfireScore(obj)
        if isPlayerCharacter(obj) then return -1 end
        if not (obj:IsA("BasePart") or obj:IsA("Model")) then return -1 end

        local name = string.lower(obj.Name)
        for _, bad in ipairs({ "firework", "firefly", "gun", "torch", "candle", "lantern", "furnace", "stove", "grill", "firearm", "icon", "ui", "gui", "wood", "log" }) do
            if name:find(bad, 1, true) then return -1 end
        end

        local score = 0

        if name == "campfire" or name == "camp fire" or name == "camp_fire" then
            score = score + 1000
        elseif name:find("campfire", 1, true) or name:find("camp fire", 1, true) or name:find("camp_fire", 1, true) or name:find("bonfire", 1, true) or name:find("firepit", 1, true) or name:find("fire pit", 1, true) or name:find("fire_pit", 1, true) or name:find("fireplace", 1, true) then
            score = score + 900
        end

        local hasFire = obj:FindFirstChildWhichIsA("Fire", true) ~= nil
        if hasFire then score = score + 500 end

        local hasPrompt = false
        local list = obj:GetDescendants()
        for _, d in ipairs(list) do
            if d:IsA("ProximityPrompt") then
                local txt = string.lower((d.ActionText or "") .. " " .. (d.ObjectText or ""))
                if txt:find("fire", 1, true) or txt:find("fuel", 1, true) or txt:find("wood", 1, true) or txt:find("warm", 1, true) or txt:find("cook", 1, true) or txt:find("light", 1, true) or txt:find("tend", 1, true) then
                    hasPrompt = true
                    break
                end
            end
        end
        if hasPrompt then score = score + 300 end

        if name:find("fire", 1, true) or name:find("camp", 1, true) then
            score = score + 150
        end

        if obj:IsA("Model") then
            score = score + 80
        end

        return score
    end

    -- 传送到篝火
    local function teleportToCampfire()
        local _, root = getCharacter()
        if not root then
            warn("[99Nights] 角色未就绪")
            return
        end

        local origin = root.Position
        local bestObj, bestScore, bestDist, bestCenter = nil, 0, math.huge, nil
        local fallbackObjs = {}

        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("BasePart") or obj:IsA("Model") then
                local s = campfireScore(obj)
                if s >= 600 then
                    local center = getCampfireCenter(obj)
                    if center then
                        local d = (center - origin).Magnitude
                        if d < 5000 then
                            if s > bestScore or (s == bestScore and d < bestDist) then
                                bestObj, bestScore, bestDist, bestCenter = obj, s, d, center
                            end
                        end
                    end
                elseif s > 0 then
                    local center = getCampfireCenter(obj)
                    if center then
                        local d = (center - origin).Magnitude
                        if d < 5000 then
                            table.insert(fallbackObjs, { obj = obj, score = s, dist = d, center = center })
                        end
                    end
                end
            end
        end

        -- 如果没强命中，从 fallback 里选分数最高且最近的
        if not bestObj and #fallbackObjs > 0 then
            table.sort(fallbackObjs, function(a, b)
                if a.score ~= b.score then return a.score > b.score end
                return a.dist < b.dist
            end)
            local f = fallbackObjs[1]
            bestObj, bestScore, bestDist, bestCenter = f.obj, f.score, f.dist, f.center
        end

        if not bestObj or not bestCenter then
            warn("[99Nights] 未找到篝火，可打印附近含 fire 的对象名")
            local names = {}
            for _, d in ipairs(Workspace:GetDescendants()) do
                if (d:IsA("Model") or d:IsA("BasePart")) and string.lower(d.Name):find("fire", 1, true) then
                    table.insert(names, d:GetFullName())
                    if #names >= 8 then break end
                end
            end
            if #names > 0 then warn("候选: " .. table.concat(names, " | ")) end
            return
        end

        local flat = Vector3.new(origin.X - bestCenter.X, 0, origin.Z - bestCenter.Z)
        if flat.Magnitude < 0.1 then flat = Vector3.new(0, 0, 1) end
        flat = flat.Unit
        local destPos = bestCenter + flat * 5 + Vector3.new(0, CONFIG.TELEPORT_Y_OFFSET, 0)
        local destCF = CFrame.lookAt(destPos, Vector3.new(bestCenter.X, destPos.Y, bestCenter.Z))

        task.spawn(function()
            local endTime = os.clock() + 0.2
            while os.clock() < endTime do
                local _, r = getCharacter()
                if r then
                    pcall(function()
                        r.Anchored = false
                        r.AssemblyLinearVelocity = Vector3.zero
                        r.Velocity = Vector3.zero
                        r.RotVelocity = Vector3.zero
                        r.CFrame = destCF
                    end)
                end
                RunService.Heartbeat:Wait()
            end
        end)

        local part = getTargetPart(bestObj)
        if part then
            triggerInteractions(bestObj, part, root)
        end

        print(string.format("[99Nights] 已传送到篝火 (%s)，分数 %d，距离 %.1f", bestObj:GetFullName(), bestScore, bestDist))
    end

    -- 收集物品
    local function gatherItems(kws, label, strictLog)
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

                    if not skip and not isPartOfCampfireOrStructure(obj) then
                        local part = getTargetPart(obj)
                        if part then
                            local matched = false
                            if strictLog then
                                local n = string.lower(obj.Name)
                                matched = hasExactWord(n, kws)
                                if matched and part.Anchored then
                                    matched = false
                                end
                                if matched and (n:find("tree", 1, true) or n:find("pine", 1, true) or n:find("fir", 1, true)) then
                                    matched = false
                                end
                                local s = part.Size
                                if s.X > CONFIG.MAX_LOG_SIZE or s.Y > CONFIG.MAX_LOG_SIZE or s.Z > CONFIG.MAX_LOG_SIZE then
                                    matched = false
                                end
                            else
                                matched = hasKeyword(getCombinedName(obj), kws)
                                local s = part.Size
                                if s.X > CONFIG.MAX_ITEM_SIZE or s.Y > CONFIG.MAX_ITEM_SIZE or s.Z > CONFIG.MAX_ITEM_SIZE then
                                    matched = false
                                end
                            end

                            if matched then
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
        ["Callback"] = function() gatherItems(CONFIG.LOG_KEYWORDS, "砍树掉落木头", true) end
    })

    Tab_Collect:Button({
        ["Title"] = "收集全部胡萝卜",
        ["Callback"] = function() gatherItems(CONFIG.CARROT_KEYWORDS, "胡萝卜(Carrot)", false) end
    })

    Tab_Collect:Button({
        ["Title"] = "收集全部浆果",
        ["Callback"] = function() gatherItems(CONFIG.BERRY_KEYWORDS, "浆果(Berry)", false) end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有医疗用品",
        ["Callback"] = function() gatherItems(CONFIG.MEDICAL_KEYWORDS, "医疗用品", false) end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有生肉",
        ["Callback"] = function() gatherItems(CONFIG.RAWMEAT_KEYWORDS, "生肉", false) end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有铁",
        ["Callback"] = function() gatherItems(CONFIG.IRON_KEYWORDS, "铁/废料", false) end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有燃烧品",
        ["Callback"] = function() gatherItems(CONFIG.FUEL_KEYWORDS, "燃烧品", false) end
    })
end
