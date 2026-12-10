# SH3DOW

- **Discord:** [discord.gg/005](https://discord.gg/005)
- **Website:** [sh3dow.store](https://sh3dow.store/)

## Load (fixed)

```lua
loadstring(game:HttpGet("https://cdn.jsdelivr.net/gh/NotYazan/5LLL@main/Main.lua"))()
```

Use `@main` (or a commit SHA). jsDelivr can keep an old `@stable` file after the tag moves.

**Menu key:** `Insert` · Console: `[SH3DOW] Main.lua v…`

## Architecture

| File | Role |
|------|------|
| `Main.lua` | OasisUI shell only |
| `Commands/init.lua` | Auto-loads every `Commands/<Name>/init.lua` |
| `Commands/<Name>/init.lua` | One isolated feature |

No feature imports another. Failed features warn in console only.

**Local:** folders auto-found. **CDN:** list names in `Commands/registry.lua`.

See `Commands/README.md`.