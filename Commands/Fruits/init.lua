-- Blox Fruits: light fruit scan + optional markers. No imports from other Commands folders.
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

    local SCAN_SECONDS = 20
    local HOP_COOLDOWN = 35
    local EMPTY_SCANS_BEFORE_HOP = 2
    local YIELD_EVERY = 600
    local ESP_FOLDER = "SH3DOW-FruitsCmd"
    local TAG = "SH3DOWFruitCmdSpot"

    local loopToken = 0
    local statusParagraph
    local lastCount = -1
    local markersOn = false
    local hopWhenEmpty = false
    local emptyStreak = 0
    local hopping = false
    local lastHopAt = 0
    local watchedJobId = game.JobId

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
        sweepVisuals()
        local sweep = (type(getgenv) == "function" and getgenv() or _G).SH3DOWSweepFruitOrphans
        if type(sweep) == "function" then
            pcall(sweep)
        end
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

    local function scanOnce(showMarkers)
        local stashes = {}
        for _, name in ipairs({ "MapStash", "Unloaded" }) do
            local folder = ReplicatedStorage:FindFirstChild(name)
            if folder then
                table.insert(stashes, folder)
            end
        end

        if showMarkers then
            clearMarkersOnly()
        end

        local host = showMarkers and getEspHost() or nil
        local seen = {}
        local ground = 0
        local steps = 0

        for _, root in ipairs(stashRoots()) do
            local ok, list = pcall(root.GetDescendants, root)
            if ok and type(list) == "table" then
                for _, object in ipairs(list) do
                    if looksLikeFruit(object) and onGround(object, stashes) and not seen[object] then
                        seen[object] = true
                        ground += 1
                        if host then
                            local part = fruitPart(object)
                            if part then
                                attachMarker(object, part, host)
                            end
                        end
                    end
                    steps += 1
                    if steps % YIELD_EVERY == 0 then
                        task.wait()
                    end
                end
            end
        end

        return ground
    end

    local function setStatus(text)
        if statusParagraph and type(statusParagraph.SetContent) == "function" then
            statusParagraph:SetContent(text)
        end
    end

    local function genv()
        return type(getgenv) == "function" and getgenv() or _G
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
            local okBody, body = pcall(game.HttpGet, game, url)
            if okBody and type(body) == "string" and body ~= "" then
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

    local function queueLoaderAfterTeleport()
        if type(queue_on_teleport) ~= "function" then
            return
        end
        local url = (type(Store) == "table" and Store.LoaderUrl) or "https://cdn.jsdelivr.net/gh/NotYazan/5LLL@main/Main.lua"
        local chunk = string.format('loadstring(game:HttpGet("%s"))()', url)
        pcall(queue_on_teleport, chunk)
    end

    local function tryServerHop()
        if hopping then
            return false
        end
        if os.clock() - lastHopAt < HOP_COOLDOWN then
            return false
        end

        hopping = true
        local env = genv()
        local prep = env.SH3DOWHubPrepareServerHop or env.SH3DOWHubAutoSetupHop
        if type(prep) == "function" then
            pcall(prep)
        end
        queueLoaderAfterTeleport()

        local external = env.SH3DOWServerHop
        if type(external) == "function" then
            local ok = external("No fruit on this server", "fruit") == true
            if ok then
                lastHopAt = os.clock()
            else
                hopping = false
            end
            return ok
        end

        local jobId = pickServerJobId()
        local fromJob = game.JobId
        local teleported = false
        if jobId then
            local ok = pcall(TeleportService.TeleportToPlaceInstance, TeleportService, game.PlaceId, jobId, LocalPlayer)
            teleported = ok == true
        end
        if not teleported then
            pcall(TeleportService.Teleport, TeleportService, game.PlaceId, LocalPlayer)
        end

        task.delay(12, function()
            if game.JobId == fromJob then
                hopping = false
            end
        end)

        lastHopAt = os.clock()
        toast("Server hop", "Joining another server…", "Info")
        return true
    end

    local function startWorker()
        stopWorker()
        local token = loopToken
        task.spawn(function()
            while token == loopToken do
                if game.JobId ~= watchedJobId then
                    watchedJobId = game.JobId
                    emptyStreak = 0
                    hopping = false
                end

                local count = scanOnce(markersOn)
                if count > 0 then
                    emptyStreak = 0
                elseif hopWhenEmpty then
                    emptyStreak += 1
                end

                local msg = string.format(
                    "Fruits on map: %d\nNext scan in %ds",
                    count,
                    SCAN_SECONDS
                )
                if hopWhenEmpty then
                    msg ..= string.format(
                        "\nHop when empty: %d/%d empty scans",
                        emptyStreak,
                        EMPTY_SCANS_BEFORE_HOP
                    )
                end
                setStatus(msg)

                if count ~= lastCount then
                    lastCount = count
                    toast("Fruit scan", count .. " on the map", "Info")
                end

                if hopWhenEmpty and count == 0 and emptyStreak >= EMPTY_SCANS_BEFORE_HOP and not hopping then
                    setStatus("No fruits — changing server…")
                    tryServerHop()
                end

                for _ = 1, SCAN_SECONDS do
                    if token ~= loopToken then
                        return
                    end
                    task.wait(1)
                end
            end
        end)
    end

    local tab = Window:Tab({ Title = "Fruits", Icon = "map-pin" })
    local main = tab:Section({ Title = "Map scan", Side = "Left" })

    statusParagraph = main:Paragraph({
        Title = "Status",
        Content = "Off — enable scan to count fruits.\nFull client cleanup when disabled.",
        Icon = "radar",
    })

    main:Toggle({
        Title = "Fruit scan",
        Content = "Counts dropped fruits every " .. SCAN_SECONDS .. "s. Clears old markers each pass.",
        Default = false,
        Callback = function(on)
            if on then
                lastCount = -1
                emptyStreak = 0
                watchedJobId = game.JobId
                toast("Fruits", "Scan started", "Success")
                startWorker()
            else
                sweepAll()
                lastCount = -1
                emptyStreak = 0
                hopping = false
                setStatus("Off — markers and scan cache cleared.")
                toast("Fruits", "Stopped and cleared", "Info")
            end
        end,
    })

    main:Toggle({
        Title = "Hop if empty",
        Content = "After "
            .. EMPTY_SCANS_BEFORE_HOP
            .. " scans with 0 fruits, join another server (needs scan on).",
        Default = false,
        Callback = function(on)
            hopWhenEmpty = on
            if not on then
                emptyStreak = 0
            end
        end,
    })

    main:Toggle({
        Title = "Show markers",
        Content = "Light labels on fruits (cleared every scan).",
        Default = false,
        Callback = function(on)
            markersOn = on
            if not on then
                clearMarkersOnly()
            end
        end,
    })

    main:Button({
        Title = "Clear now",
        Icon = "trash-2",
        Style = "Secondary",
        Callback = function()
            sweepVisuals()
            setStatus("Cleared client fruit markers.")
            toast("Fruits", "Cleared", "Success")
        end,
    })
end