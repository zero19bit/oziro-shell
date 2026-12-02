var themes = ["glass", "material", "minimal", "cyber", "light"];
var fonts = ["system", "sans", "serif", "mono"];
var styles = ["rounded", "compact"];

function color(value, empty) {
    return typeof value === "string" && ((empty && value === "") || /^#[0-9a-f]{6}$/i.test(value));
}

function allowedKeys(value, keys) {
    return value !== null && typeof value === "object" && !Array.isArray(value)
        && Object.keys(value).every(function (key) { return keys.indexOf(key) >= 0; });
}

function parse(text) {
    if (typeof text !== "string" || text.length > 4096) return null;
    var config;
    try { config = JSON.parse(text); } catch (_) { return null; }
    if (!allowedKeys(config, ["version", "theme", "accent", "font", "style", "wallpaper"])
            || config.version !== 1 || themes.indexOf(config.theme) < 0 || !color(config.accent, true)
            || fonts.indexOf(config.font) < 0 || styles.indexOf(config.style) < 0) return null;
    var wallpaper = config.wallpaper;
    if (!allowedKeys(wallpaper, ["enabled", "mode", "preset", "color", "fit"])
            || typeof wallpaper.enabled !== "boolean" || ["builtin", "solid"].indexOf(wallpaper.mode) < 0
            || ["auto", "midnight", "graphite", "aurora", "porcelain"].indexOf(wallpaper.preset) < 0
            || ["cover", "contain"].indexOf(wallpaper.fit) < 0 || !color(wallpaper.color, false)) return null;
    return config;
}

function encode(theme, accent, font, style, wallpaper) {
    return JSON.stringify({
        version: 1, theme: theme, accent: accent, font: font, style: style,
        wallpaper: {enabled: wallpaper.enabled, mode: wallpaper.mode === "image" ? "solid" : wallpaper.mode,
                    preset: wallpaper.preset, color: wallpaper.color, fit: wallpaper.fit}
    }, null, 2);
}
