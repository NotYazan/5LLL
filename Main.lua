local OASIS_LIB =
    "https://raw.githubusercontent.com/Mold53/OasisUI/v1.14.0/dist/OasisUI.lua"
local LOGO =
    "https://cdn.discordapp.com/icons/137403193473630208/d5a6def1c8ecf95deab24537986d3923.webp?size=80&quality=lossless"

local DISCORD = "https://discord.gg/005"
local WEBSITE = "https://sh3dow.store/"

local function copy(text)
    if type(setclipboard) == "function" then
        pcall(setclipboard, text)
        return true
    end
    return false
end

local function notify(title, content, kind)
    OasisUI:Notify({
        Title = title,
        Content = content,
        Type = kind or "Info",
        Duration = 3,
    })
end

local OasisUI = loadstring(game:HttpGet(OASIS_LIB), "@OasisUI")()
if type(OasisUI) ~= "table" or type(OasisUI.CreateWindow) ~= "function" then
    error("[SH3DOW] Failed to load UI")
end

local Window = OasisUI:CreateWindow({
    Title = "SH3DOW",
    Subtitle = "sh3dow.store",
    Icon = "ghost",
    Folder = "SH3DOW",
    Tags = { "SH3DOW", "discord.gg/005" },
    Theme = "Midnight",
    ToggleKey = Enum.KeyCode.Insert,
    Settings = false,
    Search = false,
    CloseAction = "Hide",
    User = {
        Name = "Sh3dow",
        Subtitle = "discord.gg/005",
        Avatar = LOGO,
        Callback = function()
            copy(DISCORD)
            notify("Discord", "Copied discord.gg/005", "Success")
        end,
    },
})

local homeTab = Window:Tab({ Title = "Home", Icon = "house" })
local welcome = homeTab:Section({ Title = "Welcome", Side = "Left" })
welcome:Paragraph({
    Title = "SH3DOW",
    Content = "Welcome to the SH3DOW menu.\n\n"
        .. "• Press Insert to show or hide the menu\n"
        .. "• Discord: discord.gg/005\n"
        .. "• Website: sh3dow.store",
    Icon = "info",
})

welcome:Label({
    Text = "Menu key",
    Value = "Insert",
})

local linksTab = Window:Tab({ Title = "Links", Icon = "link" })
local links = linksTab:Section({ Title = "Community", Side = "Left" })
links:Button({
    Title = "Copy Discord",
    Icon = "message-circle",
    Callback = function()
        if copy(DISCORD) then
            notify("Copied", "discord.gg/005", "Success")
        else
            notify("Notice", "Clipboard is not supported in this executor", "Warning")
        end
    end,
})
links:Button({
    Title = "Copy Website",
    Icon = "globe",
    Callback = function()
        if copy(WEBSITE) then
            notify("Copied", "sh3dow.store", "Success")
        else
            notify("Notice", "Clipboard is not supported in this executor", "Warning")
        end
    end,
})

links:Paragraph({
    Title = "Direct links",
    Content = "Discord: discord.gg/005\nWebsite: https://sh3dow.store/",
    Icon = "external-link",
})

local settingsTab = Window:Tab({ Title = "Settings", Icon = "settings" })
local appearance = settingsTab:Section({ Title = "Appearance", Side = "Left" })
appearance:Dropdown({
    Title = "Color theme",
    Values = {
        { Title = "Midnight", Value = "Midnight" },
        { Title = "Sapphire", Value = "Sapphire" },
        { Title = "Obsidian", Value = "Obsidian" },
        { Title = "Ocean", Value = "Ocean" },
        { Title = "Emerald", Value = "Emerald" },
        { Title = "Amber", Value = "Amber" },
        { Title = "Crimson", Value = "Crimson" },
        { Title = "Rose", Value = "Rose" },
        { Title = "Paper", Value = "Paper" },
    },
    Default = "Midnight",
    Callback = function(name)
        OasisUI:SetTheme(name)
        notify("Appearance", "Theme applied", "Success")
    end,
})

appearance:Slider({
    Title = "UI scale",
    Min = 50,
    Max = 200,
    Suffix = "%",
    Step = 5,
    Default = 100,
    Live = false,
    Callback = function(value)
        Window:SetScale(value / 100)
    end,
})

local system = settingsTab:Section({ Title = "System", Side = "Right" })
system:Paragraph({
    Title = "Menu key",
    Content = "Use Insert to toggle the menu.",
    Icon = "keyboard",
})

system:Button({
    Title = "Hide menu",
    Icon = "eye-off",
    Style = "Secondary",
    Callback = function()
        Window:Toggle()
    end,
})

system:Button({
    Title = "Unload script",
    Icon = "power",
    Style = "Danger",
    Callback = function()
        OasisUI:Unload()
    end,
})

return OasisUI