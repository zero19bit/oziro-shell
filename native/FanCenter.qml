import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// One ordinary Wayland toplevel, not a full-screen layer or keyboard grab.
FloatingWindow {
    id: win
    required property var prefs
    signal dismiss()
    title: "Oziro Command Center"
    implicitWidth: 1040
    implicitHeight: 700
    minimumSize: Qt.size(640,480)
    color: prefs.popupColor
    property bool closeAfterAction: false
    onClosed: { if (asusAction.running) closeAfterAction = true; else dismiss(); }
    property string page: "Overview"
    property var sample: null
    property string sensorStatus: "Reading hardware…"
    property string curveFan: "CPU"
    property string curveProfile: "Balanced"
    property var drafts: ({})
    property string baselineProfile: ""
    property var asusState: null
    property string asusStatus: "Checking ASUS hardware support…"
    property bool asusOutputReceived: false
    property int batteryLimitDraft: 80
    property bool batteryLimitDirty: false
    property int manualDutyDraft: 80
    property var manualBackups: []
    property string manualBackupError: ""
    readonly property var currentManualBackup: manualBackups.find(entry =>
        sameIdentifier(entry.profile, curveProfile) && sameIdentifier(entry.fan, curveFan)) || null
    readonly property bool canChange: !prefs.nestedPreview && Quickshell.env("OZIRO_LOGIN_SESSION")==="1"
    readonly property bool asusBusy: asusProbe.running || asusAction.running
    readonly property string draftKey: curveProfile + "|" + curveFan
    readonly property var currentCurve: win.findCurveFor(win.curveFan)
    readonly property var shownPoints: drafts[draftKey] !== undefined ? drafts[draftKey] : (currentCurve ? currentCurve.points : [])
    readonly property bool dirty: drafts[draftKey] !== undefined
    readonly property bool draftValid: win.validateDraft(shownPoints)
    function sameIdentifier(left, right) {
        return String(left).trim().toLowerCase() === String(right).trim().toLowerCase();
    }
    function findCurveFor(fan) {
        if (!asusState || !Array.isArray(asusState.fanProfiles)) return null;
        const profile=asusState.fanProfiles.find(p=>sameIdentifier(p.profile,curveProfile));
        if (!profile || !Array.isArray(profile.curves)) return null;
        return profile.curves.find(c=>sameIdentifier(c.fan,fan)) || null;
    }
    function validateDraft(points) {
        if (!Array.isArray(points) || points.length!==8) return false;
        for (let i=0;i<points.length;i++) {
            const p=points[i];
            if (!Number.isInteger(p.temp) || !Number.isInteger(p.pwm) || p.temp<0 || p.temp>100 || p.pwm<0 || p.pwm>255) return false;
            if (i>0 && (points[i-1].temp>p.temp || points[i-1].pwm>p.pwm)) return false;
        }
        return true;
    }
    function valueFor(kind) {
        if (!sample) return null;
        if (kind==="CPU FAN" || kind==="GPU FAN") {
            const name=kind==="CPU FAN"?"cpu_fan":"gpu_fan";
            const f=sample.fans.find(x=>x.driver==="asus" && x.label.toLowerCase()===name);
            return f ? f.rpm : null;
        }
        if (kind==="CPU") {
            const t=sample.temperatures.find(x=>x.driver==="k10temp" && x.label==="Tctl")
                || sample.temperatures.find(x=>x.driver==="coretemp" && x.label.indexOf("Package")===0);
            return t ? t.celsius : null;
        }
        const t=sample.temperatures.find(x=>x.driver==="amdgpu" && x.label==="edge");
        return t ? t.celsius : null;
    }
    function refresh() { if (!sensor.running) sensor.running=true; }
    function resetDraft() { drafts={}; baselineProfile=""; }
    function discardCurrentDraft() {
        const copy=Object.assign({},drafts);
        delete copy[draftKey];
        drafts=copy;
    }
    function editPoint(index,value) {
        if (!currentCurve || index<0 || index>=shownPoints.length) return;
        const n=Number(value);
        if (!Number.isFinite(n)) return;
        const next=shownPoints.map((p,i)=>({temp:p.temp,pwm:i===index?Math.max(0,Math.min(255,Math.round(n*255/100))):p.pwm}));
        const copy=Object.assign({},drafts);
        copy[draftKey]=next;
        if (!dirty && sample) baselineProfile=sample.platformProfile;
        drafts=copy;
    }
    function refreshAsus() {
        if (asusProbe.running || asusAction.running) return;
        asusOutputReceived=false;
        asusProbe.running=true;
    }
    function runAsusAction(args) {
        if (!canChange || asusBusy) return;
        asusOutputReceived=false;
        asusAction.command=["/usr/bin/timeout","-k","1s","50s","/usr/bin/python","-I",Quickshell.shellPath("asus-hardware.py")].concat(args);
        asusAction.running=true;
    }
    function receiveAsus(line) {
        try {
            const result=JSON.parse(line);
            asusOutputReceived=true;
            if (result.action==="probe") {
                asusState=result;
                manualBackups=Array.isArray(result.manualBackups)?result.manualBackups:[];
                manualBackupError=result.manualBackupError || "";
                if (!batteryLimitDirty && Number.isInteger(result.batteryLimit)) batteryLimitDraft=result.batteryLimit;
                asusStatus=!result.asusctlAvailable ? "asusctl is not installed"
                    : result.fanCurveSupported ? "ASUS fan-curve provider detected"
                    : "asusctl found; fan-curve support not confirmed";
                return;
            }
            if (result.ok) {
                asusStatus=result.message || "Hardware setting saved";
                if (result.action==="apply_curve") discardCurrentDraft();
                if (result.action==="set_battery_limit") {
                    batteryLimitDraft=result.batteryLimit;
                    batteryLimitDirty=false;
                }
            } else {
                asusStatus=result.error || "Hardware action failed";
            }
        } catch(e) {
            asusOutputReceived=true;
            asusStatus="Invalid ASUS hardware response";
        }
    }
    function applyCurve() {
        if (!dirty || !draftValid || !canChange || asusBusy || currentManualBackup) return;
        const data=shownPoints.map(p=>p.temp+"c:"+p.pwm).join(",");
        runAsusAction(["apply-curve",curveProfile,curveFan.toLowerCase(),data]);
    }
    function setCurveEnabled() {
        if (!currentCurve || dirty || !canChange || asusBusy || currentManualBackup) return;
        runAsusAction(["enable-curve",curveProfile,curveFan.toLowerCase(),currentCurve.enabled?"false":"true"]);
    }
    function setManualDuty() {
        if (!currentCurve || dirty || !canChange || asusBusy) return;
        runAsusAction(["set-manual-duty",curveProfile,curveFan.toLowerCase(),String(manualDutyDraft)]);
    }
    function restorePreviousCurve() {
        if (!currentManualBackup || !canChange || asusBusy) return;
        runAsusAction(["restore-previous-curve",curveProfile,curveFan.toLowerCase()]);
    }
    function saveBatteryLimit() {
        if (!batteryLimitDirty || !canChange || asusBusy) return;
        runAsusAction(["set-battery-limit",String(batteryLimitDraft)]);
    }
    function receive(line) {
        try {
            const s=JSON.parse(line);
            if (!Array.isArray(s.fans) || !Array.isArray(s.temperatures) || !Array.isArray(s.curves)) throw Error("invalid data");
            if (dirty && baselineProfile!==s.platformProfile) resetDraft();
            sample=s; sensorStatus="Live · refresh every 3 s";
        } catch(e) { sample=null; resetDraft(); sensorStatus="Invalid hardware snapshot"; }
    }
    SystemControls { id: sys }
    Process {
        id: asusProbe
        command: ["/usr/bin/timeout","-k","1s","25s","/usr/bin/python","-I",Quickshell.shellPath("asus-hardware.py"),"probe"]
        stdout: SplitParser { onRead: line => win.receiveAsus(line) }
        stderr: StdioCollector {}
        onExited: (code,status) => {
            if (code!==0 && !win.asusOutputReceived) win.asusStatus="ASUS capability probe failed or timed out";
        }
    }
    Process {
        id: asusAction
        command: []
        stdout: SplitParser { onRead: line => win.receiveAsus(line) }
        stderr: StdioCollector {}
        onExited: (code,status) => {
            if (code!==0 && !win.asusOutputReceived) win.asusStatus="ASUS hardware action failed or timed out";
            if (win.closeAfterAction) win.dismiss(); else Qt.callLater(()=>win.refreshAsus());
        }
    }
    Process {
        id: sensor
        command: ["/usr/bin/timeout","-k","1s","4s","/usr/bin/python","-I",Quickshell.shellPath("fan-status.py")]
        stdout: SplitParser { onRead: line => win.receive(line) }
        stderr: StdioCollector {}
        onExited: (code,status) => { if (code!==0) { win.sample=null; win.resetDraft(); win.sensorStatus="Sensor reader unavailable"; } }
    }
    Timer { interval: 3000; repeat: true; running: win.visible; onTriggered: win.refresh() }
    Component.onCompleted: Qt.callLater(()=>{win.refresh();win.refreshAsus();})
    Rectangle {
        anchors.fill: parent
        color: win.prefs.popupColor
        Keys.onEscapePressed: { if (!asusAction.running) win.dismiss(); }
        focus: true
        RowLayout {
            anchors.fill: parent; spacing: 0
            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: win.width<800?150:196
                color: win.prefs.cardColor
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 14; spacing: 10
                    Text { Layout.fillWidth: true; text: "OZIRO"; color: win.prefs.accent; font.pixelSize: 24; font.bold: true }
                    Text { Layout.fillWidth: true; text: "COMMAND CENTER"; color: win.prefs.muted; font.pixelSize: 10; font.letterSpacing: 1.2; wrapMode: Text.WordWrap }
                    Rectangle { Layout.fillWidth: true; height: 1; color: win.prefs.outline }
                    Repeater {
                        model: ["Overview","Cooling","Battery","Hardware","Capabilities"]
                        MenuRow {
                            required property string modelData
                            Layout.fillWidth: true; prefs: win.prefs; label: modelData
                            selected: win.page===modelData; trailing: selected?"›":""
                            onActivated: win.page=modelData
                        }
                    }
                    Item { Layout.fillHeight: true }
                    Text { Layout.fillWidth: true; text: win.prefs.powerLabel; color: win.prefs.muted; font.pixelSize: 12; wrapMode: Text.WordWrap }
                    Text { Layout.fillWidth: true; text: win.prefs.batteryPercent>=0 ? win.prefs.batteryPercent+"% battery" : "Battery unavailable"; color: win.prefs.foreground; font.pixelSize: 13 }
                    Text { Layout.fillWidth: true; text: "0.9.25 · Command preview"; wrapMode: Text.WordWrap; color: win.prefs.muted; font.pixelSize: 10 }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 0
                RowLayout {
                    Layout.fillWidth: true; Layout.margins: 20
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 4
                        Text { Layout.fillWidth: true; text: win.page; color: win.prefs.foreground; font.pixelSize: 28; font.bold: true }
                        Text { Layout.fillWidth: true; text: win.sample ? win.sample.model || "Unknown hardware" : "Detecting hardware…"; color: win.prefs.muted; textFormat: Text.PlainText; elide: Text.ElideRight; font.pixelSize: 12 }
                    }
                    Chip { prefs: win.prefs; label: "Refresh"; enabled: !sensor.running && !sys.busy && !win.asusBusy; onActivated: { win.refresh(); win.refreshAsus(); sys.request("status",""); } }
                    Chip { prefs: win.prefs; label: "×"; Accessible.name: "Close Command Center"; enabled: !asusAction.running; onActivated: win.dismiss() }
                }
                ScrollView {
                    id: scroll
                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.leftMargin: 20; Layout.rightMargin: 20
                    clip: true; contentWidth: availableWidth
                    ColumnLayout {
                        width: scroll.availableWidth; spacing: 16
                        // Keep the views instantiated so draft data stays separate from live readings.
                        ColumnLayout {
                            Layout.fillWidth: true; visible: win.page==="Overview"; spacing: 16
                            GridLayout {
                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12
                                Repeater {
                                    model: ["CPU","GPU","CPU FAN","GPU FAN"]
                                    Rectangle {
                                        id: gauge
                                        required property string modelData
                                        readonly property var reading: win.valueFor(modelData)
                                        readonly property bool rpm: modelData.endsWith("FAN")
                                        Layout.fillWidth: true; Layout.preferredHeight: 142; Layout.minimumWidth: 120
                                        radius: 14; color: win.prefs.cardColor; border.color: win.prefs.outline
                                        ColumnLayout {
                                            anchors.fill: parent; anchors.margins: 14; spacing: 5
                                            Text { Layout.fillWidth: true; text: gauge.modelData; color: win.prefs.muted; font.pixelSize: 12; font.bold: true }
                                            Item { Layout.fillHeight: true }
                                            Text { Layout.fillWidth: true; text: gauge.reading===null?"—":gauge.rpm?String(gauge.reading):gauge.reading.toFixed(1)+"°"; color: win.prefs.accent; font.pixelSize: 32; font.bold: true; horizontalAlignment: Text.AlignHCenter }
                                            Text { Layout.fillWidth: true; text: gauge.reading===null?"Sensor unavailable":gauge.rpm?"Measured RPM":"Measured temperature · °C"; color: win.prefs.muted; font.pixelSize: 11; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight }
                                            Item { Layout.fillHeight: true }
                                        }
                                    }
                                }
                            }
                            SectionLabel { prefs: win.prefs; label: "OPERATING MODE" }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                Repeater {
                                    model: ["power-saver","balanced","performance"]
                                    Chip {
                                        required property string modelData
                                        Layout.fillWidth: true
                                        prefs: win.prefs
                                        label: modelData==="power-saver"?"Silent":modelData==="balanced"?"Balanced":"Performance"
                                        selected: sys.profile===modelData
                                        enabled: win.canChange && !sys.busy && sys.profiles.includes(modelData)
                                        onActivated: { win.resetDraft(); sys.request("profile",modelData); }
                                    }
                                }
                            }
                            Text { Layout.fillWidth: true; text: "System profile: "+sys.profile+" · Firmware: "+(win.sample && win.sample.platformProfile || "unavailable"); textFormat: Text.PlainText; color: win.prefs.foreground; wrapMode: Text.WordWrap }
                            Text { Layout.fillWidth: true; text: "System power profiles influence cooling and performance, not a fixed RPM. "+(sys.profiles.length?sys.message:"No compatible power profile provider."); color: win.prefs.muted; wrapMode: Text.WordWrap }
                            MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "Cooling and fan curves"; trailing: "›"; onActivated: win.page="Cooling" }
                            MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "Battery Care"; trailing: "›"; onActivated: win.page="Battery" }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; visible: win.page==="Cooling"; spacing: 12
                            SectionLabel { prefs: win.prefs; label: "FAN PROFILE" }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 6
                                Repeater {
                                    model: ["Quiet","Balanced","Performance"]
                                    Chip {
                                        required property string modelData
                                        prefs: win.prefs; label: modelData
                                        selected: win.curveProfile===modelData
                                        enabled: !!(win.asusState && win.asusState.fanProfiles.some(p=>p.profile===modelData))
                                        onActivated: { win.curveProfile=modelData; }
                                    }
                                }
                            }
                            SectionLabel { prefs: win.prefs; label: "FAN CHANNEL" }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 6
                                Repeater {
                                    model: {
                                        const profile = win.asusState && win.asusState.fanProfiles.find(p => p.profile === win.curveProfile);
                                        return profile ? profile.curves.map(c => c.fan) : [];
                                    }
                                    Chip {
                                        required property string modelData
                                        prefs: win.prefs; label: modelData
                                        selected: win.curveFan===modelData
                                        enabled: !!win.findCurveFor(modelData)
                                        onActivated: { win.curveFan=modelData; }
                                    }
                                }
                            }
                            Text { Layout.fillWidth: true; color: win.prefs.muted; wrapMode: Text.WordWrap; text: win.currentCurve ? win.curveProfile+" · "+win.curveFan+" · Custom curve "+(win.currentCurve.enabled?"enabled":"disabled") : "No readable "+win.curveFan+" curve for this profile. The hardware or asusd may not expose it." }
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: manualDutyContent.implicitHeight + 24
                                radius: 12; color: win.prefs.cardColor; border.color: win.prefs.outline
                                ColumnLayout {
                                    id: manualDutyContent
                                    anchors.fill: parent; anchors.margins: 12; spacing: 8
                                    SectionLabel { prefs: win.prefs; label: "MANUAL FIXED DUTY" }
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 10
                                        Text { text: "PWM duty"; color: win.prefs.foreground }
                                        SpinBox {
                                            id: manualDutyBox
                                            from: 80; to: 100; stepSize: 5; editable: true
                                            value: win.manualDutyDraft
                                            enabled: !!win.currentCurve && win.canChange && !win.asusBusy
                                            onValueModified: win.manualDutyDraft=value
                                            Accessible.name: "Fixed fan PWM duty percentage"
                                        }
                                        Item { Layout.fillWidth: true }
                                        Chip {
                                            prefs: win.prefs; label: "Apply fixed duty"
                                            enabled: !!win.currentCurve && win.canChange && !win.asusBusy && !win.dirty
                                            onActivated: win.setManualDuty()
                                        }
                                        Chip {
                                            prefs: win.prefs; label: "Restore previous curve"
                                            enabled: !!win.currentManualBackup && win.canChange && !win.asusBusy
                                            onActivated: win.restorePreviousCurve()
                                        }
                                    }
                                    Text {
                                        Layout.fillWidth: true; wrapMode: Text.WordWrap
                                        color: win.prefs.muted
                                        text: win.currentManualBackup
                                            ? "Oziro has a saved original curve for this profile and fan. Restore it to return to the previous curve and enabled state."
                                            : "Applies constant PWM duty (80–100%) across all eight temperature points. This is not an RPM target and will not ramp up with temperature. Use only temporarily, monitor temperatures, and restore the previous curve after testing."
                                    }
                                    Text { Layout.fillWidth: true; visible: win.manualBackupError.length>0; color: win.prefs.warning; text: win.manualBackupError; wrapMode: Text.WordWrap }
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 238; radius: 12; color: win.prefs.cardColor; border.color: win.prefs.outline
                                Canvas {
                                    id: chart
                                    anchors.fill: parent; anchors.margins: 8
                                    property var points: win.shownPoints
                                    property color lineColor: win.prefs.accent
                                    property color gridColor: win.prefs.outline
                                    property color labelColor: win.prefs.muted
                                    onPointsChanged: requestPaint()
                                    onLineColorChanged: requestPaint()
                                    onGridColorChanged: requestPaint()
                                    onLabelColorChanged: requestPaint()
                                    onWidthChanged: requestPaint()
                                    onHeightChanged: requestPaint()
                                    onPaint: {
                                        const c=getContext("2d");
                                        c.clearRect(0,0,width,height);
                                        const l=40,r=Math.max(l+1,width-16),t=12,b=Math.max(t+1,height-28);
                                        c.font="11px sans-serif"; c.textAlign="right"; c.textBaseline="middle";
                                        c.strokeStyle=gridColor; c.fillStyle=labelColor; c.lineWidth=1;
                                        for (let p=0;p<=100;p+=25) { const y=b-p*(b-t)/100; c.beginPath(); c.moveTo(l,y); c.lineTo(r,y); c.stroke(); c.fillText(p+"%",l-5,y); }
                                        c.textAlign="center";
                                        for (let d=0;d<=100;d+=20) { const x=l+d*(r-l)/100; c.fillText(d+"°",x,b+15); }
                                        if (!points.length) return;
                                        c.strokeStyle=lineColor; c.fillStyle=lineColor; c.lineWidth=2.5;
                                        c.beginPath();
                                        for(let i=0;i<points.length;i++){ const p=points[i],x=l+p.temp*(r-l)/100,y=b-p.pwm*(b-t)/255; if(i===0)c.moveTo(x,y);else c.lineTo(x,y); }
                                        c.stroke();
                                        for(const p of points){const x=l+p.temp*(r-l)/100,y=b-p.pwm*(b-t)/255;c.beginPath();c.arc(x,y,4,0,Math.PI*2);c.fill();}
                                    }
                                }
                            }
                            Text { Layout.fillWidth: true; text: "Edit duty values numerically to preview a curve. PWM duty is not RPM."; color: win.prefs.muted; wrapMode: Text.WordWrap }
                            GridLayout {
                                Layout.fillWidth: true; columns: win.width<850?2:4; columnSpacing: 8; rowSpacing: 8
                                Repeater {
                                    model: win.shownPoints
                                    ColumnLayout {
                                        id: point
                                        required property var modelData
                                        required property int index
                                        Layout.fillWidth: true; spacing: 4
                                        Text { text: point.modelData.temp+" °C"; color: win.prefs.muted; font.pixelSize: 12 }
                                        SpinBox {
                                            Layout.fillWidth: true; from: 0; to: 100; editable: true
                                            value: Math.round(point.modelData.pwm*100/255)
                                            onValueModified: win.editPoint(point.index,value)
                                            Accessible.name: "Preview fan duty at "+point.modelData.temp+" degrees"
                                        }
                                    }
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Chip { prefs: win.prefs; label: "Discard"; enabled: win.dirty; onActivated: win.discardCurrentDraft() }
                                Chip { prefs: win.prefs; label: win.currentCurve && win.currentCurve.enabled ? "Disable curve" : "Enable curve"; selected: !!(win.currentCurve && win.currentCurve.enabled); enabled: !!win.currentCurve && !win.dirty && win.canChange && !win.asusBusy && !win.currentManualBackup; onActivated: win.setCurveEnabled() }
                                Item { Layout.fillWidth: true }
                                Chip { prefs: win.prefs; label: "Save curve"; enabled: win.dirty && win.draftValid && win.canChange && !win.asusBusy && !win.currentManualBackup; onActivated: win.applyCurve() }
                            }
                            Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; color: win.dirty && !win.draftValid ? win.prefs.warning : win.prefs.muted; text: win.dirty && !win.draftValid ? "Invalid curve: use exactly eight points, temperatures up to 100 °C, and non-decreasing temperature and fan duty." : "Saving writes only through asusctl/asusd. The previous enabled state is preserved; the helper reads back the result and attempts rollback on failure. No direct EC or sysfs writes." }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; visible: win.page==="Battery"; spacing: 14
                            SectionLabel { prefs: win.prefs; label: "BATTERY HEALTH" }
                            Text {
                                Layout.fillWidth: true; wrapMode: Text.WordWrap
                                color: win.prefs.foreground
                                text: win.asusState && win.asusState.batterySupported
                                    ? "Current charge limit: "+win.asusState.batteryLimit+"%"
                                    : "Battery charge threshold is not exposed by asusctl on this system."
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: batteryCardContent.implicitHeight + 28
                                Layout.minimumHeight: batteryCardContent.implicitHeight + 28
                                radius: 12; color: win.prefs.cardColor; border.color: win.prefs.outline
                                ColumnLayout {
                                    id: batteryCardContent
                                    anchors.fill: parent; anchors.margins: 14; spacing: 10
                                    Text { Layout.fillWidth: true; text: "Maximum charge"; color: win.prefs.foreground; font.pixelSize: 16; font.bold: true }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        SpinBox {
                                            id: batteryLimitBox
                                            from: 20; to: 100; stepSize: 5; editable: true
                                            value: win.batteryLimitDraft
                                            enabled: !!(win.asusState && win.asusState.batterySupported) && win.canChange && !win.asusBusy
                                            onValueModified: { win.batteryLimitDraft=value; win.batteryLimitDirty=true; }
                                            Accessible.name: "Maximum battery charge percentage"
                                        }
                                        Text { Layout.fillWidth: true; text: "20–100%"; color: win.prefs.muted; font.pixelSize: 12 }
                                    }
                                    Chip {
                                        prefs: win.prefs; label: "Save charge limit"
                                        enabled: !!(win.asusState && win.asusState.batterySupported) && win.batteryLimitDirty && win.canChange && !win.asusBusy
                                        onActivated: win.saveBatteryLimit()
                                    }
                                }
                            }
                            Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; color: win.prefs.muted; text: "Choose the threshold you want. Oziro never changes it automatically. Saving uses asusctl battery limit, reads the setting back, and attempts to restore the previous value if verification fails." }
                            Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; color: win.prefs.muted; text: win.asusStatus }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; visible: win.page==="Hardware"; spacing: 10
                            SectionLabel { prefs: win.prefs; label: "FAN SENSORS" }
                            Repeater {
                                model: win.sample ? win.sample.fans : []
                                RowLayout {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Text { Layout.fillWidth: true; text: modelData.driver+" · "+modelData.label; textFormat: Text.PlainText; color: win.prefs.foreground; elide: Text.ElideRight }
                                    Text { text: modelData.rpm+" RPM"; color: win.prefs.accent }
                                }
                            }
                            SectionLabel { prefs: win.prefs; label: "TEMPERATURE SENSORS" }
                            Repeater {
                                model: win.sample ? win.sample.temperatures : []
                                RowLayout {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Text { Layout.fillWidth: true; text: modelData.driver+" · "+modelData.label; textFormat: Text.PlainText; color: win.prefs.foreground; elide: Text.ElideRight }
                                    Text { text: modelData.celsius.toFixed(1)+" °C"; color: win.prefs.accent }
                                }
                            }
                            Text { Layout.fillWidth: true; text: "No active GPU polling or synthetic readings. Missing values remain unavailable."; color: win.prefs.muted; wrapMode: Text.WordWrap }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; visible: win.page==="Capabilities"; spacing: 10
                            SectionLabel { prefs: win.prefs; label: "DETECTED SUPPORT" }
                            Text {
                                Layout.fillWidth: true; textFormat: Text.PlainText; color: win.prefs.foreground; wrapMode: Text.WordWrap
                                text: "ASUS CLI: "+(win.asusState && win.asusState.asusctlAvailable?"detected":"not detected")
                                    +"\nVersion: "+(win.asusState && win.asusState.asusctlVersion || "unknown")
                                    +"\nasusd service: "+(win.asusState && win.asusState.daemonActive===true?"active":win.asusState && win.asusState.daemonActive===false?"inactive":"unknown")
                                    +"\nFan curves: "+(win.asusState && win.asusState.fanCurveSupported?"supported by CLI":"not confirmed")
                                    +"\nBattery threshold: "+(win.asusState && win.asusState.batterySupported?"supported":"not confirmed")
                                    +"\nReadable hwmon curves: "+(win.sample ? win.sample.curves.length : 0)
                            }
                            Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; color: win.prefs.muted; text: win.asusStatus }
                            SectionLabel { prefs: win.prefs; label: "NOT YET IMPLEMENTED" }
                            Text { Layout.fillWidth: true; color: win.prefs.muted; wrapMode: Text.WordWrap; text: "GPU MUX / GPU power limits\nKeyboard RGB and per-key effects\nGame profiles and automatic app switching\nFixed RPM control\n\nThese require separate hardware capability checks and safe providers." }
                        }
                    }
                }
                Text { Layout.fillWidth: true; Layout.margins: 14; text: win.asusStatus+" · "+win.sensorStatus+(win.canChange?" · Local hardware":" · Read-only preview"); color: win.prefs.muted; font.pixelSize: 11; elide: Text.ElideRight }
            }
        }
    }
}
