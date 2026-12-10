-- SH3DOW shell: OasisUI window only, then Commands/init.lua loads all features.
local MAIN_VERSION = 52
local EMBEDDED_RELEASE_SHA = "a566ea2"

local OASIS_LIB =
    "https://raw.githubusercontent.com/Mold53/OasisUI/v1.14.0/dist/OasisUI.lua"

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

local Env = if type(getgenv) == "function" then getgenv() else _G
local Store = Env.SH3DOW or {}
Env.SH3DOW = Store
_G.__SH3DOW = Store

local function clearConsole()
    pcall(function()
        game:GetService("StarterGui"):SetCore("DevConsoleClear")
    end)
    local env = if type(getgenv) == "function" then getgenv() else _G
    local synObj = rawget(_G, "syn")
    local flux = rawget(_G, "fluxus")
    local tries = {
        function()
            if type(rconsoleclear) == "function" then
                rconsoleclear()
            end
        end,
        function()
            if type(rconsoleshow) == "function" and type(rconsoleclear) == "function" then
                rconsoleshow(true)
                rconsoleclear()
            end
        end,
        function()
            if type(clearconsole) == "function" then
                clearconsole()
            end
        end,
        function()
            if type(cleardrawcache) == "function" then
                cleardrawcache()
            end
        end,
        function()
            if type(env.consoleclear) == "function" then
                env.consoleclear()
            end
        end,
        function()
            if type(env.ConsoleClear) == "function" then
                env.ConsoleClear()
            end
        end,
        function()
            if type(synObj) == "table" and type(synObj.console_clear) == "function" then
                synObj.console_clear()
            end
        end,
        function()
            if type(flux) == "table" and type(flux.console_clear) == "function" then
                flux.console_clear()
            end
        end,
    }
    for _, fn in ipairs(tries) do
        pcall(fn)
    end
end

Store.ClearConsole = clearConsole
clearConsole()
task.defer(clearConsole)
task.spawn(function()
    local starter = game:GetService("StarterGui")
    for _ = 1, 8 do
        pcall(function()
            starter:SetCore("DevConsoleClear")
        end)
        task.wait(0.15)
    end
end)

local loaderSha = Env.SH3DOW_LOADER_SHA
local RELEASE_SHA = if type(loaderSha) == "string" and loaderSha:match("^[%w]+$") then loaderSha else EMBEDDED_RELEASE_SHA
local BUILD_ID = tostring(MAIN_VERSION) .. ":" .. RELEASE_SHA
local REPO_RAW = "https://raw.githubusercontent.com/NotYazan/5LLL/" .. RELEASE_SHA
local BOOTSTRAP_URL = REPO_RAW .. "/Main.lua"
Store.MainVersion = MAIN_VERSION
Store.FileCache = {}
Store.CachedMainVersion = MAIN_VERSION
Store.ReleaseSha = RELEASE_SHA
Store.BootstrapUrl = BOOTSTRAP_URL
Store.MinFruitsVersion = 30
local priorBuildId = Store.BuildId
local forceReload = Env.SH3DOW_FORCE_RELOAD == true
if forceReload then
    Env.SH3DOW_FORCE_RELOAD = false
    Store.CommandsBooted = false
    priorBuildId = nil
end

local function tryShowWindow()
    local win = Store.Window
    if not win then
        return
    end
    for _, name in ipairs({ "Open", "Show", "Restore", "Toggle" }) do
        local fn = win[name]
        if type(fn) == "function" then
            pcall(fn, win)
            return
        end
    end
end

local function buildTeleportQueueSource()
    local url = BOOTSTRAP_URL:gsub("\\", "\\\\"):gsub('"', '\\"')
    return string.format(
        [[
local _E = if type(getgenv) == "function" then getgenv() else _G
local _S = _E.SH3DOW
if type(_S) == "table" and _S.BuildId == "%s" and type(_S.Library) == "table" then
    return
end
_E.SH3DOW_LOADER_SHA = "%s"
pcall(function() game:GetService("StarterGui"):SetCore("DevConsoleClear") end)
if type(rconsoleclear) == "function" then pcall(rconsoleclear) end
loadstring(game:HttpGet("%s?_=" .. os.time()))()
]],
        BUILD_ID,
        RELEASE_SHA,
        url
    )
end

local function registerTeleportQueue()
    local chunk = buildTeleportQueueSource()
    Store.TeleportQueueChunk = chunk
    local env = if type(getgenv) == "function" then getgenv() else nil
    local synObj = rawget(_G, "syn")
    local flux = rawget(_G, "fluxus")
    local clear = (env and env.clear_queue_on_teleport)
        or (type(synObj) == "table" and synObj.clear_queue_on_teleport)
        or (type(flux) == "table" and flux.clear_queue_on_teleport)
    if type(clear) == "function" then
        pcall(clear)
    end
    local queue = (env and env.queue_on_teleport)
        or queue_on_teleport
        or (type(synObj) == "table" and synObj.queue_on_teleport)
        or (type(flux) == "table" and flux.queue_on_teleport)
    if type(queue) ~= "function" then
        return false
    end
    return pcall(queue, chunk)
end

Store.QueueTeleportBootstrap = registerTeleportQueue

if priorBuildId == BUILD_ID and type(Store.Library) == "table" and Store.CommandsBooted == true then
    Store.BuildId = BUILD_ID
    clearConsole()
    registerTeleportQueue()
    tryShowWindow()
    warn(
        "[SH3DOW] Already loaded v"
            .. MAIN_VERSION
            .. " · "
            .. RELEASE_SHA
            .. " — skipped duplicate (rejoin to cold load, or set SH3DOW_FORCE_RELOAD = true)"
    )
    return Store.Library
