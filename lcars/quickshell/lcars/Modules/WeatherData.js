.pragma library

const DAYS = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];
const FORECAST_DAYS = 4;
const HOURLY_POINTS = 24;

function isLocation(location) {
    return !!location
        && Number.isFinite(location.lat) && Math.abs(location.lat) <= 90
        && Number.isFinite(location.lon) && Math.abs(location.lon) <= 180;
}

function forecastUrl(location, unit) {
    const speed = unit === "celsius" ? "kmh" : "mph";
    return "https://api.open-meteo.com/v1/forecast"
        + "?latitude=" + location.lat + "&longitude=" + location.lon
        + "&current=temperature_2m,weather_code,wind_speed_10m,relative_humidity_2m"
        + "&daily=temperature_2m_max,temperature_2m_min,weather_code,precipitation_probability_max,precipitation_sum"
        + "&hourly=temperature_2m,precipitation_probability,weather_code,wind_speed_10m,precipitation"
        + "&temperature_unit=" + unit + "&wind_speed_unit=" + speed
        + "&precipitation_unit=" + (unit === "celsius" ? "mm" : "inch")
        + "&timezone=auto&forecast_days=" + FORECAST_DAYS;
}

// Short uppercase word for a WMO weather interpretation code.
function condition(code) {
    if (code <= 1) {
        return "CLEAR";
    }
    if (code === 2) {
        return "PARTLY CLOUDY";
    }
    if (code === 3) {
        return "OVERCAST";
    }
    if (code <= 48) {
        return "FOG";
    }
    if (code <= 57) {
        return "DRIZZLE";
    }
    if (code <= 67) {
        return "RAIN";
    }
    if (code <= 77) {
        return "SNOW";
    }
    if (code <= 82) {
        return "SHOWERS";
    }
    if (code <= 86) {
        return "SNOW";
    }
    return "THUNDER";
}

function dayName(isoDate) {
    const [year, month, day] = isoDate.split("-").map(Number);
    return DAYS[new Date(Date.UTC(year, month - 1, day)).getUTCDay()];
}

// The next HOURLY_POINTS hourly readings from the slot containing the current time, as
// {hour, temp, pop, condition, wind, rain}: hour of day, unscaled temperature, rain probability in
// percent, wind speed and precipitation amount in the requested units (NaN when not reported).
// Local times in the response are in the location's zone, like current.time, so they compare as text.
// Returns [] when the hourly block is missing or too short to draw.
function hourlyPoints(json) {
    const hourly = json.hourly;
    if (!hourly || !Array.isArray(hourly.time) || !Array.isArray(hourly.temperature_2m)) {
        return [];
    }
    const nowTime = json.current.time;
    let start = 0;
    while (start + 1 < hourly.time.length && hourly.time[start + 1] <= nowTime) {
        start++;
    }
    const pops = hourly.precipitation_probability ?? [];
    const codes = hourly.weather_code ?? [];
    const winds = hourly.wind_speed_10m ?? [];
    const rains = hourly.precipitation ?? [];
    const points = [];
    for (let i = start; i < hourly.time.length && points.length < HOURLY_POINTS; i++) {
        if (!Number.isFinite(hourly.temperature_2m[i])) {
            break;
        }
        points.push({
            hour: Number(String(hourly.time[i]).slice(11, 13)),
            temp: hourly.temperature_2m[i],
            pop: Number.isFinite(pops[i]) ? pops[i] : 0,
            condition: Number.isFinite(codes[i]) ? condition(codes[i]) : "",
            wind: Number.isFinite(winds[i]) ? Math.round(winds[i]) : NaN,
            rain: Number.isFinite(rains[i]) ? rains[i] : NaN
        });
    }
    return points.length >= 2 ? points : [];
}

// Parses an Open-Meteo response into whole-number readings. Returns null for anything malformed,
// including the API's own error object. A bad hourly block does not fail the parse: hourly is [].
// today holds the first daily entry; days holds the following ones, each as {day, high, low}.
function parse(text) {
    let json;
    try {
        json = JSON.parse(text);
    } catch (e) {
        return null;
    }
    const now = json.current;
    const daily = json.daily;
    if (!now || !daily || !Array.isArray(daily.time) || daily.time.length < 2
            || !Number.isFinite(now.temperature_2m) || !Number.isFinite(now.weather_code)) {
        return null;
    }
    const chances = daily.precipitation_probability_max ?? [];
    const sums = daily.precipitation_sum ?? [];
    const days = daily.time.map((date, i) => ({
        day: dayName(date),
        high: Math.round(daily.temperature_2m_max[i]),
        low: Math.round(daily.temperature_2m_min[i]),
        rain: Number.isFinite(chances[i]) ? Math.round(chances[i]) : NaN,     // max probability, percent
        rainSum: Number.isFinite(sums[i]) ? sums[i] : NaN                       // in the requested precipitation unit
    }));
    if (days.some(d => Number.isNaN(d.high) || Number.isNaN(d.low))) {
        return null;
    }
    return {
        temp: Math.round(now.temperature_2m),
        condition: condition(now.weather_code),
        wind: Math.round(now.wind_speed_10m),
        humidity: Math.round(now.relative_humidity_2m),
        today: days[0],
        days: days.slice(1),
        hourly: hourlyPoints(json)
    };
}
