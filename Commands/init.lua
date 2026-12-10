-- Loads commands by folder name only — see Commands/defs.lua
return function(ctx, readFile)
    local Store = ctx.Store
    Store.Commands = Store.Commands or {}

    if Store.CommandsBooted == true and Store.CommandsBuildId == Store.BuildId then
        return
    end

    local function fetch(rel)
        return readFile(rel)
    end

    local Defs = loadstring(fetch("Commands/defs.lua"), "@Commands/defs.lua")()
    if type(Defs) ~= "table" then
        error("Commands/defs.lua must return a table")
    end

    Store.Defs = Defs
    ctx.Defs = Defs

    local root = Defs.Root or "Commands"
    local entry = Defs.Entry or "init.lua"

    local function commandPath(folderName)
        return root .. "/" .. folderName .. "/" .. entry
    end

    local SKIP = { init = true, defs = true }

    local function discoverFromDisk()
        local found = {}
        local roots = { root }
        local entryPattern = entry:gsub("%%", "%%%%"):gsub("%.", "%%.")

        if not listfiles then
            return found
        end

        for _, base in ipairs(roots) do
            local ok, paths = pcall(listfiles, base)
            if ok and type(paths) == "table" then
                for _, path in ipairs(paths) do
                    local norm = path:gsub("\\", "/")
                    local name = norm:match("/([^/]+)/" .. entryPattern .. "$")
                        or norm:match("([^/]+)/" .. entryPattern .. "$")
                    if name and not name:match("^_") and not SKIP[name:lower()] then
                        found[name] = true
                    end
                end
            end
        end
        return found
    end

    local function resolveActive()
        local active = Defs.Active
        if type(active) ~= "table" then
            error("defs.Active must be a table of folder names")
        end

        local onDisk = discoverFromDisk()
        local hasDisk = false
        for _ in pairs(onDisk) do
            hasDisk = true
            break
        end

        local names = {}
        for _, folder in ipairs(active) do
            table.insert(names, folder)
            if hasDisk and not onDisk[folder] then
                warn("[SH3DOW] Command folder not on disk; loading via HTTP:", folder)
            end
        end
        return names
    end

    local function applyOrder(names)
        local order = Defs.Order
        if type(order) ~= "table" or #order == 0 then
            return names
        end

        local set = {}
        for _, n in ipairs(names) do
            set[n] = true
        end

        local sorted = {}
        for _, n in ipairs(order) do
            if set[n] then
                table.insert(sorted, n)
                set[n] = nil
            end
        end
        for _, n in ipairs(names) do
            if set[n] then
                table.insert(sorted, n)
            end
        end
        return sorted
    end

    local function moduleVersion(src, key)
        return tonumber(src:match(key .. "%s*=%s*(%d+)"))
    end

    local function runOne(folderName)
        if Store.Commands[folderName] then
            return
        end
        local rel = commandPath(folderName)
        local src = fetch(rel)
        if folderName == "Fruits" then
            local need = tonumber(Store.MinFruitsVersion) or 28
            local ver = moduleVersion(src, "FRUITS_VERSION")
            if not ver or ver < need then
                if type(Store.RefetchBust) == "function" then
                    Store.RefetchBust()
                    src = fetch(rel)
                    ver = moduleVersion(src, "FRUITS_VERSION")
                end
            end
            if not ver or ver < need then
                error(
                    string.format(
                        "stale Fruits v%s (need >= %s). Copy Load.lua from GitHub (SH3DOW_LOADER_SHA + commit %s).",
                        tostring(ver),
                        tostring(need),
                        tostring(Store.ReleaseSha or "?")
                    )
                )
            end
        end
        local run = loadstring(src, "@" .. rel)()
        if type(run) ~= "function" then
            error("must return function(ctx)")
        end
        ctx.Command = folderName
        run(ctx)
        Store.Commands[folderName] = true
    end

    local priority = Defs.Priority or {}
    local names = applyOrder(resolveActive())

    local instant, later = {}, {}
    for _, name in ipairs(names) do
        if priority[name] then
            table.insert(instant, name)
        else
            table.insert(later, name)
        end
    end

    for _, name in ipairs(instant) do
        local ok, err = pcall(runOne, name)
        if not ok then
            warn("[SH3DOW] Command failed:", name, err)
        end
    end

    for _, name in ipairs(later) do
        task.defer(function()
            local ok, err = pcall(runOne, name)
            if not ok then
                warn("[SH3DOW] Command failed:", name, err)
            end
        end)
    end

    Store.CommandsBooted = true
    Store.CommandsBuildId = Store.BuildId
end