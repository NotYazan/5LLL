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

local OasisUI = loadstring(game:HttpGet(OASIS_LIB), "@OasisUI")()
if type(OasisUI) ~= "table" or type(OasisUI.CreateWindow) ~= "function" then
    error("[SH3DOW] OasisUI failed to load")
end

local Window = OasisUI:CreateWindow({
    Title = "SH3DOW",
    Subtitle = "sh3dow.store",
    Icon = "ghost",
    Folder = "SH3DOW",
    Tags = { "Sh3dow", "discord.gg/005" },
    Theme = "Midnight",
    ToggleKey = Enum.KeyCode.RightShift,
    User = {
        Name = "Sh3dow",
        Subtitle = "discord.gg/005",
        Avatar = LOGO,
        Callback = function()
            copy(DISCORD)
            OasisUI:Notify({
                Title = "Discord",
                Content = "Copied discord.gg/005",
                Type = "Success",
                Duration = 3,
            })
        end,
    },
})

local Tab = Window:Tab({ Title = "Home", Icon = "house" })
local welcome = Tab:Section({ Title = "Welcome", Side = "Left" })
welcome:Paragraph({
    Title = "SH3DOW",
    Content = "Discord: discord.gg/005\nWebsite: sh3dow.store",
    Icon = "info",
})

local links = Tab:Section({ Title = "Links", Side = "Left" })
links:Button({
    Title = "Discord",
    Icon = "message-circle",
    Callback = function()
        if copy(DISCORD) then
            OasisUI:Notify({ Title = "Copied", Content = "discord.gg/005", Type = "Success", Duration = 3 })
        end
    end,
})
links:Button({
    Title = "Website",
    Icon = "globe",
    Callback = function()
        if copy(WEBSITE) then
            OasisUI:Notify({ Title = "Copied", Content = "sh3dow.store", Type = "Success", Duration = 3 })
        end
    end,
})

return OasisUI