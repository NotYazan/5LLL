local OASIS_LIB =
    "https://raw.githubusercontent.com/Mold53/OasisUI/v1.14.0/dist/OasisUI.lua"
local LOGO =
    "https://cdn.discordapp.com/icons/137403193473630208/d5a6def1c8ecf95deab24537986d3923.webp?size=80&quality=lossless"

local OasisUI = loadstring(game:HttpGet(OASIS_LIB), "@OasisUI")()
if type(OasisUI) ~= "table" or type(OasisUI.CreateWindow) ~= "function" then
    error("[SH3DOW] OasisUI failed to load")
end

local Window = OasisUI:CreateWindow({
    Title = "SH3DOW",
    Subtitle = "v" .. tostring(OasisUI.Version),
    Icon = "ghost",
    Folder = "SH3DOW",
    Tags = { "Sh3dow" },
    Theme = "Midnight",
    ToggleKey = Enum.KeyCode.RightShift,
    User = {
        Name = "Sh3dow",
        Subtitle = "SH3DOW",
        Avatar = LOGO,
    },
})

local Tab = Window:Tab({ Title = "Home", Icon = "house" })
Tab:Section({ Title = "Welcome", Side = "Left" }):Paragraph({
    Title = "SH3DOW",
    Content = "Menu by Sh3dow. Add your features here.",
    Icon = "info",
})

return OasisUI