import QtQuick
import Quickshell
import "../services"

// Hosts all desktop / background widgets on WlrLayer.Bottom (above wallpaper, below windows).
// Two mutually exclusive modes via LazyLoader:
//   - Locked: tiny per-widget PanelWindows (click-through, minimal VRAM & compositor damage).
//   - Unlocked: one transparent drag canvas per screen that has widgets (native-refresh drag,
//               magnetic center-snapping, hover scale/reset/lock toolbar).
Scope {
    id: root

    // ── Locked mode: minimal per-widget PanelWindows ─────────────
    LazyLoader {
        active: WidgetService.locked
        onActiveChanged: if (!active) PopupService.scheduleGc()

        Scope {
            Variants {
                model: Quickshell.screens

                delegate: Scope {
                    id: lockedScreenScope
                    required property var modelData
                    readonly property var targetScreen: modelData
                    readonly property string screenName: modelData ? modelData.name : ""

                    Variants {
                        model: WidgetService.idsForScreen(lockedScreenScope.screenName)

                        delegate: LockedWidgetWindow {
                            required property var modelData
                            widgetId: String(modelData)
                            targetScreen: lockedScreenScope.targetScreen
                        }
                    }
                }
            }
        }
    }

    // ── Unlocked mode: smooth fullscreen drag canvas per active screen ──
    LazyLoader {
        active: !WidgetService.locked
        onActiveChanged: if (!active) PopupService.scheduleGc()

        Scope {
            Variants {
                model: Quickshell.screens

                delegate: LazyLoader {
                    id: editScreenLoader
                    required property var modelData
                    readonly property var targetScreen: modelData
                    readonly property string screenName: modelData ? modelData.name : ""

                    active: screenName !== "" && WidgetService.hasWidgetsOnScreen(screenName)
                    onActiveChanged: if (!active) PopupService.scheduleGc()

                    WidgetsEditCanvas {
                        targetScreen: editScreenLoader.targetScreen
                    }
                }
            }
        }
    }
}
