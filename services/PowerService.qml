pragma Singleton

import Quickshell

// Session / power actions driven by ConfigService.options.cmd* when livePower is true.
Singleton {
    id: root

    readonly property bool live: ConfigService.options.livePower
    readonly property var actions: [
        { id: "lock", label: "Lock", icon: "lock", confirm: false },
        { id: "suspend", label: "Suspend", icon: "suspend", confirm: false },
        { id: "logout", label: "Log Out", icon: "logout", confirm: true },
        { id: "reboot", label: "Reboot", icon: "reboot", confirm: true },
        { id: "shutdown", label: "Shut Down", icon: "power", confirm: true }
    ]

    function commandFor(id) {
        const o = ConfigService.options;
        switch (id) {
        case "lock": return o.cmdLock;
        case "suspend": return o.cmdSuspend;
        case "logout": return o.cmdLogout;
        case "reboot": return o.cmdReboot;
        case "shutdown": return o.cmdShutdown;
        default: return "";
        }
    }

    function run(id) {
        const cmd = String(root.commandFor(id) ?? "").trim();
        if (cmd === "") {
            console.warn("[PowerService] unknown action or empty command:", id);
            return;
        }
        if (root.live)
            Quickshell.execDetached(["sh", "-c", cmd]);
        else
            console.info("[PowerService] dry-run:", cmd);
    }
}
