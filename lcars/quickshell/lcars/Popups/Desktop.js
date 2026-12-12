.pragma library

// Where a moved card may lie on the desktop: the screens' arithmetic for Popups/PopupState.qml.
// Plain JavaScript that touches no QML type, so tests/test_desktop.py can run it with node.
//
// A screen is { name, x, y, width, height, clear }, in the desktop's coordinates as Quickshell's
// screens give them; `clear` is { left, right, top, bottom }, the room the theme keeps a card from
// each edge (PopupCard.clearance()). A card is placed by its top left (x, y), and `drawn` is the
// rect of everything it draws relative to that point.
// A side's clearance holds only where the desktop ends: at the seam between two screens side by
// side the frame draws nothing (sidebars stand on the desktop's outer edges), so a card crosses
// it. Top and bottom clearances hold at every edge: where they are not 0, a card does not cross
// between screens stacked one above the other.

// The smallest rect that holds both.
function union(a, b) {
    const x = Math.min(a.x, b.x);
    const y = Math.min(a.y, b.y);
    return {
        "x": x,
        "y": y,
        "width": Math.max(a.x + a.width, b.x + b.width) - x,
        "height": Math.max(a.y + a.height, b.y + b.height) - y
    };
}

// Desktop point (x, y) in `screen`'s own coordinates.
function local(x, y, screen) {
    return { "x": x - screen.x, "y": y - screen.y };
}

// Whether any of a card at (x, y) lies on `screen`.
function overlaps(x, y, drawn, screen) {
    const left = x + drawn.x;
    const top = y + drawn.y;
    return left < screen.x + screen.width && left + drawn.width > screen.x
        && top < screen.y + screen.height && top + drawn.height > screen.y;
}

// The names of the screens a card at (x, y) lies on, in the order given.
function showing(x, y, drawn, screens) {
    return screens.filter(s => overlaps(x, y, drawn, s)).map(s => s.name);
}

function besideOf(a, b) {
    return a.x + a.width === b.x && a.y < b.y + b.height && b.y < a.y + a.height;
}

function aboveOf(a, b) {
    return a.y + a.height === b.y && a.x < b.x + b.width && b.x < a.x + a.width
        && a.clear.bottom === 0 && b.clear.top === 0;
}

// Every run of screens that touch in turn along one axis, each run once, single screens included.
function runs(screens, touches) {
    const out = [];
    const extend = run => {
        out.push(run);
        const last = run[run.length - 1];
        screens.forEach(s => {
            if (run.indexOf(s) < 0 && touches(last, s)) {
                extend(run.concat([s]));
            }
        });
    };
    screens.forEach(s => extend([s]));
    return out;
}

// The places (x, y) a card may take, as rects of its top left: one per run of screens side by side
// or stacked, each the room the run leaves the card, clear of what the screens keep clear. A rect
// whose far edge is before its near one is a run too small to hold the card.
function zones(drawn, screens) {
    const zone = (left, top, right, bottom) => ({
        "x": left - drawn.x,
        "y": top - drawn.y,
        "width": right - left - drawn.width,
        "height": bottom - top - drawn.height
    });
    const across = runs(screens, besideOf).map(run => {
        const first = run[0];
        const last = run[run.length - 1];
        return zone(first.x + first.clear.left,
            Math.max(...run.map(s => s.y + s.clear.top)),
            last.x + last.width - last.clear.right,
            Math.min(...run.map(s => s.y + s.height - s.clear.bottom)));
    });
    const down = runs(screens, aboveOf).filter(run => run.length > 1).map(run => {
        const first = run[0];
        const last = run[run.length - 1];
        return zone(Math.max(...run.map(s => s.x + s.clear.left)),
            first.y + first.clear.top,
            Math.min(...run.map(s => s.x + s.width - s.clear.right)),
            last.y + last.height - last.clear.bottom);
    });
    return across.concat(down);
}

// The place nearest (x, y) at which a card lies wholly on the desktop, clear of what each screen
// it touches keeps clear. With no room anywhere, the near edges of the nearest run hold it, as a
// card too big for its screen is held today.
function keep(x, y, drawn, screens) {
    const all = zones(drawn, screens);
    const roomy = all.filter(z => z.width >= 0 && z.height >= 0);
    let best = null;
    let bestDistance = Infinity;
    (roomy.length > 0 ? roomy : all).forEach(z => {
        const px = Math.max(z.x, Math.min(x, z.x + Math.max(0, z.width)));
        const py = Math.max(z.y, Math.min(y, z.y + Math.max(0, z.height)));
        const distance = Math.hypot(px - x, py - y);
        if (distance < bestDistance) {
            best = { "x": px, "y": py };
            bestDistance = distance;
        }
    });
    return best ?? { "x": x, "y": y };
}
