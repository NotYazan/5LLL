-- Blox Fruits: light fruit scan + optional markers. No imports from other Commands folders.
local FRUITS_VERSION = 30
local DEFAULT_BOOTSTRAP = "https://raw.githubusercontent.com/NotYazan/5LLL/58f9fe0/Main.lua"
return function(ctx)
    local Window = ctx.Window
    local toast = ctx.toast
    local Store = ctx.Store
    local Players = game:GetService("Players")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local CollectionService = game:GetService("CollectionService")
    local HttpService = game:GetService("HttpService")
    local TeleportService = game:GetService("TeleportService")
    local LocalPlayer = Players.LocalPlayer

    local SCAN_SECONDS = 10
    local HOP_COOLDOWN = 12
    local EMPTY_SCANS_BEFORE_HOP = 1
    local YIELD_EVERY = 600
    local ESP_FOLDER = "5LLL-FruitsEsp"
    local TAG = "5LLLFruitEspMark"

    local FLY_FIND_EVERY = 1.2
    local FLY_ARRIVE = 7

    local loopToken = 0
    local flyToken = 0
    local flyEnabled = false
    local collectEnabled = false
    local flyConn = nil
    local flyActiveRelease = nil
    local statusParagraph
    local lastCount = -1
    local scanEnabled = false
    local markersOn = false
    local hopWhenEmpty = false
    local emptyStreak = 0
    local hopping = false
    local lastHopAt = 0
    local watchedJobId = game.JobId
    local lastScanObject = nil
    local lastScanPart = nil
    local lastScanCount = 0
    local lastScanSecondsLeft = SCAN_SECONDS
    local flyStatusText = nil
    local PREFS_PATH = "SH3DOW/fruits_prefs.json"

    local function readPrefs()
        local out = { scan = false, markers = false, fly = false, hopEmpty = false, collect = false }
        if type(Store.FruitsPrefs) == "table" then
            for key, default in pairs(out) do
                if Store.FruitsPrefs[key] ~= nil then
                    out[key] = Store.FruitsPrefs[key] == true
                end
            end
        end
        if type(readfile) == "function" and type(isfile) == "function" and isfile(PREFS_PATH) then
            local ok, raw = pcall(readfile, PREFS_PATH)
            if ok and type(raw) == "string" and raw ~= "" then
                local okJson, data = pcall(HttpService.JSONDecode, HttpService, raw)
                if okJson and type(data) == "table" then
                    for key in pairs(out) do
                        if data[key] ~= nil then
                            out[key] = data[key] == true
                        end
                    end
                end
            end
        end
        Store.FruitsPrefs = out
        return out
    end

    local function writePrefs()
        Store.FruitsPrefs = {
            scan = scanEnabled,
            markers = markersOn,
            fly = flyEnabled,
            hopEmpty = hopWhenEmpty,
            collect = collectEnabled,
        }
        if type(writefile) == "function" then
            if type(makefolder) == "function" then
                pcall(makefolder, "SH3DOW")
            end
            pcall(writefile, PREFS_PATH, HttpService:JSONEncode(Store.FruitsPrefs))
        end
    end

    local prefs = readPrefs()
    scanEnabled = prefs.scan
    markersOn = prefs.markers
    flyEnabled = prefs.fly
    hopWhenEmpty = prefs.hopEmpty
    collectEnabled = prefs.collect

    -- Declared up front so OasisUI callbacks never hit nil (Luau forward-reference rule).
    local stopFly
    local startFlyWorker
    local startWorker
    local ensureWorker
    local workerNeeded

    local function stashRoots()
        local roots = { workspace }
        for _, name in ipairs({ "MapStash", "Unloaded" }) do
            local folder = ReplicatedStorage:FindFirstChild(name)
            if folder then
                table.insert(roots, folder)
            end
        end
        return roots
    end

    local function inCharacter(object)
        local node = object.Parent
        while node and node ~= workspace do
            if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then
                return true
            end
            node = node.Parent
        end
        return false
    end

    local function inStash(object, stashes)
        for _, folder in ipairs(stashes) do
            if object:IsDescendantOf(folder) then
                return true
            end
        end
        return false
    end

    local function fruitNamed(name)
        local lower = string.match(string.lower(name), "^%s*(.-)%s*$")
        return lower == "fruit" or string.sub(lower, -6) == " fruit"
    end

    local function looksLikeFruit(object)
        if object:IsA("Tool") then
            return object:FindFirstChild("Fruit") ~= nil
                or string.find(string.lower(object.Name), "fruit", 1, true) ~= nil
        end
        if not object:IsA("Model") or object:FindFirstChildOfClass("Humanoid") then
            return false
        end
        if object:FindFirstAncestorWhichIsA("Tool") then
            return false
        end
        local parent = object.Parent
        if parent and parent:IsA("Tool") then
            return false
        end
        if parent and parent:IsA("Model") and fruitNamed(parent.Name) and parent ~= object then
            return false
        end
        local inner = object:FindFirstChild("Fruit")
        if fruitNamed(object.Name) then
            return true
        end
        if inner and inner:IsA("BasePart") then
            return true
        end
        if object:FindFirstChild("Handle") and inner then
            return true
        end
        return false
    end

    local function heldFruitTools()
        local set = {}
        for _, holder in ipairs({ LocalPlayer:FindFirstChild("Backpack"), LocalPlayer.Character }) do
            if holder then
                for _, child in ipairs(holder:GetChildren()) do
                    if child:IsA("Tool") then
                        if child:FindFirstChild("Fruit") or string.find(string.lower(child.Name), "fruit", 1, true) then
                            set[child] = true
                        end
                    end
                end
            end
        end
        return set
    end

    local function newFruitInInventory(before)
        for tool in pairs(heldFruitTools()) do
            if not before[tool] then
                return tool
            end
        end
        return nil
    end

    local function fruitTouchParts(fruit)
        local list, seen = {}, {}
        local function add(part)
            if part and part:IsA("BasePart") and not seen[part] then
                seen[part] = true
                list[#list + 1] = part
            end
        end
        if fruit:IsA("BasePart") then
            add(fruit)
        end
        add(fruit:FindFirstChild("Handle"))
        add(fruit:FindFirstChild("Fruit"))
        for _, child in ipairs(fruit:GetDescendants()) do
            if child:IsA("BasePart") then
                add(child)
            end
        end
        return list
    end

    local function touchFruitForPickup(fruit, root)
        local parts = fruitTouchParts(fruit)
        if #parts == 0 or not root then
            return false
        end
        local wasAnchored = root.Anchored
        root.Anchored = true
        for _, part in ipairs(parts) do
            if part.Parent and part:IsDescendantOf(workspace) then
                root.CFrame = part.CFrame
                root.AssemblyLinearVelocity = Vector3.zero
                local touch = firetouchinterest
                    or (type(syn) == "table" and syn.firetouchinterest)
                    or (type(fluxus) == "table" and fluxus.firetouchinterest)
                if type(touch) == "function" then
                    pcall(touch, root, part, 0)
                    task.wait(0.05)
                    pcall(touch, root, part, 1)
                end
            end
        end
        root.Anchored = wasAnchored
        for _, child in ipairs(fruit:GetDescendants()) do
            if child:IsA("ProximityPrompt") and type(fireproximityprompt) == "function" then
                pcall(fireproximityprompt, child)
                break
            end
            if child:IsA("ClickDetector") and type(fireclickdetector) == "function" then
                pcall(fireclickdetector, child)
                break
            end
        end
        return true
    end

    local function tryPickupFruit(fruit)
        if not collectEnabled or not fruit then
            return false, "off"
        end
        if not fruit.Parent then
            return false, "gone"
        end
        local before = heldFruitTools()
        local root = rootPart()
        if not root then
            return false, "no_char"
        end
        for _ = 1, 5 do
            if not fruit.Parent then
                local early = newFruitInInventory(before)
                if early then
                    return true, early.Name
                end
                return true, "gone"
            end
            touchFruitForPickup(fruit, root)
            task.wait(0.12)
            local got = newFruitInInventory(before)
            if got then
                return true, got.Name
            end
        end
        return false, "no_pickup"
    end

    local function fruitPart(object)
        local handle = object:FindFirstChild("Handle")
        if handle and handle:IsA("BasePart") then
            return handle
        end
        local inner = object:FindFirstChild("Fruit")
        if inner and inner:IsA("BasePart") then
            return inner
        end
        return (inner or object):FindFirstChildWhichIsA("BasePart", true)
    end

    local function onGround(object, stashes)
        if not object.Parent or inCharacter(object) then
            return false
        end
        if inStash(object, stashes) then
            return false
        end
        return object:IsDescendantOf(workspace)
    end

    local function getEspHost()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        if not pg then
            return nil
        end
        local host = pg:FindFirstChild(ESP_FOLDER)
        if host then
            return host
        end
        host = Instance.new("Folder")
        host.Name = ESP_FOLDER
        host.Parent = pg
        return host
    end

    local function stopWorker()
        loopToken += 1
    end

    local function sweepVisuals()
        local okTag, tagged = pcall(function()
            return CollectionService:GetTagged(TAG)
        end)
        if okTag and type(tagged) == "table" then
            for _, inst in ipairs(tagged) do
                if inst.Parent then
                    pcall(inst.Destroy, inst)
                end
            end
        end

        local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
        if pg then
            local host = pg:FindFirstChild(ESP_FOLDER)
            if host then
                pcall(host.Destroy, host)
            end
        end

    end

    local function sweepAll()
        stopWorker()
        stopFly()
        flyEnabled = false
        sweepVisuals()
    end

    local function clearMarkersOnly()
        local okTag, tagged = pcall(function()
            return CollectionService:GetTagged(TAG)
        end)
        if okTag and type(tagged) == "table" then
            for _, inst in ipairs(tagged) do
                if inst.Parent then
                    pcall(inst.Destroy, inst)
                end
            end
        end
        local host = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
        if host then
            host = host:FindFirstChild(ESP_FOLDER)
            if host then
                for _, child in ipairs(host:GetChildren()) do
                    pcall(child.Destroy, child)
                end
            end
        end
    end

    local function attachMarker(object, part, host)
        local billboard = Instance.new("BillboardGui")
        billboard.Name = "FruitMark"
        billboard.Size = UDim2.fromOffset(80, 28)
        billboard.StudsOffset = Vector3.new(0, 3, 0)
        billboard.AlwaysOnTop = true
        billboard.MaxDistance = 6000
        billboard.Adornee = part
        billboard.Parent = host

        local label = Instance.new("TextLabel")
        label.BackgroundTransparency = 1
        label.Size = UDim2.fromScale(1, 1)
        label.Font = Enum.Font.GothamBold
        label.TextSize = 14
        label.TextColor3 = Color3.fromRGB(255, 210, 90)
        label.TextStrokeTransparency = 0.4
        label.Text = object.Name == "Fruit" and "Fruit" or object.Name
        label.Parent = billboard

        pcall(function()
            CollectionService:AddTag(billboard, TAG)
        end)
    end

    local function stashList()
        local stashes = {}
        for _, name in ipairs({ "MapStash", "Unloaded" }) do
            local folder = ReplicatedStorage:FindFirstChild(name)
            if folder then
                table.insert(stashes, folder)
            end
        end
        return stashes
    end

    local function forEachGroundFruit(callback)
        local stashes = stashList()
        local steps = 0
        for _, root in ipairs(stashRoots()) do
            local ok, list = pcall(root.GetDescendants, root)
            if ok and type(list) == "table" then
                for _, object in ipairs(list) do
                    if looksLikeFruit(object) and onGround(object, stashes) then
                        callback(object)
                    end
                    steps += 1
                    if steps % YIELD_EVERY == 0 then
                        task.wait()
                    end
                end
            end
        end
    end

    local function findNearestFruit()
        local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        if not hrp then
            return nil
        end
        local nearest
        local nearestDist = math.huge
        forEachGroundFruit(function(object)
            local part = fruitPart(object)
            if part then
                local dist = (hrp.Position - part.Position).Magnitude
                if dist < nearestDist then
                    nearestDist = dist
                    nearest = object
                end
            end
        end)
        return nearest, nearestDist
    end

    local function scanOnce(showMarkers)
        if showMarkers then
            clearMarkersOnly()
        end

        local host = showMarkers and getEspHost() or nil
        local seen = {}
        local ground = 0
        local nearestObj
        local nearestPart
        local nearestDist = math.huge
        local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")

        forEachGroundFruit(function(object)
            if seen[object] then
                return
            end
            local part = fruitPart(object)
            if not part or not part.Parent then
                return
            end
            seen[object] = true
            ground += 1
            if hrp then
                local dist = (hrp.Position - part.Position).Magnitude
                if dist < nearestDist then
                    nearestDist = dist
                    nearestObj = object
                    nearestPart = part
                end
            end
            if host then
                attachMarker(object, part, host)
            end
        end)

        lastScanObject = nearestObj
        lastScanPart = nearestPart
        return ground
    end

    local lastStatusKey = ""

    local function setStatus(text)
        lastStatusKey = text
        if statusParagraph and type(statusParagraph.SetContent) == "function" then
            statusParagraph:SetContent(text)
        end
    end

    local function hopStatusWord()
        if not hopWhenEmpty then
            return "off"
        end
        return string.format("%d/%d", emptyStreak, EMPTY_SCANS_BEFORE_HOP)
    end

    -- Three lines always — stops OasisUI Paragraph auto-height jumping.
    local function setStatus3(line1, line2, line3)
        local body = string.format("%s\n%s\n%s", line1 or "—", line2 or "—", line3 or "—")
        setStatus(body)
    end

    local function formatScanStatus(count, secondsLeft)
        if flyEnabled and type(flyStatusText) == "string" and flyStatusText ~= "" then
            return string.format(
                "%s\nMap: %d · %ds\nHop: %s",
                flyStatusText,
                count,
                math.max(0, secondsLeft),
                hopStatusWord()
            )
        end
        return string.format(
            "Map: %d\nNext: %ds\nHop: %s",
            count,
            math.max(0, secondsLeft),
            hopStatusWord()
        )
    end

    local function setScanCountdown(count, secondsLeft)
        lastScanCount = count
        lastScanSecondsLeft = secondsLeft
        local key = tostring(count)
            .. ":"
            .. tostring(secondsLeft)
            .. ":"
            .. tostring(emptyStreak)
            .. ":"
            .. tostring(flyStatusText or "")
        if key == lastStatusKey then
            return
        end
        lastStatusKey = key
        setStatus(formatScanStatus(count, secondsLeft))
    end

    local function pushFlyStatus(text)
        flyStatusText = text
        setScanCountdown(lastScanCount, lastScanSecondsLeft)
    end

    local function waitUntilNextScan(token, count)
        local deadline = os.clock() + SCAN_SECONDS
        local lastShown = -1
        while token == loopToken and workerNeeded() do
            local left = deadline - os.clock()
            if left <= 0 then
                break
            end
            local shown = math.ceil(left)
            if shown ~= lastShown then
                lastShown = shown
                setScanCountdown(count, shown)
            end
            task.wait(0.25)
        end
    end

    local function rootPart()
        local char = LocalPlayer.Character
        return char and char:FindFirstChild("HumanoidRootPart")
    end


    local function createFlyMove()
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local LocalPlayer = Players.LocalPlayer

    local FlySpeed = 180
    local FLY_ACCEL = 200
    local FLY_MIN_CAP = 110
    local SNAP_STUDS = 12
    local STREAM_AHEAD_SEC = 1.5
    local STREAM_AHEAD_STUDS = 400
    local ARRIVE_STUDS = 14
    local PROGRESS_STUDS = 4
    local STALL_SEC = 8
    local CANCEL_GRACE = 1

    local CanReadPaused = pcall(function()
        return LocalPlayer.GameplayPaused
    end)

    local function gameplayPaused()
        return CanReadPaused and LocalPlayer.GameplayPaused == true
    end

    local StreamAhead = workspace.StreamingEnabled == true

    local function streamAround(position)
        if not StreamAhead then
            return
        end
        local ok, err = pcall(LocalPlayer.RequestStreamAroundAsync, LocalPlayer, position, 1)
        if not ok and StreamAhead then
            StreamAhead = false
            warn("[SH3DOW] fly: stream ahead off: " .. tostring(err))
        end
    end

    local function clipCharacter(character, wasSolid)
        for _, piece in ipairs(character:GetDescendants()) do
            if piece:IsA("BasePart") then
                if wasSolid[piece] == nil then
                    wasSolid[piece] = piece.CanCollide
                end
                piece.CanCollide = false
            end
        end
    end

    local function buried(root, character)
        local params = OverlapParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = { character }
        local hits = workspace:GetPartBoundsInBox(root.CFrame, Vector3.new(3, 5, 3), params)
        for _, hit in ipairs(hits) do
            if hit:IsA("BasePart") and hit.CanCollide and not hit:IsDescendantOf(character) then
                return true
            end
        end
        return false
    end

    local function stepOut(root, character, humanoid)
        if not root or not root.Parent or not character then
            return
        end
        for _ = 1, 30 do
            if not buried(root, character) then
                break
            end
            root.CFrame = root.CFrame + Vector3.new(0, 4, 0)
        end
        local rayParams = RaycastParams.new()
        rayParams.FilterType = Enum.RaycastFilterType.Exclude
        rayParams.FilterDescendantsInstances = { character }
        local down = workspace:Raycast(root.Position, Vector3.new(0, -12, 0), rayParams)
        if not down or down.Distance > 8 then
            return
        end
        local hip = humanoid and humanoid.HipHeight or 2
        local stand = down.Position + Vector3.new(0, hip + root.Size.Y / 2 + 2, 0)
        local before = root.CFrame
        root.CFrame = CFrame.new(stand) * (before - before.Position)
        if buried(root, character) then
            root.CFrame = before
        end
    end

    local function goalPosition(value)
        local kind = typeof(value)
        if kind == "Vector3" then
            return value
        elseif kind == "CFrame" then
            return value.Position
        elseif kind == "Instance" and value.Parent then
            if value:IsA("BasePart") then
                return value.Position
            elseif value:IsA("Model") then
                local ok, pivot = pcall(value.GetPivot, value)
                if ok then
                    return pivot.Position
                end
            end
        end
        return nil
    end

    -- Returns arrived, release, reason
    local function moveTo(target, keepGoing, options)
        options = type(options) == "table" and options or {}
        local label = options.Label
        local arrive = options.Arrive or ARRIVE_STUDS
        local resolve = type(target) == "function" and target or function()
            return target
        end
        if type(keepGoing) ~= "function" then
            keepGoing = function()
                return true
            end
        end

        local character = LocalPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if not root or not humanoid or humanoid.Health <= 0 then
            return false, nil, "no_character"
        end
        local spot = goalPosition(resolve())
        if not spot then
            return false, nil, "no_target"
        end

        if StreamAhead then
            pcall(streamAround, spot)
            task.wait(0.35)
        end

        local lift = Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
        local goal = spot + lift
        local startPos = root.Position
        local startDist = (goal - startPos).Magnitude
        local speedCap = tonumber(options.Speed)
        if not speedCap or speedCap < 20 then
            speedCap = FlySpeed
        end
        local timeout = options.Timeout or math.max(20, startDist / speedCap * 3 + 15)

        local wasSolid = {}
        clipCharacter(character, wasSolid)
        local hold = Instance.new("BodyVelocity")
        hold.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
        hold.Velocity = Vector3.zero
        hold.Parent = root
        local wasAuto = humanoid.AutoRotate
        humanoid.AutoRotate = false

        local began = os.clock()
        local best, bestAt = math.huge, began
        local cancelAt
        local done, arrived, why = false, false, nil
        local pinned
        local cap, speedNow = speedCap, 0
        local lastRemaining
        local snapAt, snaps = 0, 0
        local pausedFor, streamAt = 0, 0

        local noclip = RunService.Stepped:Connect(function()
            local current = LocalPlayer.Character
            if current then
                clipCharacter(current, wasSolid)
            end
        end)

        local function finish(result, reason)
            if not done then
                done, arrived, why = true, result, reason
            end
        end

        local mover = RunService.Heartbeat:Connect(function(delta)
            if done then
                return
            end
            if not root.Parent or humanoid.Health <= 0 or LocalPlayer.Character ~= character then
                finish(false, "character_lost")
                return
            end
            local now = os.clock()
            if keepGoing() then
                cancelAt = nil
            else
                cancelAt = cancelAt or now
                if now - cancelAt >= CANCEL_GRACE then
                    finish(false, "cancelled")
                    return
                end
            end
            if gameplayPaused() then
                pausedFor += delta
                bestAt += delta
                speedNow = 0
                lastRemaining = nil
                hold.Velocity = Vector3.zero
                root.AssemblyLinearVelocity = Vector3.zero
                return
            end
            if now - began - pausedFor > timeout then
                finish(false, "timeout")
                return
            end
            local fresh = goalPosition(resolve())
            if not fresh then
                finish(false, "target_lost")
                return
            end
            goal = fresh + lift
            local offset = goal - root.Position
            local remaining = offset.Magnitude
            if remaining <= arrive then
                pinned = CFrame.new(goal) * root.CFrame.Rotation
                root.CFrame = pinned
                root.AssemblyLinearVelocity = Vector3.zero
                finish(true, "arrived")
                return
            end
            if lastRemaining and remaining > lastRemaining + SNAP_STUDS then
                snaps += 1
                snapAt = now
                cap = math.max(math.min(FLY_MIN_CAP, speedCap), cap * 0.8)
                speedNow = math.min(speedNow, cap)
            elseif cap < speedCap and now - snapAt > 4 then
                cap = math.min(speedCap, cap + 15 * delta)
            end
            lastRemaining = remaining
            if remaining < best - PROGRESS_STUDS then
                best, bestAt = remaining, now
            elseif now - bestAt > STALL_SEC then
                bestAt = now
                speedNow = 0
                lastRemaining = nil
                root.CFrame = CFrame.new(root.Position + Vector3.new(0, 8, 0) + offset.Unit * math.min(12, remaining))
                root.AssemblyLinearVelocity = Vector3.zero
                return
            end
            if StreamAhead and remaining > 150 and now - streamAt > STREAM_AHEAD_SEC then
                streamAt = now
                task.spawn(streamAround, root.Position + offset.Unit * math.min(remaining, STREAM_AHEAD_STUDS))
            end

            local want = math.min(cap, math.max(60, remaining * 3))
            if want > speedNow then
                speedNow = math.min(want, speedNow + FLY_ACCEL * delta)
            else
                speedNow = want
            end
            local speed = math.max(speedNow, 20)
            local step = math.min(speed * delta, remaining)
            local move = offset.Unit * step
            hold.Velocity = offset.Unit * speed
            local position = root.Position + move
            local flat = Vector3.new(offset.X, 0, offset.Z)
            if flat.Magnitude > 0.5 then
                root.CFrame = CFrame.lookAt(position, position + flat.Unit)
            else
                root.CFrame = CFrame.new(position) * root.CFrame.Rotation
            end
            root.AssemblyLinearVelocity = move / math.max(delta, 1 / 240)
            root.AssemblyAngularVelocity = Vector3.zero
        end)

        while not done do
            task.wait()
        end
        mover:Disconnect()

        local pin
        if arrived then
            pin = RunService.Heartbeat:Connect(function()
                if root.Parent and pinned then
                    root.CFrame = pinned
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.AssemblyAngularVelocity = Vector3.zero
                end
            end)
        end

        local wasAnchored = root.Anchored
        if arrived then
            root.Anchored = true
        end

        local released = false
        local function release()
            if released then
                return
            end
            released = true
            if root.Parent then
                root.Anchored = wasAnchored
            end
            if pin then
                pin:Disconnect()
            end
            noclip:Disconnect()
            if hold.Parent then
                hold:Destroy()
            end
            if humanoid.Parent then
                humanoid.AutoRotate = wasAuto
            end
            for piece, was in pairs(wasSolid) do
                if piece.Parent then
                    piece.CanCollide = was
                end
            end
            if root.Parent then
                root.AssemblyLinearVelocity = Vector3.zero
                stepOut(root, character, humanoid)
            end
        end

        if label and not arrived then
            warn(string.format("[SH3DOW] fly %s: %s", label, tostring(why)))
        end

        if not arrived then
            release()
            return false, nil, why
        end
        return true, release, why
    end

        return {
            MoveTo = moveTo,
            FlySpeed = FlySpeed,
            ArriveStuds = ARRIVE_STUDS,
        }
    end
    local FlyMove = createFlyMove()
    local function disconnectFlyConn()
        if flyConn then
            pcall(function()
                flyConn:Disconnect()
            end)
            flyConn = nil
        end
    end

    local function releaseFlyHold()
        if flyActiveRelease then
            pcall(flyActiveRelease)
            flyActiveRelease = nil
        end
    end

    local function validFlyTarget(object, part, stashes)
        return object
            and object.Parent
            and part
            and part.Parent
            and looksLikeFruit(object)
            and onGround(object, stashes)
    end

    local function findFlyTarget()
        local stashes = stashList()
        if validFlyTarget(lastScanObject, lastScanPart, stashes) then
            local hrp = rootPart()
            local dist = hrp and (hrp.Position - lastScanPart.Position).Magnitude or 0
            return lastScanObject, lastScanPart, dist
        end
        return findNearestFruit()
    end

    local function shortFruitName(object)
        if not object then
            return "fruit"
        end
        local name = object.Name == "Fruit" and "Fruit" or object.Name
        local short = string.sub(name, 1, 14)
        if #name > 14 then
            short ..= "…"
        end
        return short
    end

    stopFly = function()
        flyToken += 1
        flyStatusText = nil
        disconnectFlyConn()
        releaseFlyHold()
    end

    startFlyWorker = function()
        stopFly()
        local token = flyToken
        task.spawn(function()
            local targetObject
            local targetPart
            local nextFind = 0
            while token == flyToken and flyEnabled do
                if not rootPart() then
                    task.wait(0.3)
                elseif os.clock() >= nextFind or not targetObject or not targetObject.Parent then
                    targetObject, targetPart = findFlyTarget()
                    nextFind = os.clock() + FLY_FIND_EVERY
                    if not targetPart then
                        pushFlyStatus("Fly: no target")
                        task.wait(0.5)
                    else
                        pushFlyStatus("Fly: » " .. shortFruitName(targetObject))
                    end
                elseif targetPart and targetPart.Parent then
                    local part = targetPart
                    local label = targetObject.Name or "fruit"
                    pushFlyStatus("Fly: go » " .. shortFruitName(targetObject))
                    local keepGoing = function()
                        return token == flyToken and flyEnabled and part.Parent ~= nil
                    end
                    releaseFlyHold()
                    local arrived, release, reason = FlyMove.MoveTo(part, keepGoing, {
                        Label = label,
                        Arrive = FLY_ARRIVE,
                        Speed = FlyMove.FlySpeed,
                    })
                    if release then
                        flyActiveRelease = release
                    end
                    if arrived then
                        local picked, pickNote = false, ""
                        if collectEnabled and targetObject then
                            picked, pickNote = tryPickupFruit(targetObject)
                        end
                        if picked and pickNote ~= "gone" and pickNote ~= "off" then
                            toast("Bag", "Picked: " .. tostring(pickNote), "Success")
                            pushFlyStatus("Bag: " .. tostring(pickNote))
                        else
                            toast("Fly", "Arrived at fruit", "Success")
                            pushFlyStatus("Fly: arrived")
                        end
                        releaseFlyHold()
                        targetObject = nil
                        targetPart = nil
                        task.wait(0.35)
                    elseif reason ~= "cancelled" then
                        releaseFlyHold()
                        targetObject = nil
                        targetPart = nil
                        pushFlyStatus("Fly: retry (" .. tostring(reason) .. ")")
                        if reason == "timeout" or reason == "stall" then
                            pcall(LocalPlayer.RequestStreamAroundAsync, LocalPlayer, part.Position, 2)
                        end
                        task.wait(0.25)
                    else
                        releaseFlyHold()
                    end
                else
                    targetObject = nil
                    targetPart = nil
                    task.wait(0.2)
                end
            end
            releaseFlyHold()
        end)
    end

    local function httpGet(url)
        local ok, body = pcall(game.HttpGet, game, url)
        if ok and type(body) == "string" and body ~= "" then
            return body
        end
        local req = request or http_request or (syn and syn.request)
        if req then
            local rok, res = pcall(req, { Url = url, Method = "GET" })
            if rok and type(res) == "table" and type(res.Body) == "string" and res.Body ~= "" then
                return res.Body
            end
        end
        return nil
    end

    local function pickServerJobId()
        local urls = {
            string.format(
                "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Desc&excludeFullGames=true&limit=100",
                game.PlaceId
            ),
            string.format(
                "https://games.roproxy.com/v1/games/%d/servers/Public?sortOrder=Desc&excludeFullGames=true&limit=100",
                game.PlaceId
            ),
        }
        for _, url in ipairs(urls) do
            local body = httpGet(url)
            if body then
                local okJson, data = pcall(HttpService.JSONDecode, HttpService, body)
                if okJson and type(data) == "table" and type(data.data) == "table" then
                    local choices = {}
                    for _, server in ipairs(data.data) do
                        local playing = tonumber(server.playing)
                        local maxPlayers = tonumber(server.maxPlayers)
                        if type(server.id) == "string"
                            and server.id ~= game.JobId
                            and playing
                            and maxPlayers
                            and playing < maxPlayers
                        then
                            table.insert(choices, server.id)
                        end
                    end
                    if #choices > 0 then
                        return choices[math.random(1, math.min(#choices, 12))]
                    end
                end
            end
        end
        return nil
    end

    local cachedHopRemote = nil
    local function findGameHopRemote()
        if cachedHopRemote == false then
            return nil
        end
        if typeof(cachedHopRemote) == "Instance" then
            return cachedHopRemote
        end
        local roots = { ReplicatedStorage, game:GetService("StarterGui") }
        for _, root in ipairs(roots) do
            for _, inst in ipairs(root:GetDescendants()) do
                if inst:IsA("RemoteEvent") or inst:IsA("RemoteFunction") then
                    local lower = string.lower(inst.Name)
                    local looksHop = (string.find(lower, "server", 1, true) and string.find(lower, "teleport", 1, true))
                        or string.find(lower, "serverhop", 1, true)
                        or lower == "hop"
                    if looksHop then
                        cachedHopRemote = inst
                        return inst
                    end
                end
            end
        end
        cachedHopRemote = false
        return nil
    end

    local function tryServerBrowser(jobId)
        local browser = ReplicatedStorage:FindFirstChild("__ServerBrowser")
        if not browser or not browser:IsA("RemoteFunction") then
            return false
        end
        if jobId then
            return pcall(browser.InvokeServer, browser, "teleport", jobId) == true
        end
        for page = 1, 8 do
            local okPage, servers = pcall(browser.InvokeServer, browser, page)
            if not okPage or type(servers) ~= "table" then
                break
            end
            for id, info in pairs(servers) do
                if type(id) == "string" and id ~= game.JobId and #id > 8 then
                    local count = type(info) == "table" and tonumber(info.Count or info.count or info.playing)
                    local max = type(info) == "table" and tonumber(info.Max or info.max or info.maxPlayers)
                    if not max or not count or count < max then
                        if pcall(browser.InvokeServer, browser, "teleport", id) then
                            return true
                        end
                    end
                end
            end
        end
        return false
    end

    local function tryGameRemoteHop(jobId)
        local remote = findGameHopRemote()
        if not remote then
            return false
        end
        local tries = {
            function()
                if remote:IsA("RemoteFunction") then
                    return remote:InvokeServer(jobId)
                end
                remote:FireServer(jobId)
            end,
            function()
                if remote:IsA("RemoteFunction") then
                    return remote:InvokeServer(game.PlaceId, jobId)
                end
                remote:FireServer(game.PlaceId, jobId)
            end,
            function()
                if remote:IsA("RemoteFunction") then
                    return remote:InvokeServer("Hop", jobId)
                end
                remote:FireServer("Hop", jobId)
            end,
        }
        for _, fn in ipairs(tries) do
            local ok = pcall(fn)
            if ok then
                return true
            end
        end
        return false
    end

    local function tryTeleportAsync(jobId)
        local opts = Instance.new("TeleportOptions")
        if jobId then
            opts.ServerInstanceId = jobId
        end
        local ok = pcall(TeleportService.TeleportAsync, TeleportService, game.PlaceId, { LocalPlayer }, opts)
        return ok == true
    end

    local function tryPromptTeleport(jobId)
        if type(TeleportService.PromptTeleport) ~= "function" or not jobId then
            return false
        end
        local opts = Instance.new("TeleportOptions")
        opts.ServerInstanceId = jobId
        return pcall(TeleportService.PromptTeleport, TeleportService, game.PlaceId, { LocalPlayer }, opts) == true
    end

    local function tryLegacyTeleport(jobId)
        if jobId then
            local okInst = pcall(
                TeleportService.TeleportToPlaceInstance,
                TeleportService,
                game.PlaceId,
                jobId,
                LocalPlayer
            )
            if okInst then
                return true
            end
        end
        return pcall(TeleportService.Teleport, TeleportService, game.PlaceId, LocalPlayer) == true
    end

    local function runHopAttempts(manual, jobId)
        if tryServerBrowser(jobId) then
            return true, "server browser"
        end
        if tryServerBrowser(nil) then
            return true, "server browser"
        end
        if tryGameRemoteHop(jobId) then
            return true, "game remote"
        end
        if jobId and tryTeleportAsync(jobId) then
            return true, "async"
        end
        if not manual and tryTeleportAsync(nil) then
            return true, "async-random"
        end
        if manual and tryPromptTeleport(jobId) then
            return true, "prompt"
        end
        if tryLegacyTeleport(manual and jobId or nil) then
            return true, "legacy"
        end
        return false, "blocked"
    end

    local function queueBootstrapAfterTeleport()
        if type(Store.QueueTeleportBootstrap) == "function" then
            return Store.QueueTeleportBootstrap() == true
        end
        local url = (type(Store) == "table" and Store.BootstrapUrl) or DEFAULT_BOOTSTRAP
        local chunk = string.format('loadstring(game:HttpGet("%s?_=" .. os.time()))()', url)
        local queue = queue_on_teleport
            or (type(syn) == "table" and syn.queue_on_teleport)
            or (type(fluxus) == "table" and fluxus.queue_on_teleport)
        if type(queue) ~= "function" then
            return false
        end
        return pcall(queue, chunk) == true
    end

    local function hopToServer(manual)
        if hopping then
            return false, "busy"
        end
        if not manual and os.clock() - lastHopAt < HOP_COOLDOWN then
            return false, "cooldown"
        end

        hopping = true
        stopFly()
        setStatus3("Hop", "Finding server", "…")
        lastHopAt = os.clock()

        task.spawn(function()
            local queued = queueBootstrapAfterTeleport()
            if not queued then
                toast("Hop", "queue_on_teleport missing — script may not reload", "Warning")
            end

            local fromJob = game.JobId
            local jobId = pickServerJobId()
            toast("Hop", "Joining another server…", "Info")
            local ok, mode = runHopAttempts(manual, jobId)
            if not ok and not jobId and ReplicatedStorage:FindFirstChild("__ServerBrowser") then
                ok, mode = runHopAttempts(manual, nil)
            end

            task.wait(14)
            if game.JobId ~= fromJob then
                hopping = false
                return
            end

            hopping = false
            if flyEnabled then
                startFlyWorker()
            end
            if ok and mode == "prompt" then
                setStatus3("Hop", "Confirm popup", hopStatusWord())
                return
            end

            setStatus3("Hop blocked", "Use game list", hopStatusWord())
            toast(
                "Hop",
                "Blox Fruits blocks script teleports. Use in-game server list or another hop method.",
                "Warning"
            )
        end)

        return true
    end

    workerNeeded = function()
        return scanEnabled or hopWhenEmpty
    end

    ensureWorker = function()
        if workerNeeded() then
            startWorker()
        else
            stopWorker()
        end
    end

    startWorker = function()
        if not workerNeeded() then
            return
        end
        stopWorker()
        local token = loopToken
        task.spawn(function()
            while token == loopToken and workerNeeded() do
                if game.JobId ~= watchedJobId then
                    watchedJobId = game.JobId
                    emptyStreak = 0
                    hopping = false
                end

                local count = scanOnce(scanEnabled and markersOn)
                if count > 0 then
                    emptyStreak = 0
                elseif hopWhenEmpty then
                    emptyStreak += 1
                end

                setScanCountdown(count, SCAN_SECONDS)

                if scanEnabled and count ~= lastCount then
                    lastCount = count
                    toast("Fruit scan", count .. " on the map", "Info")
                end

                if hopWhenEmpty and count == 0 and emptyStreak >= EMPTY_SCANS_BEFORE_HOP and not hopping then
                    setStatus3("Hop", "Map empty", "Joining…")
                    hopToServer(false)
                end

                waitUntilNextScan(token, count)
            end
        end)
    end

    if type(startWorker) ~= "function" or type(ensureWorker) ~= "function" or type(workerNeeded) ~= "function" then
        error("[SH3DOW] Fruits worker bindings failed to load")
    end
    if type(startFlyWorker) ~= "function" or type(stopFly) ~= "function" then
        error("[SH3DOW] Fruits fly bindings failed to load")
    end
    if type(FlyMove) ~= "table" or type(FlyMove.MoveTo) ~= "function" then
        error("[SH3DOW] Fruits fly MoveTo failed to load")
    end

    print("[SH3DOW] Fruits command v" .. FRUITS_VERSION .. " · ok")

    local tab = Window:Tab({ Title = "Fruits", Icon = "map-pin" })
    local main = tab:Section({ Title = "Scan", Side = "Left" })
    local server = tab:Section({ Title = "Server", Side = "Right" })

    statusParagraph = main:Paragraph({
        Title = "Status",
        Content = "Map: —\nNext: —\nHop: —",
        Icon = "radar",
    })

    main:Toggle({
        Title = "Scan",
        Flag = "sh3dow_fruits_scan",
        Tooltip = "Count fruits every " .. SCAN_SECONDS .. "s",
        Default = scanEnabled,
        Callback = function(on)
            scanEnabled = on
            if on then
                lastCount = -1
                emptyStreak = 0
                watchedJobId = game.JobId
                toast("Fruits", "Scan started", "Success")
            else
                lastCount = -1
                if not hopWhenEmpty then
                    sweepAll()
                    emptyStreak = 0
                    hopping = false
                    setStatus3("Off", "Cleared", hopStatusWord())
                    toast("Fruits", "Stopped and cleared", "Info")
                else
                    clearMarkersOnly()
                    setStatus3("Scan off", "Hop on", hopStatusWord())
                    toast("Fruits", "Scan off (auto hop still on)", "Info")
                end
            end
            ensureWorker()
            writePrefs()
        end,
    })

    main:Toggle({
        Title = "Markers",
        Flag = "sh3dow_fruits_markers",
        Tooltip = "ESP labels on fruits",
        Default = markersOn,
        Callback = function(on)
            markersOn = on
            if not on then
                clearMarkersOnly()
            end
            writePrefs()
        end,
    })

    main:Toggle({
        Title = "Fly",
        Flag = "sh3dow_fruits_fly",
        Tooltip = "Noclip to nearest fruit",
        Default = flyEnabled,
        Callback = function(on)
            flyEnabled = on
            if on then
                toast("Fly", "Flying to nearest fruit", "Success")
                startFlyWorker()
            else
                stopFly()
                toast("Fly", "Stopped", "Info")
            end
            writePrefs()
        end,
    })

    main:Toggle({
        Title = "To bag",
        Flag = "sh3dow_fruits_collect",
        Tooltip = "After fly arrives, touch fruit into your backpack",
        Default = collectEnabled,
        Callback = function(on)
            collectEnabled = on == true
            toast("Bag", collectEnabled and "Auto pickup on" or "Auto pickup off", collectEnabled and "Success" or "Info")
            writePrefs()
        end,
    })

    main:Button({
        Title = "Clear",
        Icon = "trash-2",
        Style = "Secondary",
        Callback = function()
            sweepVisuals()
            setStatus3("Cleared", "Markers", hopStatusWord())
            toast("Fruits", "Cleared", "Success")
        end,
    })

    server:Button({
        Title = "Hop",
        Icon = "shuffle",
        Style = "Primary",
        Callback = function()
            local ok, why = hopToServer(true)
            if not ok then
                if why == "busy" then
                    toast("Hop", "Already trying to join a server", "Warning")
                else
                    toast("Hop", "Try again in a few seconds", "Warning")
                end
            end
        end,
    })

    server:Toggle({
        Title = "Auto hop",
        Flag = "sh3dow_fruits_hop_empty",
        Tooltip = "Hop if "
            .. EMPTY_SCANS_BEFORE_HOP
            .. " scans find 0 fruits (~"
            .. (EMPTY_SCANS_BEFORE_HOP * SCAN_SECONDS)
            .. "s)",
        Default = hopWhenEmpty,
        Callback = function(on)
            hopWhenEmpty = on == true
            emptyStreak = 0
            watchedJobId = game.JobId
            if hopWhenEmpty then
                toast("Hop", "Auto hop on", "Success")
                setStatus3("Hop on", "Scanning", "0/" .. tostring(EMPTY_SCANS_BEFORE_HOP))
                ensureWorker()
            else
                toast("Hop", "Auto hop off", "Info")
                if not scanEnabled then
                    stopWorker()
                    hopping = false
                    setStatus3("Hop off", hopStatusWord(), "—")
                else
                    ensureWorker()
                end
            end
            writePrefs()
        end,
    })

    task.defer(function()
        if scanEnabled or hopWhenEmpty then
            ensureWorker()
        end
        if flyEnabled then
            startFlyWorker()
        end
        if scanEnabled or hopWhenEmpty or flyEnabled or markersOn then
            setStatus3("Ready", "Restored", hopStatusWord())
        end
    end)
end