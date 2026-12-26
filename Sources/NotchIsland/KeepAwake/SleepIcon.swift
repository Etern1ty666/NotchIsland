import SwiftUI

/// Значок «сон»: zzz, перечёркнутый, когда Mac не даём засыпать.
/// Своего «zzz.slash» в SF Symbols нет — черту рисуем сами; вдоль неё буквы прорезаны,
/// чтобы черта читалась поверх них
struct SleepIcon: View {
    let slashed: Bool
    var size: CGFloat = 12
    /// Цвет подложки под значком — им «прорезаем» буквы вдоль черты; nil — прорезь насквозь
    /// (значок на прозрачной строке меню)
    var background: Color?

    var body: some View {
        Image(systemName: "zzz")
            .font(.system(size: size, weight: .semibold))
            .overlay {
                if slashed {
                    ZStack {
                        Capsule().fill(background ?? .black).frame(width: size * 0.24, height: size * 1.4)
                            .blendMode(background == nil ? .destinationOut : .normal)
                        Capsule().frame(width: size * 0.1, height: size * 1.3)
                    }
                    .rotationEffect(.degrees(-45))
                }
            }
            .compositingGroup()
    }
}

/// Кнопка «не засыпать» с подсветкой при наведении; активный режим выделен заливкой
struct SleepButton: View {
    let slashed: Bool
    let help: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                SleepIcon(slashed: slashed, size: 14)
                Text(L("Не спать")).font(.system(size: 13, weight: .medium))
            }
            .frame(maxWidth: .infinity)
            .foregroundStyle(Theme.awake)
        }
        .islandButton(prominent: slashed, tint: Theme.awake)
        .background(Theme.awake.opacity(slashed ? 0 : 0.1), in: Capsule())
        .tint(Theme.awake)
        .accessibilityAddTraits(slashed ? .isSelected : [])
        .controlSize(.regular)
        .help(help)
        .accessibilityLabel(help)
    }
}
