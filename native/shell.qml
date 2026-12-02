//@ pragma StateDir $BASE/oziro-shell/v2
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Networking as Network
import Quickshell.Services.Pipewire
import "EnergyPolicy.js" as EnergyPolicy
import "WidgetRegistry.js" as WidgetRegistry
import "WallpaperPolicy.js" as WallpaperPolicy
import "ThemeIdentity.js" as Identity
import "LauncherModel.js" as Applications

ShellRoot {
    id: shell
    readonly property string revision: "0.9.27-festival-full.preview.1"
    // Explicit user-session IPC reload, independent of the filesystem watcher.
    IpcHandler {
        target: "oziroDev"
        function revision(): string { return shell.revision; }
        function pins(): string { return shell.pinnedApps.join(","); }
        function notificationCount(): int { return shell.notificationCount; }
        function reload(): void { Qt.callLater(() => Quickshell.reload(false)); }
    }
    IpcHandler {
        target: "oziroWorkspace"
        function rename(workspaceId: string, name: string): bool { return niri.renameWorkspace(Number(workspaceId), name); }
        function move(windowId: string, workspaceId: string): bool { return niri.moveWindow(Number(windowId), Number(workspaceId)); }
        function arrange(windowId: string, action: string): bool { return niri.arrangeWindow(Number(windowId), action); }
    }
    IpcHandler {
        target: "oziroMenu"
        function open(name: string): bool {
            if (!Object.prototype.hasOwnProperty.call(shell.menus, name) || name === "desktop") return false;
            const output = shell.focusedOutput();
            if (!output) {
                console.warn("Oziro menu IPC: waiting for an output");
                return false;
            }
            if (output.popup !== name) output.toggle(name);
            return output.popup === name;
        }
        function dismiss(): bool {
            const output = shell.activeMenuOutput || shell.focusedOutput();
            if (!output) return false;
            output.closePopup();
            return output.popup === "";
        }
    }
    Component.onCompleted: console.info("Oziro runtime:", revision)
    property bool commandOpen: false
    function openCommandCenter() {
        if (panelOnly) return;
        commandOpen=true;
    }
    Loader {
        id: commandLoader
        active: shell.commandOpen && !shell.panelOnly
        sourceComponent: Component {
            FanCenter {
                prefs: shell
                onDismiss: Qt.callLater(() => { shell.commandOpen=false; })
            }
        }
        onStatusChanged: {
            if (status === Loader.Error) {
                console.warn("Oziro Command Center: load failed");
                Qt.callLater(() => { shell.commandOpen=false; });
            }
        }
        onLoaded: console.info("Oziro Command Center: window loaded")
    }
    Preferences { id: settings }
    property alias theme: settings.theme
    property alias layoutMode: settings.layoutMode
    property alias reduceEffects: settings.reduceEffects
    property alias autoEco: settings.autoEco
    property alias energyMode: settings.energyMode
    property alias suspendDockOnBattery: settings.suspendDockOnBattery
    EnergyEngine { id: energy }
    readonly property string powerSource: energy.source
    readonly property bool onBattery: powerSource === "battery"
    readonly property string powerLabel: powerSource === "battery" ? "On battery" : powerSource === "ac" ? "AC power" : "Power unknown"
    readonly property int batteryPercent: energy.percentage
    readonly property var energyPolicy: EnergyPolicy.policy(energyMode, powerSource, reduceEffects, autoEco, dockEnabled, suspendDockOnBattery)
    readonly property bool dockSuspended: energyPolicy.suspended
    readonly property string energyReason: energyPolicy.reason
    readonly property bool powerMonitorRunning: energy.monitorRunning
    readonly property bool powerChecking: energy.checking
    function refreshPower() { energy.refresh(); }
    function energySelfTest() { return EnergyPolicy.selfTest(); }
    function selectEnergyMode(mode) {
        if (!["adaptive","balanced","eco"].includes(mode)) return;
        reduceEffects = false;
        if (mode === "adaptive") autoEco = true;
        energyMode = mode;
    }
    function resetEnergyPolicy() {
        selectEnergyMode("adaptive");
        suspendDockOnBattery = false;
    }
    property alias dockEnabled: settings.dockEnabled
    property alias dockMagnification: settings.dockMagnification
    property alias dockEdge: settings.dockEdge
    property alias pinnedApps: settings.pinnedApps
    readonly property var wallpaper: settings.wallpaper
    readonly property var identity: Identity.palette(theme)
    readonly property var themeCatalog: Identity.themes
    function themeWallpaper(id) { return Qt.resolvedUrl("wallpaper-"+Identity.palette(id).file+".svg"); }
    function packWallpaper(id) { return Qt.resolvedUrl("wallpaper-"+Identity.wallpaperId(theme,id)+".svg"); }
    readonly property string wallpaperUrl: wallpaper.mode === "image" ? WallpaperPolicy.fileUrl(wallpaper.path) : wallpaper.mode === "builtin" ? packWallpaper(wallpaper.preset) : ""
    function useThemePack(id) {
        if (!themeCatalog.some(x=>x.id===id)) return;
        const w=wallpaper;
        settings.applyThemePack(id,{enabled:true,mode:"builtin",preset:"auto",color:Identity.palette(id).bg,path:w.path,fit:"cover",layer:w.layer});
    }
    function wallpaperPathValid(path) { return WallpaperPolicy.fileUrl(path) !== ""; }
    function wallpaperSelfTest() { const a=WallpaperPolicy.selfTest(), b=Identity.selfTest(); return {total:a.total+b.total,passed:a.passed+b.passed}; }
    function selectBuiltinWallpaper(preset) {
        if (!["auto","midnight","graphite","aurora","porcelain"].includes(preset)) return;
        const w=wallpaper;
        settings.setWallpaper({enabled:true,mode:"builtin",preset:preset,color:identity.bg,path:w.path,fit:w.fit,layer:w.layer});
    }
    function updateWallpaper(key,value) {
        const next = {enabled:wallpaper.enabled,mode:wallpaper.mode,color:wallpaper.color,path:wallpaper.path,fit:wallpaper.fit,layer:wallpaper.layer,preset:wallpaper.preset};
        if (!["enabled","mode","color","path","fit","layer","preset"].includes(key)) return;
        next[key] = value;
        settings.setWallpaper(next);
    }
    function useWallpaperImage(path) {
        if (!wallpaperPathValid(path)) return false;
        settings.setWallpaper({enabled:wallpaper.enabled,mode:"image",color:wallpaper.color,path:path,fit:wallpaper.fit,layer:wallpaper.layer});
        return true;
    }
    readonly property var widgetExtensions: settings.widgetExtensions
    readonly property var enabledWidgets: settings.enabledWidgets
    readonly property var widgetCards: WidgetRegistry.builtinCards().concat(widgetExtensions)
    readonly property string widgetClock: Qt.formatDateTime(clock.date, clock24Hour ? "HH:mm" : "h:mm AP")
    readonly property string widgetDate: Qt.formatDateTime(clock.date, "dddd, MMM d")
    readonly property date today: clock.date
    function toggleWidget(id) {
        if (!widgetCards.some(m => m.id === id)) return;
        const next = enabledWidgets.includes(id) ? enabledWidgets.filter(x=>x!==id) : enabledWidgets.concat([id]);
        settings.setWidgetConfig(widgetExtensions,next);
    }
    function moveWidget(id, offset) {
        const next = WidgetRegistry.moveEnabled(enabledWidgets, id, offset);
        if (next !== enabledWidgets) settings.setWidgetConfig(widgetExtensions, next);
    }
    function installWidget(text) {
        if (typeof text !== "string" || text.length > 512) return "Manifest too long";
        let m;
        try { m = WidgetRegistry.validateManifest(JSON.parse(text)); } catch(e) { return "Invalid JSON"; }
        if (!m) return "Invalid manifest: check version, ID, title and type";
        if (widgetExtensions.some(x=>x.id===m.id)) return "ID already installed";
        if (widgetExtensions.length >= 4) return "Maximum four custom cards";
        settings.setWidgetConfig(widgetExtensions.concat([m]),enabledWidgets.concat([m.id]));
        return "Installed: " + m.title;
    }
    function removeWidget(id) {
        if (!widgetExtensions.some(m=>m.id===id)) return;
        settings.setWidgetConfig(widgetExtensions.filter(m=>m.id!==id),enabledWidgets.filter(x=>x!==id));
    }
    function resetWidgets() { settings.setWidgetConfig([],WidgetRegistry.builtinCards().map(m=>m.id)); }
    function widgetSelfTest() { return WidgetRegistry.selfTest(); }
    property alias customAccent: settings.customAccent
    property alias panelHeight: settings.panelHeight
    property alias dockIconSize: settings.dockIconSize
    property alias clock24Hour: settings.clock24Hour
    function resetAppearance() { settings.resetAppearance(); }
    function setAccent(value) {
        if (value === "" || /^#[0-9a-fA-F]{6}$/.test(value)) customAccent = value.toLowerCase();
    }
    readonly property int popupMargin: panelHeight + (layoutMode === "floating" ? 12 : 5)
    function linearChannel(c) { return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4); }
    function togglePin(id) {
        if (typeof id !== "string" || !id.length || id.length > 256) return;
        if (pinnedApps.includes(id)) pinnedApps = pinnedApps.filter(value => value !== id);
        else if (pinnedApps.length < 12) pinnedApps = pinnedApps.concat([id]);
    }
    function movePin(id, offset) {
        const next = Applications.reorderPin(pinnedApps, id, offset);
        if (next !== pinnedApps) pinnedApps = next;
    }
    property var recentApps: []
    function launchApplication(entry) {
        if (!entry || entry.runInTerminal || !entry.command.length) return false;
        entry.execute();
        recentApps = Applications.recordRecent(recentApps, entry.id);
        return true;
    }
    readonly property string settingsStatus: settings.status
    readonly property bool loginSession: Quickshell.env("OZIRO_LOGIN_SESSION") === "1"
    readonly property bool nestedPreview: Quickshell.env("OZIRO_NESTED_PREVIEW") === "1"
    readonly property bool panelOnly: Quickshell.env("OZIRO_PANEL_ONLY") === "1"
    readonly property bool eco: energyPolicy.eco
    readonly property color baseSurface: identity.surface
    readonly property color surfaceColor: eco || theme==="light" ? baseSurface : Qt.rgba(baseSurface.r,baseSurface.g,baseSurface.b,0.94)
    // Opaque content surfaces keep text legible over busy applications.
    readonly property color popupColor: Qt.rgba(surfaceColor.r,surfaceColor.g,surfaceColor.b,1)
    readonly property color cardColor: identity.card
    readonly property color hoverColor: Qt.tint(popupColor, theme === "light" ? "#10000000" : "#18ffffff")
    readonly property color foreground: identity.fg
    readonly property color accent: customAccent !== "" ? customAccent : identity.accent
    readonly property real accentLuminance: 0.2126 * linearChannel(accent.r) + 0.7152 * linearChannel(accent.g) + 0.0722 * linearChannel(accent.b)
    readonly property color selectedText: accentLuminance > 0.179 ? "#000000" : "#ffffff"
    readonly property color muted: identity.muted
    readonly property color outline: identity.outline
    readonly property color warning: theme === "light" ? "#9b3429" : "#ffab93"
    readonly property bool notificationRequested: !panelOnly && ((loginSession && !nestedPreview)
        || (Quickshell.env("OZIRO_NOTIFICATIONS") === "1" && Quickshell.env("OZIRO_PRIVATE_BUS") === "1"))
    property alias quietNotifications: settings.quietNotifications
    property alias interfaceLanguage: settings.interfaceLanguage
    property alias completedWelcome: settings.completedWelcome
    property alias appearanceFont: settings.appearanceFont
    property alias componentStyle: settings.componentStyle
    readonly property string interfaceFont: ({sans: "Sans Serif", serif: "Serif", mono: "Monospace"})[appearanceFont]
        || (Qt.application.font ? Qt.application.font.family : "Sans Serif")
    function importAppearance(text) { return settings.importAppearance(text); }
    readonly property bool persianInterface: interfaceLanguage === "fa"
        || (interfaceLanguage === "system" && Qt.locale().name.toLowerCase().startsWith("fa"))
    property int openMenuCount: 0
    property var activeMenuOutput: null
    readonly property var notificationBackend: notificationLoader.active ? notificationLoader.item : null
    readonly property alias clipboardHistory: clipboard
    ClipboardBackend { id: clipboard }
    readonly property int notificationCount: notificationBackend ? notificationBackend.count : 0
    LazyLoader {
        id: notificationLoader
        active: shell.notificationRequested
        component: NotificationBackend { quiet: shell.quietNotifications }
    }
    NiriBackend { id: niri }
    readonly property alias compositor: niri
    readonly property bool canCapture: niri.ready && !niri.actionPending
    readonly property bool compositorReady: niri.ready
    readonly property var wifiDevices: Network.Networking.devices.values.filter(device => device.type === Network.DeviceType.Wifi)
    readonly property var wiredDevices: Network.Networking.devices.values.filter(device => device.type === Network.DeviceType.Wired)
    readonly property bool wifiAvailable: wifiDevices.length > 0 && Network.Networking.backend === Network.NetworkBackendType.NetworkManager
    readonly property bool wifiBlocked: wifiAvailable && !Network.Networking.wifiHardwareEnabled
    readonly property bool wifiOn: wifiAvailable && !wifiBlocked && Network.Networking.wifiEnabled
    readonly property string wifiStatus: !wifiAvailable ? "Unavailable" : wifiBlocked ? "Hardware blocked"
        : !wifiOn ? "Off" : wifiDevices.some(device => device.connected) ? "Connected" : "On · disconnected"
    readonly property string wiredStatus: !wiredDevices.length ? qsTr("Unavailable")
        : wiredDevices.some(device => device.connected) ? qsTr("Connected") : qsTr("Disconnected")
    readonly property var bluetoothAdapter: Bluetooth.defaultAdapter || Bluetooth.adapters.values[0] || null
    readonly property string bluetoothStatus: !bluetoothAdapter ? "Unavailable" : !bluetoothAdapter.enabled ? "Off"
        : bluetoothAdapter.devices.values.some(device => device.connected) ? "Connected" : "On · disconnected"
    function setWifiEnabled(enabled) {
        if (!nestedPreview && wifiAvailable && !wifiBlocked) Network.Networking.wifiEnabled = enabled;
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    PwObjectTracker { objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : [] }
    readonly property var menus: ({
        appearance: "ThemeStudio.qml", applications: "ApplicationsCenter.qml", audio: "AudioCenter.qml", bluetooth: "BluetoothCenter.qml", calendar: "CalendarCenter.qml",
        clipboard: "ClipboardCenter.qml", controls: "ControlCenter.qml", desktop: "DesktopMenu.qml", display: "DisplayCenter.qml", energy: "EnergyCenter.qml",
        input: "InputCenter.qml", launcher: "Launcher.qml", lock: "LockCenter.qml", monitor: "SystemMonitor.qml", notifications: "NotificationCenter.qml",
        power: "PowerCenter.qml", screenshots: "ScreenshotCenter.qml", settings: "SettingsCenter.qml", shortcuts: "ShortcutCenter.qml",
        tray: "TrayCenter.qml", wallpaper: "WallpaperCenter.qml", widgets: "WidgetCenter.qml", wifi: "WifiCenter.qml",
        workspaces: "WorkspacesCenter.qml", welcome: "WelcomeCenter.qml"
    })
    function focusedOutput() {
        const scopes = outputs.instances;
        const workspace = niri.workspaces.find(w => w.is_focused);
        return (workspace && scopes.find(output => output.modelData.name === workspace.output)) || scopes[0] || null;
    }
    Timer {
        interval: 800
        running: shell.loginSession && !shell.nestedPreview && !shell.panelOnly
            && settings.freshInstall && !settings.completedWelcome && niri.ready
        onTriggered: {
            const output = shell.focusedOutput();
            if (output && !output.popup) output.toggle("welcome");
        }
    }
    Variants {
        id: outputs
        model: Quickshell.screens
        Scope {
            id: output
            required property var modelData
            property string popup: ""
            property int popupEpoch: 0
            property bool transientOpen: popup !== "" && !isWindow(popup)
            onTransientOpenChanged: shell.openMenuCount = Math.max(0,shell.openMenuCount+(transientOpen ? 1 : -1))
            Component.onDestruction: { if (transientOpen) shell.openMenuCount = Math.max(0,shell.openMenuCount-1); if (shell.activeMenuOutput === output) shell.activeMenuOutput = null; }
            function isWindow(name) {
                return ["settings", "shortcuts", "monitor", "screenshots", "applications"].includes(name);
            }
            function toggle(name, position, section) {
                if (shell.panelOnly || (popupLoader.item && popupLoader.item.dismissBlocked === true)) return;
                if (popup === name) { closePopup(); return; }
                if (!isWindow(name) && shell.activeMenuOutput && shell.activeMenuOutput !== output) {
                    shell.activeMenuOutput.closePopup();
                    if (shell.activeMenuOutput) return;
                }
                if (shell.activeMenuOutput === output) shell.activeMenuOutput = null;
                if (!isWindow(name)) shell.activeMenuOutput = output;
                popupEpoch++;
                popup = name;
                if (name === "wifi") console.info("Oziro Wi-Fi: opening panel");
                if (name === "bluetooth") console.info("Oziro Bluetooth: opening panel");
                const properties = {screen: output.modelData, prefs: shell};
                if (position) properties.contextPosition = position;
                if (name === "settings" && section) properties.section = section;
                popupLoader.setSource(Qt.resolvedUrl(shell.menus[name]), properties);
            }
            function navigate(name, section) {
                const epoch = popupEpoch;
                Qt.callLater(() => { if (popupEpoch === epoch) toggle(name, null, section); });
            }
            function closePopup() {
                if (popupLoader.item && popupLoader.item.dismissBlocked === true) return;
                if (shell.activeMenuOutput === output) shell.activeMenuOutput = null;
                popupEpoch++;
                popup = "";
                popupLoader.source = "";
            }
            Loader {
                active: shell.wallpaper.enabled && !shell.panelOnly && Quickshell.env("OZIRO_DISABLE_WALLPAPER") !== "1"
                sourceComponent: Component {
                    WallpaperSurface {
                        screen: output.modelData; prefs: shell
                        onOpenMenu: position => output.toggle("desktop", position)
                    }
                }
            }
            TopBar {
                id: topBar
                screen: output.modelData
                prefs: shell
                niriBackend: niri
                clockText: Qt.formatDateTime(clock.date, shell.clock24Hour ? "ddd, MMM d  ·  HH:mm" : "ddd, MMM d  ·  h:mm AP")
                onOpenLauncher: output.toggle("launcher")
                onOpenControls: output.toggle("controls")
                onOpenNotifications: output.toggle("notifications")
                onOpenCalendar: output.toggle("calendar")
                onOpenTray: output.toggle("tray")
                onOpenPower: output.toggle("power")
                onOpenSettings: output.toggle("settings")
            }
            Loader {
                id: popupLoader
                onLoaded: console.info("Oziro menu opened:", output.popup)
                onStatusChanged: {
                    if (status === Loader.Error) {
                        console.warn("Oziro menu load failed:", output.popup);
                        const epoch=output.popupEpoch;
                        Qt.callLater(() => { if (output.popupEpoch===epoch) output.closePopup(); });
                    }
                }
            }
            Loader {
                active: shell.notificationBackend !== null && shell.notificationBackend.latest !== null && !shell.quietNotifications
                    && Quickshell.screens[0] === output.modelData
                sourceComponent: Component {
                    NotificationToast { screen: output.modelData; prefs: shell; backend: shell.notificationBackend }
                }
            }
            Loader {
                id: dockLoader
                active: shell.dockEnabled && !shell.panelOnly && !shell.dockSuspended
                sourceComponent: Component {
                    Dock {
                        screen: output.modelData
                        prefs: shell
                        niriBackend: niri
                        onOpenLauncher: output.toggle("launcher")
                        onOpenSettings: output.toggle("settings")
                    }
                }
            }
            Connections {
                target: popupLoader.item
                ignoreUnknownSignals: true
                function onDismiss() {
                    const epoch = output.popupEpoch;
                    Qt.callLater(() => { if (output.popupEpoch === epoch) output.closePopup(); });
                }
                function onOpenLauncher() { output.navigate("launcher"); }
                function onOpenSettings() { output.navigate("settings"); }
                function onOpenDisplay() { output.navigate("settings", "Display"); }
                function onOpenDisplayControls() { output.navigate("display"); }
                function onOpenInput() { output.navigate("input"); }
                function onOpenPrivacy() { output.navigate("settings", "Privacy"); }
                function onOpenClipboard() { output.navigate("clipboard"); }
                function onOpenApplications() { output.navigate("applications"); }
                function onOpenWelcome() { output.navigate("welcome"); }
                function onReloadShell() {
                    const epoch = output.popupEpoch;
                    Qt.callLater(() => { if (output.popupEpoch === epoch) Quickshell.reload(false); });
                }
                function onOpenShortcuts() { output.navigate("shortcuts"); }
                function onOpenAppearance() { output.navigate("appearance"); }
                function onOpenPower() { output.navigate("power"); }
                function onOpenMonitor() { output.navigate("monitor"); }
                function onOpenWorkspaces() { output.navigate("workspaces"); }
                function onOpenScreenshots() { output.navigate("screenshots"); }
                function onOpenFans() { const epoch=output.popupEpoch; Qt.callLater(() => { if (output.popupEpoch !== epoch) return; output.closePopup(); if (output.popup === "") shell.openCommandCenter(); }); }
                function onOpenEnergy() { output.navigate("energy"); }
                function onOpenWidgets() { output.navigate("widgets"); }
                function onOpenWallpaper() { output.navigate("wallpaper"); }
                function onOpenTray() { output.navigate("tray"); }
                function onOpenLock() { output.navigate("lock"); }
                function onOpenNotifications() { output.navigate("notifications"); }
                function onOpenControls() { output.navigate("controls"); }
                function onOpenBluetooth() { output.navigate("bluetooth"); }
                function onOpenAudio() { output.navigate("audio"); }
                function onOpenWifi() { output.navigate("wifi"); }
                function onCaptureArea() {
                    const epoch = output.popupEpoch;
                    Qt.callLater(() => {
                        if (output.popupEpoch !== epoch) return;
                        output.closePopup();
                        if (!output.popup) niri.screenshotArea();
                    });
                }
            }
        }
    }
}
