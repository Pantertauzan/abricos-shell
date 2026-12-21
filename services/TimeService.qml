pragma Singleton

import QtQuick
import Quickshell
import "DateLocale.js" as Locale

// Shared wall clock backed by Quickshell's native SystemClock.
// Ticks once per minute by default (60× fewer wakeups); switches to 1 s precision only
// when clockFormat includes seconds. Global dateLanguage ("en" | "ro") localizes all callers.
Singleton {
    id: root

    readonly property date now: clock.date
    readonly property string language: Locale.normLang(ConfigService.options.dateLanguage)
    readonly property var dayHeaders: Locale.dayHeaders(language)
    readonly property bool _needSeconds: String(ConfigService.options.clockFormat ?? "").replace(/'[^']*'/g, "").indexOf("s") >= 0

    function format(fmt) {
        return Locale.formatDateTime(root.now, fmt, root.language);
    }

    function formatDate(d, fmt) {
        return Locale.formatDateTime(d, fmt, root.language);
    }

    SystemClock {
        id: clock
        precision: root._needSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }
}
