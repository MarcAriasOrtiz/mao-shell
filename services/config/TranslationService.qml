pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services.config
import "translationLogic.js" as Logic

// User-visible text (COMPONENT_SPECS.md §34.9). Part of the configuration
// service: the language is the setting `language` ("auto", "es" or "en") and
// the texts are translations/<language>.json, flat key -> text files.
//
// Use tr() inside bindings: they follow language and file changes.
// Dates and numbers are formatted with `locale`.
//
// Development only: MAO_SHELL_DEV_TRANSLATIONS_DIR replaces the directory.
Singleton {
    id: root

    readonly property string language: d.choice.language

    // Locale for dates and numbers: the system's when it has this language (so
    // its regional format is kept), otherwise the language's default one.
    readonly property var locale: Logic.localeMatches(Qt.locale().name, root.language) ? Qt.locale() : Qt.locale(root.language)

    // The locale's long date format without the weekday.
    readonly property string dateFormat: Logic.withoutWeekday(root.locale.dateFormat(Locale.LongFormat))

    // "initializing", "ready" or "degraded" (a file is missing or invalid; the
    // fallback language or the key is shown instead).
    readonly property string status: !d.currentDone || !d.fallbackDone ? "initializing" : root.errorString === "" ? "ready" : "degraded"
    readonly property string errorString: [d.choice.error, d.currentError, d.fallbackError].filter(e => e !== "").join("; ")

    // Text for a key, with {name} placeholders filled from params. Falls back
    // to Spanish and then to the key. Empty until the files have been read.
    function tr(key: string, params: var): string {
        const found = Logic.lookup([d.current, d.fallback], key);
        if (found.index < 0 && root.status === "initializing")
            return "";
        if (found.index !== 0 && root.status !== "initializing")
            d.reportMissing(root.language, key);
        return Logic.format(found.text, params);
    }

    QtObject {
        id: d

        readonly property var choice: Logic.chooseLanguage(ConfigService.values.language ?? "auto", Qt.locale().uiLanguages)
        readonly property string dir: Quickshell.env("MAO_SHELL_DEV_TRANSLATIONS_DIR") || Quickshell.shellPath("translations")

        property var current: ({})
        property var fallback: ({})
        property bool currentDone: false
        property bool fallbackDone: false
        property string currentError: ""
        property string fallbackError: ""

        // Keys already reported, changed in place: lookups inside bindings must
        // not notify.
        readonly property var reported: ({})

        function reportMissing(language, key) {
            const id = `${language}:${key}`;
            if (d.reported[id])
                return;
            d.reported[id] = true;
            console.warn(log, `missing text "${key}" in ${language}`);
        }

        // Returns { strings, error } and logs problems.
        function read(path, text) {
            const parsed = Logic.parse(text);
            const error = parsed.errors.length === 0 ? "" : `${path}: ${parsed.errors.slice(0, 5).join(", ")}`;
            if (error !== "")
                console.warn(log, error);
            return { strings: parsed.strings, error: error };
        }

        function failed(path, err) {
            const error = `cannot read ${path}: ${FileViewError.toString(err)}`;
            console.warn(log, error);
            return error;
        }

        onChoiceChanged: {
            if (d.choice.error !== "")
                console.warn(log, d.choice.error);
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.translation"
        defaultLogLevel: LoggingCategory.Info
    }

    FileView {
        id: currentFile

        path: `${d.dir}/${root.language}.json`
        watchChanges: true
        printErrors: false
        onLoaded: {
            const r = d.read(path, text());
            d.current = r.strings;
            d.currentError = r.error;
            d.currentDone = true;
        }
        onFileChanged: reload()
        onLoadFailed: err => {
            d.current = ({});
            d.currentError = d.failed(path, err);
            d.currentDone = true;
        }
    }

    FileView {
        id: fallbackFile

        path: `${d.dir}/${Logic.FALLBACK}.json`
        watchChanges: true
        printErrors: false
        onLoaded: {
            const r = d.read(path, text());
            d.fallback = r.strings;
            d.fallbackError = r.error;
            d.fallbackDone = true;
        }
        onFileChanged: reload()
        onLoadFailed: err => {
            d.fallback = ({});
            d.fallbackError = d.failed(path, err);
            d.fallbackDone = true;
        }
    }

    // Diagnostics: `qs ipc call translation status`, `tr <key>`, `date <ISO>`.
    IpcHandler {
        target: "translation"

        function status(): string {
            return `${root.status} (${root.language}, ${root.locale.name})`;
        }

        function tr(key: string): string {
            return root.tr(key, {});
        }

        function date(iso: string): string {
            return new Date(iso).toLocaleDateString(root.locale, Locale.LongFormat);
        }
    }
}
