import Foundation

enum Language: String, CaseIterable {
    case english = "en"
    case russian = "ru"
    var title: String { self == .english ? "English" : "Русский" }
    var locale: Locale { Locale(identifier: self == .english ? "en_US" : "ru_RU") }
    static var current: Language {
        get {
            Language(rawValue: UserDefaults.standard.string(forKey: "interfaceLanguage") ?? "") ?? .english
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "interfaceLanguage") }
    }
}

/// Keep each pair together so adding a string always requires both languages.
enum L {
    static func text(_ en: String, _ ru: String) -> String {
        Language.current == .english ? en : ru
    }
    static var finish: String { text("Shell color", "Цвет корпуса") }
    static var accent: String { text("Interface accent", "Цвет интерфейса") }
    static var automatic: String { text("Automatic", "Автоматически") }
    static var unknownFinish: String { text("Unknown finish", "Цвет неизвестен") }
    static var manualFinish: String { text("Manual override", "Выбран вручную") }
    static var detectedFinish: String { text("Factory finish", "Заводская расцветка") }
    static var editions: String { text("Special editions", "Особые издания") }
    static var editionNote: String {
        text(
            "Approximate palette. Edition graphics are omitted.",
            "Цвета приблизительные, без рисунка особого издания.")
    }
    static var controllerDescription: String {
        text("Controller. Pressed buttons are highlighted.", "Геймпад. Нажатые кнопки подсвечены.")
    }
    static var noResponse: String {
        text(
            "DualSense did not respond. Check the USB cable.",
            "Нет ответа от DualSense. Проверьте USB-кабель.")
    }
    static var commandFailed: String {
        text(
            "The controller rejected the command. Check USB.", "Контроллер не принял команду. Проверьте USB.")
    }
    static var queryFailed: String {
        text(
            "The controller did not confirm the request. Check the firmware version.",
            "Контроллер не подтвердил запрос. Проверьте версию прошивки.")
    }
    static var noIdentity: String {
        text("Could not identify the controller.", "Не удалось определить ID геймпада.")
    }
    static var unlocked: String {
        text(
            "Write protection is off. Reconnect before calibrating.",
            "Память не защищена. Переподключите геймпад перед калибровкой.")
    }
    static var unusual: String {
        text(
            "Unrecognized stick settings. Only diagnostics are available.",
            "Нестандартные параметры стиков. Доступна только диагностика.")
    }
    static var firmwareUnsupported: String {
        text(
            "This firmware is not supported for calibration.",
            "Эта прошивка не поддерживает безопасную калибровку.")
    }
    static var interrupted: String {
        text(
            "Calibration was interrupted. Restart the controller.",
            "Калибровка прервана. Перезапустите геймпад.")
    }
    static var changed: String {
        text(
            "The controller or its settings changed. Reconnect it.",
            "Геймпад или его параметры изменились. Подключите его заново.")
    }
    static var unconfirmed: String {
        text(
            "Calibration was not confirmed. Restart the controller.",
            "Калибровка не подтверждена. Перезапустите геймпад.")
    }
    static var damaged: String { text("This profile is damaged.", "Повреждён профиль.") }
    static var applyFailed: String {
        text(
            "The controller did not apply the profile. Restart it.",
            "Контроллер не применил профиль. Перезапустите геймпад.")
    }
    static var lockFailed: String {
        text(
            "Could not confirm write protection. Power cycle the DualSense.",
            "Не удалось проверить защиту памяти. Выключите и включите DualSense.")
    }
    static var writeChanged: String {
        text("The settings changed during the write.", "Параметры изменились при записи.")
    }
    static var startTitle: String { text("Calibrate stick centers?", "Откалибровать центр стиков?") }
    static var writeTitle: String { text("Save to DualSense memory?", "Записать в память DualSense?") }
    static var stopTitle: String { text("Stop calibration?", "Прервать калибровку?") }
    static var restartTitle: String { text("Restart DualSense?", "Перезапустить DualSense?") }
    static var applyTitle: String { text("Apply this profile temporarily?", "Применить профиль временно?") }
    static var deleteTitle: String { text("Delete this profile from your Mac?", "Удалить профиль с Mac?") }
    static var start: String { text("Start", "Начать") }
    static var write: String { text("Write", "Записать") }
    static var restart: String { text("Restart", "Перезапустить") }
    static var apply: String { text("Apply", "Применить") }
    static var delete: String { text("Delete", "Удалить") }
    static var startExplanation: String {
        text(
            "Move both sticks together in four directions. Keep USB connected. The original settings will be saved on your Mac. Changes last until restart.",
            "Понадобятся четыре движения обоими стиками. Не отключайте USB. Исходные параметры сохранятся на Mac. Изменения действуют до перезапуска."
        )
    }
    static var writeExplanation: String {
        text(
            "The current calibration will replace the one stored in your controller. This is an unofficial procedure. Keep USB connected through the automatic restart.",
            "Текущая калибровка заменит сохранённую в геймпаде. Это неофициальная процедура. Не отключайте USB до окончания записи и автоматического перезапуска."
        )
    }
    static var restartExplanation: String {
        text(
            "Temporary changes will be discarded. Your local profiles will be kept.",
            "Временные изменения будут сброшены. Сохранённые профили останутся на Mac.")
    }
    static var applyExplanation: String {
        text(
            "Both sticks will use these settings until restart. Use the Calibration tab to save them permanently.",
            "Параметры обоих стиков изменятся до перезапуска. Для постоянной записи используйте вкладку «Калибровка»."
        )
    }
    static var deleteExplanation: String {
        text(
            "This does not change the settings in your controller.",
            "Параметры в геймпаде останутся без изменений.")
    }
    static func recorded(_ date: Date) -> String {
        date.formatted(
            .dateTime.day().month(.abbreviated).year().hour().minute().second().locale(
                Language.current.locale))
    }
    static func shortDate(_ date: Date) -> String {
        date.formatted(
            .dateTime.day().month(.twoDigits).year(.twoDigits).hour().minute().locale(Language.current.locale)
        )
    }
    static var saveTitle: String { text("Save profile on this Mac", "Сохранить профиль на Mac") }
    static var profileName: String { text("Profile name", "Название профиля") }
    static func snapshotDescription(_ name: String) -> String {
        text(
            "This profile includes settings for both sticks on \(name).",
            "Профиль привязан к \(name) и содержит параметры обоих стиков.")
    }
    static var cancel: String { text("Cancel", "Отмена") }
    static var save: String { text("Save", "Сохранить") }
    static var close: String { text("Close", "Закрыть") }
    static var connectionChanged: String {
        text("Connection changed. Please try again.", "Подключение изменилось. Повторите действие.")
    }
    static var controllers: String { text("CONTROLLERS", "КОНТРОЛЛЕРЫ") }
    static var offline: String { text("Offline", "Офлайн") }
    static var another: String {
        text("Connect another DualSense via USB", "Подключите ещё один DualSense по USB")
    }
    static func connected(_ count: Int) -> String { text("Connected  \(count)", "Подключено  \(count)") }
    static var autoDetect: String {
        text(
            "Connect a DualSense via USB to add it here.",
            "Новый DualSense появится здесь при подключении по USB.")
    }
    static var help: String { text("How to use", "Как пользоваться") }
    static var connect: String { text("Connect DualSense", "Подключите DualSense") }
    static var editController: String { text("Edit controller name and color", "Имя и цвет геймпада") }
    static var temporary: String { text("Temporary", "Временно") }
    static func frequency(_ rate: Int) -> String { text("USB  ·  \(rate) Hz", "USB  ·  \(rate) Гц") }
    static var waiting: String { text("Waiting for input…", "Ожидание данных…") }
    static var needCable: String { text("Use a USB data cable", "Нужен USB-кабель с передачей данных") }
    static var disconnected: String { text("Controller offline", "Геймпад не подключён") }
    static var empty: String {
        text(
            "Connect a standard DualSense to your Mac. Each controller gets its own profile.",
            "Подключите стандартный DualSense к Mac. Для каждого устройства PadScope создаст отдельный профиль."
        )
    }
    static var openProfiles: String { text("Open profiles", "Открыть профили") }
    static var badLibrary: String {
        text(
            "Profile data is damaged. Autosave has been disabled.",
            "Повреждён файл профилей. Автосохранение остановлено.")
    }
    static var upLeft: String { text("up and left", "вверх-влево") }
    static var upRight: String { text("up and right", "вверх-вправо") }
    static var downLeft: String { text("down and left", "вниз-влево") }
    static var downRight: String { text("down and right", "вниз-вправо") }
    static var ongoing: String { text("Calibration in progress", "Калибровка ещё идёт") }
    static var quitExplanation: String {
        text(
            "Finish calibration or restart the controller to discard temporary settings.",
            "Продолжите калибровку или перезапустите геймпад, чтобы сбросить временные изменения.")
    }
    static var resume: String { text("Continue", "Продолжить") }
    static var restartQuit: String { text("Restart and quit", "Перезапустить и выйти") }
    static var leftStick: String { text("Left stick", "Левый стик") }
    static var rightStick: String { text("Right stick", "Правый стик") }
    static func peak(_ count: Int) -> String {
        text("5-second peak  ·  \(count) samples", "Пик за 5 секунд  ·  \(count) замеров")
    }
    static func peaks(_ left: String, _ right: String) -> String {
        text("Left  \(left)     Right  \(right)", "Левый  \(left)     Правый  \(right)")
    }
    static var releaseFive: String {
        text("Release both sticks for 5 seconds", "Отпустите оба стика на 5 секунд")
    }
    static var rangeTest: String { text("Range test", "Проверка хода") }
    static var rangeInstructions: String {
        text(
            "Trace the rim of each stick and squeeze both triggers.", "Обведите стиками край и выжмите курки."
        )
    }
    static var resetTests: String { text("Clear measurements", "Сбросить замеры") }
    static var stop: String { text("Stop", "Остановить") }
    static var driftTest: String { text("Drift test", "Тест дрейфа") }
    static func maximum(_ value: Int) -> String { text("Max \(value)%", "Макс. \(value)%") }
    static func coverage(_ value: Int) -> String { text("Coverage  \(value)%", "Обход  \(value)%") }
    static func threshold(_ value: Int) -> String { text("Threshold  \(value)%", "Порог  \(value)%") }
    static func step(_ step: Int) -> String { text("Step \(step) of 4", "Шаг \(step) из 4") }
    static var release: String { text("Release both sticks", "Отпустите оба стика") }
    static var both: String { text("Move both sticks ", "Оба стика ") }
    static var calibrateCenter: String { text("Stick center calibration", "Калибровка центра") }
    static var instructions: String {
        text(
            "Move both sticks fully in the indicated direction, then release.\nPadScope will sample the center after each movement.",
            "Отклоняйте оба стика по стрелке до упора, затем отпускайте.\nPadScope сам зафиксирует центр после каждого движения."
        )
    }
    static var left: String { text("Left   ", "Левый   ") }
    static var right: String { text("Right   ", "Правый   ") }
    static var startCalibration: String { text("Start calibration", "Начать калибровку") }
    static var abort: String { text("Stop and restart", "Прервать и перезапустить") }
    static var tempCalibration: String { text("Temporary calibration", "Временная калибровка") }
    static var untilRestart: String {
        text("Changes will be lost on restart.", "Без записи сбросится после перезапуска.")
    }
    static var discard: String { text("Discard", "Сбросить") }
    static var saveDevice: String { text("Save to DualSense", "Записать в DualSense") }
    static func firmware(_ date: String) -> String { text("Firmware  \(date)", "Прошивка  \(date)") }
    static var protected: String { text("Write protection on", "Память защищена") }
    static var driftThreshold: String { text("Drift threshold", "Порог дрейфа") }
    static var thresholdExplanation: String {
        text(
            "Used only for the test in PadScope. Game and controller settings stay unchanged.",
            "Для оценки показаний в PadScope. Настройки игр и геймпада не меняются.")
    }
    static var localProfiles: String { text("Profiles on this Mac", "Профили на Mac") }
    static func profileNumber(_ number: Int) -> String { text("Profile \(number)", "Профиль \(number)") }
    static var saveCurrent: String { text("Save current", "Сохранить текущий") }
    static var active: String { text("Active", "Активен") }
    static var centers: String { text("LX, LY, RX, RY center values", "Центры LX, LY, RX, RY") }
    static var deleteLocal: String { text("Delete from Mac", "Удалить с Mac") }
    static var firstSnapshot: String {
        text(
            "Connect a controller with supported firmware to create the first snapshot.",
            "Для первого снимка подключите контроллер с поддерживаемой прошивкой.")
    }
    static var showFile: String { text("Show file in Finder", "Показать файл в Finder") }
    static func controller(_ suffix: String) -> String {
        text("Controller  ·  \(suffix)", "Контроллер  ·  \(suffix)")
    }
    static var name: String { text("Name", "Название") }
    static var helpConnect: String {
        text(
            "Connect a standard DualSense with a USB data cable. Each controller has its own color, name, and profiles. Select one in the sidebar.",
            "Подключите стандартный DualSense кабелем USB с передачей данных. У каждого геймпада свой цвет, имя и набор профилей. Для выбора нажмите на него слева."
        )
    }
    static var check: String { text("Diagnostics", "Проверка") }
    static var helpCheck: String {
        text(
            "The percentage beside each stick shows its distance from center. Slowly trace the rim. Coverage is the share of directions that reached 90% travel. Diagonals can exceed 100%. Release both sticks for the drift test.",
            "Процент рядом со стиком показывает расстояние от центра. Обведите край медленно. «Обход» показывает долю направлений, в которых достигнуто 90% хода. На диагоналях отклонение может быть больше 100%. Для теста дрейфа отпустите стики."
        )
    }
    static var calibrate: String { text("Calibration", "Калибровка") }
    static var helpCalibrate: String {
        text(
            "The four steps adjust stick centers only. Keep USB connected. Test before writing to the controller. Calibration may not fix sticking or jitter.",
            "Четыре движения корректируют только центр. Не отключайте кабель. Проверьте результат перед записью. Если стик заедает или дёргается, калибровка может не помочь."
        )
    }
    static var profiles: String { text("Profiles", "Профили") }
    static var helpProfiles: String {
        text(
            "Snapshots are stored on this Mac. Applying a snapshot lasts until restart. To keep it on the controller, go to Calibration → Save to DualSense.",
            "Снимки сохраняются на этом Mac. Применённый снимок действует до перезапуска. Чтобы сохранить его в геймпаде, выберите «Калибровка» → «Записать в DualSense»."
        )
    }
    static var gotIt: String { text("Got it", "Понятно") }
    static var usbUnavailable: String {
        text(
            "USB access is unavailable. Close other controller tools and restart PadScope.",
            "Нет доступа к USB. Закройте другие утилиты геймпадов и перезапустите PadScope.")
    }
    static var writeFileError: String {
        text("Could not save this profile on your Mac. ", "Не удалось записать профиль на Mac. ")
    }
    static var lost: String {
        text(
            "Connection lost. Restart DualSense and try again.",
            "Связь потеряна. Перезапустите DualSense и начните заново.")
    }
    static var duplicate: String {
        text(
            "Two controllers have the same ID. Disconnect one of them.",
            "Совпадают ID двух устройств. Отключите одно из них.")
    }
    static var timeout: String {
        text(
            "Could not check the saved settings after restart. Reconnect the same controller and compare it with the saved profile.",
            "Не удалось проверить сохранение после перезапуска. Подключите тот же геймпад и сравните значения с профилем."
        )
    }
    static var initial: String { text("First connection", "При подключении") }
    static var saved: String {
        text(
            "Calibration saved to DualSense and verified after restart.",
            "Калибровка сохранена в DualSense и проверена после перезапуска.")
    }
    static var mismatch: String {
        text(
            "The settings did not match after restart. No second write was attempted.",
            "После перезапуска параметры не совпали с профилем. Повторная запись не выполнялась.")
    }
    static var unplugged: String {
        text(
            "Controller disconnected. Reconnect it and try again.",
            "Контроллер отключён. Повторите проверку после подключения.")
    }
    static var tryRestart: String {
        text("Restart the controller to check it again.", "Перезапустите контроллер для повторной проверки.")
    }
    static var before: String { text("Before calibration", "До калибровки") }
    static var preparing: String { text("Preparing…", "Подготовка…") }
    static func sampling(_ step: Int) -> String { text("Sampling \(step) of 4…", "Замер \(step) из 4…") }
    static var after: String { text("After calibration", "После калибровки") }
    static var testNow: String {
        text(
            "Temporary centers applied. Check stick return before saving to the controller.",
            "Новый центр применён временно. Проверьте возврат стиков перед записью.")
    }
    static var beforeProfile: String { text("Before switching profiles", "До смены профиля") }
    static var applying: String { text("Applying profile…", "Применение профиля…") }
    static func applied(_ name: String) -> String {
        text("“\(name)” applied until restart.", "«\(name)» применён до перезапуска.")
    }
    static var deviceSave: String { text("Saved to DualSense", "Запись в DualSense") }
    static var writing: String {
        text("Writing to memory… Keep USB connected.", "Запись в память… Не отключайте USB.")
    }
    static var restarting: String {
        text(
            "Restarting… Reconnect USB if the controller does not respond.",
            "Перезапуск… Если геймпад не отвечает, переподключите USB.")
    }
}
