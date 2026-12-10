-- Loads every Commands/<Name>/init.lua. Main does not list commands.
return function(ctx, readFile)
    local Store = ctx.Store
    Store.Commands = Store.Commands or {}
    Store.FileCache = Store.FileCache or {}

    local SKIP = {
        init = true,
        registry = true,
        order = true,
        _lib = true,
    }

    local function cachedRead(rel)
        if Store.FileCache[rel] then
            return Store.FileCache[rel]
        end
        local body = readFile(rel)
        Store.FileCache[rel] = body
        return body
    end

    local function discover()
        local found = {}
        local roots = { "Commands", "SH3DOW/Commands", "workspace/SH3DOW/Commands" }

        if listfiles then
            for _, root in ipairs(roots) do
                local ok, paths = pcall(listfiles, root)
                if ok and type(paths) == "table" then
                    for _, path in ipairs(paths) do
                        local norm = path:gsub("\\", "/")
                        local name = norm:match("([^/]+)/init%.lua$")
                        if name and not name:match("^_") and not SKIP[name:lower()] then
                            found[name] = true
                        end
                    end
                end
            end
        end

        local names = {}
        for name, _ in pairs(found) do
            table.insert(names, name)
        end

        if #names > 0 then
            table.sort(names, function(a, b)
                if a == "Home" then
                    return true
                end
                if b == "Home" then
                    return false
                end
                return a < b
            end)
            return names
        end

        local reg = loadstring(cachedRead("Commands/registry.lua"), "@Commands/registry.lua")()
        if type(reg) ~= "table" then
            error("Commands/registry.lua must return a table")
        end
        return reg
    end

    local function applyOrder(names)
        local ok, order = pcall(function()
            return loadstring(cachedRead("Commands/order.lua"), "@Commands/order.lua")()
        end)
        if not ok or type(order) ~= "table" or #order == 0 then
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

    local function runOne(name)
        local rel = "Commands/" .. name .. "/init.lua"
        local src = cachedRead(rel)
        local run = loadstring(src, "@" .. rel)()
        if type(run) ~= "function" then
            error("must return function(ctx)")
        end
        run(ctx)
        Store.Commands[name] = true
    end

    local names = applyOrder(discover())

    local priority = { Home = true }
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