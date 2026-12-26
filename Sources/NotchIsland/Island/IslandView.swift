import SwiftUI

struct IslandView: View {
    @State private var retainContent = false
    @ObservedObject var state: IslandState
    @ObservedObject var clip: ClipboardStore
    @ObservedObject var awake: KeepAwake
    /// Не @ObservedObject: замеры раз в 2 секунды перерисовывают только вкладку статистики
    let stats: SystemStats
    let statsSettings: StatsSettings
    let usage: ClaudeUsage
    let updater: Updater


    var body: some View {
        let ex = state.expanded
        let peek = state.peeking && !ex
        // В покое плавные «ушки» даёт сам вырез. Подросший остров выходит за них —
        // рисуем свои, иначе по бокам торчат прямые углы
        let flare: CGFloat = ex ? Metrics.flareExpanded : (peek ? Metrics.flarePeek : 0)
        let bodyW: CGFloat = ex ? Metrics.expanded.width
            : state.notch.width + (peek && !state.hidden ? Metrics.peek.width : 0)
        // спрятанный остров в покое — нулевой высоты, а выглядывая, сразу выскакивает из края язычком
        let h: CGFloat = ex ? state.expandedHeight
            : state.hidden ? (peek ? Metrics.hiddenPeekHeight : 0)
            : state.notch.height + (peek ? Metrics.peek.height : 0)
        let shape = IslandShape(top: flare, bottom: ex ? 24 : (peek ? 12 : 10))

        ZStack(alignment: .top) {
            // При развороте анимации повторно используем уже собранные карточки.
            if ex || peek || retainContent {
                panelContent
                    .frame(width: Metrics.expanded.width, height: state.expandedHeight, alignment: .top)
                    .opacity(ex ? 1 : 0)
                    .allowsHitTesting(ex)
                    .accessibilityHidden(!ex)
                    .animation(.easeOut(duration: 0.15), value: ex)
                    .transition(.opacity)
            }
        }
        .frame(width: bodyW + 2 * flare, height: h, alignment: .top)
        .clipShape(shape)
        .background {
            IslandBackdrop()
                .clipShape(shape)
                .overlay(shape.stroke(.primary.opacity(0.12), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.22), radius: 12, y: 6)
                .allowsHitTesting(false)
                .opacity(ex || peek ? 1 : 0)
        }
        .task(id: ex) {
            if ex {
                retainContent = true
            } else if retainContent {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                guard !Task.isCancelled, !state.expanded else { return }
                retainContent = false
            }
        }
        // новому пользователю: зелёная линия по краю острова, пока его не раскроют впервые.
        // Под островом (видна только снаружи, поверх содержимого не ложится) и исчезает сразу,
        // без затухания, — пока остров раскрывается, её уже нет
        .background {
            if state.showHint && !ex && !state.hidden {
                HintGlow(shape: shape).transition(.identity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea()
            .foregroundStyle(.primary)
            // A nonactivating panel must still render enabled, active glass controls.
            .environment(\.appearsActive, true)
            // SwiftUI-анимация прерываема: при смене состояния она идёт от текущего значения
            // Переход из peek в expanded меняет оба флага за один кадр.
            .animation(ex ? Metrics.spring : peek
                       ? (state.hidden ? Metrics.hiddenPeekPop : .easeOut(duration: Metrics.hoverDelay))
                       : Metrics.collapse, value: ex ? 2 : peek ? 1 : 0)
    }

    var panelContent: some View {
        VStack(spacing: 0) {
            IslandGlassControls { topBar }
            Group {
                if state.showSettings {
                    SettingsView(usage: usage, clip: clip, stats: stats, statsSettings: statsSettings,
                                 awake: awake, updater: updater, anchor: state.settingsAnchor,
                                 openWhatsNew: openWhatsNew)
                } else if state.showWhatsNew {
                    WhatsNewView()
                } else {
                    switch state.tab {
                    case .clipboard:
                        ClipboardTab(clip: clip, expanded: state.expanded)
                    case .stats:
                        StatsTab(stats: stats, settings: statsSettings, usage: usage,
                                 openSettings: { openSettings(true, at: SettingsView.claudeAccount) },
                                 openDetails: { item in
                                     if let menu = state.cardMenu?(item) { state.openMenu?(menu, nil) }
                                 })
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 6)
            .padding(.bottom, 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if state.updateBar {
                UpdateBar(updater: updater)
                    .frame(height: Metrics.updateBarHeight, alignment: .top)
                    .transition(.opacity)
            } else if state.whatsNewBar == .shown {
                WhatsNewBar(open: openWhatsNew, close: closeWhatsNewBar)
                    .frame(height: Metrics.updateBarHeight, alignment: .top)
                    .transition(.opacity)
            }
        }
    }

    // MARK: Верхняя строка: вкладки слева от выреза, индикаторы справа, по центру — сам вырез

    func select(_ t: Tab) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            state.tab = t
            state.showSettings = false
            state.showWhatsNew = false
        }
    }

    func openSettings(_ open: Bool, at anchor: String? = nil) {
        state.settingsAnchor = anchor
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            state.showSettings = open
            if open { state.showWhatsNew = false }
        }
    }

    /// Плашка «Что нового» или строка «Версия» в настройках: список изменений вместо вкладки
    func openWhatsNew() {
        WhatsNew.markSeen()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            state.showSettings = false
            state.showWhatsNew = true
            if state.whatsNewBar == .shown { state.whatsNewBar = .closed }
        }
    }

    func closeWhatsNewBar() {
        WhatsNew.markSeen()
        withAnimation(.easeOut(duration: 0.2)) { state.whatsNewBar = .closed }
    }

    /// Пока в буфере выбраны записи, вместо вкладок и кнопок — что с ними сделать
    var topBar: some View {
        let side = max(0, (Metrics.expanded.width - state.notch.width) / 2)
        let selecting = !clip.selection.isEmpty
        return HStack(spacing: 0) {
            Group {
                if selecting {
                    SelectionActions(clip: clip, leading: true)
                } else {
                    HStack(spacing: 6) {
                        ForEach(Tab.allCases, id: \.self) { t in
                            TabButton(systemName: t == .clipboard ? "list.clipboard" : "chart.bar.fill",
                                      title: t.title,
                                      selected: state.tab == t && !state.showSettings && !state.showWhatsNew) {
                                select(t)
                            }
                        }
                        TabButton(systemName: "gearshape", title: L("Настройки"), selected: state.showSettings) {
                            openSettings(!state.showSettings)
                        }
                    }
                }
            }
            .transition(.opacity)
            .padding(.leading, 12)
            .frame(width: side, alignment: .leading)

            Color.clear.frame(width: state.notch.width)

            Group {
                if selecting {
                    SelectionActions(clip: clip, leading: false)
                } else {
                    // «Держать экран включенным»: по клику — меню сроков прямо под кнопкой
                    GeometryReader { g in
                        SleepButton(slashed: awake.active, help: awake.statusText) {
                            state.openMenu?(awake.makeMenu(header: true), g.frame(in: .global))
                        }
                    }
                    .frame(width: 116, height: 30)
                }
            }
            .transition(.opacity)
            .padding(.trailing, 12)
            .frame(width: side, alignment: .trailing)
        }
        .frame(height: state.topBarHeight)
        .padding(.top, Metrics.topInset)
        .animation(.easeOut(duration: 0.15), value: selecting)
    }
}

private struct TabButton: View {
    let systemName: String
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .symbolRenderingMode(.monochrome)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.primary)
                .frame(width: 26, height: 18)
        }
        .islandButton(prominent: selected)
        .controlSize(.regular)
        .help(title)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Подсказка «курсор сюда» вокруг свёрнутого острова: чёткая зелёная линия ровно по его краю
/// с лёгким ореолом, пульсирует яркостью. Верхний край приходится на сам вырез — его не видно
struct HintGlow: View {
    let shape: IslandShape
    @State private var pulse = false

    var body: some View {
        // половина линии — под чёрным островом, снаружи видна ровная полоса
        shape.stroke(Theme.ok, lineWidth: 4)
            .shadow(color: Theme.ok.opacity(0.8), radius: pulse ? 5 : 2)
            .opacity(pulse ? 1 : 0.45)
            .allowsHitTesting(false)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { pulse = true }
            }
    }
}

/// Материал всплывающей панели размывает содержимое других окон за NSPanel.
private struct IslandBackdrop: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.blendingMode = .behindWindow
        view.material = .popover
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}
