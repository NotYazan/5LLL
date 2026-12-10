# Commands

## التعريفات — `defs.lua` فقط

أسماء **مجلدات**، مو مسارات ملفات:

```lua
Folders = { Home = "Home", Fruits = "Fruits" },
Active = { "Home", "Fruits" },
Order = { "Home", "Fruits" },
```

المسار `Commands/Fruits/init.lua` يُبنى تلقائياً داخل `init.lua`.

## ميزة جديدة

1. `Commands/Fruits/init.lua` → `return function(ctx) ... end`
2. عدّل `defs.lua`: أضف `Fruits` في `Folders` و `Active` و `Order`
3. لا تلمس `Main.lua`

## عزل

لا `require` / `load` بين مجلدات الأوامر.

## Lua (Solara)

إذا دالة تستدعي دالة **تُعرَّف تحتها** بنفس `local function`، ممكن `attempt to call a nil value` من الـ UI.

- عرّف `local foo` فوق الملف داخل `return function(ctx)`.
- استخدم `foo = function() ... end` أو ضع المعرّف قبل أول استدعاء.