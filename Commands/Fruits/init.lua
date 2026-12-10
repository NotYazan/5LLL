-- Blox Fruits: light fruit scan + optional markers. No imports from other Commands folders.
local FRUITS_VERSION = 25
local DEFAULT_BOOTSTRAP = "https://raw.githubusercontent.com/NotYazan/5LLL/8b25e5a/Main.lua"
return function(ctx)
    local Window = ctx.Window
    local toast = ctx.toast
    local Store = ctx.Store
    local Players = game:GetService("Players")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local CollectionService = game:GetService("CollectionService")
    local HttpService = game:GetService("HttpService")
    local TeleportService = game:GetService("TeleportService")
    local RunService = game:GetService("RunService")
    local LocalPlayer = Players.LocalPlayer

    local SCAN_SECONDS = 10
    local HOP_COOLDOWN = 12
    local EMPTY_SCANS_BEFORE_HOP = 1
    local YIELD_EVERY = 600
    local ESP_FOLDER = "5LLL-FruitsEsp"
    local TAG = "5LLLFruitEspMark"

    local FLY_SPEED = 165
    local FLY_STEP_WAIT = 0.1
    local FLY_MAX_STEP = 22
    local FLY_FIND_EVERY = 1.2
    local FLY_ARRIVE = 7
    local FLY_STUCK_STEPS = 25
    local FLY_MIN_CRUISE_Y = 14

    local loopToken = 0
    local flyToken = 0
    local flyEnabled = false
    local flyConn = nil
    local flyStabilizeConn = nil
    local flyCruiseY = nil
    local statusParagraph
    local lastCount = -1
    local scanEnabled = false
    local markersOn = false
    local hopWhenEmpty = false
    local emptyStreak = 0
    local hopping = false
    local lastHopAt = 0
    local watchedJobId = game.JobId
    local PREFS_PATH = "SH3DOW/fruits_prefs.json"

    local function readPrefs()
        local out = { scan = false, markers = false, fly = false, hopEmpty = false }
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

        forEachGroundFruit(function(object)
            if seen[object] then
                return
            end
            seen[object] = true
            ground += 1
            if host then
                local part = fruitPart(object)
                if part then
                    attachMarker(object, part, host)
                end
            end
        end)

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
        return string.format(
            "Map: %d\nNext: %ds\nHop: %s",
            count,
            math.max(0, secondsLeft),
            hopStatusWord()
        )
    end

    local function setScanCountdown(count, secondsLeft)
        local key = tostring(count) .. ":" .. tostring(secondsLeft) .. ":" .. tostring(emptyStreak)
        if key == lastStatusKey then
            return
        end
        lastStatusKey = key
        setStatus(formatScanStatus(count, secondsLeft))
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

    local function setFlyNoclip(on)
        local char = LocalPlayer.Character
        if not char then
            return
        end
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                part.CanCollide = not on
                if on then
                    part.AssemblyLinearVelocity = Vector3.zero
                    part.AssemblyAngularVelocity = Vector3.zero
                end
            end
        end
    end

    local function setFlyPhysics(on)
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.PlatformStand = on == true
            if on then
                hum:ChangeState(Enum.HumanoidStateType.Physics)
            end
        end
        setFlyNoclip(on)
    end

    local function disconnectFlyConn()
        if flyConn then
            pcall(function()
                flyConn:Disconnect()
            end)
            flyConn = nil
        end
    end

    local function disconnectFlyStabilize()
        if flyStabilizeConn then
            pcall(function()
                flyStabilizeConn:Disconnect()
            end)
            flyStabilizeConn = nil
        end
    end

    local function holdFlyAltitude(hrp, cruiseY)
        if not hrp or type(cruiseY) ~= "number" then
            return
        end
        setFlyNoclip(true)
        local p = hrp.Position
        if math.abs(p.Y - cruiseY) > 0.02 then
            hrp.CFrame = hrp.CFrame + Vector3.new(0, cruiseY - p.Y, 0)
        end
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero
    end

    local function startFlyStabilize(token)
        disconnectFlyStabilize()
        flyStabilizeConn = RunService.Heartbeat:Connect(function()
            if token ~= flyToken or not flyEnabled then
                return
            end
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum and not hum.PlatformStand then
                hum.PlatformStand = true
            end
            local cruiseY = flyCruiseY
            local hrp = rootPart()
            if hrp and cruiseY then
                holdFlyAltitude(hrp, cruiseY)
            end
        end)
    end

    local function findNearestFruitFast()
        local hrp = rootPart()
        if not hrp then
            return nil
        end
        local stashes = stashList()
        local nearest
        local nearestDist = math.huge

        local function consider(object)
            if not looksLikeFruit(object) or not onGround(object, stashes) then
                return
            end
            local part = fruitPart(object)
            if not part then
                return
            end
            local dist = (hrp.Position - part.Position).Magnitude
            if dist < nearestDist then
                nearestDist = dist
                nearest = object
            end
        end

        for _, child in ipairs(workspace:GetChildren()) do
            consider(child)
            for _, sub in ipairs(child:GetChildren()) do
                if sub:IsA("Model") or sub:IsA("Tool") then
                    consider(sub)
                end
            end
        end

        if not nearest then
            return findNearestFruit()
        end
        return nearest, nearestDist
    end

    stopFly = function()
        flyToken += 1
        disconnectFlyConn()
        disconnectFlyStabilize()
        flyCruiseY = nil
        setFlyPhysics(false)
    end

    local function flyStepToward(worldPos)
        local hrp = rootPart()
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if not hrp or not hum then
            return false, 0
        end
        local cruiseY = flyCruiseY or hrp.Position.Y
        setFlyNoclip(true)
        local p = hrp.Position
        local flatDelta = Vector3.new(worldPos.X - p.X, 0, worldPos.Z - p.Z)
        local hDist = flatDelta.Magnitude
        if hDist <= FLY_ARRIVE or hDist < 0.05 then
            holdFlyAltitude(hrp, cruiseY)
            return true, hDist
        end
        local move = math.min(hDist, FLY_MAX_STEP, FLY_SPEED * FLY_STEP_WAIT)
        local dir = flatDelta.Unit
        local nextPos = Vector3.new(p.X + dir.X * move, cruiseY, p.Z + dir.Z * move)
        hrp.CFrame = CFrame.new(nextPos, nextPos + dir)
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero
        return false, hDist
    end

    startFlyWorker = function()
        stopFly()
        local token = flyToken
        local char = LocalPlayer.Character
        if char then
            flyConn = char.DescendantAdded:Connect(function(inst)
                if flyEnabled and token == flyToken and inst:IsA("BasePart") then
                    inst.CanCollide = false
                end
            end)
        end
        task.spawn(function()
            setFlyPhysics(true)
            local hrpStart = rootPart()
            flyCruiseY = hrpStart and math.max(hrpStart.Position.Y, FLY_MIN_CRUISE_Y) or FLY_MIN_CRUISE_Y
            startFlyStabilize(token)
            local targetObject
            local targetPart
            local nextFind = 0
            local stuckSteps = 0
            local lastPos
            while token == flyToken and flyEnabled do
                local hrp = rootPart()
                if not hrp then
                    task.wait(0.3)
                else

                if os.clock() >= nextFind or not targetObject or not targetObject.Parent then
                    targetObject, _ = findNearestFruitFast()
                    targetPart = targetObject and fruitPart(targetObject) or nil
                    nextFind = os.clock() + FLY_FIND_EVERY
                    stuckSteps = 0
                    lastPos = hrp.Position
                    if not targetPart then
                        setStatus3("Fly", "No fruit", "Retry…")
                        task.wait(0.5)
                    else
                        local name = targetObject.Name == "Fruit" and "Fruit" or targetObject.Name
                        local short = string.sub(name, 1, 14)
                        if #name > 14 then
                            short ..= "…"
                        end
                        setStatus3("Fly", short, hopStatusWord())
                    end
                end

                if targetPart and targetPart.Parent then
                    local goal = targetPart.Position
                    local arrived, dist = flyStepToward(goal)
                    if arrived then
                        toast("Fly", "Arrived at fruit", "Success")
                        targetObject = nil
                        targetPart = nil
                        task.wait(0.4)
                    else
                        if lastPos and (hrp.Position - lastPos).Magnitude < 0.35 then
                            stuckSteps += 1
                            if stuckSteps >= FLY_STUCK_STEPS then
                                targetObject = nil
                                targetPart = nil
                                stuckSteps = 0
                                setStatus3("Fly", "Stuck", "Retarget")
                            end
                        else
                            stuckSteps = 0
                        end
                        lastPos = hrp.Position
                    end
                    task.wait(FLY_STEP_WAIT)
                else
                    targetObject = nil
                    targetPart = nil
                    holdFlyAltitude(hrp, flyCruiseY)
                    task.wait(0.15)
                end
                end
            end
            disconnectFlyConn()
            disconnectFlyStabilize()
            flyCruiseY = nil
            setFlyPhysics(false)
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