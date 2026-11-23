.pragma library

// Injectable notifications for development. iconPath is any readable image file.
const kinds = ["normal", "critical", "actions", "image", "progress", "low", "long"];
let cursor = 0;

function next(iconPath) {
    const kind = kinds[cursor % kinds.length];
    cursor++;
    return make(kind, iconPath);
}

function make(kind, iconPath) {
    const base = {
        "appName": "Test",
        "appIcon": "dialog-information",
        "summary": "Normal notification",
        "body": "A <b>markup</b> body with <i>emphasis</i>.",
        "urgency": 1
    };
    switch (kind) {
    case "critical":
        return Object.assign(base, {
            "appName": "Power",
            "summary": "Battery critical",
            "body": "Plug in the charger now.",
            "urgency": 2
        });
    case "actions":
        return Object.assign(base, {
            "appName": "Mail",
            "summary": "New message",
            "body": "Re: build results",
            "actions": [
                {
                    "identifier": "default",
                    "text": "Open"
                },
                {
                    "identifier": "reply",
                    "text": "Reply"
                },
                {
                    "identifier": "archive",
                    "text": "Archive"
                }
            ],
            "hasInlineReply": true,
            "replyPlaceholder": "Reply"
        });
    case "image":
        return Object.assign(base, {
            "appName": "Photos",
            "summary": "Upload finished",
            "body": "Three pictures were added to the album.",
            "image": iconPath
        });
    case "progress":
        return Object.assign(base, {
            "appName": "Download",
            "summary": "Copying files",
            "body": "42 of 100 items",
            "hints": {
                "value": 42
            }
        });
    case "low":
        return Object.assign(base, {
            "appName": "Updates",
            "summary": "Low priority",
            "body": "Disappears after five seconds.",
            "urgency": 0
        });
    case "long":
        return Object.assign(base, {
            "summary": "A very long summary that has to wrap onto a second line to prove the layout",
            "body": "Long body text repeated. ".repeat(12)
        });
    default:
        return base;
    }
}
