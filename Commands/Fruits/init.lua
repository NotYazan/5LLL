-- Blox Fruits: scan + Oasis-style fruit ESP box (no icons). No imports from other Commands folders.
local FRUITS_VERSION = 43
local DEFAULT_LOADER = "https://raw.githubusercontent.com/NotYazan/5LLL/68ac950/Load.lua"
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

    local readFile = Store.readFile
    if type(readFile) ~= "function" then
        error("[SH3DOW] Fruits needs Store.readFile")
    end
    local EspBoxFactory = loadstring(readFile("Commands/Fruits/esp_box.lua"), "@Commands/Fruits/esp_box.lua")()
    if type(EspBoxFactory) ~= "function" then
        error("[SH3DOW] esp_box must return function")
    end
    local EspBox = EspBoxFactory()

    local SCAN_SECONDS = 10
    local HOP_COOLDOWN = 12
    local EMPTY_SCANS_BEFORE_HOP = 1
    local YIELD_EVERY = 600
    local ESP_HOST = EspBox.HOST_NAME
    local TAG = "5LLLFruitEspMark"
    local espMarkers = {}
    local espRunId = 0
    local espHeartbeat = nil

    local FLY_FIND_EVERY = 1.2
    local FLY_ARRIVE = 7

    local loopToken = 0
    local flyToken = 0
    local flyEnabled = false
    local collectEnabled = false
    local storeEnabled = false
    local skipTitles = {}
    local skipObjects = {}
    local storing = false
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
    local lastHopBlockedAt = 0
    local watchedJobId = game.JobId
    local lastScanObject = nil
    local lastScanPart = nil
    local lastScanCount = 0
    local lastScanSecondsLeft = SCAN_SECONDS
    local flyStatusText = nil
    local PREFS_PATH = "SH3DOW/fruits_prefs.json"
    local LOG_PATH = "SH3DOW/fruits_log.txt"
    local LOG_MEM_MAX = 500
    local logEnabled = false
    local logLines = {}
    local logParagraph

    local function readPrefs()
        local out = {
            scan = false,
            markers = false,
            fly = false,
            hopEmpty = false,
            collect = false,
            store = true,
            log = false,
        }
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
            store = storeEnabled,
            log = logEnabled,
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
    storeEnabled = prefs.store ~= false
    if storeEnabled and not collectEnabled then
        collectEnabled = true
    end
    logEnabled = prefs.log == true

    local function refreshLogParagraph()
        if not logParagraph or type(logParagraph.SetContent) ~= "function" then
            return
        end
        if #logLines == 0 then
            logParagraph:SetContent("-")
            return
        end
        local tail = {}
        local start = math.max(1, #logLines - 6)
        for i = start, #logLines do
            tail[#tail + 1] = logLines[i]
        end
        logParagraph:SetContent(table.concat(tail, "\n"))
    end

    local function appendLogFile(line)
        if type(writefile) ~= "function" then
            return
        end
        if type(makefolder) == "function" then
            pcall(makefolder, "SH3DOW")
        end
        local existing = ""
        if type(isfile) == "function" and type(readfile) == "function" and isfile(LOG_PATH) then
            local ok, raw = pcall(readfile, LOG_PATH)
            if ok and type(raw) == "string" then
                existing = raw
            end
        end
        existing = existing .. line .. "\n"
        if #existing > 512000 then
            existing = string.sub(existing, -384000)
        end
        pcall(writefile, LOG_PATH, existing)
    end

    local function fruitLog(tag, message)
        if not logEnabled then
            return
        end
        tag = tostring(tag or "info")
        message = tostring(message or "")
        local line = string.format(
            "[%s] v%s | %s | %s",
            os.date("%Y-%m-%d %H:%M:%S"),
            tostring(FRUITS_VERSION),
            tag,
            message
        )
        logLines[#logLines + 1] = line
        while #logLines > LOG_MEM_MAX do
            table.remove(logLines, 1)
        end
        print("[SH3DOW/Fruits] " .. line)
        appendLogFile(line)
        refreshLogParagraph()
    end

    Store.FruitsLog = fruitLog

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
                        local bf = child.ToolTip == "Blox Fruit"
                            or (
                                child:FindFirstChild("Fruit")
                                and type(child.Name) == "string"
                                and string.find(child.Name, "-", 1, true)
                                and child.Name ~= "Tool-Tool"
                            )
                        if bf then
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

    local function canonFruitName(raw)
        if type(raw) ~= "string" or raw == "" or raw == "Fruit" then
            return nil
        end
        local t = string.match(raw, "^%s*(.-)%s*$")
        t = string.gsub(t, "%s*[Ff]ruit%s*$", "")
        local a, b = string.match(t, "^(.-)%-(.+)$")
        if a and b and a == b then
            t = a
        end
        if t == "" or t == "Tool" or t == "Combat" then
            return nil
        end
        return t
    end

    local function commF(...)
        local remotes = ReplicatedStorage:FindFirstChild("Remotes")
        local remote = remotes and remotes:FindFirstChild("CommF_")
        if not remote then
            return false, "no_commf"
        end
        local packed = table.pack(...)
        local ok, res = pcall(function()
            return table.pack(remote:InvokeServer(table.unpack(packed, 1, packed.n)))
        end)
        if not ok then
            return false, res
        end
        if res.n == 0 then
            return true
        end
        return true, res[1], res
    end

    local function closeStoreDialog()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        if not pg then
            return false
        end
        local closed = false
        for _, frame in ipairs(pg:GetDescendants()) do
            if
                frame:IsA("GuiObject")
                and frame.Visible
                and (frame.Name == "Dialogue" or frame.Name == "Dialog" or string.find(frame.Name, "Dialog", 1, true))
            then
                for _, object in ipairs(frame:GetDescendants()) do
                    local name = string.lower(object.Name)
                    if
                        object:IsA("GuiButton")
                        and (string.find(name, "exit", 1, true) or string.find(name, "close", 1, true))
                    then
                        if type(firesignal) == "function" then
                            pcall(firesignal, object.MouseButton1Click)
                        end
                        break
                    end
                end
                frame.Visible = false
                closed = true
            end
        end
        return closed
    end

    local function dismissGameDialogues()
        for _ = 1, 4 do
            closeStoreDialog()
            task.wait(0.08)
        end
    end

    local function sameFruitKey(text, code, name)
        if type(text) ~= "string" or text == "" then
            return false
        end
        if text == code or text == name or text == name .. " Fruit" or text == name .. "-" .. name then
            return true
        end
        return canonFruitName(text) == name
    end

    local function bagHasFruit(name, code)
        local ok, list = commF("getInventoryFruits")
        if not ok or type(list) ~= "table" then
            ok, list = commF("getInventory")
        end
        if not ok or type(list) ~= "table" then
            return false
        end
        local function match(value, key)
            if sameFruitKey(key, code, name) or sameFruitKey(value, code, name) then
                return true
            end
            if type(value) ~= "table" then
                return false
            end
            local item = value.Name or value.name or value.Fruit or value.fruit
            return sameFruitKey(item, code, name)
        end
        for key, item in pairs(list) do
            if match(item, key) then
                return true
            end
        end
        return false
    end

    local function fruitToolName(tool)
        if not tool or not tool:IsA("Tool") then
            return nil
        end
        local name = canonFruitName(tool.Name) or canonFruitName(tool.ToolTip)
        if name then
            return name
        end
        if tool:FindFirstChild("Fruit") or tool.ToolTip == "Blox Fruit" then
            if string.find(tool.Name, "-", 1, true) then
                return canonFruitName(tool.Name)
            end
        end
        return nil
    end

    local function fruitStoreCode(tool, name)
        if type(tool.Name) == "string" and string.find(tool.Name, "-", 1, true) then
            return tool.Name
        end
        if type(name) == "string" and name ~= "" then
            return name .. "-" .. name
        end
        return nil
    end

    local function resolveStorePair(tool)
        local name = fruitToolName(tool)
        local code = fruitStoreCode(tool, name)
        if code then
            return name or canonFruitName(code) or code, code
        end
        return nil, nil
    end

    local function holdingTool(tool)
        if not tool or not tool.Parent then
            return false
        end
        local char = LocalPlayer.Character
        return tool:IsDescendantOf(LocalPlayer) or (char and tool:IsDescendantOf(char))
    end

    local function isFruitTool(tool)
        if not tool or not tool:IsA("Tool") then
            return false
        end
        if tool.Name == "Tool" or tool.Name == "Combat" then
            return tool.ToolTip == "Blox Fruit"
        end
        if tool.ToolTip == "Blox Fruit" then
            return true
        end
        local inner = tool:FindFirstChild("Fruit")
        if not inner then
            return false
        end
        if fruitToolName(tool) then
            return true
        end
        return type(tool.Name) == "string" and string.find(tool.Name, "-", 1, true) ~= nil
    end

    local function storeFruitTool(tool)
        if not isFruitTool(tool) then
            return false, "not_tool"
        end
        local name, code = resolveStorePair(tool)
        if not code then
            fruitLog("store", "unknown tool=" .. tostring(tool and tool.Name))
            return false, "unknown"
        end
        name = name or canonFruitName(code) or code
        if name == "Tool" or code == "Tool-Tool" then
            return false, "not_fruit"
        end
        if bagHasFruit(name, code) then
            skipTitles[name] = true
            fruitLog("store", "precheck owned name=" .. name)
            return false, "owned"
        end
        local char = LocalPlayer.Character
        local humanoid = char and char:FindFirstChildOfClass("Humanoid")
        if tool.Parent == char and humanoid then
            pcall(function()
                humanoid:UnequipTools()
            end)
            task.wait(0.15)
        end
        local function attempt()
            dismissGameDialogues()
            local ok, value = commF("StoreFruit", code, tool)
            local waited = os.clock()
            while holdingTool(tool) and os.clock() - waited < 1.2 do
                task.wait(0.1)
            end
            local gone = not holdingTool(tool)
            return ok, value, gone
        end
        local ok, value, gone = attempt()
        if not gone and tonumber(value) ~= 4 and not bagHasFruit(name, code) and holdingTool(tool) then
            task.wait(0.8)
            ok, value, gone = attempt()
        end
        if ok and gone then
            skipTitles[name] = true
            fruitLog("store", "ok name=" .. name .. " code=" .. code)
            return true, "stored"
        end
        if tonumber(value) == 4 or bagHasFruit(name, code) then
            skipTitles[name] = true
            fruitLog("store", "owned name=" .. name .. " res=" .. tostring(value))
            return false, "owned"
        end
        fruitLog("store", "fail name=" .. name .. " code=" .. code .. " res=" .. tostring(value))
        return false, "failed"
    end

  -- Hand / backpack tools are not on the map - store them without a world target.
    local function storeAllHeldFruits(force)
        if not storeEnabled and force ~= true then
            return 0, 0, 0
        end
        if storing then
            return 0, 0, 0
        end
        storing = true
        local tools = {}
        for _, holder in ipairs({ LocalPlayer:FindFirstChild("Backpack"), LocalPlayer.Character }) do
            if holder then
                for _, tool in ipairs(holder:GetChildren()) do
                    if isFruitTool(tool) then
                        tools[#tools + 1] = tool
                    end
                end
            end
        end
        if #tools == 0 then
            storing = false
            return 0, 0, 0
        end
        fruitLog("store", "held sweep count=" .. #tools .. " force=" .. tostring(force == true))
        dismissGameDialogues()
        local stored, owned, failed = 0, 0, 0
        for _, tool in ipairs(tools) do
            if not holdingTool(tool) then
                continue
            end
            local ok, why = storeFruitTool(tool)
            local title = fruitToolName(tool) or tool.Name
            if ok then
                stored += 1
                markSkipFruit(nil, title)
            elseif why == "owned" then
                owned += 1
                markSkipFruit(nil, title)
            else
                failed += 1
            end
            task.wait(0.12)
        end
        storing = false
        return stored, owned, failed
    end

    local function storeHeldNow(force)
        local stored, owned, failed = storeAllHeldFruits(force == true)
        if stored > 0 then
            toast("Store", "Stored " .. stored .. " fruit(s)", "Success")
            pushFlyStatus("Store: x" .. stored)
        elseif owned > 0 then
            toast("Store", "Already in bag (" .. owned .. ")", "Info")
            pushFlyStatus("Skip: in bag")
        elseif failed > 0 then
            toast("Store", "Could not store - check dialogue/CommF", "Warning")
            pushFlyStatus("Store fail")
        elseif force == true then
            toast("Store", "No fruit in hand or backpack", "Info")
        end
        return stored, owned, failed
    end

    local function shouldSkipWorldFruit(object)
        if not object then
            return true
        end
        if skipObjects[object] then
            return true
        end
        local title = canonFruitName(object.Name)
        if title and skipTitles[title] then
            return true
        end
        return false
    end

    local function markSkipFruit(object, title)
        if object then
            skipObjects[object] = true
        end
        if title then
            skipTitles[title] = true
        end
        if logEnabled then
            fruitLog(
                "skip",
                string.format(
                    "title=%s obj=%s",
                    tostring(title or "?"),
                    object and object.Name or "(hand)"
                )
            )
        end
    end

    local function pickupWanted()
        return collectEnabled or storeEnabled
    end

    local function shortFruitName(object)
        if not object then
            return "fruit"
        end
        local name = object.Name == "Fruit" and "Fruit?" or object.Name
        local short = string.sub(name, 1, 14)
        if #name > 14 then
            short ..= "..."
        end
        return short
    end

    local function tryPickupFruit(fruit)
        if not pickupWanted() then
            fruitLog("pickup", "skipped pickupWanted=false")
            return false, "off"
        end
        local before = heldFruitTools()
        if not fruit then
            local got = newFruitInInventory(before)
            if got then
                fruitLog("pickup", "sync tool=" .. got.Name)
                return true, got
            end
            return false, "off"
        end
        if not fruit.Parent then
            local got = newFruitInInventory(before)
            if got then
                fruitLog("pickup", "gone-but-held tool=" .. got.Name)
                return true, got
            end
            fruitLog("pickup", "gone name=" .. tostring(fruit.Name))
            return false, "gone"
        end
        local root = rootPart()
        if not root then
            fruitLog("pickup", "no_char")
            return false, "no_char"
        end
        for try = 1, 8 do
            if not fruit.Parent then
                local early = newFruitInInventory(before)
                if early then
                    fruitLog("pickup", "vanished-into-inv tool=" .. early.Name)
                    return true, early
                end
                fruitLog("pickup", "vanished try=" .. try)
                return false, "gone"
            end
            touchFruitForPickup(fruit, root)
            task.wait(0.15)
            local got = newFruitInInventory(before)
            if got then
                fruitLog("pickup", "ok tool=" .. got.Name .. " try=" .. try)
                return true, got
            end
        end
        local late = newFruitInInventory(before)
        if late then
            fruitLog("pickup", "late tool=" .. late.Name)
            return true, late
        end
        fruitLog("pickup", "fail fruit=" .. (fruit and fruit.Name or "?"))
        return false, "no_pickup"
    end

    local function finishPickupStore(targetObject, pickResult)
        if not pickResult or typeof(pickResult) ~= "Instance" then
            return false
        end
        local title = fruitToolName(pickResult) or (targetObject and shortFruitName(targetObject)) or "?"
        toast("Bag", "Picked: " .. tostring(pickResult.Name), "Success")
        pushFlyStatus("Bag: " .. tostring(title))
        if storeEnabled then
            local stored, why = storeFruitTool(pickResult)
            if stored then
                markSkipFruit(targetObject, title)
                toast("Store", "Stored " .. tostring(title), "Success")
                pushFlyStatus("Store: " .. tostring(title))
            elseif why == "owned" then
                markSkipFruit(targetObject, title)
                toast("Store", title .. " already stocked - next fruit", "Info")
                pushFlyStatus("Skip: " .. tostring(title))
            else
                if targetObject then
                    skipObjects[targetObject] = true
                end
                toast("Store", "Could not store - trying next", "Warning")
                pushFlyStatus("Store fail")
            end
        elseif collectEnabled and targetObject then
            skipObjects[targetObject] = true
        end
        return true
    end

    local function handleAfterFruitContact(worldObject, heldBefore)
        releaseFlyHold()
        dismissGameDialogues()
        task.wait(0.25)
        if pickupWanted() and worldObject then
            local picked, pickResult = tryPickupFruit(worldObject)
            if picked and typeof(pickResult) ~= "Instance" then
                pickResult = newFruitInInventory(heldBefore)
            end
            if picked and pickResult and storeEnabled then
                task.wait(0.2)
                local stored, why = storeFruitTool(pickResult)
                if stored then
                    markSkipFruit(worldObject, fruitToolName(pickResult))
                    toast("Store", "Stored " .. tostring(fruitToolName(pickResult) or pickResult.Name), "Success")
                    pushFlyStatus("Store: ok")
                    return true
                end
                if why == "owned" then
                    markSkipFruit(worldObject, fruitToolName(pickResult))
                    toast("Store", "Already in bag", "Info")
                    return true
                end
            end
        else
            task.wait(0.1)
        end
        if storeEnabled then
            task.wait(0.15)
            local stored, owned, failed = storeAllHeldFruits()
            fruitLog(
                "store",
                string.format("after-contact stored=%d owned=%d fail=%d", stored, owned, failed)
            )
            if worldObject and (stored > 0 or owned > 0) then
                skipObjects[worldObject] = true
            end
            if stored > 0 then
                toast("Store", "Stored " .. stored .. " from hand/backpack", "Success")
                pushFlyStatus("Store: hand x" .. stored)
                return true
            end
            if owned > 0 then
                toast("Store", "Already stocked - next fruit", "Info")
                pushFlyStatus("Skip: in bag")
                return true
            end
            if failed > 0 then
                pushFlyStatus("Store fail")
            end
            return stored + owned > 0
        end
        local got = newFruitInInventory(heldBefore)
        if got then
            return finishPickupStore(worldObject, got)
        end
        if isFruitTool(LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Tool")) then
            local equipped = LocalPlayer.Character:FindFirstChildOfClass("Tool")
            fruitLog("pickup", "equipped-in-hand tool=" .. equipped.Name)
            if collectEnabled and worldObject then
                skipObjects[worldObject] = true
            end
            pushFlyStatus("Bag: in hand")
            return collectEnabled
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
        return EspBox.ensureHost(pg)
    end

    local function clearEspEntry(object)
        local marker = espMarkers[object]
        if marker then
            EspBox.destroyMarker(marker)
            espMarkers[object] = nil
        end
    end

    local function stopEspHeartbeat()
        if espHeartbeat then
            espHeartbeat:Disconnect()
            espHeartbeat = nil
        end
    end

    local function tickEsp()
        if not markersOn then
            return
        end
        local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        if not hrp then
            return
        end
        for object, marker in pairs(espMarkers) do
            local part = marker.Part
            if typeof(object) ~= "Instance" or not object.Parent or not part or not part.Parent then
                clearEspEntry(object)
            else
                local studs = (hrp.Position - part.Position).Magnitude
                local title = EspBox.fruitTitle(object.Name)
                EspBox.updateTexts(marker, {
                    Name = EspBox.displayName(object),
                    Rarity = EspBox.rarityLabel(title),
                    Value = EspBox.formatDistance(studs),
                })
                EspBox.setCardScale(marker, studs)
            end
        end
    end

    local function startEspHeartbeat()
        if espHeartbeat then
            return
        end
        espHeartbeat = RunService.Heartbeat:Connect(tickEsp)
    end

    local function bumpEspRun()
        espRunId += 1
        for object in pairs(espMarkers) do
            clearEspEntry(object)
        end
        table.clear(espMarkers)
        stopEspHeartbeat()
    end

    local function showFruitEsp(object, part, host, studs)
        local title = EspBox.fruitTitle(object.Name)
        local card = {
            Name = EspBox.displayName(object),
            Rarity = EspBox.rarityLabel(title),
            Value = EspBox.formatDistance(studs),
        }
        local existing = espMarkers[object]
        if existing and existing.Board and existing.Board.Parent then
            EspBox.bindAdornee(existing, part)
            EspBox.updateTexts(existing, card)
            EspBox.attachHighlight(existing, object, host, espRunId)
            if type(studs) == "number" then
                EspBox.setCardScale(existing, studs)
            end
            return
        end
        local marker = EspBox.createFruitBox(host, {
            Adornee = part,
            Name = card.Name,
            Rarity = card.Rarity,
            Value = card.Value,
        }, espRunId)
        marker.Part = part
        EspBox.attachHighlight(marker, object, host, espRunId)
        espMarkers[object] = marker
        pcall(function()
            CollectionService:AddTag(marker.Board, TAG)
        end)
        if type(studs) == "number" then
            EspBox.setCardScale(marker, studs)
        end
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

        stopEspHeartbeat()
        table.clear(espMarkers)

        local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
        if pg then
            local host = pg:FindFirstChild(ESP_HOST)
            if host then
                pcall(host.Destroy, host)
            end
        end
    end

    local function shutdownFruits()
        stopWorker()
        stopFly()
        hopping = false
        sweepVisuals()
    end

    local function sweepAll()
        stopWorker()
        stopFly()
        flyEnabled = false
        sweepVisuals()
    end

    local function clearMarkersOnly()
        bumpEspRun()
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
            local host = pg:FindFirstChild(ESP_HOST)
            if host then
                for _, child in ipairs(host:GetChildren()) do
                    if child:IsA("BillboardGui") or child:IsA("Highlight") then
                        pcall(child.Destroy, child)
                    end
                end
            end
        end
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
            if shouldSkipWorldFruit(object) then
                return
            end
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
        local host = showMarkers and getEspHost() or nil
        local espSeen = showMarkers and {} or nil
        local seen = {}
        local ground = 0
        local eligible = 0
        local nearestObj
        local nearestPart
        local nearestDist = math.huge
        local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")

        forEachGroundFruit(function(object)
            if typeof(object) ~= "Instance" then
                return
            end
            if seen[object] then
                return
            end
            local part = fruitPart(object)
            if not part or not part.Parent then
                return
            end
            seen[object] = true
            ground += 1
            local dist = 0
            if hrp then
                dist = (hrp.Position - part.Position).Magnitude
            end
            local skipped = shouldSkipWorldFruit(object)
            if not skipped then
                eligible += 1
                if hrp then
                    if dist < nearestDist then
                        nearestDist = dist
                        nearestObj = object
                        nearestPart = part
                    end
                elseif not nearestObj then
                    nearestObj = object
                    nearestPart = part
                    nearestDist = math.huge
                end
            end
            if scanEnabled then
                fruitLog(
                    "detect",
                    string.format(
                        "name=%s dist=%d skip=%s",
                        object.Name,
                        math.floor(dist),
                        tostring(skipped)
                    )
                )
            end
            if host and not skipped then
                espSeen[object] = true
                showFruitEsp(object, part, host, dist)
            end
        end)

        if espSeen then
            for object in pairs(espMarkers) do
                if not espSeen[object] then
                    clearEspEntry(object)
                end
            end
            startEspHeartbeat()
        end

        lastScanObject = nearestObj
        lastScanPart = nearestPart
        lastScanCount = eligible
        if scanEnabled then
            fruitLog(
                "scan",
                string.format(
                    "total=%d go=%d nearest=%s dist=%s",
                    ground,
                    eligible,
                    nearestObj and nearestObj.Name or "-",
                    nearestDist < math.huge and tostring(math.floor(nearestDist)) or "-"
                )
            )
        end
        return eligible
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

    -- Three lines always - stops OasisUI Paragraph auto-height jumping.
    local function setStatus3(line1, line2, line3)
        local body = string.format("%s\n%s\n%s", line1 or "-", line2 or "-", line3 or "-")
        setStatus(body)
    end

    local function formatScanStatus(count, secondsLeft)
        if flyEnabled and type(flyStatusText) == "string" and flyStatusText ~= "" then
            return string.format(
                "%s\nMap: %d | %ds\nHop: %s",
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
        if shouldSkipWorldFruit(object) then
            return false
        end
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
            return lastScanObject, lastScanPart
        end
        local object = findNearestFruit()
        if typeof(object) ~= "Instance" then
            return nil, nil
        end
        local part = fruitPart(object)
        if not part or not part.Parent then
            return nil, nil
        end
        return object, part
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
                if storeEnabled then
                    local stored, owned = storeAllHeldFruits()
                    if stored > 0 or owned > 0 then
                        targetObject = nil
                        targetPart = nil
                        task.wait(0.35)
                    end
                end
                if not rootPart() then
                    task.wait(0.3)
                elseif os.clock() >= nextFind or typeof(targetObject) ~= "Instance" or not targetObject.Parent then
                    targetObject, targetPart = findFlyTarget()
                    if typeof(targetObject) ~= "Instance" or typeof(targetPart) ~= "Instance" then
                        targetObject = nil
                        targetPart = nil
                    end
                    nextFind = os.clock() + FLY_FIND_EVERY
                    if not targetPart then
                        pushFlyStatus("Fly: no target")
                        fruitLog("fly", "no target")
                        task.wait(0.5)
                    else
                        pushFlyStatus("Fly: -> " .. shortFruitName(targetObject))
                        fruitLog(
                            "fly",
                            "target=" .. targetObject.Name .. " part=" .. (targetPart and targetPart.Name or "?")
                        )
                    end
                elseif targetPart and targetPart.Parent then
                    local part = targetPart
                    local label = targetObject.Name or "fruit"
                    pushFlyStatus("Fly: go -> " .. shortFruitName(targetObject))
                    local hrpFly = rootPart()
                    if hrpFly then
                        local flyDist = (hrpFly.Position - part.Position).Magnitude
                        if flyDist > 120 then
                            fruitLog("fly", "stream " .. math.floor(flyDist) .. " studs")
                            pcall(LocalPlayer.RequestStreamAroundAsync, LocalPlayer, part.Position, 2)
                            task.wait(0.45)
                        end
                    end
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
                        fruitLog("fly", "arrived " .. (targetObject and targetObject.Name or "?"))
                        local heldBeforeArrive = heldFruitTools()
                        local okContact = handleAfterFruitContact(targetObject, heldBeforeArrive)
                        if not okContact then
                            local stillHeld = newFruitInInventory(heldBeforeArrive)
                            if stillHeld and storeEnabled then
                                storeAllHeldFruits()
                            elseif stillHeld then
                                finishPickupStore(targetObject, stillHeld)
                            else
                                fruitLog("pickup", "after-fly no tool in hand")
                                pushFlyStatus("Fly: no pickup")
                            end
                        end
                        targetObject = nil
                        targetPart = nil
                        task.wait(0.15)
                    elseif reason ~= "cancelled" then
                        releaseFlyHold()
                        targetObject = nil
                        targetPart = nil
                        fruitLog("fly", "retry reason=" .. tostring(reason))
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
        local pin = type(Store) == "table" and Store.LoaderCommit
        local url = (pin and ("https://raw.githubusercontent.com/NotYazan/5LLL/" .. pin .. "/Load.lua"))
            or (type(Store) == "table" and Store.LoaderUrl)
            or DEFAULT_LOADER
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
        fruitLog("hop", "start manual=" .. tostring(manual))
        setStatus3("Hop", "Finding server", "...")
        lastHopAt = os.clock()

        task.spawn(function()
            local queued = queueBootstrapAfterTeleport()
            if not queued then
                toast("Hop", "queue_on_teleport missing - script may not reload", "Warning")
                fruitLog("hop", "queue_on_teleport missing")
            end

            local fromJob = game.JobId
            local jobId = pickServerJobId()
            toast("Hop", "Joining another server...", "Info")
            local ok, mode = runHopAttempts(manual, jobId)
            if not ok and not jobId and ReplicatedStorage:FindFirstChild("__ServerBrowser") then
                ok, mode = runHopAttempts(manual, nil)
            end

            task.wait(14)
            if game.JobId ~= fromJob then
                hopping = false
                fruitLog("hop", "left server ok")
                return
            end

            hopping = false
            emptyStreak = 0
            lastHopBlockedAt = os.clock()
            fruitLog(
                "hop",
                "blocked ok=" .. tostring(ok) .. " mode=" .. tostring(mode) .. " backoff=" .. HOP_COOLDOWN * 2
            )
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
        return scanEnabled or hopWhenEmpty or markersOn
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
                    skipTitles = {}
                    skipObjects = {}
                    fruitLog("session", "new job " .. string.sub(tostring(game.JobId), 1, 8))
                end

                local count = 0
                if scanEnabled or markersOn then
                    count = scanOnce(markersOn)
                end
                if not scanEnabled then
                    count = 0
                end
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

                local hopBackoff = os.clock() - lastHopBlockedAt < HOP_COOLDOWN * 2
                if
                    scanEnabled
                    and hopWhenEmpty
                    and count == 0
                    and emptyStreak >= EMPTY_SCANS_BEFORE_HOP
                    and not hopping
                    and not hopBackoff
                then
                    fruitLog("hop", "auto empty streak=" .. emptyStreak)
                    setStatus3("Hop", "Map empty", "Joining...")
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

    print("[SH3DOW] Fruits command v" .. FRUITS_VERSION .. " | ok")

    local tab = Window:Tab({ Title = "Fruits", Icon = "map-pin" })
    local main = tab:Section({ Title = "Scan", Side = "Left" })
    local server = tab:Section({ Title = "Server", Side = "Right" })

    statusParagraph = main:Paragraph({
        Title = "Status",
        Content = "Map: -\nNext: -\nHop: -",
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
        Title = "Fruit ESP",
        Flag = "sh3dow_fruits_markers",
        Tooltip = "Oasis-style fruit box over world spawns (no icons)",
        Default = markersOn,
        Callback = function(on)
            markersOn = on
            if on then
                ensureWorker()
            else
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
        Title = "Pick up",
        Flag = "sh3dow_fruits_collect",
        Tooltip = "After fly: touch fruit into backpack",
        Default = collectEnabled,
        Callback = function(on)
            collectEnabled = on == true
            toast("Pick", collectEnabled and "Auto pickup on" or "Auto pickup off", collectEnabled and "Success" or "Info")
            writePrefs()
        end,
    })

    main:Toggle({
        Title = "Auto store",
        Flag = "sh3dow_fruits_store",
        Tooltip = "After pickup: CommF StoreFruit; if duplicate, skip to next map fruit",
        Default = storeEnabled,
        Callback = function(on)
            storeEnabled = on == true
            if storeEnabled and not collectEnabled then
                collectEnabled = true
                toast("Store", "Pickup enabled (needed to store)", "Info")
            end
            toast("Store", storeEnabled and "Auto store on" or "Auto store off", storeEnabled and "Success" or "Info")
            if storeEnabled then
                task.defer(function()
                    storeHeldNow(true)
                end)
            end
            writePrefs()
        end,
    })

    main:Button({
        Title = "Store now",
        Icon = "package",
        Style = "Primary",
        Callback = function()
            if not storeEnabled then
                storeEnabled = true
                if not collectEnabled then
                    collectEnabled = true
                end
                writePrefs()
                toast("Store", "Auto store enabled", "Info")
            end
            storeHeldNow(true)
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

    local debugSec = tab:Section({ Title = "Debug", Side = "Right" })

    logParagraph = debugSec:Paragraph({
        Title = "Last log",
        Content = logEnabled and "(logging on)" or "Log off",
        Icon = "file-text",
    })

    debugSec:Toggle({
        Title = "Event log",
        Flag = "sh3dow_fruits_log",
        Tooltip = "Write all fruit events to console + SH3DOW/fruits_log.txt",
        Default = logEnabled,
        Callback = function(on)
            logEnabled = on == true
            writePrefs()
            if logEnabled then
                fruitLog(
                    "boot",
                    string.format(
                        "log on job=%s fly=%s scan=%s store=%s",
                        string.sub(tostring(game.JobId), 1, 8),
                        tostring(flyEnabled),
                        tostring(scanEnabled),
                        tostring(storeEnabled)
                    )
                )
            else
                refreshLogParagraph()
            end
            toast("Log", logEnabled and "Event log on" or "Event log off", logEnabled and "Success" or "Info")
        end,
    })

    debugSec:Button({
        Title = "Log",
        Icon = "clipboard-list",
        Style = "Primary",
        Callback = function()
            local body = table.concat(logLines, "\n")
            if body == "" and type(isfile) == "function" and type(readfile) == "function" and isfile(LOG_PATH) then
                local ok, raw = pcall(readfile, LOG_PATH)
                if ok and type(raw) == "string" then
                    body = raw
                end
            end
            if body == "" then
                toast("Log", "No lines yet - enable Event log first", "Warning")
                return
            end
            local copied = ctx.copy and ctx.copy(body)
            if copied then
                toast("Log", "Copied " .. tostring(#logLines) .. " session lines", "Success")
            else
                toast("Log", "Saved at " .. LOG_PATH, "Info")
            end
            print("[SH3DOW/Fruits] --- log dump ---\n" .. string.sub(body, -12000))
        end,
    })

    debugSec:Button({
        Title = "Clear log file",
        Icon = "eraser",
        Style = "Secondary",
        Callback = function()
            logLines = {}
            if type(writefile) == "function" then
                pcall(writefile, LOG_PATH, "")
            end
            refreshLogParagraph()
            toast("Log", "Cleared " .. LOG_PATH, "Success")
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
                    setStatus3("Hop off", hopStatusWord(), "-")
                else
                    ensureWorker()
                end
            end
            writePrefs()
        end,
    })

    if type(Store.RegisterUnload) == "function" then
        Store.RegisterUnload("Fruits", shutdownFruits)
    end

    task.defer(function()
        if scanEnabled or hopWhenEmpty or markersOn then
            ensureWorker()
        end
        if flyEnabled then
            startFlyWorker()
        end
        if scanEnabled or hopWhenEmpty or flyEnabled or markersOn then
            setStatus3("Ready", "Restored", hopStatusWord())
        end
        if logEnabled then
            fruitLog("boot", "Fruits v" .. FRUITS_VERSION .. " restored")
        end
    end)
end