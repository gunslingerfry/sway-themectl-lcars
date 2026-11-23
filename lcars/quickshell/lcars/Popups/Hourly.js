.pragma library

// Whole-degree temperature range covering the points, at least minSpan wide, as {lo, hi}.
function bounds(points, minSpan) {
    if (points.length === 0) {
        return {
            "lo": 0,
            "hi": minSpan
        };
    }
    const temps = points.map(p => p.temp);
    let lo = Math.floor(Math.min(...temps));
    let hi = Math.ceil(Math.max(...temps));
    if (hi - lo < minSpan) {
        lo = Math.floor(lo - (minSpan - (hi - lo)) / 2);
        hi = lo + minSpan;
    }
    return {
        "lo": lo,
        "hi": hi
    };
}

// Centre x of the index-th of count equal slots across width.
function slotX(index, count, width) {
    return width * (index + 0.5) / count;
}

// Slot index under x, or -1 outside 0..width.
function slotAt(x, count, width) {
    return x < 0 || x >= width ? -1 : Math.floor(x / width * count);
}

// Indices of the points whose hour of day is a multiple of step.
function tickIndices(points, step) {
    const indices = [];
    points.forEach((p, i) => {
        if (p.hour % step === 0) {
            indices.push(i);
        }
    });
    return indices;
}

function hourLabel(hour) {
    return String(hour).padStart(2, "0");
}
