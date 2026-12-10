local OASIS_LIB =
    "https://raw.githubusercontent.com/Mold53/OasisUI/v1.14.0/dist/OasisUI.lua"

local DISCORD = "https://discord.gg/005"
local WEBSITE = "https://sh3dow.store/"

local Env = if type(getgenv) == "function" then getgenv() else _G
local Sh3dow = Env.SH3DOW or {}
Env.SH3DOW = Sh3dow

local function copy(text)
    if type(setclipboard) ~= "function" then
        return false
    end
    return pcall(setclipboard, text)
end

if Sh3dow.Library and type(Sh3dow.Library.Unload) == "function" then
    pcall(function()
        Sh3dow.Library:Unload()
    end)
end

local Library = loadstring(game:HttpGet(OASIS_LIB), "@OasisUI")()
if type(Library) ~= "table" or type(Library.CreateWindow) ~= "function" then
    error("[SH3DOW] Failed to load UI")
end
Sh3dow.Library = Library

local function notify(title, content, kind)
    local lib = Sh3dow.Library
    if lib and type(lib.Notify) == "function" then
        lib:Notify({
            Title = title,
            Content = content,
            Type = kind or "Info",
            Duration = 3,
        })
    end
end

-- User omitted on purpose: OasisUI shows your Roblox display name + avatar here.
-- Settings = true: pinned Settings tab (gear) at the bottom of the sidebar.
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
})

Sh3dow.Window = Window

if Window.FavoritesEntry and Window.FavoritesEntry.Button then
    Window.FavoritesEntry.Button.Visible = false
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
            notify("Copied", "discord.gg/005", "Success")
        else
            notify("Clipboard", "Not supported in this executor", "Warning")
        end
    end,
})

main:Button({
    Title = "Copy website link",
    Icon = "globe",
    Style = "Primary",
    Callback = function()
        if copy(WEBSITE) then
            notify("Copied", "sh3dow.store", "Success")
        else
            notify("Clipboard", "Not supported in this executor", "Warning")
        end
    end,
})

return Library