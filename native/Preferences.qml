import QtQuick
import Quickshell
import Quickshell.Io
import "WidgetRegistry.js" as Registry
import "WallpaperPolicy.js" as WallpaperPolicy
import "AppearanceProfile.js" as Appearance

Scope {
    id: prefs
    property string theme: "glass"
    property string layoutMode: "top"
    property bool reduceEffects: false
    property bool autoEco: true
    property string energyMode: "adaptive"
    property bool suspendDockOnBattery: false
    property bool dockEnabled: false
    property bool dockMagnification: true
    property string dockEdge: "auto"
    property var pinnedApps: []
    property var wallpaper: WallpaperPolicy.normalize(null)
    function setWallpaper(config) { wallpaper = WallpaperPolicy.normalize(config); save(); }
    function applyThemePack(id,config) {
        resettingAppearance = true;
        theme = id;
        customAccent = "";
        wallpaper = WallpaperPolicy.normalize(config);
        resettingAppearance = false;
        save();
    }
    property var widgetExtensions: []
    property var enabledWidgets: ["clock","battery","audio","memory"]
    property bool updatingWidgets: false
    function setWidgetConfig(extensions, enabled) {
        updatingWidgets = true;
        widgetExtensions = Registry.normalizeExtensions(extensions);
        enabledWidgets = Registry.normalizeEnabled(enabled, widgetExtensions);
        updatingWidgets = false;
        save();
    }
    property string customAccent: ""
    property int panelHeight: 32
    property int dockIconSize: 46
    property bool clock24Hour: true
    property bool quietNotifications: false
    property string interfaceLanguage: "system"
    property string appearanceFont: "system"
    property string componentStyle: "rounded"
    property bool completedWelcome: false
    property bool freshInstall: false
    property bool resettingAppearance: false
    function resetAppearance() {
        resettingAppearance = true;
        theme = "glass";
        customAccent = "";
        panelHeight = 32;
        dockIconSize = 46;
        dockMagnification = true;
        dockEdge = "auto";
        layoutMode = "top";
        clock24Hour = true;
        appearanceFont = "system";
        componentStyle = "rounded";
        resettingAppearance = false;
        save();
    }
    function importAppearance(text) {
        const draft = Appearance.parse(text);
        if (!draft) return false;
        resettingAppearance = true;
        theme = draft.theme;
        customAccent = draft.accent.toLowerCase();
        appearanceFont = draft.font;
        componentStyle = draft.style;
        wallpaper = WallpaperPolicy.normalize(Object.assign({}, draft.wallpaper, {layer: wallpaper.layer}));
        resettingAppearance = false;
        save();
        return true;
    }
    function boundedInt(value, fallback, min, max) {
        return typeof value === "number" && Number.isFinite(value) ? Math.max(min, Math.min(max, Math.round(value))) : fallback;
    }
    property bool initialized: false
    property bool writable: true
    property string status: "Loading settings"
    readonly property string settingsPath: Quickshell.statePath(Quickshell.env("OZIRO_LOGIN_SESSION") === "1" ? "login-preferences.json" : "preferences.json")
    function load() {
        if (Quickshell.env("OZIRO_NESTED_PREVIEW") === "1") {
            dockEnabled = true;
            theme = "material";
            wallpaper = WallpaperPolicy.normalize({enabled:true,mode:"builtin",preset:"auto",color:"#111c30"});
            status = "Temporary preview settings";
            initialized = true;
            return;
        }
        if (Quickshell.env("OZIRO_LOGIN_SESSION") === "1") {
            dockEnabled = true;
            theme = "material";
            wallpaper = WallpaperPolicy.normalize({enabled:true,mode:"builtin",preset:"auto",color:"#111c30"});
        }
        const text = file.text();
        if (text.length > 65536) {
            writable = false;
            status = "Oversized settings: read-only session";
            initialized = true;
            return;
        }
        if (text.trim()) {
            try {
                const data = JSON.parse(text);
                if (!data || data.version !== 1) throw new Error("Unsupported settings format");
                if (["glass","material","minimal","cyber","light"].includes(data.theme)) theme = data.theme;
                if (["floating","top","bottom"].includes(data.layoutMode)) layoutMode = data.layoutMode;
                if (typeof data.reduceEffects === "boolean") reduceEffects = data.reduceEffects;
                if (typeof data.autoEco === "boolean") autoEco = data.autoEco;
                if (typeof data.dockEnabled === "boolean") dockEnabled = data.dockEnabled;
                if (typeof data.dockMagnification === "boolean") dockMagnification = data.dockMagnification;
                if (["auto", "left", "right"].includes(data.dockEdge)) dockEdge = data.dockEdge;
                if (Array.isArray(data.pinnedApps)) pinnedApps = [...new Set(data.pinnedApps.filter(id =>
                    typeof id === "string" && id.length > 0 && id.length <= 256))].slice(0,12);
                if (typeof data.customAccent === "string" && /^#[0-9a-fA-F]{6}$/.test(data.customAccent)) customAccent = data.customAccent;
                panelHeight = boundedInt(data.panelHeight, 32, 30, 68);
                // Migrate only the old stock bar dimensions; retain other explicit sizes and layouts.
                if (data.appearanceRevision !== 2 && data.panelHeight === 48 && data.layoutMode === "floating") {
                    panelHeight = 32;
                    layoutMode = "top";
                }
                dockIconSize = boundedInt(data.dockIconSize, 46, 36, 64);
                if (typeof data.clock24Hour === "boolean") clock24Hour = data.clock24Hour;
                if (typeof data.quietNotifications === "boolean") quietNotifications = data.quietNotifications;
                if (["system", "en", "fa"].includes(data.interfaceLanguage)) interfaceLanguage = data.interfaceLanguage;
                if (Appearance.fonts.includes(data.appearanceFont)) appearanceFont = data.appearanceFont;
                if (Appearance.styles.includes(data.componentStyle)) componentStyle = data.componentStyle;
                if (typeof data.completedWelcome === "boolean") completedWelcome = data.completedWelcome;
                if (["adaptive","balanced","eco"].includes(data.energyMode)) energyMode = data.energyMode;
                if (typeof data.suspendDockOnBattery === "boolean") suspendDockOnBattery = data.suspendDockOnBattery;
                widgetExtensions = Registry.normalizeExtensions(data.widgetExtensions);
                enabledWidgets = Registry.normalizeEnabled(data.enabledWidgets, widgetExtensions);
                wallpaper = WallpaperPolicy.normalize(data.wallpaper);
                status = "Settings loaded";
            } catch (error) {
                writable = false;
                status = "Invalid settings: read-only session";
                console.warn("Oziro preferences:", error);
            }
        } else if (writable) {
            freshInstall = true;
            status = "Default settings";
        }
        initialized = true;
    }
    function save() {
        if (!initialized || !writable || resettingAppearance || updatingWidgets || Quickshell.env("OZIRO_NESTED_PREVIEW") === "1") return;
        file.setText(JSON.stringify({
            version: 1, appearanceRevision: 2, theme: theme, layoutMode: layoutMode,
            reduceEffects: reduceEffects, autoEco: autoEco,
            energyMode: energyMode, suspendDockOnBattery: suspendDockOnBattery,
            dockEnabled: dockEnabled, dockMagnification: dockMagnification, dockEdge: dockEdge, pinnedApps: pinnedApps,
            customAccent: customAccent, panelHeight: panelHeight,
            dockIconSize: dockIconSize, clock24Hour: clock24Hour, quietNotifications: quietNotifications,
            interfaceLanguage: interfaceLanguage, completedWelcome: completedWelcome,
            appearanceFont: appearanceFont, componentStyle: componentStyle,
            widgetExtensions: widgetExtensions, enabledWidgets: enabledWidgets,
            wallpaper: wallpaper
        }, null, 2) + "\n");
    }
    onThemeChanged: save()
    onLayoutModeChanged: save()
    onReduceEffectsChanged: save()
    onAutoEcoChanged: save()
    onEnergyModeChanged: save()
    onSuspendDockOnBatteryChanged: save()
    onDockEnabledChanged: save()
    onDockMagnificationChanged: save()
    onDockEdgeChanged: save()
    onPinnedAppsChanged: save()
    onCustomAccentChanged: save()
    onPanelHeightChanged: save()
    onDockIconSizeChanged: save()
    onClock24HourChanged: save()
    onQuietNotificationsChanged: save()
    onInterfaceLanguageChanged: save()
    onCompletedWelcomeChanged: save()
    onAppearanceFontChanged: save()
    onComponentStyleChanged: save()
    FileView {
        id: file
        path: Quickshell.env("OZIRO_NESTED_PREVIEW") === "1" ? "" : prefs.settingsPath
        blockLoading: true
        atomicWrites: true
        // The document is tiny and writes only follow explicit user actions.
        // Synchronous writes avoid dropping the last setting on immediate exit.
        blockWrites: true
        onSaved: prefs.status = "Settings saved"
        onSaveFailed: error => {
            prefs.status = "Settings save failed";
            console.warn("Oziro preferences save:", error);
        }
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound) {
                prefs.writable = false;
                prefs.status = "Settings unreadable: read-only session";
            }
        }
    }
    Component.onCompleted: load()
}
