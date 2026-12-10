-- Oasis-style fruit ESP card (no fruit images — empty icon slot).
return function()
    local HOST_NAME = "5LLL-fruit-esp"

    local FRUIT_CARD_W, FRUIT_CARD_H = 276, 110
    local FRUIT_POINTER_H = 11
    local FRUIT_CARD_BG = Color3.fromRGB(7, 15, 25)
    local FRUIT_CARD_INNER = Color3.fromRGB(13, 25, 39)
    local FRUIT_CARD_BLUE = Color3.fromRGB(0, 174, 255)
    local FRUIT_CARD_GLOW = Color3.fromRGB(0, 205, 255)
    local FRUIT_CARD_TEXT = Color3.fromRGB(245, 248, 255)
    local FRUIT_CARD_BADGE = Color3.fromRGB(40, 54, 72)
    local FRUIT_CARD_BADGE_TEXT = Color3.fromRGB(230, 238, 248)
    local FRUIT_CARD_VALUE = Color3.fromRGB(0, 190, 255)
    local FRUIT_CHIP_W, FRUIT_CHIP_H = 164, 42
    local FRUIT_CHIP_POINTER_H = 7
    local FRUIT_CARD_SIZE_OFFSET = Vector2.new(0, (FRUIT_CARD_H / 2 + FRUIT_POINTER_H) / FRUIT_CARD_H)
    local FRUIT_CHIP_SIZE_OFFSET = Vector2.new(0, (FRUIT_CHIP_H / 2 + FRUIT_CHIP_POINTER_H) / FRUIT_CHIP_H)
    local FRUIT_FAR_IN, FRUIT_FAR_OUT = 210, 190

    local RARITY_MAP = {
        Rocket = "Common", Spin = "Common", Blade = "Common", Chop = "Common", Spring = "Common", Bomb = "Common",
        Smoke = "Common", Spike = "Common", Barrier = "Common",
        Flame = "Uncommon", Ice = "Uncommon", Sand = "Uncommon", Dark = "Uncommon", Eagle = "Uncommon",
        Falcon = "Uncommon", Diamond = "Uncommon",
        Light = "Rare", Rubber = "Rare", Ghost = "Rare", Magma = "Rare",
        Quake = "Legendary", Buddha = "Legendary", Love = "Legendary", Creation = "Legendary", Spider = "Legendary",
        Sound = "Legendary", Phoenix = "Legendary", Portal = "Legendary", Lightning = "Legendary", Rumble = "Legendary",
        Pain = "Legendary", Blizzard = "Legendary",
        Gravity = "Mythical", Mammoth = "Mythical", ["T-Rex"] = "Mythical", Dough = "Mythical", Shadow = "Mythical",
        Venom = "Mythical", Gas = "Mythical", Spirit = "Mythical", Tiger = "Mythical", Yeti = "Mythical",
        Magnet = "Mythical", Kitsune = "Mythical", Control = "Mythical", Dragon = "Mythical",
    }

    local RARITY_CHIP = {
        Common = "Common",
        Uncommon = "Uncommon",
        Rare = "Rare",
        Legendary = "Legend",
        Mythical = "Mythic",
        Unknown = "Unknown",
    }

    local function setText(label, text)
        if label and type(text) == "string" and label.Text ~= text then
            label.Text = text
        end
    end

    local function fruitTitle(name)
        if type(name) ~= "string" or name == "" or name == "Fruit" then
            return nil
        end
        local base = name:match("^([%w%-]+)") or name
        base = base:gsub("-Fruit$", ""):gsub(" Fruit$", "")
        if RARITY_MAP[base] then
            return base
        end
        for title in pairs(RARITY_MAP) do
            if string.find(name, title, 1, true) then
                return title
            end
        end
        return nil
    end

    local function displayName(object)
        if typeof(object) ~= "Instance" then
            return "Unknown Fruit"
        end
        local title = fruitTitle(object.Name)
        if title then
            return title .. " Fruit"
        end
        if object.Name == "Fruit" then
            return "Unknown Fruit"
        end
        if string.find(string.lower(object.Name), "fruit", 1, true) then
            return object.Name
        end
        return object.Name
    end

    local function rarityLabel(title)
        if not title then
            return "?"
        end
        local tier = RARITY_MAP[title] or "Unknown"
        return RARITY_CHIP[tier] or tier
    end

    local function formatDistance(studs)
        if type(studs) ~= "number" or studs < 0 then
            return "-"
        end
        return string.format("%d M", math.floor(studs + 0.5))
    end

    local function ensureHost(playerGui)
        if not playerGui then
            return nil
        end
        local host = playerGui:FindFirstChild(HOST_NAME)
        if host then
            return host
        end
        host = Instance.new("ScreenGui")
        host.Name = HOST_NAME
        host.ResetOnSpawn = false
        host.DisplayOrder = 999
        host.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        host.Parent = playerGui
        return host
    end

    local function createFruitBox(parent, data, runId)
        local gui = Instance.new("BillboardGui")
        gui.Name = "FruitESP"
        gui.Size = UDim2.fromOffset(FRUIT_CARD_W, FRUIT_CARD_H)
        gui.SizeOffset = FRUIT_CARD_SIZE_OFFSET
        gui.StudsOffsetWorldSpace = Vector3.new(0, 1.5, 0)
        gui.AlwaysOnTop = true
        gui.LightInfluence = 0
        gui.MaxDistance = math.huge
        gui.ClipsDescendants = false
        gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        gui.Adornee = data.Adornee
        if runId ~= nil then
            gui:SetAttribute("5LLLRun", runId)
        end
        gui.Parent = parent

        local root = Instance.new("Frame")
        root.Name = "CardRoot"
        root.AnchorPoint = Vector2.new(0.5, 0.5)
        root.Position = UDim2.fromScale(0.5, 0.5)
        root.Size = UDim2.fromOffset(FRUIT_CARD_W, FRUIT_CARD_H)
        root.BackgroundTransparency = 1
        root.BorderSizePixel = 0
        root.Parent = gui
        local scale = Instance.new("UIScale")
        scale.Scale = 1
        scale.Parent = root

        local glow = Instance.new("Frame")
        glow.Name = "Glow"
        glow.AnchorPoint = Vector2.new(0.5, 0.5)
        glow.Position = UDim2.fromScale(0.5, 0.5)
        glow.Size = UDim2.new(1, 8, 1, 8)
        glow.BackgroundColor3 = FRUIT_CARD_GLOW
        glow.BackgroundTransparency = 0.88
        glow.BorderSizePixel = 0
        glow.ZIndex = 1
        glow.Parent = root
        local glowCorner = Instance.new("UICorner")
        glowCorner.CornerRadius = UDim.new(0, 18)
        glowCorner.Parent = glow

        local box = Instance.new("Frame")
        box.Name = "FruitCard"
        box.Size = UDim2.fromScale(1, 1)
        box.BackgroundColor3 = FRUIT_CARD_BG
        box.BackgroundTransparency = 0.06
        box.BorderSizePixel = 0
        box.ZIndex = 2
        box.Parent = root
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 14)
        corner.Parent = box
        local stroke = Instance.new("UIStroke")
        stroke.Color = FRUIT_CARD_BLUE
        stroke.Thickness = 2
        stroke.Transparency = 0.05
        stroke.Parent = box

        local iconHolder = Instance.new("Frame")
        iconHolder.Name = "FruitIcon"
        iconHolder.Size = UDim2.fromOffset(82, 82)
        iconHolder.Position = UDim2.fromOffset(12, 14)
        iconHolder.BackgroundColor3 = FRUIT_CARD_INNER
        iconHolder.BackgroundTransparency = 0.08
        iconHolder.BorderSizePixel = 0
        iconHolder.ZIndex = 2
        iconHolder.Parent = box
        local iconCorner = Instance.new("UICorner")
        iconCorner.CornerRadius = UDim.new(0, 13)
        iconCorner.Parent = iconHolder
        local iconStroke = Instance.new("UIStroke")
        iconStroke.Color = FRUIT_CARD_BLUE
        iconStroke.Thickness = 1.5
        iconStroke.Parent = iconHolder

        local image = Instance.new("ImageLabel")
        image.Name = "FruitImage"
        image.Size = UDim2.new(1, -12, 1, -12)
        image.Position = UDim2.fromOffset(6, 6)
        image.BackgroundTransparency = 1
        image.Image = ""
        image.ScaleType = Enum.ScaleType.Fit
        image.ZIndex = 3
        image.Parent = iconHolder

        local name = Instance.new("TextLabel")
        name.Name = "FruitName"
        name.Size = UDim2.fromOffset(155, 25)
        name.Position = UDim2.fromOffset(108, 18)
        name.BackgroundTransparency = 1
        name.Text = data.Name or "Unknown Fruit"
        name.TextColor3 = FRUIT_CARD_TEXT
        name.TextSize = 17
        name.Font = Enum.Font.GothamBold
        name.TextXAlignment = Enum.TextXAlignment.Left
        name.TextYAlignment = Enum.TextYAlignment.Center
        name.TextTruncate = Enum.TextTruncate.AtEnd
        name.ZIndex = 2
        name.Parent = box

        local badge = Instance.new("Frame")
        badge.Name = "RarityBadge"
        badge.Size = UDim2.fromOffset(110, 23)
        badge.Position = UDim2.fromOffset(108, 49)
        badge.BackgroundColor3 = FRUIT_CARD_BADGE
        badge.BorderSizePixel = 0
        badge.ZIndex = 2
        badge.Parent = box
        local badgeCorner = Instance.new("UICorner")
        badgeCorner.CornerRadius = UDim.new(0, 12)
        badgeCorner.Parent = badge
        local badgeRow = Instance.new("UIListLayout")
        badgeRow.FillDirection = Enum.FillDirection.Horizontal
        badgeRow.HorizontalAlignment = Enum.HorizontalAlignment.Center
        badgeRow.VerticalAlignment = Enum.VerticalAlignment.Center
        badgeRow.SortOrder = Enum.SortOrder.LayoutOrder
        badgeRow.Padding = UDim.new(0, 6)
        badgeRow.Parent = badge

        local diamondSlot = Instance.new("Frame")
        diamondSlot.Name = "DiamondSlot"
        diamondSlot.Size = UDim2.fromOffset(10, 10)
        diamondSlot.BackgroundTransparency = 1
        diamondSlot.LayoutOrder = 1
        diamondSlot.ZIndex = 2
        diamondSlot.Parent = badge
        local diamond = Instance.new("Frame")
        diamond.AnchorPoint = Vector2.new(0.5, 0.5)
        diamond.Position = UDim2.fromScale(0.5, 0.5)
        diamond.Size = UDim2.fromOffset(7, 7)
        diamond.Rotation = 45
        diamond.BackgroundColor3 = FRUIT_CARD_BADGE_TEXT
        diamond.BorderSizePixel = 0
        diamond.ZIndex = 3
        diamond.Parent = diamondSlot

        local rarity = Instance.new("TextLabel")
        rarity.Name = "RarityText"
        rarity.AutomaticSize = Enum.AutomaticSize.X
        rarity.Size = UDim2.fromOffset(0, 23)
        rarity.BackgroundTransparency = 1
        rarity.Text = data.Rarity or "?"
        rarity.TextColor3 = FRUIT_CARD_BADGE_TEXT
        rarity.TextSize = 12
        rarity.Font = Enum.Font.GothamSemibold
        rarity.LayoutOrder = 2
        rarity.ZIndex = 3
        rarity.Parent = badge

        local valueRow = Instance.new("Frame")
        valueRow.Name = "ValueRow"
        valueRow.Size = UDim2.fromOffset(150, 22)
        valueRow.Position = UDim2.fromOffset(108, 77)
        valueRow.BackgroundTransparency = 1
        valueRow.ZIndex = 2
        valueRow.Parent = box
        local valueLayout = Instance.new("UIListLayout")
        valueLayout.FillDirection = Enum.FillDirection.Horizontal
        valueLayout.VerticalAlignment = Enum.VerticalAlignment.Center
        valueLayout.SortOrder = Enum.SortOrder.LayoutOrder
        valueLayout.Padding = UDim.new(0, 6)
        valueLayout.Parent = valueRow

        local pin = Instance.new("Frame")
        pin.Size = UDim2.fromOffset(12, 16)
        pin.BackgroundTransparency = 1
        pin.LayoutOrder = 1
        pin.Parent = valueRow
        local pinTip = Instance.new("Frame")
        pinTip.AnchorPoint = Vector2.new(0.5, 0.5)
        pinTip.Position = UDim2.fromOffset(6, 9)
        pinTip.Size = UDim2.fromOffset(7, 7)
        pinTip.Rotation = 45
        pinTip.BackgroundColor3 = FRUIT_CARD_VALUE
        pinTip.BorderSizePixel = 0
        pinTip.ZIndex = 3
        pinTip.Parent = pin
        local pinHead = Instance.new("Frame")
        pinHead.Position = UDim2.fromOffset(1, 0)
        pinHead.Size = UDim2.fromOffset(10, 10)
        pinHead.BackgroundColor3 = FRUIT_CARD_VALUE
        pinHead.BorderSizePixel = 0
        pinHead.ZIndex = 4
        pinHead.Parent = pin
        local pinRound = Instance.new("UICorner")
        pinRound.CornerRadius = UDim.new(1, 0)
        pinRound.Parent = pinHead

        local value = Instance.new("TextLabel")
        value.Name = "ValueText"
        value.AutomaticSize = Enum.AutomaticSize.X
        value.Size = UDim2.fromOffset(0, 22)
        value.BackgroundTransparency = 1
        value.Text = tostring(data.Value or "-")
        value.TextColor3 = FRUIT_CARD_VALUE
        value.TextSize = 16
        value.Font = Enum.Font.GothamBold
        value.LayoutOrder = 2
        value.ZIndex = 2
        value.Parent = valueRow

        local pointer = Instance.new("CanvasGroup")
        pointer.Name = "Pointer"
        pointer.AnchorPoint = Vector2.new(0.5, 0)
        pointer.Position = UDim2.new(0.5, 0, 1, -1)
        pointer.Size = UDim2.fromOffset(24, FRUIT_POINTER_H + 1)
        pointer.BackgroundTransparency = 1
        pointer.ZIndex = 3
        pointer.Parent = root
        local wedge = Instance.new("Frame")
        wedge.AnchorPoint = Vector2.new(0.5, 0.5)
        wedge.Size = UDim2.fromOffset(15, 15)
        wedge.Rotation = 45
        wedge.BackgroundColor3 = FRUIT_CARD_BG
        wedge.BorderSizePixel = 0
        wedge.Parent = pointer
        local wedgeStroke = Instance.new("UIStroke")
        wedgeStroke.Color = FRUIT_CARD_BLUE
        wedgeStroke.Thickness = 2
        wedgeStroke.Transparency = 0.05
        wedgeStroke.Parent = wedge

        local chip = Instance.new("Frame")
        chip.Name = "FruitChip"
        chip.AnchorPoint = Vector2.new(0.5, 0.5)
        chip.Position = UDim2.fromScale(0.5, 0.5)
        chip.Size = UDim2.fromOffset(FRUIT_CHIP_W, FRUIT_CHIP_H)
        chip.BackgroundTransparency = 1
        chip.Visible = false
        chip.Parent = gui

        local chipBox = Instance.new("Frame")
        chipBox.Name = "ChipCard"
        chipBox.Size = UDim2.fromScale(1, 1)
        chipBox.BackgroundColor3 = FRUIT_CARD_BG
        chipBox.BackgroundTransparency = 0.06
        chipBox.ZIndex = 2
        chipBox.Parent = chip
        local chipCorner = Instance.new("UICorner")
        chipCorner.CornerRadius = UDim.new(0, 11)
        chipCorner.Parent = chipBox
        local chipStroke = Instance.new("UIStroke")
        chipStroke.Color = FRUIT_CARD_BLUE
        chipStroke.Thickness = 1.5
        chipStroke.Parent = chipBox

        local chipIcon = Instance.new("Frame")
        chipIcon.Name = "ChipIcon"
        chipIcon.Position = UDim2.fromOffset(5, 5)
        chipIcon.Size = UDim2.fromOffset(32, 32)
        chipIcon.BackgroundColor3 = FRUIT_CARD_INNER
        chipIcon.BackgroundTransparency = 0.08
        chipIcon.ZIndex = 2
        chipIcon.Parent = chipBox
        local chipIconCorner = Instance.new("UICorner")
        chipIconCorner.CornerRadius = UDim.new(0, 8)
        chipIconCorner.Parent = chipIcon

        local chipImage = Instance.new("ImageLabel")
        chipImage.Name = "ChipImage"
        chipImage.Position = UDim2.fromOffset(3, 3)
        chipImage.Size = UDim2.new(1, -6, 1, -6)
        chipImage.BackgroundTransparency = 1
        chipImage.Image = ""
        chipImage.ScaleType = Enum.ScaleType.Fit
        chipImage.ZIndex = 3
        chipImage.Parent = chipIcon

        local chipName = Instance.new("TextLabel")
        chipName.Name = "ChipName"
        chipName.Position = UDim2.fromOffset(44, 5)
        chipName.Size = UDim2.fromOffset(FRUIT_CHIP_W - 52, 17)
        chipName.BackgroundTransparency = 1
        chipName.Text = data.Name or "Unknown Fruit"
        chipName.TextColor3 = FRUIT_CARD_TEXT
        chipName.TextSize = 13
        chipName.Font = Enum.Font.GothamBold
        chipName.TextTruncate = Enum.TextTruncate.AtEnd
        chipName.ZIndex = 2
        chipName.Parent = chipBox

        local chipRow = Instance.new("Frame")
        chipRow.Name = "ChipRow"
        chipRow.Position = UDim2.fromOffset(44, 22)
        chipRow.Size = UDim2.fromOffset(FRUIT_CHIP_W - 52, 15)
        chipRow.BackgroundTransparency = 1
        chipRow.ZIndex = 2
        chipRow.Parent = chipBox
        local chipLayout = Instance.new("UIListLayout")
        chipLayout.FillDirection = Enum.FillDirection.Horizontal
        chipLayout.VerticalAlignment = Enum.VerticalAlignment.Center
        chipLayout.SortOrder = Enum.SortOrder.LayoutOrder
        chipLayout.Padding = UDim.new(0, 5)
        chipLayout.Parent = chipRow

        local chipValue = Instance.new("TextLabel")
        chipValue.Name = "ChipValue"
        chipValue.AutomaticSize = Enum.AutomaticSize.X
        chipValue.Size = UDim2.fromOffset(0, 15)
        chipValue.BackgroundTransparency = 1
        chipValue.Text = tostring(data.Value or "-")
        chipValue.TextColor3 = FRUIT_CARD_VALUE
        chipValue.TextSize = 12
        chipValue.Font = Enum.Font.GothamBold
        chipValue.LayoutOrder = 1
        chipValue.ZIndex = 2
        chipValue.Parent = chipRow

        local chipDot = Instance.new("Frame")
        chipDot.Size = UDim2.fromOffset(5, 5)
        chipDot.Rotation = 45
        chipDot.BackgroundColor3 = FRUIT_CARD_BADGE_TEXT
        chipDot.BackgroundTransparency = 0.3
        chipDot.LayoutOrder = 2
        chipDot.ZIndex = 2
        chipDot.Parent = chipRow

        local chipRarity = Instance.new("TextLabel")
        chipRarity.Name = "ChipRarity"
        chipRarity.AutomaticSize = Enum.AutomaticSize.X
        chipRarity.Size = UDim2.fromOffset(0, 15)
        chipRarity.BackgroundTransparency = 1
        chipRarity.Text = data.Rarity or "?"
        chipRarity.TextColor3 = FRUIT_CARD_BADGE_TEXT
        chipRarity.TextTransparency = 0.15
        chipRarity.TextSize = 11
        chipRarity.Font = Enum.Font.GothamSemibold
        chipRarity.LayoutOrder = 3
        chipRarity.ZIndex = 2
        chipRarity.Parent = chipRow

        local chipPointer = Instance.new("CanvasGroup")
        chipPointer.AnchorPoint = Vector2.new(0.5, 0)
        chipPointer.Position = UDim2.new(0.5, 0, 1, -1)
        chipPointer.Size = UDim2.fromOffset(16, FRUIT_CHIP_POINTER_H + 1)
        chipPointer.BackgroundTransparency = 1
        chipPointer.ZIndex = 3
        chipPointer.Parent = chip
        local chipWedge = Instance.new("Frame")
        chipWedge.AnchorPoint = Vector2.new(0.5, 0.5)
        chipWedge.Size = UDim2.fromOffset(10, 10)
        chipWedge.Rotation = 45
        chipWedge.BackgroundColor3 = FRUIT_CARD_BG
        chipWedge.BorderSizePixel = 0
        chipWedge.Parent = chipPointer
        local chipWedgeStroke = Instance.new("UIStroke")
        chipWedgeStroke.Color = FRUIT_CARD_BLUE
        chipWedgeStroke.Thickness = 1.5
        chipWedgeStroke.Parent = chipWedge

        local marker = {
            Board = gui,
            Box = box,
            NameLabel = name,
            Meta = rarity,
            Label = value,
            Scale = scale,
            CardRoot = root,
            Chip = chip,
            ChipName = chipName,
            ChipMeta = chipRarity,
            ChipLabel = chipValue,
        }
        return marker
    end

    local function setCardScale(marker, studs)
        if not marker or not marker.Board or type(studs) ~= "number" then
            return
        end
        local far = false
        if marker.Chip then
            far = studs >= (marker.Far and FRUIT_FAR_OUT or FRUIT_FAR_IN)
        end
        if far then
            if marker.Far ~= true then
                marker.Far = true
                marker.ScaleNow = nil
                if marker.CardRoot then
                    marker.CardRoot.Visible = false
                end
                marker.Chip.Visible = true
                marker.Board.SizeOffset = FRUIT_CHIP_SIZE_OFFSET
                marker.Board.Size = UDim2.fromOffset(FRUIT_CHIP_W, FRUIT_CHIP_H)
            end
            return
        end
        if marker.Far ~= false then
            marker.Far = false
            marker.ScaleNow = nil
            if marker.CardRoot then
                marker.CardRoot.Visible = true
            end
            if marker.Chip then
                marker.Chip.Visible = false
            end
            marker.Board.SizeOffset = FRUIT_CARD_SIZE_OFFSET
        end
        if not marker.Scale then
            return
        end
        local size = math.clamp(1 - (studs - 25) / 500, 0.65, 1)
        size = math.floor(size * 20 + 0.5) / 20
        if marker.ScaleNow == size then
            return
        end
        marker.ScaleNow = size
        marker.Scale.Scale = size
        marker.Board.Size =
            UDim2.fromOffset(math.floor(FRUIT_CARD_W * size + 0.5), math.floor(FRUIT_CARD_H * size + 0.5))
    end

    local function updateTexts(marker, data)
        if not marker or not marker.Board then
            return
        end
        setText(marker.NameLabel, data.Name)
        setText(marker.Meta, data.Rarity)
        setText(marker.Label, data.Value)
        setText(marker.ChipName, data.Name)
        setText(marker.ChipMeta, data.Rarity)
        setText(marker.ChipLabel, data.Value)
    end

    local function attachHighlight(marker, fruitObject, host, runId)
        if not marker or typeof(fruitObject) ~= "Instance" or not host then
            return
        end
        local highlight = marker.Highlight
        if not highlight or not highlight.Parent then
            highlight = Instance.new("Highlight")
            highlight.Name = "5LLL-fruit-outline"
            highlight.OutlineColor = Color3.fromRGB(0, 185, 255)
            highlight.OutlineTransparency = 0
            highlight.FillTransparency = 1
            highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            if runId ~= nil then
                highlight:SetAttribute("5LLLRun", runId)
            end
            highlight.Parent = host
            marker.Highlight = highlight
        end
        highlight.Adornee = fruitObject
    end

    local function bindAdornee(marker, part)
        if not marker or not marker.Board or not part or not part.Parent then
            return
        end
        if marker.Board.Adornee ~= part then
            marker.Board.Adornee = part
        end
        marker.Part = part
    end

    local function destroyMarker(marker)
        if not marker then
            return
        end
        if marker.Highlight then
            pcall(marker.Highlight.Destroy, marker.Highlight)
        end
        if marker.Board then
            pcall(marker.Board.Destroy, marker.Board)
        end
    end

    return {
        HOST_NAME = HOST_NAME,
        ensureHost = ensureHost,
        createFruitBox = createFruitBox,
        setCardScale = setCardScale,
        updateTexts = updateTexts,
        attachHighlight = attachHighlight,
        bindAdornee = bindAdornee,
        destroyMarker = destroyMarker,
        displayName = displayName,
        fruitTitle = fruitTitle,
        rarityLabel = rarityLabel,
        formatDistance = formatDistance,
    }
end