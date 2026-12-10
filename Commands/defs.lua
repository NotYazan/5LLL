--[[
  تعريفات الأوامر — أسماء المجلدات فقط (بدون مسارات).
  المسارات تُبنى داخل Commands/init.lua من Root + Entry + اسم المجلد.

  إضافة ميزة (مثال فواكة):
    1) أنشئ مجلد Commands/Fruits/ وملف init.lua
    2) أضف Fruits تحت Folders و Active و Order
]]

return {
    Root = "Commands",
    Entry = "init.lua",

    -- أسماء المجلدات (للمرجع داخل الأوامر إذا احتجت)
    Folders = {
        Home = "Home",
        Fruits = "Fruits",
    },

    -- ما يُحمَّل (أسماء مجلدات فقط)
    Active = {
        "Home",
        "Fruits",
    },

    -- ترتيب التبويبات (أسماء مجلدات)
    Order = {
        "Home",
        "Fruits",
    },

    -- يفتح فوراً بدون defer (أخف على الدخول)
    Priority = {
        Home = true,
        Fruits = true,
    },
}