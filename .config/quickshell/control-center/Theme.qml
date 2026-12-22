pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: theme
    property string mode: "light"
    readonly property bool dark: mode !== "light"
    // "terminal" usa as cores do tema do kitty no lugar das do wallpaper
    readonly property bool adaptive: mode === "wallpaper" || mode === "terminal"
    property color wallpaperAccent: "#b2c5e0"
    property color wallpaperTint: "#181e25"
    // botões das janelas no modo Mac: cores do kitty no modo terminal, senão as do Mac
    property var terminalTraffic: null
    readonly property var traffic: mode === "terminal" && terminalTraffic ? terminalTraffic
        : mode === "wallpaper" ? ["#ff5f57", "#febc2e", "#28c840"].map(c => Qt.tint(c, glass(wallpaperAccent, 0.4))) : ["#ff5f57", "#febc2e", "#28c840"]
    readonly property color titleBar: adaptive ? glass(wallpaperTint, 0.78) : dark ? "#c7121924" : "#66ffffff"
    readonly property color accent: adaptive ? wallpaperAccent : "#ededed"
    function glass(color, alpha) { return Qt.rgba(color.r, color.g, color.b, alpha); }
    function receive(text) {
        try { const data = JSON.parse(text); mode = data.mode; wallpaperAccent = data.accent; wallpaperTint = data.tint; terminalTraffic = data.traffic ?? null; } catch(e) { console.warn("Tema: resposta inválida"); }
    }
    readonly property color background: adaptive ? glass(wallpaperTint, 0.33) : dark ? "#54121924" : "#0fffffff"
    readonly property color barBackground: adaptive ? glass(wallpaperTint, 0.33) : dark ? "#54121924" : "#0fffffff"
    readonly property color barHover: adaptive ? glass(wallpaperAccent, 0.22) : dark ? "#73303b4b" : "#24ffffff"
    readonly property color barHoverBorder: dark ? "transparent" : "#33ffffff"
    readonly property color barSelected: adaptive ? glass(wallpaperAccent, 0.30) : dark ? "#7049576b" : "#29ffffff"
    readonly property color barBorder: dark ? "transparent" : "#1affffff"
    readonly property color card: "#0effffff"
    readonly property color hover: adaptive ? glass(wallpaperAccent, 0.22) : dark ? "#73303b4b" : "#1cffffff"
    readonly property color selected: adaptive ? glass(wallpaperAccent, 0.30) : dark ? "#7049576b" : "#2affffff"
    readonly property color border: dark ? "transparent" : "#1affffff"
    readonly property color text: "#f5f5f5"
    readonly property color muted: "#99ffffff"
    readonly property color danger: "#ffb4ab"
    readonly property color tooltip: dark ? "#b8121924" : "#d04a5260"
    readonly property string font: "SF Pro Display"
    readonly property string icons: "JetBrainsMono Nerd Font Propo"
    // Idioma = locale do sistema (/etc/locale.conf); "en" para LANG=en_*, senão português.
    property string lang: "pt"
    readonly property bool en: lang === "en"
    readonly property var locale: Qt.locale(en ? "en_US" : "pt_BR")
    function tr(pt, english) { return en ? english : pt; }
    function setLanguage(value) {
        // A interface troca quando /etc/locale.conf muda (após a senha), junto com o reload do Hyprland.
        if (!["pt", "en"].includes(value) || value === lang || langWriter.running) return;
        langWriter.exec(["sh", "-c", "localectl set-locale LANG=\"$1\" && hyprctl reload >/dev/null", "_", value === "en" ? "en_US.UTF-8" : "pt_BR.UTF-8"]);
    }
    FileView {
        id: localeFile
        path: "/etc/locale.conf"
        watchChanges: true
        onLoaded: theme.lang = /^LANG=en/m.test(text()) ? "en" : "pt"
        onFileChanged: reload()
    }
    Process { id: langWriter }
    function setMode(value) {
        if (!["light", "dark", "wallpaper", "terminal"].includes(value)) return;
        mode = value;
        writer.exec(["python", Quickshell.shellDir + "/theme-mode.py", value]);
    }
    Process {
        id: reader
        running: true
        command: ["python", Quickshell.shellDir + "/theme-mode.py"]
        stdout: StdioCollector { onStreamFinished: theme.receive(text) }
    }
    Process { id: writer; stdout: StdioCollector { onStreamFinished: theme.receive(text) } }
    Process {
        id: kittyUpdater
        running: true
        command: ["python", Quickshell.shellDir + "/kitty_adaptive.py", "--refresh"]
        // o tema Adaptativo do kitty muda com o wallpaper; no modo terminal a interface acompanha
        onExited: if (theme.mode === "terminal" && !reader.running) reader.running = true
    }
    FileView {
        path: Quickshell.env("HOME") + "/.config/hypr/.current_wallpaper"
        watchChanges: true
        onFileChanged: {
            if (theme.mode === "wallpaper" && !reader.running && !writer.running) reader.running = true;
            if (!kittyUpdater.running) kittyUpdater.running = true;
        }
    }
    IpcHandler {
        target: "theme"
        function set(mode: string): void { theme.setMode(mode); }
        function status(): string { return theme.mode; }
        // chamado ao trocar o tema do kitty no Win+W
        function refresh(): void { if (theme.mode === "terminal" && !reader.running) reader.running = true; }
        function language(value: string): void { theme.setLanguage(value); }
    }
}
