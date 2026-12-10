# SH3DOW

- **Discord:** [discord.gg/005](https://discord.gg/005)
- **Website:** [sh3dow.store](https://sh3dow.store/)

## Load (one link — always latest on `main`)

```lua
loadstring(game:HttpGet("https://cdn.jsdelivr.net/gh/NotYazan/5LLL@main/Main.lua"))()
```

Same line is in `Load.lua`. Do **not** use `@stable` (jsDelivr can keep an old copy). You do **not** need to change this URL when we update the repo.

**Menu key:** `Insert` · Console: `[SH3DOW] Main.lua v…`

## Architecture

| File | Role |
|------|------|
| `Main.lua` | OasisUI shell only |
| `Commands/init.lua` | Loads commands from `Commands/defs.lua` |
| `Commands/<Name>/init.lua` | One isolated feature |

No feature imports another. Failed features warn in console only.

See `Commands/defs.lua` to enable command folders.