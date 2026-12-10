import QtQuick
import ".."

// Hairline theme: a label as the frame letters its blocks: the label face (`hairline.label_font`),
// `hairline.label_size` px, capitals, spaced 1.5 px, plain text. New in this theme; it has no base
// file.
Text {
    textFormat: Text.PlainText      // a label may hold a sender's words: never markup
    color: Theme.role("text_label")
    font.family: Theme.lookup("hairline", "label_font", Theme.displayFamily)
    font.pixelSize: Theme.lookup("hairline", "label_size", 10)
    font.letterSpacing: 1.5
    font.capitalization: Font.AllUppercase
    font.hintingPreference: Font.PreferFullHinting
    renderType: Text.NativeRendering
}
