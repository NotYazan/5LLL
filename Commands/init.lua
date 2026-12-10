-- Loads commands by folder name only — see Commands/defs.lua
return function(ctx, readFile)
    local Store = ctx.Store
    Store.Commands = Store.Commands or {}
    Store.FileCache = Store.FileCache or {}

    local function cachedRead(rel)
        if Store.FileCache[rel] then
            return Store.FileCache[rel]
        end
        local body = readFile(rel)
        Store.FileCache[rel] = body
        return body
    end

    local Defs = loadstring(cachedRead("Commands/defs.lua"), "@Commands/defs.lua")()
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
        local roots = { root, "SH3DOW/" .. root, "workspace/SH3DOW/" .. root }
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

        if not hasDisk then
            return active
        end

        local names = {}
        for _, folder in ipairs(active) do
            if onDisk[folder] then
                table.insert(names, folder)
            else
                warn("[SH3DOW] Missing command folder on disk:", folder)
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

    local function runOne(folderName)
        local rel = commandPath(folderName)
        local src = cachedRead(rel)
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
end