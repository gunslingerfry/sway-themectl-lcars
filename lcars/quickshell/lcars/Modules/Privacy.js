.pragma library

// What the privacy block reports: the microphone, a camera, or the screen in use, and by whom.
// Plain JavaScript that touches no QML type, so tests/test_privacy.py can run it with node.
//
// A node is { id, properties }, its PipeWire properties as pw-dump shows them; a link is
// { source, target, active }, the ids of the node it comes from and the node it feeds, and whether
// data flows on it. Only an active link into a program's capture stream ("Stream/Input/...") counts,
// and what it captures is told by the node it comes from:
// - the microphone: an "Audio/Source" (a virtual one included) or an "Audio/Duplex" node. A sink's
//   monitor ("Audio/Sink", or a stream with stream.capture.sink set) or another program's stream is
//   not the microphone;
// - a camera: a "Video/Source" or "Stream/Output/Video" node that says it is one, by device.api
//   "v4l2" or "libcamera", or media.role "Camera";
// - the screen: any other such video node, which is how a screencast portal's node arrives.
// The source decides, not the stream's own class: a stream may not say it is video
// ("Stream/Input/Unknown", as GStreamer's pipewiresrc gives).

const KINDS = ["mic", "camera", "screen"];

// A property as a string: pw-dump gives JSON types, Quickshell gives strings.
function prop(node, key) {
    const value = node && node.properties ? node.properties[key] : undefined;
    return value === undefined || value === null ? "" : String(value);
}

// The program behind a stream: application.name, else its binary, else the node's own name.
function program(node) {
    return prop(node, "application.name") || prop(node, "application.process.binary") || prop(node, "node.name");
}

function isCamera(node) {
    const api = prop(node, "device.api");
    return api === "v4l2" || api === "libcamera" || prop(node, "media.role") === "Camera";
}

// What a link from `source` into `stream` uses: "mic", "camera", "screen", or "".
function kindOf(source, stream) {
    if (!prop(stream, "media.class").startsWith("Stream/Input/")) {
        return "";
    }
    const from = prop(source, "media.class");
    if (from.startsWith("Audio/Source") || from === "Audio/Duplex") {
        return prop(stream, "stream.capture.sink") === "true" ? "" : "mic";
    }
    if (from === "Video/Source" || from === "Stream/Output/Video") {
        return isCamera(source) ? "camera" : "screen";
    }
    return "";
}

// What is in use: [{ kind, programs }] in the order microphone, camera, screen, only those in use,
// each program named once, in the order first seen.
function uses(nodes, links) {
    const byId = {};
    nodes.forEach(node => byId[node.id] = node);
    const found = {};
    links.forEach(link => {
        if (!link.active) {
            return;
        }
        const stream = byId[link.target];
        const kind = kindOf(byId[link.source], stream);
        if (kind === "") {
            return;
        }
        const programs = found[kind] || (found[kind] = []);
        const name = program(stream);
        if (name !== "" && programs.indexOf(name) < 0) {
            programs.push(name);
        }
    });
    return KINDS.filter(kind => found[kind]).map(kind => ({ "kind": kind, "programs": found[kind] }));
}

// The block's text for `used`, with `words` naming each kind: the kinds as one value, and a line of
// programs for each, which leads with its kind's word when there are several.
function describe(used, words) {
    return {
        "value": used.map(use => words[use.kind]).join(" "),
        "details": used.map(use => (used.length > 1 ? words[use.kind] + " " : "") + use.programs.join(", "))
    };
}
