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
    error("[SH3DOW] فشل تحميل الواجهة")
end

local Window = OasisUI:CreateWindow({
    Title = "شادو",
    Subtitle = "sh3dow.store",
    Icon = "ghost",
    Folder = "SH3DOW",
    Tags = { "شادو", "discord.gg/005" },
    Theme = "Midnight",
    ToggleKey = Enum.KeyCode.Insert,
    Settings = false,
    Search = false,
    CloseAction = "Hide",
    User = {
        Name = "شادو",
        Subtitle = "discord.gg/005",
        Avatar = LOGO,
        Callback = function()
            copy(DISCORD)
            notify("ديسكورد", "تم نسخ الرابط: discord.gg/005", "Success")
        end,
    },
})

-- الرئيسية
local homeTab = Window:Tab({ Title = "الرئيسية", Icon = "house" })
local welcome = homeTab:Section({ Title = "مرحباً", Side = "Left" })
welcome:Paragraph({
    Title = "شادو — SH3DOW",
    Content = "مرحباً بك في منيو شادو.\n\n"
        .. "• افتح المنيو واغلقه بزر Insert\n"
        .. "• الديسكورد: discord.gg/005\n"
        .. "• الموقع: sh3dow.store",
    Icon = "info",
})

welcome:Label({
    Text = "اختصار المنيو",
    Value = "Insert",
})

-- الروابط
local linksTab = Window:Tab({ Title = "الروابط", Icon = "link" })
local links = linksTab:Section({ Title = "تواصل معنا", Side = "Left" })
links:Button({
    Title = "نسخ ديسكورد",
    Icon = "message-circle",
    Callback = function()
        if copy(DISCORD) then
            notify("تم النسخ", "discord.gg/005", "Success")
        else
            notify("تنبيه", "المُنفّذ لا يدعم النسخ للحافظة", "Warning")
        end
    end,
})
links:Button({
    Title = "نسخ الموقع",
    Icon = "globe",
    Callback = function()
        if copy(WEBSITE) then
            notify("تم النسخ", "sh3dow.store", "Success")
        else
            notify("تنبيه", "المُنفّذ لا يدعم النسخ للحافظة", "Warning")
        end
    end,
})

links:Paragraph({
    Title = "روابط مباشرة",
    Content = "Discord: discord.gg/005\nالموقع: https://sh3dow.store/",
    Icon = "external-link",
})

-- الإعدادات (عربي بدل تبويب OasisUI الإنجليزي)
local settingsTab = Window:Tab({ Title = "الإعدادات", Icon = "settings" })
local appearance = settingsTab:Section({ Title = "المظهر", Side = "Left" })
appearance:Dropdown({
    Title = "سمة الألوان",
    Values = {
        { Title = "منتصف الليل", Value = "Midnight" },
        { Title = "ياقوت أزرق", Value = "Sapphire" },
        { Title = "سبج", Value = "Obsidian" },
        { Title = "محيط", Value = "Ocean" },
        { Title = "زمرد", Value = "Emerald" },
        { Title = "كهرمان", Value = "Amber" },
        { Title = "قرمزي", Value = "Crimson" },
        { Title = "وردي", Value = "Rose" },
        { Title = "ورقي", Value = "Paper" },
    },
    Default = "Midnight",
    Callback = function(name)
        OasisUI:SetTheme(name)
        notify("المظهر", "تم تطبيق السمة", "Success")
    end,
})

appearance:Slider({
    Title = "حجم الواجهة",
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

local system = settingsTab:Section({ Title = "النظام", Side = "Right" })
system:Paragraph({
    Title = "مفتاح المنيو",
    Content = "استخدم زر Insert لإظهار المنيو أو إخفائه.",
    Icon = "keyboard",
})

system:Button({
    Title = "إخفاء المنيو",
    Icon = "eye-off",
    Style = "Secondary",
    Callback = function()
        Window:Toggle()
    end,
})

system:Button({
    Title = "إغلاق السكربت",
    Icon = "power",
    Style = "Danger",
    Callback = function()
        OasisUI:Unload()
    end,
})

return OasisUI