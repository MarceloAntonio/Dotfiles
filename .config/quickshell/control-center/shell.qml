//@ pragma Env QSG_USE_SIMPLE_ANIMATION_DRIVER=1
// ^ animações pelo tempo real: o driver padrão conta 1/60 s por quadro e acelera tudo no monitor de 144 Hz
import Quickshell
import "personalize" as Personalize
import "monitors" as Monitors
import "bar" as DesktopBar
import "mac" as Mac

ShellRoot {
    readonly property var notificationService: Notifications
    DeviceWatcher {}
    Variants {
        model: Mac.MacState.enabled ? Quickshell.screens : []
        delegate: Mac.MacLayer {
            required property var modelData
            screen: modelData
            outputName: modelData.name
        }
    }
    Variants {
        model: Quickshell.screens
        delegate: Monitors.DisplayWindow {
            required property var modelData
            screen: modelData
            outputName: modelData.name
        }
    }
    Variants {
        model: Quickshell.screens
        delegate: PowerMenu {
            required property var modelData
            screen: modelData
            outputName: modelData.name
        }
    }
    Variants {
        model: Quickshell.screens
        delegate: DesktopBar.WorkspaceOverview {
            required property var modelData
            screen: modelData
            outputName: modelData.name
        }
    }
    Variants {
        model: Quickshell.screens
        delegate: DesktopBar.CommandsWindow {
            required property var modelData
            screen: modelData
            outputName: modelData.name
        }
    }
    Variants {
        model: Quickshell.screens
        delegate: DesktopBar.BarWindow {
            required property var modelData
            screen: modelData
            outputName: modelData.name
        }
    }
    Variants {
        model: Quickshell.screens
        delegate: DesktopBar.CalendarWindow {
            required property var modelData
            screen: modelData
            outputName: modelData.name
        }
    }
    Variants {
        model: Quickshell.screens
        delegate: ControlWindow {
            required property var modelData
            screen: modelData
            outputName: modelData.name
        }
    }
    Variants {
        model: Quickshell.screens
        delegate: OsdWindow {
            required property var modelData
            screen: modelData
            outputName: modelData.name
        }
    }
    Variants {
        model: Quickshell.screens
        delegate: NotificationWindow {
            required property var modelData
            screen: modelData
            outputName: modelData.name
        }
    }
    Variants {
        model: Quickshell.screens
        delegate: Personalize.PersonalizeWindow {
            required property var modelData
            screen: modelData
            outputName: modelData.name
        }
    }
}
