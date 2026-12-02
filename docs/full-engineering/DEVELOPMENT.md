# Developing Oziro Full

Base changes on `festival-full` in a separate worktree. Put system protocol and state parsing in the provider modules, presentation in QML views, and persistent preference normalization in `Preferences.qml`. Add packaged runtime assets to `native/runtime-files.sh`. Start an isolated preview before opening the native shell in a desktop already running a panel.

## Extension formats

Open Widgets → Manage and paste a local version 1 definition.

```json
{"version":1,"id":"user-power-summary","title":"Power summary","type":"battery"}
```

The only keys are `version`, `id`, `title` and `type`. A custom ID starts with `user-` and contains up to 32 following lowercase letters, digits or hyphens. The title is at most 48 characters. Known types are `clock`, `battery`, `audio` and `memory`. Input is at most 512 characters and the registry supports four custom cards. Install, remove, enable and reorder are managed through the registry. Widgets inherit the corresponding fixed data source. They receive no process, filesystem or network execution capability.

Theme Studio accepts the following data format.

```json
{
  "version": 1,
  "theme": "cyber",
  "accent": "#9bd0c3",
  "font": "system",
  "style": "rounded",
  "wallpaper": {"enabled": true, "mode": "builtin", "preset": "aurora", "color": "#102629", "fit": "cover"}
}
```

Appearance profiles accept the five preset IDs in `ThemeIdentity.js`, four font choices and two component styles. Wallpaper assets use the bundled preset catalog or a solid color. The editor limits documents to 4,096 characters. The live settings schema adds `appearanceFont`, `componentStyle`, `interfaceLanguage` and `completedWelcome` as optional version 1 fields. Older preference files retain their existing fields and defaults.

## IPC

```bash
quickshell -p "$PWD/native" ipc call oziroMenu open workspaces
quickshell -p "$PWD/native" ipc call oziroMenu open monitor
quickshell -p "$PWD/native" ipc call oziroDev revision
quickshell -p "$PWD/native" ipc call oziroWorkspace rename WORKSPACE_ID Lab
```

Use `niri msg --json workspaces` and `niri msg --json windows` to obtain IDs. `oziroWorkspace move WINDOW_ID WORKSPACE_ID` and `arrange WINDOW_ID float|center` enqueue only typed requests. A true return value means the shell accepted the request. Read Niri state for confirmation.

## Checks

```bash
bash native/audit-check.sh
python -B -m unittest discover -s native/tests -p 'test_*.py'
node --test native/tests/desktop-models.test.cjs
niri validate --config native/nested-preview.kdl
niri validate --config native/session-candidate.kdl
```

The GitHub workflow starts Niri and Quickshell on an isolated Xvfb display and collects raw logs, performance samples and screenshots. Test changes with distinct fixture data and preserve unavailable states. Network, power, package, display and notification tests keep host services outside their fixture boundary. [Wayland workflow](https://github.com/zero19bit/oziro-shell/actions/workflows/festival-wayland.yml?query=branch%3Afestival-full)
