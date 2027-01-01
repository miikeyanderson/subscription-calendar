import SwiftUI

struct BudgetEditor: View {
    let store: PurchaseStore
    let onFinished: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    @State private var amount: String
    @State private var failedToSave = false
    @FocusState private var input: Input?

    private enum Input { case budget }

    init(store: PurchaseStore, onFinished: @escaping () -> Void) {
        self.store = store
        self.onFinished = onFinished
        _amount = State(initialValue: (Decimal(store.budgetCents) / 100)
            .formatted(.number.grouping(.never).precision(.fractionLength(2))))
    }

    private var cents: Int? {
        Renewal.parseCents(amount, locale: locale).flatMap { PurchaseStore.validBudget.contains($0) ? $0 : nil }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                AmountField(title: "Each week, Thursday to Wednesday (USD)", label: "Budget",
                            spokenLabel: "Weekly budget in US dollars",
                            identifier: "spending.budget", amount: $amount, input: $input, field: .budget)
                    .padding(20)
                    .calendarSurface()
                if !amount.isEmpty && cents == nil {
                    FormWarning("Enter an amount above zero with up to eight digits and two decimal places.")
                }
            }
            .fontMedium(size: 16)
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
            .padding(.bottom, 32)
        }
        .softCalendarEdges()
        .scrollDismissesKeyboard(.interactively)
        .foregroundStyle(Color.calendarInk)
        .background(Color.calendarCanvas.ignoresSafeArea())
        .navigationTitle("Weekly budget")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { input = nil }
                    .accessibilityLabel("Dismiss keyboard")
            }
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel", systemImage: "xmark") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", systemImage: "checkmark", action: save)
                    .tint(cents == nil ? Color.calendarControl : Color.calendarInk)
                    .disabled(cents == nil)
                    .accessibilityHint(cents == nil ? "Enter an amount above zero." : "")
                    .accessibilityIdentifier("spending.budget.save")
            }
        }
        .alert("Couldn’t save changes", isPresented: $failedToSave) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your budget is unchanged. Try again in a moment.")
        }
    }

    private func save() {
        guard let cents else { return }
        do {
            try store.setBudget(cents)
            onFinished()
        } catch {
            failedToSave = true
        }
    }
}
