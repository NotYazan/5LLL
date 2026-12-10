# SH3DOW

- **Discord:** [discord.gg/005](https://discord.gg/005)
- **Website:** [sh3dow.store](https://sh3dow.store/)

## Load

Executors often cache `HttpGet` **without** the `?query` — `Main` may be new while `Commands/Fruits` stays old. **Pin the git commit** in the path (update `RELEASE_SHA` in `Main.lua` each release).

```lua
local _sha = "884d8a5"
getgenv().SH3DOW_LOADER_SHA = _sha
loadstring(game:HttpGet("https://raw.githubusercontent.com/NotYazan/5LLL/" .. _sha .. "/Main.lua?_=" .. os.time()))()
```

After each push, replace `884d8a5` with the release commit (`EMBEDDED_RELEASE_SHA` / `Load.lua`). Same as `Load.lua`.

**Menu key:** `Insert` · Console: `[SH3DOW] Main.lua v…` · `Fruits command v…`

One load per session: use the full loader from `Load.lua` (~120+ chars). A short saved script + an old `queue_on_teleport` can run 5LLL twice (different `release …` lines). Roblox messages (`Invalid entry`, `Cloud instance`, `Infinite yield… PlayerGui Main`) are from the game, not 5LLL.

## Architecture

| File | Role |
|------|------|
| `Main.lua` | OasisUI shell only |
| `Commands/init.lua` | Loads commands from `Commands/defs.lua` |
| `Commands/<Name>/init.lua` | One isolated feature |

See `Commands/defs.lua` to enable command folders.