pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.icons
import qs.components.indicators
import qs.components.inputs
import qs.components.layouts
import qs.components.motion
import qs.components.panels
import qs.components.text
import qs.core
import qs.services.activity
import qs.services.applications
import qs.services.audio
import qs.services.bluetooth
import qs.services.clipboard
import qs.services.config
import qs.services.files
import qs.services.hyprland
import qs.services.layout
import qs.services.media
import qs.services.network
import qs.services.notifications
import qs.services.panels
import qs.services.screenshot
import qs.services.session
import qs.services.system
import qs.services.theme
import qs.services.timer
import qs.services.tray
import qs.services.updates
import qs.services.usage
import qs.services.wallpaper
import qs.services.assistant
import qs.services.weather
import "core/moduleRegistry.js" as Registry

// mao-shell entry point.
//
// Startup order: shared services (services/) are singletons created on first
// use. Once the configuration has loaded, feature modules from the registry
// (core/moduleRegistry.js) are loaded through ModuleLoader, so a failing module
// does not stop the shell: "global" modules once, "screen" modules once per
// monitor inside its ScreenScope.
ShellRoot {
    id: root

    // Registry plus the development module. Development only:
    // scripts/run-nested.sh --dev-module sets MAO_SHELL_DEV_MODULE to a QML file
    // inside the repository (and MAO_SHELL_DEV_MODULE_KIND to "global" or
    // "screen"), which is loaded as the extra module "dev".
    readonly property var registry: Registry.build(Registry.MODULES,
        Registry.devEntry(Quickshell.env("MAO_SHELL_DEV_MODULE") || "", Quickshell.env("MAO_SHELL_DEV_MODULE_KIND") || ""))

    // Names disabled in the configuration (`modules.disabled`).
    readonly property var disabled: Registry.disabledNames(ConfigService.values.modules?.disabled ?? [], root.registry.entries)

    // Modules start only after the configuration has loaded, so a disabled
    // module is never started and stopped again at startup.
    readonly property bool configLoaded: ConfigService.status !== "initializing"
    readonly property var disabledModules: root.configLoaded ? root.disabled.names : root.registry.entries.map(e => e.name)

    // Referencing the services here creates them before any module is loaded.
    readonly property string configStatus: ConfigService.status
    readonly property string translationStatus: TranslationService.status
    readonly property string themeStatus: ThemeService.status
    readonly property string iconsStatus: IconService.status
    readonly property string panelsStatus: PanelService.status
    readonly property string applicationsStatus: ApplicationService.status
    readonly property string hyprlandStatus: HyprlandService.status
    readonly property string metricsStatus: SystemMetricsService.status
    readonly property string audioStatus: AudioService.status
    readonly property string mediaStatus: MediaService.status
    readonly property string networkStatus: NetworkService.status
    readonly property string bluetoothStatus: BluetoothService.status
    readonly property string notificationsStatus: NotificationService.status
    readonly property string sessionStatus: SessionService.status
    readonly property string updatesStatus: UpdateService.status
    readonly property string trayStatus: TrayService.status
    readonly property string weatherStatus: WeatherService.status
    readonly property string assistantStatus: AssistantService.status
    readonly property string bindsStatus: BindService.status
    readonly property string filesStatus: FileService.status
    readonly property string trashStatus: TrashService.status
    readonly property string recentStatus: RecentFileService.status
    readonly property string commandsStatus: CommandModeService.status
    readonly property string clipboardStatus: ClipboardService.status
    readonly property string wallpaperStatus: WallpaperService.status
    readonly property string animatedStatus: EngineService.status
    readonly property string palettesStatus: PaletteService.status
    readonly property string screenshotStatus: ScreenshotService.status
    // Applies the chosen keyboard layouts at start (P5-029).
    readonly property string keyboardStatus: KeyboardLayoutService.status
    readonly property string windowLookStatus: WindowLookService.status
    readonly property string windowRulesStatus: WindowRuleService.status
    // Applies Hyprland's settings at start (P5-031).
    readonly property string hyprlandOptionsStatus: HyprlandOptionService.status
    // Asks Hyprland to blur behind mao-shell's surfaces.
    readonly property string layerBlurStatus: LayerBlurService.status
    // Applies the kept display settings at start (P5-031).
    readonly property string displaysStatus: MonitorService.status
    // So `qs ipc call hyprlandImport` answers before Settings is open (P5-031).
    readonly property string hyprlandImportStatus: HyprlandImportService.status
    // So `qs ipc call lock` answers even without the lock module (P5-017).
    readonly property bool lockAvailable: LockService.available
    // Registers the custom actions' shortcuts at start (P5-019).
    readonly property string actionsStatus: ActionService.status
    // Follows the activity rules from the start (P5-018).
    readonly property string activityStatus: ActivityService.status
    readonly property string usageStatus: UsageService.status
    // Keeps the login screen with the wallpaper and palette (P5-036).
    readonly property string loginThemeStatus: LoginThemeService.status
    // So `qs ipc call bootTheme look` answers scripts/boot-theme.sh (P5-037).
    readonly property string bootThemeStatus: BootThemeService.status
    // Only answers IPC until something shows it (P7-001).
    readonly property string cleanupStatus: CleanupService.status
    // Gives Mao-Term the palette from the start (P5-035).
    readonly property string terminalLookStatus: TerminalThemeService.status
    readonly property bool editMode: EditModeService.active
    readonly property string layoutError: LayoutService.error

    LoggingCategory {
        id: log
        name: "mao.shell"
        defaultLogLevel: LoggingCategory.Info
    }

    // One scope per connected monitor, following hotplug and geometry changes.
    ScreenScopes {
        id: screens

        modules: Registry.ofKind(root.registry.entries, "screen")
        disabledModules: root.disabledModules
    }

    Instantiator {
        id: globalModules

        model: Registry.ofKind(root.registry.entries, "global")

        delegate: ModuleLoader {
            required property var modelData

            name: modelData.name
            path: modelData.path
            active: !root.disabledModules.includes(modelData.name)
        }
    }

    // Diagnostics: `qs ipc call modules list` returns a JSON array of
    // { name, kind, screen, status, error }.
    IpcHandler {
        target: "modules"

        function list(): string {
            const out = [];
            const describe = (loader, kind, screen) => ({
                name: loader.name,
                kind: kind,
                screen: screen,
                status: loader.status,
                error: loader.errorString
            });
            for (let i = 0; i < globalModules.count; i++) {
                const loader = globalModules.objectAt(i);
                if (loader !== null)
                    out.push(describe(loader, "global", ""));
            }
            for (const scope of screens.scopes)
                for (const loader of scope.moduleLoaders)
                    out.push(describe(loader, "screen", scope.name));
            return JSON.stringify(out);
        }
    }

    onDisabledChanged: {
        for (const error of root.disabled.errors)
            console.warn(log, error);
    }

    Component.onCompleted: {
        for (const error of root.registry.errors)
            console.warn(log, error);
        console.debug(log, `config service ${root.configStatus}, theme service ${root.themeStatus}`);
        console.info(log, `started, ${root.registry.entries.length} module(s) registered`);
    }
}
