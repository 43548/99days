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

-- 左侧栏 Tab（只留传送和收集）
local Tab_Teleport = Window:Tab({ ["Locked"] = false, ["Title"] = " 传送" })
local Tab_Collect  = Window:Tab({ ["Locked"] = false, ["Title"] = " 收集" })

do
    local NAMES = {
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

    local collecting = false

    local function getCharacter()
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

    local function isInsideFireOrCampfire(obj)
        local cur = obj
        for _ = 1, 6 do
            if not cur or cur == Workspace then break end
            local n = string.lower(cur.Name)
            if n:find("campfire", 1, true)
                or n:find("camp fire", 1, true)
                or n:find("camp_fire", 1, true)
                or n:find("bonfire", 1, true)
                or n:find("firepit", 1, true)
                or n:find("fire pit", 1, true)
                or n:find("fireplace", 1, true) then
                return true
            end
            if cur:IsA("Model") or cur:IsA("Folder") or cur:IsA("BasePart") then
                if cur:FindFirstChildWhichIsA("Fire", true) then
                    return true
                end
            end
            cur = cur.Parent
        end
        return false
    end

    local function fireTouch(obj, part, root)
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

    -- ============================================================
    -- 传送到篝火
    -- ============================================================
    local function findCampfire()
        local _, root = getCharacter()
        if not root then return nil end
        local origin = root.Position
        local bestObj, bestPos, bestScore, bestDist = nil, nil, 0, math.huge

        for _, obj in ipairs(Workspace:GetDescendants()) do
            if (obj:IsA("BasePart") or obj:IsA("Model")) and not isPlayerObj(obj) then
                local n = string.lower(obj.Name)
                local score = 0
                local pos = nil

                if n:find("campfire", 1, true)
                    or n:find("camp fire", 1, true)
                    or n:find("camp_fire", 1, true)
                    or n:find("bonfire", 1, true)
                    or n:find("firepit", 1, true)
                    or n:find("fire pit", 1, true) then
                    score = score + 1000
                end

                if score < 1000 and (obj:IsA("BasePart") or obj:IsA("Model")) then
                    local fire = obj:FindFirstChildWhichIsA("Fire", true)
                    if fire then
                        score = score + 500
                        if fire.Parent and fire.Parent:IsA("BasePart") then
                            pos = fire.Parent.Position
                        end
                    end
                end

                if score > 0 then
                    if not pos then
                        pos = getPos(obj)
                    end
                    if pos then
                        local d = (pos - origin).Magnitude
                        if d < 5000 then
                            if score > bestScore or (score == bestScore and d < bestDist) then
                                bestObj, bestPos, bestScore, bestDist = obj, pos, score, d
                            end
                        end
                    end
                end
            end
        end

        return bestObj, bestPos, bestDist
    end

    local function teleportToCampfire()
        local _, root = getCharacter()
        if not root then
            warn("[99Nights] 角色未就绪")
            return
        end

        local bestObj, bestPos, bestDist = findCampfire()
        if not bestObj or not bestPos then
            warn("[99Nights] 未找到篝火")
            return
        end

        local origin = root.Position
        local dir = origin - bestPos
        local flat = Vector3.new(dir.X, 0, dir.Z)
        if flat.Magnitude < 0.1 then flat = Vector3.new(0, 0, 1) end
        flat = flat.Unit

        local destPos = bestPos + flat * 4 + Vector3.new(0, 3, 0)
        local destCF = CFrame.lookAt(destPos, Vector3.new(bestPos.X, destPos.Y, bestPos.Z))

        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then
            pcall(function()
                hum.Sit = false
                hum:ChangeState(Enum.HumanoidStateType.GettingUp)
            end)
        end

        task.spawn(function()
            local endTime = os.clock() + 0.25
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

        local part = getPart(bestObj)
        if part then fireTouch(bestObj, part, root) end
        print(string.format("[99Nights] 已传送到篝火 (%s)，距离 %.1f", bestObj:GetFullName(), bestDist))
    end

    -- ============================================================
    -- 收集：拉到脚底下（高频强制 CFrame + 触发拾取）
    -- ============================================================
    local function pullItems(namesList, label, strictLog)
        if collecting then return end
        collecting = true

        local _, root = getCharacter()
        if not root then
            collecting = false
            return
        end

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
                        local tooBig = s.X > 25 or s.Y > 25 or s.Z > 25

                        -- 收集木头时排除篝火内部/火堆附近的 Log，避免把篝火拉过来
                        local isFireLog = strictLog and isInsideFireOrCampfire(obj)

                        if not tooBig and not isFireLog then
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

        local _, r0 = getCharacter()
        if not r0 then collecting = false; return end
        local basePos = r0.Position

        for i, item in ipairs(targets) do
            local obj, part = item.obj, item.part
            local angle = (i - 1) * (math.pi * 2 / math.max(#targets, 1))
            local radius = 2.5 + (i % 3) * 1.0
            local destCF = CFrame.new(basePos + Vector3.new(math.cos(angle) * radius, 1, math.sin(angle) * radius))

            task.spawn(function()
                local endTime = os.clock() + 0.18
                while os.clock() < endTime do
                    local _, r = getCharacter()
                    if not r then break end
                    local curDest = CFrame.new(r.Position + Vector3.new(math.cos(angle) * radius, 1, math.sin(angle) * radius))

                    if obj and obj.Parent and part and part.Parent then
                        pcall(function()
                            if obj:IsA("Model") then
                                for _, d in ipairs(obj:GetDescendants()) do
                                    if d:IsA("BasePart") then
                                        d.Anchored = false
                                        d.CanCollide = false
                                        d.CanTouch = true
                                        d.AssemblyLinearVelocity = Vector3.zero
                                        d.Velocity = Vector3.zero
                                    end
                                end
                                obj:PivotTo(curDest)
                            else
                                part.Anchored = false
                                part.CanCollide = false
                                part.CanTouch = true
                                part.CFrame = curDest
                                part.AssemblyLinearVelocity = Vector3.zero
                                part.Velocity = Vector3.zero
                            end
                        end)

                        fireTouch(obj, part, r)
                    end
                    RunService.Heartbeat:Wait()
                end

                local _, r = getCharacter()
                if r and obj and obj.Parent and part and part.Parent then
                    fireTouch(obj, part, r)
                end
            end)
        end

        task.wait(0.22)
        print(string.format("[99Nights] %s 已拉到脚下，共 %d 个", label, #targets))
        collecting = false
    end

    -- ============================================================
    -- UI：传送
    -- ============================================================
    Tab_Teleport:Button({
        ["Title"] = "传送到篝火",
        ["Callback"] = function()
            teleportToCampfire()
        end
    })

    -- ============================================================
    -- UI：收集
    -- ============================================================
    Tab_Collect:Button({
        ["Title"] = "收集全部木头",
        ["Callback"] = function() pullItems(NAMES.LOG, "木头(Log)", true) end
    })

    Tab_Collect:Button({
        ["Title"] = "收集全部胡萝卜",
        ["Callback"] = function() pullItems(NAMES.CARROT, "胡萝卜(Carrot)", false) end
    })

    Tab_Collect:Button({
        ["Title"] = "收集全部浆果",
        ["Callback"] = function() pullItems(NAMES.BERRY, "浆果(Berry)", false) end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有医疗用品",
        ["Callback"] = function() pullItems(NAMES.MEDICAL, "医疗用品(Bandage/Medkit)", false) end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有生肉",
        ["Callback"] = function() pullItems(NAMES.RAWMEAT, "生肉", false) end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有铁",
        ["Callback"] = function() pullItems(NAMES.IRON, "铁/废料", false) end
    })

    Tab_Collect:Button({
        ["Title"] = "收集所有燃烧品",
        ["Callback"] = function() pullItems(NAMES.FUEL, "燃烧品", false) end
    })
end
