pragma Singleton
import Quickshell

Singleton {
    property string current: ""
    function toggle(name: string): void { current = current === name ? "" : name }
    function close(name: string): void { if (current === name) current = "" }
}
