//@ pragma UseQApplication
import QtQml
import Quickshell

ShellRoot {
    Connections {
        target: Quickshell
        function onReloadCompleted() {
            Quickshell.inhibitReloadPopup()
        }
    }

    VolumeOsd {}
    ScreenshotOsd {}
    SettingsWindow {}
    Notifications {}
    PowerMenu {}
    Bar {}
    Todo {}
    Wheel {}
}
