.pragma library

// Search and ordering of launcher entries. Pure functions: no QML, no I/O, no clock.

const PREFIX = 100;           // token starts the text
const WORD_PREFIX = 70;       // token starts a later word
const SUBSTRING = 40;         // token sits inside a word
const SUBSEQUENCE_CAP = SUBSTRING - 1;   // scattered letters never outrank a contiguous match
const MAX_SPAN = 3;           // scattered letters must fall within this many times the token length, unless each starts a word
const LENGTH_PENALTY = 0.25;  // per character of text, so the tighter name wins a tie
const GENERIC_WEIGHT = 0.5;
const KEYWORD_WEIGHT = 0.4;
const FRECENCY_WEIGHT = 6;    // keeps the bonus (about 28 at most) below the gap between match classes
const DAY_MS = 24 * 3600 * 1000;
const RECENCY_STEPS = [[1, 1], [7, 0.6], [30, 0.3]];   // [days, factor]; older use counts 0.1
const OLDEST_RECENCY = 0.1;

function isWordStart(text, at) {
    return at === 0 || !/[a-z0-9]/.test(text[at - 1]);
}

// Letters of `token` found in order inside `text`; -1 when they are not, or are too spread out.
function subsequenceScore(token, text) {
    let score = 0;
    let from = 0;
    let previous = -2;
    let first = -1;
    let acronym = true;
    for (const ch of token) {
        const at = text.indexOf(ch, from);
        if (at < 0) {
            return -1;
        }
        const starts = isWordStart(text, at);
        score += 1 + (at === previous + 1 ? 5 : 0) + (starts ? 8 : 0);
        acronym = acronym && starts;
        first = first < 0 ? at : first;
        previous = at;
        from = at + 1;
    }
    if (!acronym && previous - first + 1 > MAX_SPAN * token.length) {
        return -1;
    }
    return Math.min(score, SUBSEQUENCE_CAP);
}

function startsWord(token, text, from) {
    for (let at = from; at >= 0; at = text.indexOf(token, at + 1)) {
        if (isWordStart(text, at)) {
            return true;
        }
    }
    return false;
}

// Score of one lower-case token against one lower-case text; -1 when it does not match.
function tokenScore(token, text) {
    const first = text.indexOf(token);
    let base = -1;
    if (first < 0) {
        base = token.length > 1 ? subsequenceScore(token, text) : -1;
    } else if (first === 0) {
        base = PREFIX;
    } else {
        base = startsWord(token, text, first) ? WORD_PREFIX : SUBSTRING;
    }
    return base < 0 ? -1 : base - text.length * LENGTH_PENALTY;
}

function lower(value) {
    return String(value ?? "").toLowerCase();
}

// Searchable records for the displayable entries, built once per application list.
function index(entries) {
    return entries.filter(e => !e.noDisplay).map(e => ({
        "entry": e,
        "id": e.id,
        "name": e.name,
        "genericName": e.genericName ?? "",
        "icon": e.icon ?? "",
        "fields": [
            {
                "text": lower(e.name),
                "weight": 1
            },
            {
                "text": lower(e.genericName),
                "weight": GENERIC_WEIGHT
            }
        ].concat(Array.from(e.keywords ?? []).map(k => ({
            "text": lower(k),
            "weight": KEYWORD_WEIGHT
        })))
    }));
}

// Sum over the tokens of the best weighted field score; -1 when any token matches nothing.
function matchScore(tokens, doc) {
    let total = 0;
    for (const token of tokens) {
        let best = -1;
        for (const field of doc.fields) {
            const s = tokenScore(token, field.text);
            if (s >= 0) {
                best = Math.max(best, s * field.weight);
            }
        }
        if (best < 0) {
            return -1;
        }
        total += best;
    }
    return total;
}

// Launch-count and recency bonus of a { count, last } record; 0 for none.
function frecency(record, now) {
    if (!record) {
        return 0;
    }
    const days = Math.max(0, (now - record.last) / DAY_MS);
    const step = RECENCY_STEPS.find(s => days <= s[0]);
    return Math.log(1 + record.count) * (step ? step[1] : OLDEST_RECENCY) * FRECENCY_WEIGHT;
}

function tokensOf(query) {
    return lower(query).split(/\s+/).filter(t => t.length > 0);
}

function result(doc, score) {
    return {
        "entry": doc.entry,
        "id": doc.id,
        "name": doc.name,
        "genericName": doc.genericName,
        "icon": doc.icon,
        "score": score
    };
}

// Matches of `query` over `docs`, best first: [{ entry, id, name, genericName, icon, score }].
// An empty query lists everything, most frecent first. Ties fall back to the name.
function rank(docs, query, records, now) {
    const tokens = tokensOf(query);
    const scored = [];
    for (const doc of docs) {
        const match = tokens.length > 0 ? matchScore(tokens, doc) : 0;
        if (match >= 0) {
            scored.push(result(doc, match + frecency(records[doc.id], now)));
        }
    }
    return scored.sort((a, b) => b.score - a.score || a.name.localeCompare(b.name));
}

// Matches of `query` over a short fixed list, such as a menu, in the shape rank() gives.
// An empty query lists everything; ties keep the order of `docs`.
function filter(docs, query) {
    const tokens = tokensOf(query);
    return docs.map((doc, order) => ({
        "doc": doc,
        "order": order,
        "score": tokens.length > 0 ? matchScore(tokens, doc) : 0
    })).filter(m => m.score >= 0)
        .sort((a, b) => b.score - a.score || a.order - b.order)
        .map(m => result(m.doc, m.score));
}
