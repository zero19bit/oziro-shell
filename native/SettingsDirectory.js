var sections = [
    ["Overview", "نمای کلی", "start welcome home"],
    ["Appearance", "ظاهر", "color accent style dark light"],
    ["Themes", "پوسته‌ها", "studio palette accent import export"],
    ["Wallpapers", "پس‌زمینه‌ها", "desktop backdrop image picture"],
    ["Dock", "داک", "pin favorites magnification"],
    ["Panel", "نوار بالا", "top bar clock status"],
    ["Workspaces", "فضاهای کاری", "windows tiling layout"],
    ["Widgets", "ابزارک‌ها", "cards dashboard registry"],
    ["Notifications", "اعلان‌ها", "alert history do not disturb"],
    ["Network", "شبکه", "wi-fi ethernet internet connection"],
    ["Bluetooth", "بلوتوث", "device pairing headset"],
    ["Audio", "صدا", "microphone volume speaker sound"],
    ["Display", "نمایشگر", "monitor scale resolution brightness"],
    ["Keyboard", "صفحه‌کلید", "bindings shortcuts layout screenshot keyboard"],
    ["Mouse and Touchpad", "ماوس و تاچ‌پد", "pointer scroll tap touchpad"],
    ["Power", "توان و باتری", "energy profile charging battery sleep"],
    ["Applications", "برنامه‌ها", "launcher search packages file manager"],
    ["Privacy", "حریم خصوصی", "clipboard data history"],
    ["Security", "امنیت", "lock session permissions"],
    ["Accessibility", "دسترس‌پذیری", "language persian farsi english rtl motion فونت فارسی زبان"],
    ["Updates", "به‌روزرسانی‌ها", "version release rollback packages"],
    ["Developer Settings", "تنظیمات توسعه‌دهنده", "diagnostics hardware monitor ipc"],
    ["About Oziro", "دربارهٔ اوزیرو", "version festival tabriz about"],
];

function filter(query) {
    var tokens = query.trim().toLowerCase().split(/\s+/).filter(Boolean);
    return sections.filter(function (section) {
        var index = section.join(" ").toLowerCase().replace(/\u200c/g, "");
        return tokens.every(function (token) { return index.indexOf(token.replace(/\u200c/g, "")) >= 0; });
    });
}

function title(key, rtl) {
    var section = sections.find(function (entry) { return entry[0] === key; });
    return section ? section[rtl ? 1 : 0] : key;
}
