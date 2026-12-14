import Quickshell
import Quickshell.Io
import QtQuick
import "Pinentry"
import "Pinentry/Answer.js" as Answer

// The card of bin/lcars-pinentry, a configuration of its own that the frame never loads: started by
// it with `qs -p <this file>` for one request and ended with it. It lies in the frame's folder
// because Quickshell serves a configuration only the files inside its folder, and the card is drawn
// with the frame's own parts (Popups/PopupCard.qml and the rest) as each theme gives them.
// It connects to the socket named in LCARS_PINENTRY_SOCKET, reads the request (one JSON line),
// shows it, says UP once it is on screen, and sends its answer back on the socket; nothing else.
// It quits once it has answered, when told END, when the socket closes, and when no request has
// come within ten seconds. Nothing typed into it is printed or logged.
ShellRoot {
    id: root

    property var request: null

    // No reload while a request is up: a file of the frame saved in that moment would drop the card.
    settings.watchFiles: false

    function quit() {
        Qt.quit();
    }

    Socket {
        id: link

        path: Quickshell.env("LCARS_PINENTRY_SOCKET") || ""
        connected: path !== ""
        onConnectionStateChanged: {
            if (!connected) {
                root.quit();
            }
        }
        onError: root.quit()

        parser: SplitParser {
            onRead: line => {
                if (line === "END") {
                    root.quit();
                } else if (root.request === null) {
                    root.request = Answer.parse(line);
                    if (root.request === null) {
                        root.quit();
                    }
                }
            }
        }
    }

    Timer {
        interval: 10000
        running: root.request === null
        onTriggered: root.quit()
    }

    LazyLoader {
        active: root.request !== null

        PinCard {
            request: root.request
            onUp: {
                link.write("UP\n");
                link.flush();
            }
            onAnswered: line => {
                link.write(line + "\n");
                link.flush();
                root.quit();
            }
        }
    }
}
