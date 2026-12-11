.pragma library
.import "Format.js" as Format

// The windows block's rules: which windows it shows, in what order, how they group, which icon each
// gets, which window a click on a group goes to, what its card lists, and the words it shows. Plain
// JavaScript that touches no QML type, so tests/test_windows.py can run it with node.
// A window is { id, appId, title, focused, workspace, number, screens }: on sway its container id,
// its app id (or X11 class), its title, whether it has the focus, its workspace's name and number
// (-1 for none), and the screen that workspace is on; elsewhere the compositor's window list gives
// the same less the workspace. A position is an index into the list of windows.

// The scratchpad's workspace in sway's tree.
const SCRATCHPAD = "__i3_scratch";

// Glyphs of a Nerd Font, by their names on the Nerd Fonts cheat sheet (3.5.1).
const TERMINAL = 0xe795;        // nf-dev-terminal
const FIREFOX = 0xf269;         // nf-fa-firefox
const CHROME = 0xf268;          // nf-fa-chrome
const WEB = 0xf059f;            // nf-md-web
const DISCORD = 0xf1ff;         // nf-fa-discord
const SLACK = 0xf04b1;          // nf-md-slack
const TELEGRAM = 0xf2c6;        // nf-fa-telegram
const CHAT = 0xf0369;           // nf-md-message_text
const MATRIX = 0xf0628;         // nf-md-matrix
const TEAMS = 0xf02bb;          // nf-md-microsoft_teams
const VIDEO = 0xf0567;          // nf-md-video
const THUNDERBIRD = 0xf370;     // nf-linux-thunderbird
const MAIL = 0xf01ee;           // nf-md-email
const VSCODE = 0xf0a1e;         // nf-md-microsoft_visual_studio_code
const VSCODIUM = 0xf372;        // nf-linux-vscodium
const EMACS = 0xe632;           // nf-custom-emacs
const NEOVIM = 0xf36f;          // nf-linux-neovim
const VIM = 0xe7c5;             // nf-dev-vim
const INTELLIJ = 0xe7b5;        // nf-dev-intellij
const PYCHARM = 0xe877;         // nf-dev-pycharm
const SUBLIME = 0xe7aa;         // nf-dev-sublime
const TEXT = 0xf0dc8;           // nf-md-file_document_edit
const OBSIDIAN = 0xe6bb;        // nf-custom-obsidian
const MPV = 0xf36e;             // nf-linux-mpv
const VLC = 0xf057c;            // nf-md-vlc
const SPOTIFY = 0xf1bc;         // nf-fa-spotify
const FOLDER = 0xf024b;         // nf-md-folder
const GIMP = 0xf338;            // nf-linux-gimp
const INKSCAPE = 0xf33b;        // nf-linux-inkscape
const KRITA = 0xf33d;           // nf-linux-krita
const BLENDER = 0xf00ab;        // nf-md-blender_software
const OFFICE = 0xf376;          // nf-linux-libreoffice
const WRITER = 0xf37c;          // nf-linux-libreofficewriter
const CALC = 0xf378;            // nf-linux-libreofficecalc
const IMPRESS = 0xf37a;         // nf-linux-libreofficeimpress
const PDF = 0xf0226;            // nf-md-file_pdf_box
const STEAM = 0xf1b6;           // nf-fa-steam
const KEY = 0xf0306;            // nf-md-key
const VOLUME = 0xf057e;         // nf-md-volume_high

