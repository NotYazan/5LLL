# SH3DOW

- **Discord:** [discord.gg/005](https://discord.gg/005)
- **Website:** [sh3dow.store](https://sh3dow.store/)

## Load

Use **`refs/heads/main`** (not `refs/tags/live` — force-moving `live` left raw CDN serving old `Main.lua`).

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/NotYazan/5LLL/refs/heads/main/Main.lua?_=" .. os.time()))()
```

Same as `Load.lua`. `?_=` + `os.time()` reduces executor cache hits.

**Menu key:** `Insert` · Console: `[SH3DOW] Main.lua v…` · `Fruits command v…`

## Architecture

| File | Role |
|------|------|
| `Main.lua` | OasisUI shell only |
| `Commands/init.lua` | Loads commands from `Commands/defs.lua` |
| `Commands/<Name>/init.lua` | One isolated feature |

See `Commands/defs.lua` to enable command folders.