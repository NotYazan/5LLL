# SH3DOW

- **Discord:** [discord.gg/005](https://discord.gg/005)
- **Website:** [sh3dow.store](https://sh3dow.store/)

## Load (fixed — use tag `live`)

GitHub `refs/heads/main` can serve an old copy. The **`live`** tag tracks the latest release.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/NotYazan/5LLL/refs/tags/live/Main.lua?_=" .. os.time()))()
```

Same as `Load.lua`. `os.time()` avoids executor `HttpGet` cache. **Do not change the URL** (we move the `live` tag when we update).

**Menu key:** `Insert` · Console: `[SH3DOW] Main.lua v…` · `Fruits command v…`

## Architecture

| File | Role |
|------|------|
| `Main.lua` | OasisUI shell only |
| `Commands/init.lua` | Loads commands from `Commands/defs.lua` |
| `Commands/<Name>/init.lua` | One isolated feature |

See `Commands/defs.lua` to enable command folders.