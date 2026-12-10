-- Only supported entry. Do not HttpGet Main.lua directly.
local REPO = "NotYazan/5LLL"
local PIN = "47bf7c7" -- must equal git commit for this tree; run tools/Set-Pin.ps1 after release commits

local env = _G
if type(getgenv) == "function" then
    env = getgenv()
end

local store = env.SH3DOW or {}
env.SH3DOW = store

local function rawUrl(commit, relativePath)
    return "https://raw.githubusercontent.com/"
        .. REPO
        .. "/"
        .. commit
        .. "/"
        .. relativePath
        .. "?_="
        .. tostring(os.time())
end

local function httpGet(url)
    local ok, body = pcall(game.HttpGet, game, url)
    if ok and type(body) == "string" and body ~= "" then
        return body
    end
    return nil
end

local function fetchModule(commit, relativePath, label)
    local url = rawUrl(commit, relativePath)
    local body = httpGet(url)
    if not body then
        return nil, "HttpGet failed: " .. url
    end
    local chunk, err = loadstring(body, label or ("@" .. relativePath))
    if type(chunk) ~= "function" then
        return nil, "compile " .. relativePath .. ": " .. tostring(err)
    end
    local okRun, result = pcall(chunk)
    if not okRun then
        return nil, "run " .. relativePath .. ": " .. tostring(result)
    end
    return result, nil
end

local release, relErr = fetchModule(PIN, "Release.lua", "@SH3DOW/Release.lua")
if type(release) ~= "table" or type(release.MainVersion) ~= "number" then
    return warn("[SH3DOW] Release.lua invalid: " .. tostring(relErr))
end

if type(release.Repo) == "string" and release.Repo ~= "" then
    REPO = release.Repo
end

local mainVer = release.MainVersion
local buildId = tostring(mainVer) .. ":" .. PIN

env.SH3DOW_LOADER_SHA = PIN
env.SH3DOW_BOOT_TOKEN = (env.SH3DOW_BOOT_TOKEN or 0) + 1
store.Release = release
store.LoaderCommit = PIN
store.SessionMainVersion = math.max(tonumber(store.SessionMainVersion) or 0, mainVer)

warn(
    "[SH3DOW] Load "
        .. PIN
        .. " | Main v"
        .. mainVer
        .. " | Fruits>="
        .. tostring(release.MinFruitsVersion or "?")
)

local function waitForBoot(maxSec)
    local deadline = os.clock() + maxSec
    while store._BootInProgress == true and os.clock() < deadline do
        task.wait(0.05)
    end
end

if store._BootInProgress == true then
    waitForBoot(10)
end

if
    type(store.ShutdownAll) == "function"
    and (store.CommandsBooted == true or type(store.Library) == "table")
then
    warn("[SH3DOW] Reloading (v" .. mainVer .. ") - closing previous session...")
    pcall(store.ShutdownAll)
    task.wait(0.15)
elseif store._BootInProgress == true and not store.CommandsBooted then
    store._BootInProgress = false
end

if type(store.BuildId) == "string" and store.BuildId ~= "" and store.BuildId ~= buildId then
    env.SH3DOW_FORCE_RELOAD = true
end

store._BootInProgress = true

local mainBody = httpGet(rawUrl(PIN, "Main.lua"))
if not mainBody then
    store._BootInProgress = false
    return warn("[SH3DOW] HttpGet failed: " .. rawUrl(PIN, "Main.lua"))
end

local chunk, err = loadstring(mainBody, "@SH3DOW/Main.lua")
if type(chunk) ~= "function" then
    store._BootInProgress = false
    return warn("[SH3DOW] compile Main: " .. tostring(err))
end

local okRun, runErr = pcall(chunk)
if not okRun then
    store._BootInProgress = false
    warn("[SH3DOW] Main runtime: " .. tostring(runErr))
end