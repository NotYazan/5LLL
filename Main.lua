-- SH3DOW Main.lua version (printed in console when loaded)
local MAIN_VERSION = 11

local OASIS_LIB =
    "https://raw.githubusercontent.com/Mold53/OasisUI/v1.14.0/dist/OasisUI.lua"

local DISCORD = "https://discord.gg/005"
local WEBSITE = "https://sh3dow.store/"

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

local Env = if type(getgenv) == "function" then getgenv() else _G
local Store = Env.SH3DOW or {}
Env.SH3DOW = Store
_G.__SH3DOW = Store
Store.MainVersion = MAIN_VERSION

print("[SH3DOW] Main.lua v" .. MAIN_VERSION)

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

    -- OasisUI default: Settings=1, profile=2. We want profile, divider, Settings.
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

    -- Profile + divider + Settings needs more than OasisUI's default 94px.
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

-- Fix cramped sidebar: saved compact mode squishes labels and the profile card.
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

local home = Window:Tab({ Title = "Home", Icon = "house" })
local main = home:Section({ Title = "SH3DOW", Side = "Left" })

main:Paragraph({
    Title = "Welcome",
    Content = "Press Insert to toggle this menu.\nDiscord: discord.gg/005\nWebsite: sh3dow.store",
    Icon = "info",
})

main:Button({
    Title = "Copy Discord invite",
    Icon = "message-circle",
    Style = "Primary",
    Callback = function()
        if copy(DISCORD) then
            toast("Copied", "discord.gg/005", "Success")
        else
            toast("Clipboard", "Not supported in this executor", "Warning")
        end
    end,
})

main:Button({
    Title = "Copy website link",
    Icon = "globe",
    Style = "Primary",
    Callback = function()
        if copy(WEBSITE) then
            toast("Copied", "sh3dow.store", "Success")
        else
            toast("Clipboard", "Not supported in this executor", "Warning")
        end
    end,
})

task.defer(function()
    layoutBottomSidebar(Window)
    Window:SaveState()
end)

return Library