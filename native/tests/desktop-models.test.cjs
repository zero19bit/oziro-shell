const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const vm = require('node:vm');

function loadModel(filename) {
    const source = fs.readFileSync(path.join(__dirname, '..', filename), 'utf8');
    const context = vm.createContext({});
    vm.runInContext(source, context, {filename});
    return context;
}

const launcher = loadModel('LauncherModel.js');
const terminal = {id: 'foot', name: 'Terminal', genericName: 'Terminal emulator', categories: ['System'], keywords: ['shell']};
const editor = {id: 'editor', name: 'Text Editor', genericName: 'Editor', categories: ['Utility'], keywords: ['text']};
const catalog = [terminal, editor];

test('launcher filters desktop entry categories and matches multiple case-insensitive terms', () => {
    const system = launcher.categories.find(category => category.label === 'System');
    assert.deepEqual(Array.from(launcher.filter(catalog, '  SHELL term ', system)), [terminal]);
    assert.deepEqual(Array.from(launcher.filter(catalog, 'editor', system)), []);
    assert.deepEqual(Array.from(launcher.filter(catalog, 'editor', launcher.categories[0])), [editor]);
});

test('launcher retains pin and recency order with missing entries ignored', () => {
    assert.deepEqual(Array.from(launcher.orderById(catalog, ['editor', 'gone', 'foot'])), [editor, terminal]);
    assert.deepEqual(Array.from(launcher.recordRecent(['editor', 'foot'], 'foot')), ['foot', 'editor']);
    assert.equal(launcher.recordRecent(Array.from({length: 12}, (_, id) => String(id)), 'foot').length, 12);
});

test('dock reordering moves a pin without losing other pinned applications', () => {
    const pins = ['editor', 'foot', 'browser'];
    assert.deepEqual(Array.from(launcher.reorderPin(pins, 'editor', 2)), ['foot', 'browser', 'editor']);
    assert.deepEqual(Array.from(launcher.reorderPin(pins, 'browser', -9)), ['browser', 'editor', 'foot']);
    assert.equal(launcher.reorderPin(pins, 'editor', -1), pins);
    assert.equal(launcher.reorderPin(pins, 'missing', 1), pins);
    assert.equal(launcher.reorderPin(pins, 'editor', 0.5), pins);
});

test('workspace names support Persian and reject control characters', () => {
    const model = loadModel('WindowModel.js');
    assert.equal(model.workspaceName('  آزمایشگاه  '), 'آزمایشگاه');
    assert.equal(model.workspaceName('   '), '');
    assert.equal(model.workspaceName('invalid\nname'), null);
    assert.equal(model.workspaceName('x'.repeat(41)), null);
});

test('window focus updates preserve the floating state', () => {
    const model = loadModel('WindowModel.js');
    const old = model.snapshot([], [
        {id: 1, workspace_id: 8, is_focused: true, is_floating: true},
        {id: 2, workspace_id: 8, is_floating: false},
    ]);
    assert.equal(model.focus(old, 2)[0].is_floating, true);
    assert.equal(model.update(old, {id: 2, workspace_id: 8, is_focused: true})[0].is_floating, true);
    assert.notEqual(model.snapshot(old, [old[0], {...old[1], is_floating: true}]), old);
});

test('monitor computes rates only from matching, monotonic counters', () => {
    const monitor = loadModel('MonitorModel.js');
    const previous = {time: 10, network: {eth0: [10, 12], eth1: [200, 200], gone: [5, 5]}};
    const current = {time: 12, network: {eth0: [14, 18], eth1: [0, 0], new: [200, 400]}};
    assert.deepEqual(Array.from(monitor.rates(previous, current, 'network')), [2, 3]);
    assert.equal(monitor.rates(null, current, 'network'), null);
    assert.equal(monitor.rates(current, previous, 'network'), null);
});

test('monitor does not attribute CPU ticks to a reused process ID', () => {
    const monitor = loadModel('MonitorModel.js');
    const previous = [{pid: 12, start: 5, ticks: 2}, {pid: 13, start: 8, ticks: 10}];
    const current = [{pid: 12, start: 7, ticks: 55}, {pid: 13, start: 8, ticks: 60}];
    assert.equal(monitor.processes(current, previous, 2, 100)[0].cpu, -1);
    assert.equal(monitor.processes(current, previous, 2, 100)[1].cpu, 25);
});

test('settings directory searches both languages and keeps all sections accessible', () => {
    const directory = loadModel('SettingsDirectory.js');
    assert.equal(directory.sections.length, 23);
    assert.deepEqual(Array.from(directory.filter('  driver ')), []);
    assert.equal(directory.filter(' صفحه کلید ')[0][0], 'Keyboard');
    assert.equal(directory.filter('scroll tap')[0][0], 'Mouse and Touchpad');
    assert.equal(directory.title('Appearance', true), 'ظاهر');
});

test('portable themes round trip without local file paths or executable settings', () => {
    const model = loadModel('AppearanceProfile.js');
    const text = model.encode('cyber', '#9bd0c3', 'serif', 'compact',
        {enabled: true, mode: 'image', path: '/home/user/photo.png', color: '#102629', preset: 'auto', fit: 'cover'});
    const profile = model.parse(text);
    assert.ok(profile);
    assert.equal(profile.font, 'serif');
    assert.equal(profile.wallpaper.mode, 'solid');
    assert.equal(profile.wallpaper.path, undefined);
    assert.equal(model.parse(JSON.stringify({...profile, script: 'anything'})), null);
    assert.equal(model.parse(JSON.stringify({...profile, wallpaper: {...profile.wallpaper, mode: 'https://example.test'}})), null);
    assert.equal(model.parse(' '.repeat(4100)), null);
});

for (const filename of ['DockMotion.js', 'EnergyPolicy.js', 'ThemeIdentity.js', 'WallpaperPolicy.js', 'WidgetRegistry.js', 'WindowModel.js']) {
    test(`${filename} self-test`, () => {
        const report = loadModel(filename).selfTest();
        assert.ok(report.total > 0);
        assert.equal(report.passed, report.total);
    });
}
