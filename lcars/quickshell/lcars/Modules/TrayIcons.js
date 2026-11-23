.pragma library
.import Quickshell as Quickshell

// Outside the shell directory, so addressed absolutely: Quickshell blackholes relative escapes.
// The set's badges are built for each theme from templates/tray/, in its own colours; a badge of
// your own is an SVG in the overlay's assets/tray/.
const active = "file://" + Quickshell.Quickshell.env("HOME") + "/.config/themes/active/";
const builtDir = active + "generated/tray/";
const ownDir = active + "assets/tray/";
const built = ["audio", "bluetooth", "chat", "discord", "generic", "input", "network", "slack", "teams"];

// Ordered rules: the first rule with a keyword found in the item's id or title wins. `badge`
// names a badge, one of `built` or an SVG of your own, without the extension; "" keeps the
// application's own icon as it is. Your own rules come from tray.json (see Modules/Tray.qml) and
// are tried first.
const rules = [
    { badge: "network", keywords: ["nm-applet", "network"] },
    { badge: "bluetooth", keywords: ["blueman", "bluetooth"] },
    { badge: "input", keywords: ["solaar"] },
    { badge: "audio", keywords: ["pavucontrol", "volume"] },
    { badge: "slack", keywords: ["slack"] },
    { badge: "teams", keywords: ["teams"] },
    { badge: "discord", keywords: ["discord"] },
    { badge: "chat", keywords: ["chat", "messag"] }
];

// The rule for a status-notifier item: the first match in `own`, then in the built-in rules.
// null when none matches.
function ruleFor(item, own) {
    const haystack = ((item.id || "") + " " + (item.title || "")).toLowerCase();
    const matches = r => r && typeof r.badge === "string" && Array.isArray(r.keywords)
        && r.keywords.some(k => typeof k === "string" && k !== "" && haystack.includes(k.toLowerCase()));
    return (own || []).find(matches) || rules.find(matches) || null;
}

// The URL of the rule's LCARS badge, or "" for a rule that keeps the application's own icon.
function badgeUrl(rule) {
    if (!rule || rule.badge === "") {
        return "";
    }
    return (built.includes(rule.badge) ? builtDir : ownDir) + rule.badge + ".svg";
}
