local _sha = "8b25e5a"
if type(getgenv) == "function" then
    getgenv().SH3DOW_LOADER_SHA = _sha
end
loadstring(game:HttpGet("https://raw.githubusercontent.com/NotYazan/5LLL/" .. _sha .. "/Main.lua?_=" .. os.time()))()