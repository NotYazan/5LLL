-- SH3DOW shell: OasisUI window only, then Commands/init.lua loads all features.
-- Versions: Release.lua (loaded by Load.lua into Store.Release). Do not run this file directly.

local OASIS_LIB =
    "https://raw.githubusercontent.com/Mold53/OasisUI/v1.14.0/dist/OasisUI.lua"

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

local Env = if type(getgenv) == "function" then getgenv() else _G
local Store = Env.SH3DOW or {}
Env.SH3DOW = Store
_G.__SH3DOW = Store

local Release = Store.Release
local loaderSha = Env.SH3DOW_LOADER_SHA

local function abortBoot(msg)
    warn(msg)
    Store._BootInProgress = false
    return Store.Library
end

if type(Release) ~= "table" or type(Release.MainVersion) ~= "number" then
    return abortBoot("[SH3DOW] Boot blocked: run Load.lua only (Release manifest missing).")
end
if type(loaderSha) ~= "string" or not loaderSha:match("^[%w]+$") then
    return abortBoot("[SH3DOW] Boot blocked: run Load.lua only (SH3DOW_LOADER_SHA missing).")
end

local MAIN_VERSION = Release.MainVersion
local RELEASE_SHA = loaderSha
local REPO = if type(Release.Repo) == "string" and Release.Repo ~= "" then Release.Repo else "NotYazan/5LLL"
local BUILD_ID = tostring(MAIN_VERSION) .. ":" .. RELEASE_SHA
local REPO_RAW = "https://raw.githubusercontent.com/" .. REPO .. "/" .. RELEASE_SHA
local LOADER_URL = REPO_RAW .. "/Load.lua"

Store.MainVersion = MAIN_VERSION
Store.FileCache = {}
Store.CachedMainVersion = MAIN_VERSION
Store.ReleaseSha = RELEASE_SHA
Store.LoaderUrl = LOADER_URL
Store.MinFruitsVersion = tonumber(Release.MinFruitsVersion) or 34
Store.Unloaders = Store.Unloaders or {}

function Store.RegisterUnload(name, fn)
    if type(name) == "string" and type(fn) == "function" then
        Store.Unloaders[name] = fn
    end
end

function Store.ShutdownAll()
    local unloaders = Store.Unloaders
    if type(unloaders) == "table" then
        for _, fn in pairs(unloaders) do
            pcall(fn)
        end
        table.clear(unloaders)
    end
    if type(Store.Library) == "table" and type(Store.Library.Unload) == "function" then
        pcall(function()
            Store.Library:Unload()
        end)
    end
    Store.Window = nil
    Store.Library = nil
    Store.Commands = {}
    Store.CommandsBooted = false
    Store.CommandsBuildId = nil
    Store._BootInProgress = false
    -- SessionMainVersion, LoaderCommit, ReleaseSha: keep across reload (downgrade guard)
end

local priorBuildId = Store.BuildId
local forceReload = Env.SH3DOW_FORCE_RELOAD == true
if forceReload then
    Env.SH3DOW_FORCE_RELOAD = false
end

if tonumber(Env.SH3DOW_BOOT_TOKEN) == nil or Env.SH3DOW_BOOT_TOKEN == 0 then
    Env.SH3DOW_BOOT_TOKEN = (Env.SH3DOW_BOOT_TOKEN or 0) + 1
end
local bootToken = tonumber(Env.SH3DOW_BOOT_TOKEN) or 0

if Store._BootInProgress == true then
    local deadline = os.clock() + 12
    while Store._BootInProgress == true and os.clock() < deadline do
        task.wait(0.05)
    end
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

if type(Store._BootToken) == "number" and bootToken < Store._BootToken then
    warn("[SH3DOW] Older boot ignored (newer load in progress)")
    return Store.Library
end

if type(Store.Library) == "table" or Store.CommandsBooted == true then
    warn("[SH3DOW] Hot reload - shutting down previous session")
    Store.ShutdownAll()
elseif Store._BootInProgress == true then
    Store._BootInProgress = false
end

Store._BootToken = bootToken

local sessionFloor = tonumber(Store.SessionMainVersion) or 0
if MAIN_VERSION < sessionFloor then
    warn(
        "[SH3DOW] DOWNGRADE BLOCKED: this Main is v"
            .. MAIN_VERSION
            .. " but session requires >= v"
            .. sessionFloor
            .. ". Run Load.lua from GitHub pin "
            .. tostring(Store.LoaderCommit or RELEASE_SHA)
            .. " only."
    )
    Store._BootInProgress = false
    return Store.Library
end
Store.SessionMainVersion = math.max(sessionFloor, MAIN_VERSION)
Store.LoaderCommit = if type(loaderSha) == "string" and loaderSha ~= "" then loaderSha else Store.LoaderCommit

local function buildTeleportQueueSource()
    return string.format(
        [[
local _E = _G
if type(getgenv) == "function" then _E = getgenv() end
local _S = _E.SH3DOW
if type(_S) == "table" and _S.BuildId == "%s" and type(_S.Library) == "table" and _S.CommandsBooted == true then
    return
end
if type(_S) == "table" and _S._BootInProgress == true then
    return
end
_E.SH3DOW_LOADER_SHA = "%s"
local _pin = "%s"
local _floor = %d
if type(_S) == "table" then
    _S.SessionMainVersion = math.max(tonumber(_S.SessionMainVersion) or 0, _floor)
    _S.LoaderCommit = _pin
end
local _repo = "%s"
local _url = "https://raw.githubusercontent.com/" .. _repo .. "/" .. _pin .. "/Load.lua?_=" .. os.time()
pcall(function()
    loadstring(game:HttpGet(_url))()
end)
]],
        BUILD_ID,
        RELEASE_SHA,
        RELEASE_SHA,
        MAIN_VERSION,
        REPO:gsub("%%", "%%%%")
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

Store._BootInProgress = true
Store.BuildId = BUILD_ID
Store.CommandsBooted = false
Store.Commands = {}

local function endBoot()
    Store._BootInProgress = false
end

print(string.rep("-", 48))
print("[SH3DOW] Main.lua v" .. MAIN_VERSION .. " | release " .. RELEASE_SHA)
if type(Store.BootLoaderUrl) == "string" and Store.BootLoaderUrl ~= "" then
    print("[SH3DOW] Booted from Load:")
    print(Store.BootLoaderUrl)
elseif type(Store.LoaderUrl) == "string" then
    print("[SH3DOW] Loader (expected):")
    print(Store.LoaderUrl:match("^[^?]+") or Store.LoaderUrl)
end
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

local Library
local okUi, uiErr = pcall(function()
    Library = loadstring(game:HttpGet(OASIS_LIB), "@OasisUI")()
end)
if not okUi or type(Library) ~= "table" or type(Library.CreateWindow) ~= "function" then
    endBoot()
    error("[SH3DOW] Failed to load UI: " .. tostring(uiErr))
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
    Title = "SH3DOW v" .. tostring(MAIN_VERSION),
    Subtitle = "sh3dow.store | " .. RELEASE_SHA,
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

local okCmd, cmdErr = pcall(function()
    local boot = loadstring(readFile("Commands/init.lua"), "@Commands/init.lua")()
    boot(ctx, readFile)
end)
if not okCmd then
    endBoot()
    error("[SH3DOW] Commands failed: " .. tostring(cmdErr))
end

registerTeleportQueue()
endBoot()

task.defer(function()
    layoutBottomSidebar(Window)
    Window:SaveState()
end)

return Library