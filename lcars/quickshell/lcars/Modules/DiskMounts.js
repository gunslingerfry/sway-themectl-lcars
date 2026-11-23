.pragma library

const MAX_ROWS_WITH_SMALL = 5;
const SMALL_SIZE = /^[\d.]+[KM]$/;

// Row for one `findmnt -rno TARGET,FSTYPE,SIZE,USED,USE%,SOURCE` line, or null when malformed.
// -r escapes whitespace in TARGET as \xNN.
function parseLine(line) {
    const fields = line.trim().split(/\s+/);
    if (fields.length < 6) {
        return null;
    }
    const percent = parseInt(fields[4]);
    return {
        target: fields[0].replace(/\\x([0-9a-fA-F]{2})/g, (_, hex) => String.fromCharCode(parseInt(hex, 16))),
        fstype: fields[1],
        size: fields[2],
        used: fields[3],
        percent: isFinite(percent) ? percent : 0,
        source: fields[5].replace(/\[.*\]$/, "")   // btrfs subvolumes share a source
    };
}

// Mounted filesystems from findmnt output: one row per backing device (first mount wins),
// with tiny partitions such as the ESP dropped once more than MAX_ROWS_WITH_SMALL rows would show.
function parse(output) {
    const seen = new Set();
    const rows = [];
    for (const line of output.split("\n")) {
        const row = line.trim() === "" ? null : parseLine(line);
        if (row && !seen.has(row.source)) {
            seen.add(row.source);
            rows.push(row);
        }
    }
    return rows.length > MAX_ROWS_WITH_SMALL ? rows.filter(row => !SMALL_SIZE.test(row.size)) : rows;
}
