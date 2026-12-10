// Canonical copy shared by every LCARS config through symlinks (bin/sync-common.sh). Edit only this file.
pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Design tokens of the active theme. Reloads when the generated file changes.
// color(), role(), font() and geometry() always return a usable value, even when the file is missing.
Singleton {
    id: root

    // LCARS_THEME_JSON points the shell at another theme.json without switching themes (development only).
    readonly property string path: Quickshell.env("LCARS_THEME_JSON") || (Quickshell.env("HOME") + "/.config/themes/active/generated/theme.json")
    property var tokens: ({})
    // Counts token loads. Whatever shows a file from the theme's generated/ directory puts this in
    // its source, so the file is read again when the theme changes under the same path.
    property int revision: 0

    readonly property var fallback: ({
        "role": {
            "bg": "#000000",
            "text_body": "#f5f6fa",
            "text_dim": "#52526a"
        },
        "font": {
            "display": "Antonio",
            "body": "Fira Sans Condensed",
            "mono_nerd": "JetBrainsMono Nerd Font",
            "size_bar": 24,
            "size_label": 20,
            "size_body": 14,
            "size_title": 13
        },
        "geometry": {
            "h": 36,
            "W": 192,
            "R": 128,
            "r": 64,
            "g": 6,
            "G": 6,
            "pill_h": 52,
            "radius": 12,
            "border": 2
        }
    })

    // Antonio when installed, else the body face. Frame text uses this family.
    readonly property string displayFamily: Qt.fontFamilies().includes(font("display")) ? font("display") : font("body")
    // Family that renders the workspace-icon glyphs.
    readonly property string nerdFamily: font("mono_nerd")

    readonly property var blockRotation: ["orange", "butterscotch", "violet", "lilac"]
    readonly property var sideRotation: ["barley", "violet", "lilac", "mauve"]

    function lookup(group, name, defaultValue) {
        const value = tokens[group] ? tokens[group][name] : undefined;
        if (value !== undefined) {
            return value;
        }
        const alt = fallback[group] ? fallback[group][name] : undefined;
        return alt !== undefined ? alt : defaultValue;
    }

    function color(name) {
        const value = tokens.color ? tokens.color[name] : undefined;
        return value !== undefined ? value : "#808080";
    }

    function role(name) {
        return lookup("role", name, "#808080");
    }

    function font(name) {
        return lookup("font", name, "sans-serif");
    }

    function geometry(name) {
        return lookup("geometry", name, 0);
    }

    // Colour of the index-th block along a header or footer bar.
    function blockColor(index) {
        return color(blockRotation[index % blockRotation.length]);
    }

    // Frame text a theme may replace (`labels` in tokens.json), else the caller's own wording.
    function label(name, fallback) {
        return lookup("labels", name, fallback);
    }

    // The name shown for this machine wherever the frames and the lock screen show one: the `host`
    // label when it is set, for example to keep the real name out of a screenshot, else `real`.
    function hostName(real) {
        return label("host", "") || real;
    }

    // What a theme hangs in its wallpaper (`wallpaper` in tokens.json): `ship` names a drawing,
    // and the ship_* entries place it (see Modules/WallpaperView.qml).
    function wallpaper(name, fallback) {
        return lookup("wallpaper", name, fallback);
    }

    // A block title a theme renames (`relabel` in tokens.json, keyed by the upper-case original).
    function relabel(text) {
        return lookup("relabel", String(text).toUpperCase(), text);
    }

    // Text drawn on a sidebar block: black on the flat fills, the theme's `text_on_block` where
    // blocks are dark panels.
    readonly property color blockInk: lookup("role", "text_on_block", role("text_on_color"))
    // Themes with the `conduit` geometry token draw pipes and bare screens in place of flat fills.
    readonly property bool conduit: geometry("conduit") > 0
    // Themes whose blocks are dark outlined panels that hold their content, in place of solid fills
    // with the content beside them: every conduit theme, and any theme that sets the `panels`
    // geometry token.
    readonly property bool panels: conduit || geometry("panels") > 0
    // Themes whose small shapes (title tabs, day cells, list rows, the search field) are dark outlined
    // plates, and whose bars are segmented, in place of solid pills: every theme with panels, and any
    // theme that sets the `plates` geometry token.
    readonly property bool plates: panels || geometry("plates") > 0
    // The pipes' own colour; what glows at their joints is each piece's frame colour.
    readonly property color metal: lookup("role", "conduit", "#3a3f3c")

    // Colour of the index-th block down a sidebar.
    function sideColor(index) {
        return color(sideRotation[index % sideRotation.length]);
    }

    // Re-reads the token file; needed when the `active` symlink is retargeted, which the inode watch misses.
    function reload() {
        themeFile.reload();
    }

    FileView {
        id: themeFile

        path: root.path
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.tokens = JSON.parse(text());
                root.revision++;
            } catch (e) {
                console.warn("Theme: invalid " + root.path + ": " + e);
            }
        }
    }
}
