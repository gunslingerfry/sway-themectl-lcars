.pragma library

// Counter snapshot of every "cpu" line of /proc/stat: the aggregate first, then one entry per core.
// Each entry is { idle, total } in jiffies, idle including iowait and total excluding the guest columns
// (the kernel already counts guest time under user and nice).
function parse(text) {
    const samples = [];
    for (const line of text.split("\n")) {
        if (!line.startsWith("cpu")) {
            break;
        }
        const fields = line.trim().split(/\s+/).slice(1, 9).map(Number);
        samples.push({
            "idle": fields[3] + fields[4],
            "total": fields.reduce((sum, value) => sum + value, 0)
        });
    }
    return samples;
}

// Busy percentage (0..100) of each entry between two parse() snapshots of equal length.
// An entry whose counters did not advance reads 0.
function busy(previous, current) {
    return current.map((sample, i) => {
        const total = sample.total - previous[i].total;
        if (total <= 0) {
            return 0;
        }
        const idle = sample.idle - previous[i].idle;
        return Math.max(0, Math.min(100, 100 * (1 - idle / total)));
    });
}
