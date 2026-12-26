import SwiftUI

/// Semantic content colors work with the system glass in either appearance.
enum Theme {
    /// Спокойно / заметно / под завязку — нагрузка, лимиты, состояния
    static let ok = Color(red: 0.32, green: 0.86, blue: 0.47)
    static let warning = Color(red: 1.0, green: 0.74, blue: 0.2)
    static let critical = Color(red: 1.0, green: 0.36, blue: 0.32)
    /// Опасные действия и ошибки: «Отключить», «Отмена», предупреждения в настройках
    static let danger = Color(red: 1, green: 0.45, blue: 0.4)
    static let link = Color(red: 0.45, green: 0.7, blue: 1)
    /// Системный акцент выделения в буфере: рамка, номер и действия.
    static let selection = Color.accentColor
    /// Включён режим «Держать экран включенным»
    static let awake = Color.orange
    /// Карточка без данных (нет входа или ещё не загрузилось)
    static let idle = Color.primary.opacity(0.45)
    /// Оттенок «таблеток» в строке меню (поверх размытия): тёмный, одинаково читается на светлой и тёмной строке меню
    static let menuBarPill = Color(white: 0.11)
}

extension View {
    /// A separate native glass surface for each card, coordinated by the panel container.
    func cardBackground(_ tint: Color? = nil) -> some View {
        modifier(IslandCardSurface(tint: tint))
    }
}

private struct IslandViewportHeight: EnvironmentKey {
    static let defaultValue: CGFloat = .infinity
}

extension EnvironmentValues {
    var islandViewportHeight: CGFloat {
        get { self[IslandViewportHeight.self] }
        set { self[IslandViewportHeight.self] = newValue }
    }
}

private struct IslandCardSurface: ViewModifier {
    let tint: Color?
    @Environment(\.islandViewportHeight) private var viewportHeight
    @State private var visible = false

    func body(content: Content) -> some View {
        surface(content)
            // The clipboard flow layout measures all items. Off-screen cards must
            // retain their layout without allocating a glass sampling surface.
            .onGeometryChange(for: Bool.self) { proxy in
                let frame = proxy.frame(in: .named("fadingScroll"))
                return frame.maxY >= -24 && frame.minY <= viewportHeight + 24
            } action: { visible = $0 }
    }

    @ViewBuilder private func surface(_ content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        if #available(macOS 26.0, *), visible {
            if let tint {
                content.glassEffect(.clear.tint(tint).interactive(), in: shape)
            } else {
                content.glassEffect(.clear.interactive(), in: shape)
            }
        } else if #available(macOS 26.0, *) {
            content
        } else {
            content.background(.ultraThinMaterial, in: shape)
        }
    }
}

/// Цвет по уровню нагрузки: спокойно / заметно / под завязку
func loadColor(_ u: Double, calm: Double = 0.5, busy: Double = 0.8) -> Color {
    if u < calm { return Theme.ok }
    if u < busy { return Theme.warning }
    return Theme.critical
}

/// «37%» — число крупно, знак процента мельче и тусклее; при высокой нагрузке число краснеет.
/// `color` задаёт цвет числа явно, `ink` — основной цвет (системный на острове, в строке меню — под неё)
func percentText(_ u: Double, size: CGFloat, warn: Bool = true, color: Color? = nil, ink: Color = .primary) -> Text {
    let number = Text("\(Int((u * 100).rounded()))")
        .font(.system(size: size, weight: .semibold, design: .rounded).monospacedDigit())
        .foregroundColor(color ?? (warn && u >= 0.8 ? loadColor(u) : ink))
    let sign = Text("%")
        .font(.system(size: size * 0.75, weight: .semibold, design: .rounded))
        .foregroundColor(ink.opacity(0.5))
    return Text("\(number)\(sign)")
}

/// Крупное значение с подписью помельче и потусклее: «13,3 ГБ из 16,0 ГБ»
func valueText(_ big: String, _ small: String = "") -> Text {
    let b = Text(big).font(.system(size: 20, weight: .semibold, design: .rounded).monospacedDigit())
    let s = Text(small).font(.system(size: 11, weight: .medium)).foregroundColor(Color.primary.opacity(0.45))
    return Text("\(b)\(s)")
}
