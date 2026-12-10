-- SH3DOW Main.lua version (printed in console when loaded)
local MAIN_VERSION = 6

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

if Window._layoutSidebar then
    Window:_layoutSidebar()
end

local fe = Window.FavoritesEntry
if fe and fe.Button then
    fe.Button.Visible = false
    fe.Button.Size = UDim2.new(1, 0, 0, 0)
end

task.defer(function()
    if Window._layoutSidebar then
        Window:_layoutSidebar()
    end
    Window:SaveState()
end)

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

return Library