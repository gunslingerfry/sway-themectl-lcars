.pragma library

// Current, minimum, maximum and mean of a series. All zero when the series is empty.
function summarize(values) {
    const count = values.length;
    if (count === 0) {
        return {
            "current": 0,
            "min": 0,
            "max": 0,
            "avg": 0
        };
    }
    let min = values[0];
    let max = values[0];
    let sum = 0;
    for (let i = 0; i < count; i++) {
        const value = values[i];
        min = Math.min(min, value);
        max = Math.max(max, value);
        sum += value;
    }
    return {
        "current": values[count - 1],
        "min": min,
        "max": max,
        "avg": sum / count
    };
}

// Maps value (lo..hi) to a y coordinate in a plot of the given height, clamped to the plot.
function yOf(value, lo, hi, height) {
    const fraction = Math.max(0, Math.min(1, (value - lo) / (hi - lo)));
    return height * (1 - fraction);
}

// Plot points for a series laid out right-aligned: the newest sample sits on the right edge,
// and a full buffer (capacity samples) spans the whole width.
function trace(values, capacity, lo, hi, width, height) {
    const count = values.length;
    const step = width / (capacity - 1);
    const points = new Array(count);
    for (let i = 0; i < count; i++) {
        points[i] = Qt.point(width - (count - 1 - i) * step, yOf(values[i], lo, hi, height));
    }
    return points;
}

// The trace closed down to the baseline, for filling.
function area(points, height) {
    if (points.length === 0) {
        return [];
    }
    return points.concat([Qt.point(points[points.length - 1].x, height), Qt.point(points[0].x, height)]);
}
