import QtQuick
import Quickshell.Services.Notifications

// One notification as the UI sees it: a real Notification (source) or an injected one (fake).
// popup, read and hovered are UI state; everything else mirrors the notification.
QtObject {
    id: root

    property var source: null
    property var fake: ({})
    property bool popup: false
    property bool read: false
    property bool hovered: false

    readonly property string appName: source ? source.appName : (fake.appName ?? "")
    readonly property string appIcon: source ? source.appIcon : (fake.appIcon ?? "")
    readonly property string image: source ? source.image : (fake.image ?? "")
    readonly property string summary: source ? source.summary : (fake.summary ?? "")
    // The sender's text with its img tags taken out. The card shows a body as styled text, which
    // could otherwise load whatever address such a tag names, and which takes a line break only
    // as a tag: so each of the sender's line breaks becomes one.
    readonly property string body: withoutImages(source ? source.body : (fake.body ?? "")).replace(/\r?\n/g, "<br>")
    readonly property int urgency: source ? source.urgency : (fake.urgency ?? NotificationUrgency.Normal)
    readonly property bool resident: source ? source.resident : (fake.resident ?? false)
    readonly property bool ephemeral: source ? source.transient : (fake.transient ?? false)
    readonly property bool hasInlineReply: source ? source.hasInlineReply : (fake.hasInlineReply ?? false)
    readonly property string replyPlaceholder: source ? source.inlineReplyPlaceholder : (fake.replyPlaceholder ?? "")
    readonly property var actions: toActions(source ? source.actions : fake.actions)
    readonly property bool critical: urgency === NotificationUrgency.Critical
    readonly property bool low: urgency === NotificationUrgency.Low
    readonly property bool hasDefault: actions.some(a => a.identifier === "default")

    // The "value" hint as 0..100, or -1 when the sender gave none.
    readonly property int progress: {
        const hints = source ? source.hints : fake.hints;
        const value = hints ? hints.value : undefined;
        return value === undefined ? -1 : Math.max(0, Math.min(100, Number(value)));
    }

    // The sender asked for no expiry (an expire time of 0), as the agents hook does for its notices.
    readonly property bool lasting: source !== null && source.expireTimeout === 0
    // Popup lifetime in ms; 0 keeps it until dismissed.
    readonly property int timeout: critical || lasting ? 0 : urgency === NotificationUrgency.Low ? 5000 : 10000

    signal closeRequested()

    function toActions(list) {
        const out = [];
        for (let i = 0; list && i < list.length; i++) {
            out.push({
                "identifier": list[i].identifier,
                "text": list[i].text
            });
        }
        return out;
    }

    function showPopup() {
        popup = false;
        popup = true;
    }

    function invoke(identifier) {
        popup = false;
        if (!source) {
            console.log("lcars-notify: injected notification action '" + identifier + "'");
            closeRequested();
            return;
        }
        for (let i = 0; i < source.actions.length; i++) {
            if (source.actions[i].identifier === identifier) {
                source.actions[i].invoke();
                return;
            }
        }
    }

    // Click on the card body: the default action when the sender gave one, else hide the popup.
    function activate() {
        if (hasDefault) {
            invoke("default");
        } else {
            popup = false;
        }
    }

    function dismiss() {
        popup = false;
        if (source) {
            source.dismiss();
        }
        closeRequested();
    }

    property Timer popupTimer: Timer {
        interval: root.timeout
        running: root.popup && !root.hovered && root.timeout > 0
        onTriggered: {
            root.popup = false;
            if (root.ephemeral) {
                root.dismiss();
            }
        }
    }

    // `text` with every img tag removed, closed or not. It goes round until nothing changes,
    // since taking one tag out can join the text either side of it into another.
    function withoutImages(text) {
        let out = String(text);
        let before;
        do {
            before = out;
            out = out.replace(/<img\b[^>]*>?/gi, "");
        } while (out !== before);
        return out;
    }
}
