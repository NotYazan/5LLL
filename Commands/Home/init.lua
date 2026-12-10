-- Home command - links only. No imports from other Commands folders.
return function(ctx)
    local Window = ctx.Window
    local copy = ctx.copy
    local toast = ctx.toast

    local DISCORD = "https://discord.gg/005"
    local WEBSITE = "https://sh3dow.store/"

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
end