// An application's glyph by its app id or X11 class, in lower case.
const GLYPHS = {
    "org.wezfurlong.wezterm": TERMINAL,
    "foot": TERMINAL,
    "footclient": TERMINAL,
    "alacritty": TERMINAL,
    "kitty": TERMINAL,
    "com.mitchellh.ghostty": TERMINAL,
    "org.gnome.console": TERMINAL,
    "org.gnome.ptyxis": TERMINAL,
    "org.gnome.terminal": TERMINAL,
    "org.kde.konsole": TERMINAL,
    "xfce4-terminal": TERMINAL,
    "xterm": TERMINAL,
    "firefox": FIREFOX,
    "org.mozilla.firefox": FIREFOX,
    "firefox-esr": FIREFOX,
    "chromium": CHROME,
    "chromium-browser": CHROME,
    "google-chrome": CHROME,
    "brave-browser": WEB,
    "librewolf": WEB,
    "vivaldi-stable": WEB,
    "org.gnome.epiphany": WEB,
    "org.qutebrowser.qutebrowser": WEB,
    "discord": DISCORD,
    "vesktop": DISCORD,
    "slack": SLACK,
    "org.telegram.desktop": TELEGRAM,
    "telegramdesktop": TELEGRAM,
    "signal": CHAT,
    "element": MATRIX,
    "teams-for-linux": TEAMS,
    "zoom": VIDEO,
    "thunderbird": THUNDERBIRD,
    "org.mozilla.thunderbird": THUNDERBIRD,
    "org.gnome.evolution": MAIL,
    "org.gnome.geary": MAIL,
    "code": VSCODE,
    "code-oss": VSCODE,
    "code-url-handler": VSCODE,
    "codium": VSCODIUM,
    "vscodium": VSCODIUM,
    "emacs": EMACS,
    "neovide": NEOVIM,
    "gvim": VIM,
    "jetbrains-idea": INTELLIJ,
    "jetbrains-idea-ce": INTELLIJ,
    "jetbrains-pycharm": PYCHARM,
    "jetbrains-pycharm-ce": PYCHARM,
    "sublime_text": SUBLIME,
    "org.gnome.texteditor": TEXT,
    "org.gnome.gedit": TEXT,
    "gedit": TEXT,
    "org.kde.kate": TEXT,
    "org.xfce.mousepad": TEXT,
    "obsidian": OBSIDIAN,
    "mpv": MPV,
    "vlc": VLC,
    "org.videolan.vlc": VLC,
    "spotify": SPOTIFY,
    "org.gnome.nautilus": FOLDER,
    "thunar": FOLDER,
    "org.kde.dolphin": FOLDER,
    "pcmanfm": FOLDER,
    "pcmanfm-qt": FOLDER,
    "nemo": FOLDER,
    "gimp": GIMP,
    "gimp-2.10": GIMP,
    "org.gimp.gimp": GIMP,
    "inkscape": INKSCAPE,
    "org.inkscape.inkscape": INKSCAPE,
    "krita": KRITA,
    "org.kde.krita": KRITA,
    "blender": BLENDER,
    "libreoffice-startcenter": OFFICE,
    "soffice": OFFICE,
    "libreoffice-writer": WRITER,
    "libreoffice-calc": CALC,
    "libreoffice-impress": IMPRESS,
    "org.pwmt.zathura": PDF,
    "org.gnome.evince": PDF,
    "org.gnome.papers": PDF,
    "org.kde.okular": PDF,
    "steam": STEAM,
    "org.keepassxc.keepassxc": KEY,
    "keepassxc": KEY,
    "pavucontrol": VOLUME,
    "org.pulseaudio.pavucontrol": VOLUME
};

// The `windows.scope` token: "screen" for only the windows on the block's own screen, else "all".
function scope(value) {
    return value === "screen" ? "screen" : "all";
}

// The character with code point `code`, as a string.
function glyph(code) {
    if (code <= 0xffff) {
        return String.fromCharCode(code);
    }
    const rest = code - 0x10000;
    return String.fromCharCode(0xd800 + (rest >> 10), 0xdc00 + (rest & 0x3ff));
}

// How many characters `text` holds, a character above U+FFFF counted once.
function characters(text) {
    const value = typeof text === "string" ? text : "";
    let count = 0;
    for (let i = 0; i < value.length; i++) {
        const unit = value.charCodeAt(i);
        const next = i + 1 < value.length ? value.charCodeAt(i + 1) : 0;
        if (unit >= 0xd800 && unit <= 0xdbff && next >= 0xdc00 && next <= 0xdfff) {
            i++;
        }
        count++;
    }
    return count;
}

// A workspace's icon: its label as the workspaces block shows it (its name less its number), when
// that is one or two characters long; else "".
function workspaceIcon(name) {
    const label = Format.workspaceLabel(typeof name === "string" ? name : "");
    const count = characters(label);
    return count >= 1 && count <= 2 ? label : "";
}

// The `windows.icons` and `windows.glyphs` tokens as { glyphs, icons }: whether applications get
// glyphs at all (only `false` turns them off), and the icons map with its app ids in lower case,
// strings only.
function settings(icons, glyphs) {
    const own = {};
    if (icons && typeof icons === "object" && !Array.isArray(icons)) {
        Object.keys(icons).forEach(key => {
            if (typeof icons[key] === "string") {
                own[key.trim().toLowerCase()] = icons[key].trim();
            }
        });
    }
    return { "glyphs": glyphs !== false, "icons": own };
}

