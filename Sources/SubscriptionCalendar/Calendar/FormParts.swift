import SwiftUI

/// A title beside its control, or above it at larger text sizes.
struct FormField<Control: View>: View {
    let title: LocalizedStringKey
    let control: Control

    @Environment(\.dynamicTypeSize) private var typeSize

    init(_ title: LocalizedStringKey, @ViewBuilder control: () -> Control) {
        self.title = title
        self.control = control()
    }

    var body: some View {
        let stacked = typeSize > .large
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 10))
        layout {
            Text(title)
                .fixedSize(horizontal: !stacked, vertical: true)
                .accessibilityHidden(true) // The native control announces its own label.
            if !stacked { Spacer(minLength: 0) }
            control
        }
        .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
        .padding(.vertical, stacked ? 12 : 0)
    }
}

struct AmountField<Field: Hashable>: View {
    let title: LocalizedStringKey
    let label: LocalizedStringKey
    let spokenLabel: LocalizedStringKey
    let identifier: String
    @Binding var amount: String
    let input: FocusState<Field?>.Binding
    let field: Field

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.calendarDetail)
                .accessibilityHidden(true)
            HStack(spacing: 5) {
                Text("$").accessibilityHidden(true)
                TextField(label, text: $amount, prompt: Text("0.00").foregroundColor(.calendarDetail))
                    .keyboardType(.decimalPad)
                    .monospacedDigit()
                    .focused(input, equals: field)
                    .accessibilityLabel(Text(spokenLabel))
                    .accessibilityIdentifier(identifier)
            }
            .font(.system(.largeTitle, design: .rounded, weight: .semibold))
            .frame(minHeight: 48)
        }
        .contentShape(Rectangle())
        .onTapGesture { input.wrappedValue = field }
    }
}

struct FormWarning: View {
    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(Color.calendarRemove)
            .fixedSize(horizontal: false, vertical: true)
    }
}

extension View {
    @ViewBuilder
    func softCalendarEdges() -> some View {
        if #available(iOS 26, *) { scrollEdgeEffectStyle(.soft, for: .all) } else { self }
    }
}
