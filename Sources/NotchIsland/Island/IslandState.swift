import SwiftUI

final class IslandState: ObservableObject {
    @Published var expanded = false
    /// Курсор лежит на вырезе и остров вот-вот раскроется — он немного «подрастает»
    @Published var peeking = false
    /// Остров всегда открывается на буфере
    @Published var tab: Tab = .clipboard
    /// Размер выреза (или его имитации на экране без выреза)
    @Published var notch = CGSize(width: 180, height: 32)
    /// Вырез у Mac есть, но текущий режим экрана его не использует (дублирование на проектор,
    /// разрешение 16:10): картинка начинается ниже выреза, и рисованный остров закрывал бы строку меню.
    /// Свёрнутый остров тогда уходит в край экрана и выезжает, когда курсор упёрся в верх по центру
    @Published var hidden = false
    /// Открыта страница настроек (шестерёнка справа от zzz) — вместо вкладки
    @Published var showSettings = false
    /// К какой строке прокрутить открывшиеся настройки (например, `SettingsView.claudeAccount`); nil — с начала
    @Published var settingsAnchor: String?
    /// Новому пользователю вокруг выреза пульсирует зелёное свечение — «курсор сюда».
    /// Гаснет навсегда, когда остров раскроют впервые; после обновлений не появляется
    @Published var showHint = UserDefaults.standard.string(forKey: DefaultsKey.islandHintVersion) == nil
    /// Есть обновление или оно ставится — внизу острова полоса с кнопкой и прогрессом
    @Published var updateBar = false
    /// Приложение обновилось — внизу острова плашка «Что нового» (полоса обновления важнее и встаёт на её место)
    @Published var whatsNewBar = WhatsNewBarState.none
    /// Открыт список изменений «Что нового» — вместо вкладки, как настройки
    @Published var showWhatsNew = false
    /// Показать меню под кнопкой (её рамка в координатах острова) или, без рамки, у курсора
    var openMenu: ((NSMenu, CGRect?) -> Void)?
    /// Меню карточки статистики или Claude — те же подробности, что у её значка в строке меню
    var cardMenu: ((MenuItem) -> NSMenu)?

    /// Высота раскрытого острова зависит от вкладки; что не влезло, прокручивается.
    /// Настройки открываются в высоте текущей вкладки: если бы остров уменьшился, курсор
    /// (например, на карточке Claude внизу) оказался бы снаружи и остров свернулся бы
    var expandedHeight: CGFloat {
        let tabHeight: CGFloat
        switch tab {
        case .clipboard: tabHeight = Metrics.clipboardHeight
        case .stats: tabHeight = Metrics.statsHeight
        }
        return tabHeight + Metrics.topInset + (updateBar || whatsNewBar != .none ? Metrics.updateBarHeight : 0)
    }

    /// Верхняя строка раскрытого острова: по высоте выреза, но не ниже кнопок
    var topBarHeight: CGFloat { max(notch.height, 32) }
}

enum Tab: String, CaseIterable {
    case clipboard, stats
    var title: String {
        switch self {
        case .clipboard: return L("Буфер")
        case .stats: return L("Статистика")
        }
    }
}
