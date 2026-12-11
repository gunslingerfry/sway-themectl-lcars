import QtQuick
import Quickshell.Io
import "../Sidebar"
import ".."
import "Format.js" as Format

// Network block: IPv4 address of the default-route interface (or the first global address),
// the interface name, and its live throughput sampled from /proc/net/dev every pollMs.
ValueBlock {
    id: root

    property string address
    property string addressIface
    property string routeIface
    property var samples: []        // {time, rx, tx} over the last windowMs
    property real rxRate: NaN
    property real txRate: NaN

    readonly property string iface: routeIface !== "" ? routeIface : addressIface
    readonly property int pollMs: 2000
    readonly property int windowMs: 10000   // rates are averaged over this window
    readonly property int addressMs: 10000
    readonly property int routeMs: 30000

    function parseAddresses(text) {
        let links = [];
        try {
            links = JSON.parse(text).filter(link => link.addr_info && link.addr_info.length > 0);
        } catch (e) {
            links = [];
        }
        const preferred = links.find(link => link.ifname === routeIface) || links[0];
        address = preferred ? preferred.addr_info[0].local + "/" + preferred.addr_info[0].prefixlen : "";
        addressIface = preferred ? preferred.ifname : "";
    }

    function parseRoute(text) {
        try {
            const routes = JSON.parse(text).filter(route => route.dev);
            routes.sort((a, b) => (a.metric || 0) - (b.metric || 0));
            routeIface = routes.length > 0 ? routes[0].dev : "";
        } catch (e) {
            routeIface = "";
        }
    }

    // "eth0: rx_bytes <7 rx fields> tx_bytes ..."; rates are the byte deltas over the oldest sample
    // still inside windowMs, so they move at a glance rather than twitching every poll.
    function sampleCounters(text) {
        let counters = null;
        for (const line of text.split("\n")) {
            const match = line.match(/^\s*([^:\s]+):\s*(\d+)\s+(?:\d+\s+){7}(\d+)/);
            if (match && match[1] === iface) {
                counters = match;
            }
        }
        if (!counters) {
            samples = [];
            rxRate = NaN;
            txRate = NaN;
            return;
        }
        const now = Date.now();
        const next = samples.filter(s => s.iface === iface && now - s.time <= windowMs);
        next.push({ "iface": iface, "time": now, "rx": Number(counters[2]), "tx": Number(counters[3]) });
        samples = next;
        const oldest = next[0];
        const latest = next[next.length - 1];
        const seconds = (latest.time - oldest.time) / 1000;
        if (seconds > 0 && latest.rx >= oldest.rx && latest.tx >= oldest.tx) {
            rxRate = (latest.rx - oldest.rx) / seconds;
            txRate = (latest.tx - oldest.tx) / seconds;
        } else {
            rxRate = NaN;
            txRate = NaN;
        }
    }

    label: ""
    value: address !== "" ? address : "NO LINK"
    detail: iface
    detail2: iface !== "" ? "↓ " + Format.formatRate(rxRate) + "   ↑ " + Format.formatRate(txRate) : ""
    valueSize: 22
    quiet: address === ""           // no link

    // These two go on while the sidebar leaves the block out for being quiet, to learn of a link.
    Timer {
        interval: root.addressMs
        running: root.visible || root.parent?.hushed === true
        repeat: true
        triggeredOnStart: true
        onTriggered: addresses.running = true
    }

    Timer {
        interval: root.routeMs
        running: root.visible || root.parent?.hushed === true
        repeat: true
        triggeredOnStart: true
        onTriggered: route.running = true
    }

    Timer {
        interval: root.pollMs
        running: root.visible && root.iface !== ""
        repeat: true
        triggeredOnStart: true
        onTriggered: counters.reload()
    }

    Process {
        id: addresses

        command: ["ip", "-j", "-4", "addr", "show", "scope", "global"]
        stdout: StdioCollector {
            onStreamFinished: root.parseAddresses(text)
        }
    }

    Process {
        id: route

        command: ["ip", "-j", "route", "show", "default"]
        stdout: StdioCollector {
            onStreamFinished: root.parseRoute(text)
        }
    }

    FileView {
        id: counters

        path: "/proc/net/dev"
        onLoaded: root.sampleCounters(text())
    }
}
