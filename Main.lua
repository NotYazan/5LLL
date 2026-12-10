-- SH3DOW bootstrap only: OasisUI shell + load Commands from manifest.
local MAIN_VERSION = 12
local STABLE_BASE = "https://cdn.jsdelivr.net/gh/NotYazan/5LLL@stable"
local OASIS_LIB =
    "https://raw.githubusercontent.com/Mold53/OasisUI/v1.14.0/dist/OasisUI.lua"

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

local Env = if type(getgenv) == "function" then getgenv() else _G
local Store = Env.SH3DOW or {}
Env.SH3DOW = Store
_G.__SH3DOW = Store
Store.MainVersion = MAIN_VERSION

print("[SH3DOW] Main.lua v" .. MAIN_VERSION)

local function readFile(relativePath)
    local tries = {
        relativePath,
        "SH3DOW/" .. relativePath,
        "workspace/SH3DOW/" .. relativePath,
    }
    if readfile and isfile then
        for _, path in ipairs(tries) do
            if isfile(path) then
                local ok, body = pcall(readfile, path)
                if ok and type(body) == "string" then
                    return body
                end
            end
        end
    end
    local url = STABLE_BASE .. "/" .. relativePath:gsub(" ", "%%20")
    return game:HttpGet(url)
end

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

local function loadCommands()
    local manifestSrc = readFile("Commands/manifest.lua")
    local manifest = loadstring(manifestSrc, "@Commands/manifest.lua")()
    if type(manifest) ~= "table" then
        error("[SH3DOW] Commands/manifest.lua must return a table")
    end

    for _, name in ipairs(manifest) do
        local rel = "Commands/" .. name .. "/init.lua"
        local ok, err = pcall(function()
            local src = readFile(rel)
            local run = loadstring(src, "@" .. rel)()
            if type(run) ~= "function" then
                error("must return function(ctx)")
            end
            run(ctx)
        end)
        if not ok then
            warn("[SH3DOW] Command failed:", name, err)
        end
    end
end

loadCommands()

task.defer(function()
    layoutBottomSidebar(Window)
    Window:SaveState()
end)

return Library