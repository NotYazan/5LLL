local OASIS_LIB =
    "https://raw.githubusercontent.com/Mold53/OasisUI/v1.14.0/dist/OasisUI.lua"

local DISCORD = "https://discord.gg/005"
local WEBSITE = "https://sh3dow.store/"

local function copy(text)
    if type(setclipboard) ~= "function" then
        return false
    end
    return pcall(setclipboard, text)
end

local OasisUI = loadstring(game:HttpGet(OASIS_LIB), "@OasisUI")()
if type(OasisUI) ~= "table" or type(OasisUI.CreateWindow) ~= "function" then
    error("[SH3DOW] Failed to load UI")
end

local function notify(title, content, kind)
    OasisUI:Notify({
        Title = title,
        Content = content,
        Type = kind or "Info",
        Duration = 3,
    })
end

local Window = OasisUI:CreateWindow({
    Title = "SH3DOW",
    Subtitle = "sh3dow.store",
    Icon = "ghost",
    Folder = "SH3DOW",
    Theme = "Midnight",
    ToggleKey = Enum.KeyCode.Insert,
    Settings = true,
    Search = false,
    CloseAction = "Hide",
    User = false,
})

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

return OasisUI