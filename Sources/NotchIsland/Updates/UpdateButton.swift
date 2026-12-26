import SwiftUI

/// Полоса внизу острова: «Доступно обновление», затем прогресс скачивания и установки
struct UpdateBar: View {
    @ObservedObject var updater: Updater

    var body: some View {
        switch updater.phase {
        case .available, .ready:
            GreenButton(icon: "arrow.down.circle.fill", title: "Доступно обновление",
                        help: "Поставить новую версию — приложение перезапустится") { updater.update() }
        case .downloading(let p):
            ProgressCapsule(title: "Скачиваю обновление", progress: p)
        case .extracting(let p):
            ProgressCapsule(title: "Распаковываю", progress: p)
        case .installing:
            ProgressCapsule(title: "Устанавливаю", progress: nil)
        case .failed(let message):
            GreenButton(icon: "arrow.clockwise.circle.fill", title: "Не удалось обновить — ещё раз",
                        help: message, color: Theme.warning) { updater.update() }
        default:
            EmptyView()
        }
    }
}

/// Статус обновлений в настройках, справа от «Версия …»
struct UpdateStatus: View {
    @ObservedObject var updater: Updater

    var body: some View {
        switch updater.phase {
        case .idle:
            PillButton(title: "Проверить обновления") { updater.checkForUpdates() }
        case .checking:
            busy("Проверяю")
        case .upToDate:
            Label(L("Последняя версия"), systemImage: "checkmark.circle.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.ok)
        case .available(let v), .ready(let v):
            PillButton(title: L("Обновить до %@", v)) { updater.update() }
        case .downloading(let p):
            HStack(spacing: 8) {
                ProgressBar(progress: p).frame(width: 110, height: 6)
                Text(p.map { "\(Int(($0 * 100).rounded()))%" } ?? L("Скачиваю"))
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Color.primary.opacity(0.7))
            }
        case .extracting:
            busy("Распаковываю")
        case .installing:
            busy("Устанавливаю")
        case .failed(let message):
            HStack(spacing: 8) {
                Text(L("Не удалось")).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.danger)
                    .help(message)
                PillButton(title: "Ещё раз") { updater.update() }
            }
        }
    }

    func busy(_ text: String) -> some View {
        HStack(spacing: 6) {
            GlassActivityIndicator().frame(width: 14, height: 14)
            Text(L(text)).font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.primary.opacity(0.7))
        }
    }
}

/// Зелёная «таблетка»-кнопка внизу острова
struct GreenButton: View {
    let icon: String
    let title: String
    let help: String
    var color = Theme.ok
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 12, weight: .bold))
                Text(L(title)).font(.system(size: 12, weight: .semibold))
            }
            .frame(height: 26)
        }
        .islandButton(prominent: true, tint: color)
        .tint(color)
        .controlSize(.small)
        .help(L(help))
        .accessibilityLabel(L(title))
    }
}

/// «Скачиваю обновление · 45%» — капсула заполняется зелёным по мере загрузки
struct ProgressCapsule: View {
    let title: String
    /// nil — сколько осталось, неизвестно: капсула мягко пульсирует
    let progress: Double?
    var body: some View {
        HStack(spacing: 8) {
            Text(L(title)).font(.system(size: 12, weight: .semibold))
            if let progress {
                ProgressBar(progress: progress).frame(width: 80, height: 6)
                Text(progress, format: .percent.precision(.fractionLength(0))).monospacedDigit()
            } else {
                GlassActivityIndicator().frame(width: 16, height: 16)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .islandGlass(in: Capsule())
    }
}

struct ProgressBar: View {
    let progress: Double?

    var body: some View {
        GeometryReader { geometry in
            Color.clear
                .islandGlass(in: Capsule())
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(Theme.ok.opacity(0.8))
                        .frame(width: geometry.size.width * min(1, max(0, progress ?? 0.25)))
                }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityValue(progress.map { "\(Int(min(1, max(0, $0)) * 100))%" } ?? "")
    }
}

struct GlassActivityIndicator: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rotating = false

    var body: some View {
        Circle()
            .trim(from: 0.08, to: 0.8)
            .stroke(.primary, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
            .padding(3)
            .rotationEffect(.degrees(rotating && !reduceMotion ? 360 : 0))
            .islandGlass(in: Circle())
            .animation(reduceMotion ? nil : .linear(duration: 0.9).repeatForever(autoreverses: false),
                       value: rotating)
            .onAppear { rotating = true }
            .accessibilityHidden(true)
    }
}
