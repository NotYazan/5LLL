-- Blox Fruits fly mover (settings from SH3DOW oasis MoveTo). No scan/counter logic.
return function()
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local LocalPlayer = Players.LocalPlayer

    local FlySpeed = 180
    local FLY_ACCEL = 200
    local FLY_MIN_CAP = 110
    local SNAP_STUDS = 12
    local STREAM_AHEAD_SEC = 1.5
    local STREAM_AHEAD_STUDS = 400
    local ARRIVE_STUDS = 14
    local PROGRESS_STUDS = 4
    local STALL_SEC = 8
    local CANCEL_GRACE = 1

    local CanReadPaused = pcall(function()
        return LocalPlayer.GameplayPaused
    end)

    local function gameplayPaused()
        return CanReadPaused and LocalPlayer.GameplayPaused == true
    end

    local StreamAhead = workspace.StreamingEnabled == true

    local function streamAround(position)
        if not StreamAhead then
            return
        end
        local ok, err = pcall(LocalPlayer.RequestStreamAroundAsync, LocalPlayer, position, 1)
        if not ok and StreamAhead then
            StreamAhead = false
            warn("[SH3DOW] fly: stream ahead off: " .. tostring(err))
        end
    end

    local function clipCharacter(character, wasSolid)
        for _, piece in ipairs(character:GetDescendants()) do
            if piece:IsA("BasePart") then
                if wasSolid[piece] == nil then
                    wasSolid[piece] = piece.CanCollide
                end
                piece.CanCollide = false
            end
        end
    end

    local function buried(root, character)
        local params = OverlapParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = { character }
        local hits = workspace:GetPartBoundsInBox(root.CFrame, Vector3.new(3, 5, 3), params)
        for _, hit in ipairs(hits) do
            if hit:IsA("BasePart") and hit.CanCollide and not hit:IsDescendantOf(character) then
                return true
            end
        end
        return false
    end

    local function stepOut(root, character, humanoid)
        if not root or not root.Parent or not character then
            return
        end
        for _ = 1, 30 do
            if not buried(root, character) then
                break
            end
            root.CFrame = root.CFrame + Vector3.new(0, 4, 0)
        end
        local rayParams = RaycastParams.new()
        rayParams.FilterType = Enum.RaycastFilterType.Exclude
        rayParams.FilterDescendantsInstances = { character }
        local down = workspace:Raycast(root.Position, Vector3.new(0, -12, 0), rayParams)
        if not down or down.Distance > 8 then
            return
        end
        local hip = humanoid and humanoid.HipHeight or 2
        local stand = down.Position + Vector3.new(0, hip + root.Size.Y / 2 + 2, 0)
        local before = root.CFrame
        root.CFrame = CFrame.new(stand) * (before - before.Position)
        if buried(root, character) then
            root.CFrame = before
        end
    end

    local function goalPosition(value)
        local kind = typeof(value)
        if kind == "Vector3" then
            return value
        elseif kind == "CFrame" then
            return value.Position
        elseif kind == "Instance" and value.Parent then
            if value:IsA("BasePart") then
                return value.Position
            elseif value:IsA("Model") then
                local ok, pivot = pcall(value.GetPivot, value)
                if ok then
                    return pivot.Position
                end
            end
        end
        return nil
    end

    -- Returns arrived, release, reason
    local function moveTo(target, keepGoing, options)
        options = type(options) == "table" and options or {}
        local label = options.Label
        local arrive = options.Arrive or ARRIVE_STUDS
        local resolve = type(target) == "function" and target or function()
            return target
        end
        if type(keepGoing) ~= "function" then
            keepGoing = function()
                return true
            end
        end

        local character = LocalPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if not root or not humanoid or humanoid.Health <= 0 then
            return false, nil, "no_character"
        end
        local spot = goalPosition(resolve())
        if not spot then
            return false, nil, "no_target"
        end

        local lift = Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
        local goal = spot + lift
        local startPos = root.Position
        local startDist = (goal - startPos).Magnitude
        local speedCap = tonumber(options.Speed)
        if not speedCap or speedCap < 20 then
            speedCap = FlySpeed
        end
        local timeout = options.Timeout or math.max(20, startDist / speedCap * 3 + 15)

        local wasSolid = {}
        clipCharacter(character, wasSolid)
        local hold = Instance.new("BodyVelocity")
        hold.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
        hold.Velocity = Vector3.zero
        hold.Parent = root
        local wasAuto = humanoid.AutoRotate
        humanoid.AutoRotate = false

        local began = os.clock()
        local best, bestAt = math.huge, began
        local cancelAt
        local done, arrived, why = false, false, nil
        local pinned
        local cap, speedNow = speedCap, 0
        local lastRemaining
        local snapAt, snaps = 0, 0
        local pausedFor, streamAt = 0, 0

        local noclip = RunService.Stepped:Connect(function()
            local current = LocalPlayer.Character
            if current then
                clipCharacter(current, wasSolid)
            end
        end)

        local function finish(result, reason)
            if not done then
                done, arrived, why = true, result, reason
            end
        end

        local mover = RunService.Heartbeat:Connect(function(delta)
            if done then
                return
            end
            if not root.Parent or humanoid.Health <= 0 or LocalPlayer.Character ~= character then
                finish(false, "character_lost")
                return
            end
            local now = os.clock()
            if keepGoing() then
                cancelAt = nil
            else
                cancelAt = cancelAt or now
                if now - cancelAt >= CANCEL_GRACE then
                    finish(false, "cancelled")
                    return
                end
            end
            if gameplayPaused() then
                pausedFor += delta
                bestAt += delta
                speedNow = 0
                lastRemaining = nil
                hold.Velocity = Vector3.zero
                root.AssemblyLinearVelocity = Vector3.zero
                return
            end
            if now - began - pausedFor > timeout then
                finish(false, "timeout")
                return
            end
            local fresh = goalPosition(resolve())
            if not fresh then
                finish(false, "target_lost")
                return
            end
            goal = fresh + lift
            local offset = goal - root.Position
            local remaining = offset.Magnitude
            if remaining <= arrive then
                pinned = CFrame.new(goal) * root.CFrame.Rotation
                root.CFrame = pinned
                root.AssemblyLinearVelocity = Vector3.zero
                finish(true, "arrived")
                return
            end
            if lastRemaining and remaining > lastRemaining + SNAP_STUDS then
                snaps += 1
                snapAt = now
                cap = math.max(math.min(FLY_MIN_CAP, speedCap), cap * 0.8)
                speedNow = math.min(speedNow, cap)
            elseif cap < speedCap and now - snapAt > 4 then
                cap = math.min(speedCap, cap + 15 * delta)
            end
            lastRemaining = remaining
            if remaining < best - PROGRESS_STUDS then
                best, bestAt = remaining, now
            elseif now - bestAt > STALL_SEC then
                bestAt = now
                speedNow = 0
                lastRemaining = nil
                root.CFrame = CFrame.new(root.Position + Vector3.new(0, 8, 0) + offset.Unit * math.min(12, remaining))
                root.AssemblyLinearVelocity = Vector3.zero
                return
            end
            if StreamAhead and remaining > 150 and now - streamAt > STREAM_AHEAD_SEC then
                streamAt = now
                task.spawn(streamAround, root.Position + offset.Unit * math.min(remaining, STREAM_AHEAD_STUDS))
            end

            local want = math.min(cap, math.max(60, remaining * 3))
            if want > speedNow then
                speedNow = math.min(want, speedNow + FLY_ACCEL * delta)
            else
                speedNow = want
            end
            local speed = math.max(speedNow, 20)
            local step = math.min(speed * delta, remaining)
            local move = offset.Unit * step
            hold.Velocity = offset.Unit * speed
            local position = root.Position + move
            local flat = Vector3.new(offset.X, 0, offset.Z)
            if flat.Magnitude > 0.5 then
                root.CFrame = CFrame.lookAt(position, position + flat.Unit)
            else
                root.CFrame = CFrame.new(position) * root.CFrame.Rotation
            end
            root.AssemblyLinearVelocity = move / math.max(delta, 1 / 240)
            root.AssemblyAngularVelocity = Vector3.zero
        end)

        while not done do
            task.wait()
        end
        mover:Disconnect()

        local pin
        if arrived then
            pin = RunService.Heartbeat:Connect(function()
                if root.Parent and pinned then
                    root.CFrame = pinned
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.AssemblyAngularVelocity = Vector3.zero
                end
            end)
        end

        local wasAnchored = root.Anchored
        if arrived then
            root.Anchored = true
        end

        local released = false
        local function release()
            if released then
                return
            end
            released = true
            if root.Parent then
                root.Anchored = wasAnchored
            end
            if pin then
                pin:Disconnect()
            end
            noclip:Disconnect()
            if hold.Parent then
                hold:Destroy()
            end
            if humanoid.Parent then
                humanoid.AutoRotate = wasAuto
            end
            for piece, was in pairs(wasSolid) do
                if piece.Parent then
                    piece.CanCollide = was
                end
            end
            if root.Parent then
                root.AssemblyLinearVelocity = Vector3.zero
                stepOut(root, character, humanoid)
            end
        end

        if label and not arrived then
            warn(string.format("[SH3DOW] fly %s: %s", label, tostring(why)))
        end

        if not arrived then
            release()
            return false, nil, why
        end
        return true, release, why
    end

    return {
        MoveTo = moveTo,
        FlySpeed = FlySpeed,
        ArriveStuds = ARRIVE_STUDS,
    }
end