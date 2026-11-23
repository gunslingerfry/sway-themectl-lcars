import QtQuick
import ".."

// Frame text for popup cards: Antonio, hinted, uppercase.
Text {
    color: Theme.color("almond")
    font.family: Theme.displayFamily
    font.hintingPreference: Font.PreferFullHinting
    font.pixelSize: 18
    font.capitalization: Font.AllUppercase
}
