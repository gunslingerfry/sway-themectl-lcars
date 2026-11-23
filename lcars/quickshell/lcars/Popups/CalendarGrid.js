.pragma library

const ROWS = 6;
const COLUMNS = 7;

// The six weeks shown for a month, as 42 {year, month, day, inMonth} cells.
// month is 0-11; firstDay is the weekday a row starts on (0 = Sunday).
function monthGrid(year, month, firstDay) {
    const lead = (new Date(year, month, 1).getDay() - firstDay + COLUMNS) % COLUMNS;
    const cells = [];
    for (let i = 0; i < ROWS * COLUMNS; i++) {
        const date = new Date(year, month, 1 - lead + i);
        cells.push({
            "year": date.getFullYear(),
            "month": date.getMonth(),
            "day": date.getDate(),
            "inMonth": date.getMonth() === month
        });
    }
    return cells;
}

// The month `delta` months from year/month, as {year, month}.
function shiftMonth(year, month, delta) {
    const date = new Date(year, month + delta, 1);
    return {
        "year": date.getFullYear(),
        "month": date.getMonth()
    };
}

function isToday(cell, today) {
    return cell.inMonth && cell.year === today.getFullYear() && cell.month === today.getMonth() && cell.day === today.getDate();
}
