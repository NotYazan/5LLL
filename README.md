# SH3DOW

- **Discord:** [discord.gg/005](https://discord.gg/005)
- **Website:** [sh3dow.store](https://sh3dow.store/)

## Load (fixed — does not change)

Use this only. Tag `stable` on GitHub is pinned; we do not move it unless you ask for an update.

```lua
loadstring(game:HttpGet("https://cdn.jsdelivr.net/gh/NotYazan/5LLL@stable/Main.lua"))()
```

Same line is in `Load.lua`.

**Menu key:** `Insert`

## Commands (features)

Each feature lives in `Commands/FeatureName/init.lua`. Listed in `Commands/manifest.lua`. Commands never import each other; `Main.lua` loads each with `pcall`.

**Note:** Tag `@stable` is frozen until you request an update. New command layout is on `main` until `stable` is moved.

## Update policy

- `stable` = production loader (frozen).
- `main` = development; use `@main` only when testing.