// An application's glyph under `set` (settings()): the icons token's, else the table's, matched
// without regard to case; "" for its own icon.
function appGlyph(appId, set) {
    const id = typeof appId === "string" ? appId.trim().toLowerCase() : "";
    const chosen = set && typeof set === "object" ? set : settings(null, true);
    if (id === "" || chosen.glyphs === false) {
        return "";
    }
    if (chosen.icons && Object.prototype.hasOwnProperty.call(chosen.icons, id)) {
        return chosen.icons[id];
    }
    return Object.prototype.hasOwnProperty.call(GLYPHS, id) ? glyph(GLYPHS[id]) : "";
}

// What stands for a window, as { kind, text }: its workspace's icon ("workspace"), else its
// application's glyph ("glyph"), else the application's own icon ("own") where `hasOwn` says it has
// one, else a mark with the first letter of `name`, its application's name ("letter").
function look(win, set, hasOwn, name) {
    const icon = workspaceIcon(win ? win.workspace : "");
    if (icon !== "") {
        return { "kind": "workspace", "text": icon };
    }
    const sign = appGlyph(win ? win.appId : "", set);
    if (sign !== "") {
        return { "kind": "glyph", "text": sign };
    }
    return hasOwn === true ? { "kind": "own", "text": "" } : { "kind": "letter", "text": initial(name) };
}

// Where a window stands: numbered workspaces first, by number; then those with a name only; the
// scratchpad last.
function rank(win) {
    if (win.workspace === SCRATCHPAD) {
        return [2, 0];
    }
    return win.number >= 0 ? [0, win.number] : [1, 0];
}

// `windows` by workspace (rank()), each workspace's windows in the order they came.
function ordered(windows) {
    const list = Array.isArray(windows) ? windows.filter(win => win && typeof win === "object") : [];
    return list.map((win, index) => ({ "win": win, "key": rank(win).concat([index]) }))
        .sort((a, b) => a.key[0] - b.key[0] || a.key[1] - b.key[1] || a.key[2] - b.key[2])
        .map(entry => entry.win);
}

// The windows of sway's tree (`swaymsg -t get_tree`), ordered(). The scratchpad's are on no screen.
function fromTree(tree) {
    const found = [];
    const visit = (node, workspace, output) => {
        if (!node || typeof node !== "object") {
            return;
        }
        const children = (Array.isArray(node.nodes) ? node.nodes : []).concat(Array.isArray(node.floating_nodes) ? node.floating_nodes : []);
        const space = node.type === "workspace" ? node : workspace;
        const screen = node.type === "output" ? node : output;
        if (space && children.length === 0 && (node.type === "con" || node.type === "floating_con")) {
            const props = node.window_properties && typeof node.window_properties === "object" ? node.window_properties : {};
            const name = String(space.name || "");
            found.push({
                "id": node.id,
                "appId": String(node.app_id || props.class || ""),
                "title": String(node.name || ""),
                "focused": node.focused === true,
                "workspace": name,
                "number": typeof space.num === "number" ? space.num : -1,
                "screens": name === SCRATCHPAD || !screen ? [] : [String(screen.name || "")]
            });
            return;
        }
        children.forEach(child => visit(child, space, screen));
    };
    visit(tree, null, null);
    return ordered(found);
}

// The list after a sway window event that needs no new look at the tree: `change` "focus" moves the
// focus to `container`, "title" gives it its new title. Null when the tree must be read again: any
// other change, or a container the list does not hold.
function patch(windows, change, container) {
    const list = Array.isArray(windows) ? windows : [];
    const id = container && typeof container === "object" ? container.id : undefined;
    const at = list.findIndex(win => win && win.id === id);
    if (at < 0 || (change !== "focus" && change !== "title")) {
        return null;
    }
    if (change === "focus") {
        return list.map((win, index) => Object.assign({}, win, { "focused": index === at }));
    }
    return list.map((win, index) => index === at ? Object.assign({}, win, { "title": String(container.name || "") }) : win);
}

// The sway command that goes to the window with container `id`; "" for no id.
function focusCommand(id) {
    return typeof id === "number" && isFinite(id) && id >= 0 && Math.floor(id) === id ? "[con_id=" + id + "] focus" : "";
}

// The icons the block shows, in order: [{ appId, workspace, members, gapAfter }], `members` the
// positions of the windows behind each icon, `gapAfter` true where the next icon is another
// workspace's. Windows keep their order. Grouped, the windows of one application on one workspace
// share the icon of the first of them; a window without an app id stays on its own. With scope
// "screen", only windows on the screen called `screenName`.
// What names a window for as long as it lives: its id, or failing one its place in the list.
function windowKey(win, position) {
    return String(win && win.id !== undefined && win.id !== null ? win.id : "#" + position);
}

