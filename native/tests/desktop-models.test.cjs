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

for (const filename of ['DockMotion.js', 'EnergyPolicy.js', 'ThemeIdentity.js', 'WallpaperPolicy.js', 'WidgetRegistry.js', 'WindowModel.js']) {
    test(`${filename} self-test`, () => {
        const report = loadModel(filename).selfTest();
        assert.ok(report.total > 0);
        assert.equal(report.passed, report.total);
    });
}