end

Store.BuildId = BUILD_ID
Store.CommandsBooted = false
Store.Commands = {}

if type(loaderSha) ~= "string" or loaderSha ~= RELEASE_SHA then
    warn(
        "[SH3DOW] Use Load.lua (sets SH3DOW_LOADER_SHA). Short loaders mix cached Main with old modules."
    )
end

print(string.rep("-", 48))
print("[SH3DOW] Main.lua v" .. MAIN_VERSION .. " · release " .. RELEASE_SHA)
print(string.rep("-", 48))

Store.HttpBust = tostring(os.time()) .. "_" .. tostring(math.random(1, 999999))

local function httpGet(url)
    local ok, body = pcall(function()
        local policy = Enum.HttpCachePolicy and Enum.HttpCachePolicy.None
        if policy and type(HttpService.RequestAsync) == "function" then
            local res = HttpService:RequestAsync({
                Url = url,
                Method = "GET",
                CachePolicy = policy,
            })
            if res and res.Success and type(res.Body) == "string" then
                return res.Body
            end
        end
        return nil
    end)
    if ok and type(body) == "string" and body ~= "" then
        return body
    end
    return game:HttpGet(url)
end

local function readFile(relativePath)
    local url = REPO_RAW
        .. "/"
        .. relativePath:gsub(" ", "%%20")
        .. "?mv="
        .. tostring(MAIN_VERSION)
        .. "&_="
        .. tostring(os.time())
        .. "_"
        .. tostring(math.random(1, 999999))
        .. "&b="
        .. tostring(Store.HttpBust or "0")
    return httpGet(url)
end

Store.RefetchBust = function()
    Store.HttpBust = tostring(os.time()) .. "_" .. tostring(math.random(1, 999999))
end
Store.readFile = readFile

local function copy(text)
    if type(setclipboard) ~= "function" then
        return false
    end
    return pcall(setclipboard, text)
end

local function toast(title, content, kind)
    local s = _G.__SH3DOW
    if not s then
        return
    end
    local win = s.Window
    if win and type(win.Notify) == "function" then
        win:Notify({
            Title = title,
            Content = content,
            Type = kind or "Info",
            Duration = 3,
        })
        return
    end
    local lib = s.Library
    if lib and type(lib.Notify) == "function" then
        lib:Notify({
            Title = title,
            Content = content,
            Type = kind or "Info",
            Duration = 3,
        })
    end
end

if Store.Library and type(Store.Library.Unload) == "function" then
    pcall(function()
        Store.Library:Unload()
    end)
end

local Library = loadstring(game:HttpGet(OASIS_LIB), "@OasisUI")()
if type(Library) ~= "table" or type(Library.CreateWindow) ~= "function" then
    error("[SH3DOW] Failed to load UI")
end
Store.Library = Library

local function layoutBottomSidebar(win)
    local Util = Library.Util
    local bottom = win.SidebarBottom
    if not bottom or not Util then
        return
    end

    if win.UserCard then
        win.UserCard.LayoutOrder = 1
    end

    for _, tab in win.Tabs do
        if tab.Id == "Settings" and tab.Entry and tab.Entry.Button then
            tab.Entry.Button.LayoutOrder = 3
        end
    end

    if not bottom:FindFirstChild("SH3DOW_SidebarDivider") then
        local holder = Util.New("Frame", {
            Name = "SH3DOW_SidebarDivider",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 14),
            LayoutOrder = 2,
            Parent = bottom,
        })
        Util.New("Frame", {
            Size = UDim2.new(1, -16, 0, 1),
            Position = UDim2.new(0, 8, 0.5, 0),
            Theme = { BackgroundColor3 = "Divider" },
            Parent = holder,
        })
    end

    if not bottom:FindFirstChild("SH3DOW_BottomPad") then
        Util.New("Frame", {
            Name = "SH3DOW_BottomPad",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 6),
            LayoutOrder = 4,
            Parent = bottom,
        })
    end

    local bottomHeight = 132
    if win.UserCard and win.Interface.ShowUser ~= false then
        bottom.Size = UDim2.new(1, 0, 0, bottomHeight)
        if win.TabList then
            win.TabList.Size = UDim2.new(1, 0, 1, -bottomHeight)
        end
    elseif win._layoutSidebar then
        win:_layoutSidebar()
    end
end

local Window = Library:CreateWindow({
    Title = "SH3DOW",
    Subtitle = "sh3dow.store",
    Icon = "ghost",
    Folder = "SH3DOW",
    Theme = "Midnight",
    ToggleKey = Enum.KeyCode.Insert,
    Settings = true,
    Search = false,
    CloseAction = "Hide",
    AutoSave = true,
    DefaultConfig = "main",
    SidebarWidth = 196,
    Size = UDim2.fromOffset(720, 480),
    MinSize = Vector2.new(560, 380),
    User = {
        Name = LocalPlayer.DisplayName,
        Subtitle = "@" .. LocalPlayer.Name,
    },
})

Store.Window = Window

Window.Interface.Compact = false
Window:SetCompact(false, true)
Window:SetFitScreen(true)
Window:SetScale(1)
layoutBottomSidebar(Window)

local fe = Window.FavoritesEntry
if fe and fe.Button then
    fe.Button.Visible = false
    fe.Button.Size = UDim2.new(1, 0, 0, 0)
end

local ctx = {
    Window = Window,
    Library = Library,
    Store = Store,
    copy = copy,
    toast = toast,
}

local boot = loadstring(readFile("Commands/init.lua"), "@Commands/init.lua")()
boot(ctx, readFile)

registerTeleportQueue()

task.defer(function()
    layoutBottomSidebar(Window)
    Window:SaveState()
end)

return Library