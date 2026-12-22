-- 基础服务定义
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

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
    -- 精确名称表（小写，完全匹配）
    local NAMES = {
        CAMPFIRE = { "campfire" },
        TREE     = { "tree", "pine", "fir", "spruce" },

        LOG      = { "log" },
        CARROT   = { "carrot" },
        BERRY    = { "berry" },
        MEDICAL  = { "bandage", "medkit" },
        RAWMEAT  = { "morsel", "steak", "ribs", "mackerel", "salmon" },

        IRON = {
            "bolt", "sheet metal", "broken fan", "old radio", "broken microwave",
            "tyre", "metal chair", "old car engine", "washing machine",
            "cultist experiment", "cultist prototype", "ufo junk", "ufo component", "scrap"
        },

        FUEL = {
            "log", "chair", "biofuel", "coal", "fuel canister", "oil barrel",
            "cultist king corpse", "alien corpse", "elite alien corpse",
            "wolf corpse", "alpha wolf corpse", "bear corpse",
            "super log", "purple fur tufts"
        },
    }

    local CHOP_RADIUS = 45
    local KILL_RADIUS = 45
    local collecting = false

    local function getRoot()
        local char = LocalPlayer.Character
        return char, char and char:FindFirstChild("HumanoidRootPart")
    end

    local function exactMatch(name, list)
        local low = string.lower(tostring(name or ""))
        for _, v in ipairs(list) do
            if low == v then return true end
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

    local function getPos(obj)
        if not obj or not obj.Parent then return nil end
        if obj:IsA("BasePart") then return obj.Position end
        if obj:IsA("Model") then
            local ok, cf = pcall(function() return obj:GetPivot() end)
            if ok and cf then return cf.Position end
            local p = obj:FindFirstChildWhichIsA("BasePart", true)
            if p then return p.Position end
        end
        return nil
    end

    local function triggerPickup(obj, part, root)
        if not part then return end
        pcall(function()
            part.CanTouch = true
        end)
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

    local function equipAnyTool(char)
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
        local tool = char and char:FindFirstChildOfClass("Tool")
        if not tool and bp then
            for _, t in ipairs(bp:GetChildren()) do
                if t:IsA("Tool") then tool = t; break end
            end
        end
        if tool and hum and tool.Parent ~= char then
            pcall(function() hum:EquipTool(tool) end)
        end
        return tool
    end

    -- 传送到篝火（优先精确 Campfire，找不到则按 Fire 实例定位）
    local function teleportToCampfire()
        local _, root = getRoot()
        if not root then return end

        local origin = root.Position
        local targetObj, targetPos, bestDist = nil, nil, math.huge

        -- 1. 精确 campfire
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if (obj:IsA("BasePart") or obj:IsA("Model")) and not isPlayerObj(obj) then
                if exactMatch(obj.Name, NAMES.CAMPFIRE) then
                    local pos = getPos(obj)
                    if pos then
                        local d = (pos - origin).Magnitude
                        if d < bestDist then
                            targetObj, targetPos, bestDist = obj, pos, d
                        end
                    end
                end
            end
        end

        -- 2. 兜底：带 Fire 实例的模型/部件
        if not targetObj then
            for _, obj in ipairs(Workspace:GetDescendants()) do
                if (obj:IsA("BasePart") or obj:IsA("Model")) and not isPlayerObj(obj) then
                    local fire = obj:FindFirstChildWhichIsA("Fire", true)
                    if fire then
                        local pos = (fire.Parent and fire.Parent:IsA("BasePart")) and fire.Parent.Position or getPos(obj)
                        if pos then
                            local d = (pos - origin).Magnitude
                            if d < bestDist then
                                targetObj, targetPos, bestDist = obj, pos, d
                            end
                        end
                    end
                end
            end
        end

        if not targetObj or not targetPos then
            warn("[99Nights] 未找到篝火")
            return
        end

        local dir = origin - targetPos
        local flat = Vector3.new(dir.X, 0, dir.Z)
        if flat.Magnitude < 0.1 then flat = Vector3.new(0, 0, 1) end
        flat = flat.Unit

        local dest = targetPos + flat * 4 + Vector3.new(0, 3, 0)
        local destCF = CFrame.lookAt(dest, Vector3.new(targetPos.X, dest.Y, targetPos.Z))

        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then pcall(function() hum.Sit = false end) end

        -- 锁定 0.3 秒防服务端拉回
        task.spawn(function()
            local endTime = os.clock() + 0.3
            while os.clock() < endTime do
                local _, r = getRoot()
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

        local part = getPart(targetObj)
        if part then triggerPickup(targetObj, part, root) end
        print(string.format("[99Nights] 已传送到篝火 (%s)", targetObj:GetFullName()))
    end

    -- 拉取物资到玩家脚下（不移动玩家）
    local function pullItems(namesList, label)
        if collecting then return end
        collecting = true

        local _, root = getRoot()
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
                        if s.X <= 25 and s.Y <= 25 and s.Z <= 25 then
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
            warn("[99Nights] 没找到: " .. label)
            collecting = false
            return
        end

        local count = 0
        for i, item in ipairs(targets) do
            local _, r = getRoot()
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
        local _, r = getRoot()
        if r then
            for _, item in ipairs(targets) do
                if item.obj and item.obj.Parent and item.part and item.part.Parent then
                    triggerPickup(item.obj, item.part, r)
                end
            end
        end

        print(string.format("[99Nights] %s 已拉到脚下 (%d)", label, count))
        collecting = false
    end

    -- 砍树光环
    local chopping, chopThread = false, nil
    local function startChop()
        if chopping then return end
        chopping = true
        chopThread = task.spawn(function()
            while chopping do
                local char, root = getRoot()
                if char and root then
                    local tool = equipAnyTool(char)
                    local origin = root.Position
                    local bestObj, bestPart, bestDist = nil, nil, math.huge

                    for _, obj in ipairs(Workspace:GetDescendants()) do
                        if (obj:IsA("BasePart") or obj:IsA("Model")) and not isPlayerObj(obj) then
                            if exactMatch(obj.Name, NAMES.TREE) then
                                local part = getPart(obj)
                                if part then
                                    local d = (part.Position - origin).Magnitude
                                    if d <= CHOP_RADIUS and d < bestDist then
                                        bestObj, bestPart, bestDist = obj, part, d
                                    end
                                end
                            end
                        end
                    end

                    if bestObj and bestPart then
                        if bestDist > 6 then
                            local pos = bestPart.Position
                            local flat = Vector3.new(pos.X - origin.X, 0, pos.Z - origin.Z)
                            if flat.Magnitude > 0.1 then flat = flat.Unit else flat = Vector3.new(0, 0, 1) end
                            local dest = pos - flat * 4 + Vector3.new(0, 2, 0)
                            pcall(function()
                                root.CFrame = CFrame.lookAt(dest, Vector3.new(pos.X, dest.Y, pos.Z))
                            end)
                        end
                        triggerPickup(bestObj, bestPart, root)
                        if tool then pcall(function() tool:Activate() end) end
                    end
                end
                task.wait(0.15)
            end
        end)
    end

    local function stopChop()
        chopping = false
        if chopThread then task.cancel(chopThread); chopThread = nil end
    end

    -- 杀戮光环
    local killing, killThread = false, nil
    local function startKill()
        if killing then return end
        killing = true
        killThread = task.spawn(function()
            while killing do
                local char, root = getRoot()
                if char and root then
                    local tool = equipAnyTool(char)
                    local origin = root.Position
                    local bestObj, bestPart, bestDist = nil, nil, math.huge

                    for _, obj in ipairs(Workspace:GetDescendants()) do
                        if obj:IsA("Model") and not isPlayerObj(obj) then
                            local hum = obj:FindFirstChildOfClass("Humanoid")
                            if hum and hum.Health > 0 then
                                local part = getPart(obj)
                                if part then
                                    local d = (part.Position - origin).Magnitude
                                    if d <= KILL_RADIUS and d < bestDist then
                                        bestObj, bestPart, bestDist = obj, part, d
                                    end
                                end
                            end
                        end
                    end

                    if bestObj and bestPart then
                        if bestDist > 5 then
                            local pos = bestPart.Position
                            local flat = Vector3.new(pos.X - origin.X, 0, pos.Z - origin.Z)
                            if flat.Magnitude > 0.1 then flat = flat.Unit else flat = Vector3.new(0, 0, 1) end
                            local dest = pos - flat * 4 + Vector3.new(0, 2, 0)
                            pcall(function()
                                root.CFrame = CFrame.lookAt(dest, Vector3.new(pos.X, dest.Y, pos.Z))
                            end)
                        end
                        triggerPickup(bestObj, bestPart, root)
                        if tool then pcall(function() tool:Activate() end) end
                    end
                end
                task.wait(0.15)
            end
        end)
    end

    local function stopKill()
        killing = false
        if killThread then task.cancel(killThread); killThread = nil end
    end

    -- UI：功能
    Tab_Function:Input({
        ["Title"] = "砍树范围",
        ["Placeholder"] = "默认 45",
        ["Value"] = tostring(CHOP_RADIUS),
        ["Callback"] = function(v)
            local n = tonumber(v)
            if n and n > 0 then CHOP_RADIUS = n end
        end
    })

    Tab_Function:Toggle({
        ["Title"] = "砍树光环",
        ["Callback"] = function(on)
            if on then startChop() else stopChop() end
        end
    })

    Tab_Function:Input({
        ["Title"] = "杀戮范围",
        ["Placeholder"] = "默认 45",
        ["Value"] = tostring(KILL_RADIUS),
        ["Callback"] = function(v)
            local n = tonumber(v)
            if n and n > 0 then KILL_RADIUS = n end
        end
    })

    Tab_Function:Toggle({
        ["Title"] = "杀戮光环",
        ["Callback"] = function(on)
            if on then startKill() else stopKill() end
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
        ["Callback"] = function() pullItems(NAMES.LOG, "木头") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集全部胡萝卜",
        ["Callback"] = function() pullItems(NAMES.CARROT, "胡萝卜") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集全部浆果",
        ["Callback"] = function() pullItems(NAMES.BERRY, "浆果") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有医疗用品",
        ["Callback"] = function() pullItems(NAMES.MEDICAL, "医疗用品") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有生肉",
        ["Callback"] = function() pullItems(NAMES.RAWMEAT, "生肉") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有铁",
        ["Callback"] = function() pullItems(NAMES.IRON, "铁") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有燃烧品",
        ["Callback"] = function() pullItems(NAMES.FUEL, "燃烧品") end
    })
end
