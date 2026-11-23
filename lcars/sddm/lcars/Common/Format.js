.pragma library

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
