//@ pragma IconTheme Papirus-Dark
import Quickshell
import Quickshell.Io
import QtQuick
import "Frame"
import "Popups"
import "Modules/AgentWindow.js" as AgentWindow

ShellRoot {
    id: root

    property bool frameVisible: true
    property string layout: "auto"
    // Made at start, so the timers' IPC targets are there and a saved run ends on time without a timer block.
    readonly property var timer: TimerState
    // Made at start, so the stopwatch's IPC target is there and a saved count goes on without a stopwatch block.
    readonly property var stopwatch: StopwatchState
    // Made at start, so the backlight's IPC target is there without a backlight block.
    readonly property var backlight: BacklightState
    // Made at start, so the window list fills in time and its IPC target is there without a windows block.
    readonly property var windows: WindowList

    function leftSurfaces() {
        return surfaces.instances.filter(s => s.isLeft);
    }

    // Surfaces of the screen that owns focus (the first screen when none does).
    function focusedSurface() {
        return surfaces.instances.find(s => s.ownsFocus) ?? surfaces.instances[0] ?? null;
    }

    function focusedLauncher() {
        return focusedSurface()?.launcher ?? null;
    }

    function hideLaunchers() {
        surfaces.instances.forEach(s => s.launcher.hide());
    }

    function showLauncher() {
        Menus.close();
        const target = focusedLauncher();
        surfaces.instances.filter(s => s.launcher !== target).forEach(s => s.launcher.hide());
        target?.show();
        return target;
    }

    // Opens command menu `name` on the screen that owns focus, in place of the launcher.
    function openMenu(name) {
        hideLaunchers();
        Menus.open(name, focusedSurface()?.screen ?? null);
    }

    function toggleMenu(name) {
        if (Menus.shown === name) {
            Menus.close(name);
        } else {
            openMenu(name);
        }
    }

    Variants {
        id: surfaces

        model: Quickshell.screens
        delegate: FrameSurfaces {
            required property var modelData

            screen: modelData
            artVisible: root.frameVisible
            layoutMode: root.layout
        }
    }

    // The reload command of this config's sway-themectl process: after a theme switch, colours follow the new `active` target.
    // Targets that show and hide something call it open and close: `qs ipc` takes `show` for its own.
    IpcHandler {
        target: "theme"

        function reload(): void {
            Theme.reload();
        }
    }

    IpcHandler {
        target: "frame"

        function toggle(): void {
            root.frameVisible = !root.frameVisible;
        }

        // "auto" picks the frame per screen; "away" previews the single-screen frame on the leftmost one.
        function layout(mode: string): string {
            if (mode !== "auto" && mode !== "away") {
                return "unknown layout '" + mode + "'";
            }
            root.layout = mode;
            return "";
        }

        function open(): void {
            root.frameVisible = true;
        }

        function close(): void {
            root.frameVisible = false;
        }

        // JSON: for each screen, the pixels of its width and of its height that programs other than
        // the frame have reserved; "" until sway has sized the frame's probes. sway-themectl asks
        // this to tell of another bar (`taken` under [frame] in theme.toml).
        function taken(): string {
            const all = surfaces.instances;
            return all.length > 0 && all.every(s => s.measured) ? JSON.stringify(all.map(s => s.taken)) : "";
        }
    }

    IpcHandler {
        target: "tribute"

        function open(): void {
            root.leftSurfaces().forEach(s => s.tribute.show());
        }

        function close(): void {
            root.leftSurfaces().forEach(s => s.tribute.hide());
        }
    }

    IpcHandler {
        target: "clock"

        function toggle(): void {
            PopupState.toggle("clock");
        }

        function open(): void {
            PopupState.show("clock");
        }

        function close(): void {
            PopupState.hide("clock");
        }
    }

    IpcHandler {
        target: "weather"

        function toggle(): void {
            PopupState.toggle("weather");
        }

        function open(): void {
            PopupState.show("weather");
        }

        function close(): void {
            PopupState.hide("weather");
        }
    }

    // The to-do list and its window: qs ipc -c lcars call todo add "text", and so on.
    IpcHandler {
        target: "todo"

        function toggle(): void {
            PopupState.toggle("todo");
        }

        function open(): void {
            PopupState.show("todo");
        }

        function close(): void {
            PopupState.hide("todo");
        }

        // "" when added, else why not.
        function add(text: string): string {
            return TodoList.add(text) ? "" : "nothing to add";
        }

        // Checks off item `number`, counted from 1 as list() prints them.
        function done(number: int): string {
            if (number < 1 || number > TodoList.items.length) {
                return "no item " + number;
            }
            TodoList.done(number - 1);
            return "";
        }

        // Checks off the first item whose text is exactly `text`, whatever its number is by now.
        function remove(text: string): string {
            const at = TodoList.items.indexOf(TodoList.clean(text));
            if (at < 0) {
                return "no such item";
            }
            TodoList.done(at);
            return "";
        }

        function undo(): string {
            return TodoList.undo() ? "" : "nothing to undo";
        }

        // Marks item `number` as the one the block shows, or clears its mark.
        function mark(number: int): string {
            if (number < 1 || number > TodoList.items.length) {
                return "no item " + number;
            }
            TodoList.mark(number - 1);
            return "";
        }

        // One line per item, numbered from 1; the marked one has a star after its number.
        function list(): string {
            return TodoList.items.map((item, i) => (i + 1) + (i === TodoList.marked ? " * " : " ") + item).join("\n");
        }
    }

    // qs ipc -c lcars call popups debug: which card is open and every registered anchor block.
    // pin <kind> opens a card and pins it, unpin <kind> closes a pinned one, pinned lists the pinned kinds as JSON.
    // move <kind> <x> <y> and where <kind>: see below. Kinds: clock, weather, todo, agents, windows, meters.
    IpcHandler {
        target: "popups"

        // "" when pinned, else why not.
        function pin(kind: string): string {
            if (kind === "meters") {
                // A meter's card that is open is the one to pin. With none open, the first meters block
                // of the layout that has something to show opens its own; the newest is listed first.
                if (PopupState.blocks("meters").some(b => b.shownKey !== "")) {
                    PopupState.setPinned("meters", true);
                    return "";
                }
                const block = PopupState.blocks("meters").slice().reverse().find(b => b.metrics.length > 0);
                if (!block) {
                    return "no meters block";
                }
                block.pin();
                return "";
            }
            return PopupState.pin(kind) ? "" : "no card '" + kind + "'";
        }

        function unpin(kind: string): void {
            if (kind === "meters" && PopupState.isPinned(kind)) {
                PopupState.blocks(kind).forEach(block => block.hide());
            } else {
                PopupState.unpin(kind);
            }
        }

        function pinned(): string {
            return JSON.stringify(PopupState.pinned);
        }

        // Moves a pinned card so that its top left lies at (x, y) in the desktop's coordinates,
        // onto another screen or across a seam, or as near as it may lie. "" when moved, else why not.
        function move(kind: string, x: int, y: int): string {
            return PopupState.moveCard(kind, x, y);
        }

        // JSON: whether the card is pinned and moved, and for each screen that shows it, the card's
        // box on the desktop.
        function where(kind: string): string {
            return JSON.stringify(PopupState.where(kind));
        }

        function debug(): string {
            const entries = PopupState.entries.map(e => ({
                "kind": e.kind,
                "alive": PopupState.alive(e.item),
                "screen": PopupState.alive(e.item) ? (e.item.screen ? e.item.screen.name : "null") : "dead"
            }));
            const anchors = Quickshell.screens.map(s => s.name + ":" + (PopupState.anchorOn("weather", s) ? "ok" : "none"));
            return JSON.stringify({ "shown": PopupState.shown, "pinned": PopupState.pinned, "entries": entries, "anchors": anchors });
        }
    }

    // qs ipc -c lcars call agents toggle: the agents block's card, open or shut.
    // agents focus <name or pid>: goes to that session's window; "" when sway is asked, else why not.
    IpcHandler {
        target: "agents"

        function toggle(): void {
            PopupState.toggle("agents");
        }

        function focus(who: string): string {
            const block = PopupState.blocks("agents")[0];
            if (!block) {
                return "no agents block";
            }
            const picked = AgentWindow.pick(block.sessions, who);
            return picked.session ? block.goTo(picked.session) : picked.reason;
        }
    }

    // qs ipc -c lcars call battery toggle: the battery block's card, open or shut.
    IpcHandler {
        target: "battery"

        function toggle(): void {
            if (PopupState.isOpen("battery") || PopupState.blocks("battery").some(block => block.present)) {
                PopupState.toggle("battery");
            }
        }
    }

    // qs ipc -c lcars call units refresh: every units block asks again now. units get: what the
    // newest one holds, the JSON of bin/lcars-units, or null without one. Here for the reason the
    // meters target is.
    IpcHandler {
        target: "units"

        function refresh(): string {
            const blocks = PopupState.blocks("units");
            blocks.forEach(block => block.refresh());
            return blocks.length > 0 ? "" : "no units block";
        }

        function get(): string {
            return JSON.stringify(PopupState.blocks("units")[0]?.told ?? null);
        }
    }

    // qs ipc -c lcars call updates get: what the newest updates block holds, the JSON of
    // bin/lcars-updates, or null without one. updates refresh: every updates block has the helper
    // look now. updates toggle, open, close: the card.
    IpcHandler {
        target: "updates"

        function get(): string {
            return JSON.stringify(PopupState.blocks("updates")[0]?.told ?? null);
        }

        function refresh(): string {
            const blocks = PopupState.blocks("updates");
            blocks.forEach(block => block.refresh(true));
            return blocks.length > 0 ? "" : "no updates block";
        }

        function toggle(): void {
            PopupState.toggle("updates");
        }

        function open(): void {
            PopupState.show("updates");
        }

        function close(): void {
            PopupState.hide("updates");
        }
    }

    // qs ipc -c lcars call phone get: what the newest phone block holds, the JSON of bin/lcars-phone
    // with the phone it shows as `shown`, or null without one. phone ring|ping <name or id>: "" once
    // asked, else why not; an empty name means the phone the block shows. phone toggle: its card.
    // phone lock|mount|play|previous|next <name or id>, and phone dismiss <name or id> <notification
    // id>, alike; mount opens the phone's files once they are mounted.
    IpcHandler {
        target: "phone"

        function get(): string {
            const block = PopupState.blocks("phone")[0];
            return JSON.stringify(block ? Object.assign({}, block.told ?? {}, { "shown": block.phone?.id ?? null }) : null);
        }

        function ring(who: string): string {
            return PopupState.blocks("phone")[0]?.actOn("ring", who) ?? "no phone block";
        }

        function ping(who: string): string {
            return PopupState.blocks("phone")[0]?.actOn("ping", who) ?? "no phone block";
        }

        function lock(who: string): string {
            return PopupState.blocks("phone")[0]?.actOn("lock", who) ?? "no phone block";
        }

        function mount(who: string): string {
            return PopupState.blocks("phone")[0]?.actOn("mount", who) ?? "no phone block";
        }

        function play(who: string): string {
            return PopupState.blocks("phone")[0]?.actOn("play", who) ?? "no phone block";
        }

        function previous(who: string): string {
            return PopupState.blocks("phone")[0]?.actOn("previous", who) ?? "no phone block";
        }

        function next(who: string): string {
            return PopupState.blocks("phone")[0]?.actOn("next", who) ?? "no phone block";
        }

        function dismiss(who: string, note: string): string {
            return PopupState.blocks("phone")[0]?.actOn("dismiss", who, note) ?? "no phone block";
        }

        function toggle(): void {
            PopupState.toggle("phone");
        }

        function open(): void {
            PopupState.show("phone");
        }

        function close(): void {
            PopupState.hide("phone");
        }
    }

    // qs ipc -c lcars call meters open cpu|mem|temp|gpu|load, and close. The target lives here, not in the
    // meters block: a layout may show that block on more than one sidebar, and a target can have
    // only one handler.
    IpcHandler {
        target: "meters"

        function open(metric: string): void {
            const blocks = PopupState.blocks("meters");
            const target = blocks.find(block => block.metrics.some(m => m.key === metric)) ?? blocks[0];
            if (target) {
                blocks.filter(block => block !== target).forEach(block => block.hide());     // one card at a time
                target.show(metric);
            }
        }

        function close(): void {
            PopupState.blocks("meters").forEach(block => block.hide());
        }
    }

    IpcHandler {
        target: "launcher"

        function toggle(): void {
            if (surfaces.instances.some(s => s.launcher.shown)) {
                root.hideLaunchers();
            } else {
                root.showLauncher();
            }
        }

        function open(): void {
            root.showLauncher();
        }

        function close(): void {
            root.hideLaunchers();
        }

        // Shows the launcher with `text` typed in; returns the top ten matches as JSON [{ name, score }].
        function query(text: string): string {
            const launcher = root.showLauncher();
            if (!launcher) {
                return "[]";
            }
            launcher.setQuery(text);
            return JSON.stringify(launcher.results.slice(0, 10).map(r => ({
                "name": r.name,
                "score": Math.round(r.score * 10) / 10
            })));
        }
    }

    IpcHandler {
        target: "power"

        function open(): void {
            root.openMenu("power");
        }

        function close(): void {
            Menus.close("power");
        }

        function toggle(): void {
            root.toggleMenu("power");
        }
    }

    IpcHandler {
        target: "screenshot"

        function open(): void {
            root.openMenu("screenshot");
        }

        function close(): void {
            Menus.close("screenshot");
        }

        function toggle(): void {
            root.toggleMenu("screenshot");
        }
    }

    IpcHandler {
        target: "clipboard"

        function open(): void {
            root.openMenu("clipboard");
        }

        function close(): void {
            Menus.close("clipboard");
        }

        function toggle(): void {
            root.toggleMenu("clipboard");
        }
    }

    IpcHandler {
        target: "emoji"

        function open(): void {
            root.openMenu("emoji");
        }

        function close(): void {
            Menus.close("emoji");
        }

        function toggle(): void {
            root.toggleMenu("emoji");
        }
    }

    // qs ipc -c lcars call themes open, close, toggle, and rows: the rows the themes page shows now,
    // filtered as typed, as JSON [{ theme, active, colors }]; [] while it is closed or still reading.
    IpcHandler {
        target: "themes"

        function open(): void {
            root.openMenu("themes");
        }

        function close(): void {
            Menus.close("themes");
        }

        function toggle(): void {
            root.toggleMenu("themes");
        }

        function rows(): string {
            const page = surfaces.instances.map(s => s.commandMenu).find(m => m.name === "themes");
            return JSON.stringify((page?.results ?? []).map(r => ({
                "theme": r.entry.id,
                "active": r.entry.active,
                "colors": r.entry.chips
            })));
        }
    }

    // qs ipc -c lcars call run open, close, and toggle: the run page. run type <text>: opens it with
    // that text typed. run start <text>: runs a command as the page does, apart from the frame.
    // run rows: what the open page lists now, filtered as typed, as JSON [{ command, state, kind }],
    // where kind is typed, running, or earlier; [] while it is closed.
    IpcHandler {
        target: "run"

        function open(): void {
            root.openMenu("run");
        }

        function close(): void {
            Menus.close("run");
        }

        function toggle(): void {
            root.toggleMenu("run");
        }

        function type(text: string): void {
            root.hideLaunchers();
            Menus.open("run", root.focusedSurface()?.screen ?? null, text);
        }

        function start(text: string): string {
            if (text.trim() === "") {
                return "nothing to run";
            }
            Quickshell.execDetached([Menus.bin + "lcars-run", "start", "--", text]);
            return "";
        }

        function rows(): string {
            const page = surfaces.instances.map(s => s.commandMenu).find(m => m.name === "run");
            return JSON.stringify((page?.results ?? []).map(r => ({
                "command": r.name,
                "state": r.genericName,
                "kind": r.id === "typed" ? "typed" : r.id.startsWith("running:") ? "running" : "earlier"
            })));
        }
    }

    // Every call returns the effective settings as JSON, or an "error: ..." line when refused.
    IpcHandler {
        target: "fx"

        function preset(name: string): string {
            return Fx.setPreset(name) ? Fx.snapshot() : "error: unknown preset '" + name + "'";
        }

        function toggle(): string {
            Fx.toggle();
            return Fx.snapshot();
        }

        function set(name: string, value: string): string {
            const error = Fx.setValue(name, value);
            return error === "" ? Fx.snapshot() : "error: " + error;
        }

        function get(): string {
            return Fx.snapshot();
        }

        function alert(): void {
            Alert.raise();
        }

        function ack(): void {
            Alert.acknowledge();
        }
    }
}