function arrange(windows, scopeName, screenName, group) {
    const icons = [];
    const byApp = {};
    (Array.isArray(windows) ? windows : []).forEach((win, position) => {
        const appId = win && typeof win.appId === "string" ? win.appId : "";
        const workspace = win && typeof win.workspace === "string" ? win.workspace : "";
        const screens = win && Array.isArray(win.screens) ? win.screens : [];
        if (scopeName === "screen" && screens.indexOf(screenName) < 0) {
            return;
        }
        const key = workspace + "\n" + appId;
        if (group && appId !== "" && byApp[key]) {
            byApp[key].members.push(position);
            return;
        }
        const grouping = group && appId !== "";
        const icon = { "key": grouping ? "g" + key : "w" + windowKey(win, position), "appId": appId, "workspace": workspace,
                       "members": [position], "gapAfter": false };
        icons.push(icon);
        if (appId !== "") {
            byApp[key] = icon;
        }
    });
    icons.forEach((icon, index) => {
        icon.gapAfter = index + 1 < icons.length && icons[index + 1].workspace !== icon.workspace;
    });
    return icons;
}

// The member a click on an icon goes to, as an index into `active`, which says of each member
// whether it is the active window: the one after the active member, round to the first, or the
// first while none is active. -1 for an icon with no members.
function pick(active) {
    const count = Array.isArray(active) ? active.length : 0;
    if (count === 0) {
        return -1;
    }
    const current = active.indexOf(true);
    return current < 0 ? 0 : (current + 1) % count;
}

// The lines of the card: every window, as { position }, each run of windows on one workspace under
// a heading { number, label }: the workspace's number, or "Scratchpad", and its label, as the
// workspaces block shows them. Windows on no workspace have no heading.
function cardLines(windows) {
    const lines = [];
    let last = "";
    (Array.isArray(windows) ? windows : []).forEach((win, position) => {
        const workspace = win && typeof win.workspace === "string" ? win.workspace : "";
        if (workspace !== "" && workspace !== last) {
            const scratch = workspace === SCRATCHPAD;
            lines.push({
                "key": "h" + workspace,
                "number": scratch ? "Scratchpad" : typeof win.number === "number" && win.number >= 0 ? String(win.number) : "",
                "label": scratch ? "" : Format.workspaceLabel(workspace)
            });
        }
        last = workspace;
        lines.push({ "key": "w" + windowKey(win, position), "position": position });
    });
    return lines;
}

// An application's name: its desktop entry's, else the last part of a reverse-DNS app id
// ("org.example.Editor" is "Editor"), else the app id itself.
function appName(appId, entryName) {
    const named = typeof entryName === "string" ? entryName.trim() : "";
    if (named !== "") {
        return named;
    }
    const id = typeof appId === "string" ? appId.trim() : "";
    return /^[A-Za-z][\w-]*(\.[A-Za-z][\w-]*){2,}$/.test(id) ? id.slice(id.lastIndexOf(".") + 1) : id;
}

// The letter on the mark of an application without an icon: the first letter (one with capitals)
// or digit of its name, in capitals, else its first character, else "?".
function initial(name) {
    const text = typeof name === "string" ? name.trim() : "";
    const found = text.split("").find(c => /[0-9]/.test(c) || c.toLowerCase() !== c.toUpperCase());
    return (found || text.charAt(0) || "?").toUpperCase();
}

// What the block's label says: the title of the window under the pointer (its application's name
// when it has no title), else the active window's application, else `fallback`.
// `hovered` is { title, name } or null; `active` is a name, "" for none.
function caption(hovered, active, fallback) {
    if (hovered) {
        return String(hovered.title || "").trim() || String(hovered.name || "") || fallback;
    }
    return active || fallback;
}

// Every window as the IPC target's list() prints it: JSON [{ position, appId, title, active,
// workspace }], numbered from 1 in the list's order; `workspace` is "" off sway.
function listing(windows) {
    return JSON.stringify((Array.isArray(windows) ? windows : []).map((win, index) => ({
        "position": index + 1,
        "appId": String(win.appId || ""),
        "title": String(win.title || ""),
        "active": win.focused === true,
        "workspace": String(win.workspace || "")
    })));
}

// Why `position` names none of `count` windows, or "" when it names one; positions count from 1.
function refusal(position, count) {
    if (typeof position !== "number" || !isFinite(position) || Math.floor(position) !== position) {
        return "not a position";
    }
    if (count === 0) {
        return "no windows";
    }
    return position < 1 || position > count ? "positions run from 1 to " + count : "";
}
