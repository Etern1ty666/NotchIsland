import SwiftUI
import AppKit
import IOKit.pwr_mgt

final class KeepAwake: NSObject, ObservableObject {
    /// Сроки в меню; nil — пока не выключат вручную
    static let options: [(title: String, minutes: Int?)] = [
        ("30 минут", 30), ("1 час", 60), ("3 часа", 180), ("8 часов", 480), ("Всегда", nil),
    ]

    @Published private(set) var active = false
    /// Когда режим выключится сам; nil — держится, пока не выключат
    @Published private(set) var until: Date?
    /// Какой срок выбран (номер в options) — для галочки в меню и переключателя в настройках
    @Published private(set) var chosen: Int?
    private var assertionID: IOPMAssertionID = 0
    private var timer: Timer?

    @Published private(set) var countdown = ""

    override init() {
        super.init()
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification,
                     NSWorkspace.sessionDidBecomeActiveNotification] {
            center.addObserver(self, selector: #selector(refresh), name: name, object: nil)
        }
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(refresh),
            name: Notification.Name("com.apple.screenIsUnlocked"), object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(refresh),
            name: .NSSystemClockDidChange, object: nil)
    }

    deinit {
        timer?.invalidate()
        if active { IOPMAssertionRelease(assertionID) }
        DistributedNotificationCenter.default().removeObserver(self)
    }

    @objc private func refresh(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in self?.update() }
    }

    func update(now: Date = Date()) {
        guard active, let until else { return }
        guard until > now else { disable(); return }
        let value = Self.shortRemaining(until: until, now: now)
        if countdown != value { countdown = value }
    }

    func enable(minutes: Int?) {
        if !active {
            let result = IOPMAssertionCreateWithName(
                kIOPMAssertionTypeNoDisplaySleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                "NotchIsland: экран не гаснет" as CFString,
                &assertionID)
            guard result == kIOReturnSuccess else { return }
        }
        // повторный выбор срока просто перезапускает отсчёт
        timer?.invalidate()
        timer = nil
        until = minutes.map { Date().addingTimeInterval(TimeInterval($0) * 60) }
        active = true
        if until != nil {
            // Повторная проверка также страхует пропущенное уведомление пробуждения.
            let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.update() }
            RunLoop.main.add(t, forMode: .common)
            timer = t
            update()
        } else {
            countdown = ""
        }
    }

    func disable() {
        timer?.invalidate()
        timer = nil
        guard active else { return }
        IOPMAssertionRelease(assertionID)
        assertionID = 0
        countdown = ""
        chosen = nil
        until = nil
        active = false
    }

    /// Название режима — в меню и подсказках
    static var title: String { L("Держать экран включенным") }

    var statusText: String {
        guard active else { return Self.title }
        guard let until else { return Self.title + " · " + L("Пока не выключите") }
        return L("Экран не гаснет до %@", until.formatted(date: .omitted, time: .shortened))
    }

    /// «Ещё 25 мин · до 14:30», «Пока не выключите» — в меню значка zzz
    var remainingText: String {
        guard active else { return L("Выключено") }
        guard let until else { return L("Пока не выключите") }
        let m = max(1, Int((until.timeIntervalSinceNow / 60).rounded(.up)))
        return L("Ещё %@ · до %@", formatMinutes(m), until.formatted(date: .omitted, time: .shortened))
    }

    /// Сколько осталось — одной единицей для строки меню: «3ч», «25м», «40с».
    /// Округляем вверх: «25м» — осталось не больше 25 минут
    static func shortRemaining(until: Date, now: Date = Date()) -> String {
        let s = until.timeIntervalSince(now)
        guard s > 0 else { return "" }
        if s > 3600 { return "\(Int((s / 3600).rounded(.up)))" + L("ч") }
        if s > 60 { return "\(Int((s / 60).rounded(.up)))" + L("м") }
        return "\(Int(s.rounded(.up)))" + L("с")
    }

    /// Меню сроков — одно и то же у кнопки на острове и в строке меню.
    /// header — с названием режима (у кнопки zzz); в строке меню название уже у пункта-родителя
    func makeMenu(header: Bool) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        fill(menu, header: header)
        return menu
    }

    /// Пункты меню сроков — в готовое меню. header — с названием режима (у кнопки zzz на острове);
    /// в строке меню — только сроки
    func fill(_ menu: NSMenu, header: Bool) {
        update()
        if header {
            let title = NSMenuItem(title: active ? remainingText : Self.title, action: nil, keyEquivalent: "")
            title.isEnabled = false
            menu.addItem(title)
            menu.addItem(.separator())
        }
        for (i, o) in Self.options.enumerated() {
            let item = NSMenuItem(title: L(o.title), action: #selector(pick(_:)), keyEquivalent: "")
            item.target = self
            item.tag = i
            item.state = active && chosen == i ? .on : .off
            menu.addItem(item)
        }
        if active {
            menu.addItem(.separator())
            let off = NSMenuItem(title: L("Выключить"), action: #selector(turnOff), keyEquivalent: "")
            off.target = self
            menu.addItem(off)
        }
    }

    /// Включить на срок из options (по номеру)
    func choose(_ index: Int) {
        enable(minutes: Self.options[index].minutes)
        if active { chosen = index }
    }

    @objc private func pick(_ sender: NSMenuItem) { choose(sender.tag) }

    @objc private func turnOff() { disable() }
}
