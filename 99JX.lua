-- 基础服务定义
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

-- 加载 WindUI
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

-- 左侧栏
local Tab_Function = Window:Tab({ ["Locked"] = false, ["Title"] = " 功能" })
local Tab_Teleport = Window:Tab({ ["Locked"] = false, ["Title"] = " 传送" })
local Tab_Collect  = Window:Tab({ ["Locked"] = false, ["Title"] = " 收集" })

do
    -- ===== 精确词表（只认准确名字，不做关键词搜索） =====
    local NAMES = {
        CAMPFIRE = { "campfire" },
        TREE     = { "tree", "pine", "fir", "spruce" },
        ENEMY    = { "wolf", "bear", "boar", "deer", "moose", "cougar", "fox" },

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

    local function getCharacter()
        local char = LocalPlayer.Character
        return char, char and char:FindFirstChild("HumanoidRootPart")
    end

    local function isExactName(name, list)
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

    local function fireInteract(obj, part, root)
        if not part then return end
        pcall(function()
            if part.CanTouch == false then part.CanTouch = true end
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
    end

    local function equipAnyTool(char)
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
        local tool = char and char:FindFirstChildOfClass("Tool")
        if not tool and backpack then
            for _, t in ipairs(backpack:GetChildren()) do
                if t:IsA("Tool") then tool = t; break end
            end
        end
        if tool and hum and tool.Parent ~= char then
            pcall(function() hum:EquipTool(tool) end)
        end
        return tool
    end

    local function findNearestExact(namesList, radius)
        local _, root = getCharacter()
        if not root then return nil end
        local origin = root.Position
        local bestObj, bestPart, bestDist = nil, nil, math.huge

        for _, obj in ipairs(Workspace:GetDescendants()) do
            if (obj:IsA("BasePart") or obj:IsA("Model")) and not isPlayerObj(obj) then
                if isExactName(obj.Name, namesList) then
                    local part = getPart(obj)
                    local pos = getPos(obj)
                    if part and pos then
                        local d = (pos - origin).Magnitude
                        if d <= radius and d < bestDist then
                            bestObj, bestPart, bestDist = obj, part, d
                        end
                    end
                end
            end
        end
        return bestObj, bestPart, bestDist
    end

    -- ===== 砍树光环 =====
    local chopping, chopConn = false, nil
    local function startChop()
        if chopping then return end
        chopping = true
        chopConn = task.spawn(function()
            while chopping do
                local char, root = getCharacter()
                if char and root then
                    local tool = equipAnyTool(char)
                    local obj, part = findNearestExact(NAMES.TREE, CHOP_RADIUS)
                    if obj and part then
                        local pos = part.Position
                        local dir = pos - root.Position
                        local flat = Vector3.new(dir.X, 0, dir.Z)
                        if flat.Magnitude > 0.1 then flat = flat.Unit else flat = Vector3.new(0, 0, 1) end
                        local dest = pos - flat * 5 + Vector3.new(0, 2, 0)
                        pcall(function()
                            root.CFrame = CFrame.lookAt(dest, Vector3.new(pos.X, dest.Y, pos.Z))
                        end)
                        fireInteract(obj, part, root)
                        if tool then pcall(function() tool:Activate() end) end
                    end
                end
                task.wait(0.12)
            end
        end)
    end

    local function stopChop()
        chopping = false
        if chopConn then task.cancel(chopConn); chopConn = nil end
    end

    -- ===== 杀戮光环 =====
    local killing, killConn = false, nil
    local function startKill()
        if killing then return end
        killing = true
        killConn = task.spawn(function()
            while killing do
                local char, root = getCharacter()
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
                        local pos = bestPart.Position
                        local dir = pos - root.Position
                        local flat = Vector3.new(dir.X, 0, dir.Z)
                        if flat.Magnitude > 0.1 then flat = flat.Unit else flat = Vector3.new(0, 0, 1) end
                        local dest = pos - flat * 4 + Vector3.new(0, 2, 0)
                        pcall(function()
                            root.CFrame = CFrame.lookAt(dest, Vector3.new(pos.X, dest.Y, pos.Z))
                        end)
                        fireInteract(bestObj, bestPart, root)
                        if tool then pcall(function() tool:Activate() end) end
                    end
                end
                task.wait(0.12)
            end
        end)
    end

    local function stopKill()
        killing = false
        if killConn then task.cancel(killConn); killConn = nil end
    end

    -- ===== 传送到篝火（只认 Campfire，不再跳过父级） =====
    local function teleportToCampfire()
        local _, root = getCharacter()
        if not root then return end

        local origin = root.Position
        local bestObj, bestPos, bestDist = nil, nil, math.huge

        for _, obj in ipairs(Workspace:GetDescendants()) do
            if (obj:IsA("BasePart") or obj:IsA("Model")) and not isPlayerObj(obj) then
                if isExactName(obj.Name, NAMES.CAMPFIRE) then
                    local pos = getPos(obj)
                    if pos then
                        local d = (pos - origin).Magnitude
                        if d < bestDist then
                            bestObj, bestPos, bestDist = obj, pos, d
                        end
                    end
                end
            end
        end

        if not bestObj or not bestPos then
            warn("[99Nights] 未找到名字为 Campfire 的对象")
            return
        end

        local dir = origin - bestPos
        local flat = Vector3.new(dir.X, 0, dir.Z)
        if flat.Magnitude < 0.1 then flat = Vector3.new(0, 0, 1) end
        flat = flat.Unit

        local dest = bestPos + flat * 4 + Vector3.new(0, 3, 0)
        root.CFrame = CFrame.lookAt(dest, Vector3.new(bestPos.X, dest.Y, bestPos.Z))

        task.wait(0.1)
        local part = getPart(bestObj)
        if part then fireInteract(bestObj, part, root) end
        print("[99Nights] 已传送到 Campfire")
    end

    -- ===== 收集（用玩家瞬移触发拾取，不再拉动物品导致卡住） =====
    local collecting = false
    local function collectByExact(namesList, label)
        if collecting then return end
        collecting = true

        local char, root = getCharacter()
        if not root then collecting = false; return end

        local startCF = root.CFrame
        local targets = {}
        local seen = {}

        for _, obj in ipairs(Workspace:GetDescendants()) do
            if (obj:IsA("BasePart") or obj:IsA("Model")) and not isPlayerObj(obj) then
                if isExactName(obj.Name, namesList) then
                    local skip = false
                    if obj:IsA("BasePart") then
                        local m = obj:FindFirstAncestorOfClass("Model")
                        if m and seen[m] then skip = true end
                    end
                    if not skip then
                        local part = getPart(obj)
                        local pos = getPos(obj)
                        if part and pos then
                            table.insert(targets, { obj = obj, part = part, pos = pos })
                            if obj:IsA("Model") then seen[obj] = true end
                        end
                    end
                end
            end
        end

        if #targets == 0 then
            warn("[99Nights] 没有找到: " .. label)
            collecting = false
            return
        end

        for _, item in ipairs(targets) do
            local c, r = getCharacter()
            if not r then break end
            local dest = item.pos + Vector3.new(0, 2.5, 0)
            pcall(function()
                r.Anchored = false
                r.AssemblyLinearVelocity = Vector3.zero
                r.Velocity = Vector3.zero
                r.CFrame = CFrame.new(dest)
            end)
            task.wait(0.05)
            fireInteract(item.obj, item.part, r)
            task.wait(0.05)
        end

        -- 回到原位
        local _, r = getCharacter()
        if r then
            pcall(function() r.CFrame = startCF end)
        end

        print("[99Nights] 收集完成: " .. label .. " (" .. #targets .. "个)")
        collecting = false
    end

    -- ===== UI：功能 =====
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

    -- ===== UI：传送 =====
    Tab_Teleport:Button({
        ["Title"] = "传送到篝火",
        ["Callback"] = function()
            teleportToCampfire()
        end
    })

    -- ===== UI：收集 =====
    Tab_Collect:Button({
        ["Title"] = "收集全部木头",
        ["Callback"] = function() collectByExact(NAMES.LOG, "Log") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集全部胡萝卜",
        ["Callback"] = function() collectByExact(NAMES.CARROT, "Carrot") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集全部浆果",
        ["Callback"] = function() collectByExact(NAMES.BERRY, "Berry") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有医疗用品",
        ["Callback"] = function() collectByExact(NAMES.MEDICAL, "Bandage/Medkit") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有生肉",
        ["Callback"] = function() collectByExact(NAMES.RAWMEAT, "Morsel/Steak/Ribs/Mackerel/Salmon") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有铁",
        ["Callback"] = function() collectByExact(NAMES.IRON, "Iron/Scrap") end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有燃烧品",
        ["Callback"] = function() collectByExact(NAMES.FUEL, "Fuel/Burnables") end
    })
end
