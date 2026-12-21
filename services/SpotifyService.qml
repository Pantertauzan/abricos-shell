pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// Spotify-only MPRIS wrapper. Every property has a safe default while Spotify is closed.
// `position` / `length` are in seconds; `seek(seconds)` is an ABSOLUTE position.
Singleton {
    id: root

    readonly property var player: root._findPlayer(Mpris.players.values)
    readonly property bool available: player !== null

    readonly property bool isPlaying: player?.isPlaying ?? false
    readonly property string title: player?.trackTitle ?? ""
    readonly property string artist: player?.trackArtist ?? ""
    readonly property string album: player?.trackAlbum ?? ""
    readonly property string artUrl: player?.trackArtUrl ?? ""

    readonly property real length: (player?.lengthSupported ?? false) ? Math.max(0, root._num(player.length)) : 0
    readonly property real position: {
        if (!(player?.positionSupported ?? false))
            return 0;
        const p = Math.max(0, root._num(player.position));
        return root.length > 0 ? Math.min(p, root.length) : p;
    }

    readonly property bool canSeek: (player?.canSeek ?? false) && (player?.positionSupported ?? false)
    readonly property bool canGoNext: player?.canGoNext ?? false
    readonly property bool canGoPrevious: player?.canGoPrevious ?? false
    readonly property bool canTogglePlaying: player?.canTogglePlaying ?? false

    readonly property bool volumeSupported: player?.volumeSupported ?? false
    readonly property real volume: volumeSupported ? Math.max(0, Math.min(1, root._num(player.volume))) : 0

    function togglePlaying() {
        const p = root.player;
        if (p?.canTogglePlaying) p.togglePlaying();
    }

    function next() {
        const p = root.player;
        if (p?.canGoNext) p.next();
    }

    function previous() {
        const p = root.player;
        if (p?.canGoPrevious) p.previous();
    }

    function seek(seconds) {
        const p = root.player;
        if (!p || !root.canSeek) return;
        let s = Math.max(0, root._num(seconds));
        if (root.length > 0) s = Math.min(s, root.length);
        p.position = s;
    }

    function setVolume(v) {
        const p = root.player;
        if (!p || !p.volumeSupported || !p.canControl) return;
        p.volume = Math.max(0, Math.min(1, root._num(v)));
    }

    function _num(v) {
        const n = Number(v);
        return isFinite(n) ? n : 0;
    }

    function _findPlayer(list) {
        let fallback = null;
        const n = list?.length ?? 0;
        for (let i = 0; i < n; i++) {
            const p = list[i];
            if (!p) continue;
            const bus = String(p.dbusName ?? "").toLowerCase();
            if (bus === "org.mpris.mediaplayer2.spotify") return p;
            if (fallback === null && [p.identity, p.desktopEntry, bus]
                    .some(s => String(s ?? "").toLowerCase().indexOf("spotify") >= 0))
                fallback = p;
        }
        return fallback;
    }

    property int _menuOpenCount: 0

    function setMenuOpen(open) {
        root._menuOpenCount = Math.max(0, root._menuOpenCount + (open ? 1 : -1));
        if (open && root.player?.positionSupported)
            root.player.positionChanged();
    }

    // Re-emit MPRIS positionChanged only while SpotifyMenu or SpotifyWidget holds it open.
    Timer {
        interval: 1000
        repeat: true
        running: root._menuOpenCount > 0 && root.isPlaying && (root.player?.positionSupported ?? false)
        onTriggered: root.player?.positionChanged()
    }
}
