import SwiftUI

/// Shared styling for our SwiftUI controls. Glass is rendered by SwiftUI;
/// button geometry and interaction belong to the app, with no stock button bezel.
extension View {
    func islandButton(prominent: Bool = false, circular: Bool = false, tint: Color? = nil) -> some View {
        buttonStyle(IslandGlassButtonStyle(selected: prominent, circular: circular, tint: tint))
    }

    @ViewBuilder
    func islandGlass<S: Shape>(in shape: S, tint: Color? = nil) -> some View {
        if #available(macOS 26.0, *) {
            if let tint {
                self.glassEffect(.clear.tint(tint), in: shape)
            } else {
                self.glassEffect(.clear, in: shape)
            }
        } else {
            self.background(.ultraThinMaterial, in: shape)
        }
    }
}

struct IslandGlassButtonStyle: ButtonStyle {
    var selected = false
    var circular = false
    var tint: Color?

    func makeBody(configuration: Configuration) -> some View {
        IslandGlassButtonBody(configuration: configuration, selected: selected,
                              circular: circular, tint: tint)
    }
}

private struct IslandGlassButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let selected: Bool
    let circular: Bool
    let tint: Color?
    @Environment(\.controlSize) private var controlSize
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var height: CGFloat {
        switch controlSize {
        case .mini: return 20
        case .small: return 26
        case .large: return 34
        default: return 30
        }
    }

    private var horizontalPadding: CGFloat {
        circular ? 0 : (controlSize == .mini ? 7 : 10)
    }

    private var label: some View {
        configuration.label
            .padding(.horizontal, horizontalPadding)
            .frame(minHeight: height)
            .frame(width: circular ? height : nil, height: circular ? height : nil)
            .foregroundStyle(configuration.role == .destructive ? Theme.danger : Color.primary)
            .contentShape(Capsule())
    }

    @ViewBuilder private var surface: some View {
        if #available(macOS 26.0, *) {
            if selected {
                label.glassEffect(.clear.tint((tint ?? .accentColor).opacity(0.3))
                    .interactive(enabled), in: Capsule())
            } else {
                label.glassEffect(.clear.interactive(enabled), in: Capsule())
            }
        } else {
            label.background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(selected ? (tint ?? .accentColor) : .clear, lineWidth: 1))
        }
    }

    var body: some View {
        surface
            .opacity(enabled ? 1 : 0.4)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct CircleIconButton: View {
    let systemName: String
    let help: String
    var active = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .semibold))
                .frame(width: 16, height: 16)
        }
        .islandButton(prominent: active, circular: true)
        .controlSize(.regular)
        .help(L(help))
        .accessibilityLabel(L(help))
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

struct PillButton: View {
    let title: String
    var destructive = false
    let action: () -> Void

    var body: some View {
        Button(role: destructive ? .destructive : nil, action: action) {
            Text(L(title))
                .font(.system(size: 11, weight: .semibold))
        }
        .islandButton()
        .controlSize(.small)
    }
}

struct HeaderButton: View {
    let title: String
    var help: String?
    let action: () -> Void

    var body: some View {
        Button(L(title), action: action)
            .islandButton()
            .controlSize(.mini)
            .help(L(help ?? ""))
    }
}

struct RefreshButton: View {
    let busy: Bool
    let action: () -> Void
    @State private var angle: Double = 0

    var body: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.6)) { angle += 360 }
            action()
        } label: {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: 10, weight: .semibold))
                .rotationEffect(.degrees(angle))
        }
        .islandButton(circular: true)
        .controlSize(.mini)
        .disabled(busy)
        .help(L("Обновить"))
        .accessibilityLabel(L("Обновить"))
    }
}

/// Separate glass segments, with no filled track behind the controls.
struct SegmentPicker<T: Hashable>: View {
    let options: [(value: T, title: String)]
    @Binding var selection: T

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.value) { option in
                Button {
                    selection = option.value
                } label: {
                    Text(L(option.title)).font(.system(size: 11, weight: .semibold))
                }
                .islandButton(prominent: selection == option.value)
                .accessibilityAddTraits(selection == option.value ? .isSelected : [])
            }
        }
        .controlSize(.mini)
        .fixedSize()
        .accessibilityElement(children: .contain)
        .onMoveCommand { direction in
            guard let index = options.firstIndex(where: { $0.value == selection }) else { return }
            switch direction {
            case .left where index > 0: selection = options[index - 1].value
            case .right where index + 1 < options.count: selection = options[index + 1].value
            default: break
            }
        }
    }
}

/// Group nearby controls so the system coordinates their glass rendering.
struct IslandGlassControls<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: 0) { content() }
        } else {
            content()
        }
    }
}
