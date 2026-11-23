.pragma library

// Canonical copy shared by the frame (Modules/Format.js) and the lock (Common/Format.js) through
// symlinks (bin/sync-common.sh). Edit only this file.

// Autonamed workspaces are called "N: <label or icons> "; returns the part after "N:".
function workspaceLabel(name) {
    return name.replace(/^\d+:?\s*/, "").trim();
}

function workspaceText(number, name) {
    const label = workspaceLabel(name);
    return label ? number + " " + label : String(number);
}

// Keeps the last `max` characters, marking the cut with an ellipsis.
function clipLeft(text, max) {
    return text.length > max ? "…" + text.slice(text.length - max + 1) : text;
}

// Readable "stardate": two-digit year, zero-padded ordinal day, and tenths of the day.
// 2026-11-02 14:40 -> 26306.6. Not a canon formula; chosen so it can be decoded at a glance.
function stardate(date) {
    const year = date.getFullYear();
    const dayOfYear = (Date.UTC(year, date.getMonth(), date.getDate()) - Date.UTC(year, 0, 1)) / 86400000 + 1;
    const tenth = Math.floor((date.getHours() * 60 + date.getMinutes()) / 144);
    return String(year % 100).padStart(2, "0") + String(dayOfYear).padStart(3, "0") + "." + tenth;
}

// "FRIDAY 30 OCT 2026", always English regardless of the session locale.
function dateLine(date) {
    return Qt.locale("C").toString(date, "dddd d MMM yyyy").toUpperCase();
}

function timeLine(date) {
    return Qt.formatTime(date, "HH:mm");
}

// Bytes per second as "812 KB/S" or "1.4 MB/S"; non-finite input gives "--".
function formatRate(bytesPerSecond) {
    if (!isFinite(bytesPerSecond)) {
        return "--";
    }
    const kb = bytesPerSecond / 1024;
    if (kb >= 1000) {
        return (kb / 1024).toFixed(1) + " MB/S";
    }
    return (kb >= 10 ? kb.toFixed(0) : kb.toFixed(1)) + " KB/S";
}

// Seconds as "3D 04:12".
function formatUptime(seconds) {
    if (!isFinite(seconds)) {
        return "--";
    }
    const minutes = Math.floor(seconds / 60);
    const pad = n => String(n).padStart(2, "0");
    return Math.floor(minutes / 1440) + "D " + pad(Math.floor(minutes / 60) % 24) + ":" + pad(minutes % 60);
}

function formatGiB(bytes) {
    return (bytes / 1073741824).toFixed(1);
}
