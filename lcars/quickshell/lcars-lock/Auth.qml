import QtQuick
import Quickshell.Io
import Quickshell.Services.Pam

// AuthState verified by one PamContext. The entry is held only until PAM asks for it and is never logged.
// A slow verification stays VERIFYING indefinitely: there is deliberately no timeout, since killing
// the conversation would only turn a slow backend into a denial.
AuthState {
    id: root

    property string service: "swaylock"
    property string pending

    onVerify: entry => {
        pending = entry;
        if (!root.pam.start()) {
            pending = "";
            reject();
        }
    }

    property PamContext pam: PamContext {
        config: root.service

        onPamMessage: {
            if (responseRequired) {
                respond(root.pending);
                root.pending = "";
            }
        }
        onCompleted: result => {
            root.pending = "";
            if (result === PamResult.Success) {
                root.accept();
            } else {
                root.reject();
            }
        }
        onError: error => {
            root.pending = "";
            console.warn("lcars-lock: PAM error: " + PamError.toString(error));
            root.reject();
        }
    }

    // Seeds the caps indicator; typed letters keep it current afterwards.
    property Process capsProbe: Process {
        command: ["sh", "-c", "cat /sys/class/leds/*capslock/brightness 2>/dev/null"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.caps = /1/.test(text)
        }
    }
}
