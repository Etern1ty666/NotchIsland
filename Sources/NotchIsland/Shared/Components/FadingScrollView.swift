import SwiftUI

/// Прокрутка без полосы: пока ниже есть ещё содержимое, нижний край растворяется
/// и висит стрелка вниз — по клику прокручивает до конца. scrollTo — id строки, к которой прокрутить
/// при появлении (и плавно — если сменится, пока страница открыта)
struct FadingScrollView<Content: View>: View {
    var scrollTo: String? = nil
    @ViewBuilder let content: () -> Content
    @State private var moreBelow = false
    @State private var moreAbove = false

    var body: some View {
        GeometryReader { outer in
            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    IslandGlassControls {
                        VStack(spacing: 0) {
                            content()
                            .environment(\.islandViewportHeight, outer.size.height)
                            .padding(.horizontal, 3)
                            .padding(.top, 3)
                            .padding(.bottom, 12)
                            Color.clear.frame(height: 0).id("end")
                        }
                    }
                    // где кончается содержимое — читаем изнутри: на macOS настройки (preference)
                    // из ScrollView наружу не доходят
                    .background(GeometryReader { g in
                        let frame = g.frame(in: .named("fadingScroll"))
                        Color.clear
                            .onAppear {
                                update(frame.maxY, visible: outer.size.height)
                                moreAbove = frame.minY < -2
                            }
                            .onChange(of: frame.maxY) { update($0, visible: outer.size.height) }
                            .onChange(of: frame.minY < -2) { moreAbove = $0 }
                    })
                }
                .coordinateSpace(name: "fadingScroll")
                .onAppear {
                    // после первой раскладки — иначе прокручивать ещё нечего
                    guard let scrollTo else { return }
                    DispatchQueue.main.async { proxy.scrollTo(scrollTo, anchor: .center) }
                }
                .onChange(of: scrollTo) { target in
                    guard let target else { return }
                    withAnimation(.easeInOut(duration: 0.35)) { proxy.scrollTo(target, anchor: .center) }
                }
                // прокрутка только вверх-вниз: вбок страница не уезжает и не пружинит
                .modifier(NoHorizontalBounce())
                // Fade only the scrolling area, never the footer control. This
                // removes the hard cut through the last partially visible card.
                .mask {
                    VStack(spacing: 0) {
                        LinearGradient(colors: [moreAbove ? .clear : .white, .white],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(height: 14)
                        Color.white
                        LinearGradient(colors: [.white, moreBelow ? .clear : .white],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(height: 28)
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 6) {
                    if moreBelow {
                        Button {
                            withAnimation(.easeInOut(duration: 0.35)) { proxy.scrollTo("end", anchor: .bottom) }
                        } label: {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Color.primary)
                                .frame(width: 34, height: 18)
                                .contentShape(Capsule())
                        }
                        .islandButton()
                        .controlSize(.small)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 4)
                        .help(L("Ниже есть ещё"))
                        .accessibilityLabel(L("Прокрутить вниз"))
                        .transition(.opacity)
                    }
                }
            }
        }
    }

    private func update(_ bottom: CGFloat, visible: CGFloat) {
        let more = bottom > visible + 2
        if more != moreBelow { withAnimation(.easeOut(duration: 0.2)) { moreBelow = more } }
    }
}

/// Пружина прокрутки — только когда содержимое больше окна (macOS 13.3+): не тянется вбок
struct NoHorizontalBounce: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 13.3, *) {
            content.scrollBounceBehavior(.basedOnSize)
        } else {
            content
        }
    }
}
