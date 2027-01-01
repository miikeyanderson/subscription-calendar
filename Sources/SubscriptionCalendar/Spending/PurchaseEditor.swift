import SwiftUI

struct PurchaseEditor: View {
    let store: PurchaseStore
    let calendar: Calendar
    /// Receives the purchase's day when it was added or moved.
    let onFinished: (Date?) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    @State private var editing: Bool
    @State private var opened: Purchase
    @State private var amount: String
    @State private var name: String
    @State private var date: Date
    @State private var category: PurchaseCategory?
    @State private var confirmingRemoval = false
    @State private var failedToSave = false
    @State private var changedElsewhere = false
    @State private var removedElsewhere = false
    @FocusState private var input: Input?

    private enum Input { case amount, name }

    init(purchase: Purchase?, today: Date, store: PurchaseStore, calendar: Calendar, onFinished: @escaping (Date?) -> Void) {
        self.store = store
        self.calendar = calendar
        self.onFinished = onFinished
        let opened = purchase ?? Purchase(name: "", cents: 0, day: BillingDay(today, in: calendar))
        _editing = State(initialValue: purchase != nil)
        _opened = State(initialValue: opened)
        _amount = State(initialValue: purchase.map(Self.amount) ?? "")
        _name = State(initialValue: opened.name)
        _date = State(initialValue: opened.day.date(in: calendar) ?? today)
        _category = State(initialValue: opened.category)
    }

    private var cents: Int? {
        Renewal.parseCents(amount, locale: locale).flatMap { Purchase.validCents.contains($0) ? $0 : nil }
    }

    private var valid: Bool { cents != nil && Renewal.cleanName(name) != nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                AmountField(title: "Amount (USD)", label: "Amount", spokenLabel: "Amount in US dollars",
                            identifier: "spending.amount", amount: $amount, input: $input, field: .amount)
                    .padding(20)
                    .calendarSurface()

                if !amount.isEmpty && cents == nil {
                    FormWarning("Enter an amount with up to eight digits and two decimal places.")
                }

                VStack(spacing: 0) {
                    FormField("Name") {
                        TextField("Name", text: $name, prompt: Text("Where or what").foregroundColor(.calendarDetail))
                            .textInputAutocapitalization(.words)
                            .multilineTextAlignment(.trailing)
                            .focused($input, equals: .name)
                            .submitLabel(.done)
                            .accessibilityIdentifier("spending.name")
                    }
                    Divider()
                    FormField("Date") {
                        DatePicker("Date", selection: $date, in: calendar.pickerDays(including: date), displayedComponents: .date)
                            .environment(\.calendar, calendar)
                            .datePickerStyle(.compact)
                            .labelsHidden()
                            .accessibilityIdentifier("spending.day")
                    }
                    Divider()
                    FormField("Category") {
                        Picker("Category", selection: $category) {
                            Text("None").tag(PurchaseCategory?.none)
                            ForEach(PurchaseCategory.allCases) { category in
                                Label(category.name, systemImage: category.symbol).tag(PurchaseCategory?.some(category))
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("spending.category")
                    }
                }
                .padding(.horizontal, 20)
                .calendarSurface()

                if !name.isEmpty && Renewal.cleanName(name) == nil {
                    FormWarning("Use a name of 1 to 80 characters on one line.")
                }

                if editing {
                    Button(role: .destructive) { confirmingRemoval = true } label: {
                        Text("Remove purchase")
                            .font(.body.weight(.medium))
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.calendarRemove)
                    .accessibilityIdentifier("spending.remove")
                    .alert("Remove this purchase?", isPresented: $confirmingRemoval) {
                        Button("Cancel", role: .cancel) {}
                        Button("Remove", role: .destructive) { apply(removing: true) }
                    }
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
        .navigationTitle(editing ? "Edit purchase" : "Add purchase")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .onAppear { if !editing { input = .amount } }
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
                Button("Save", systemImage: "checkmark") { apply(removing: false) }
                    .tint(valid ? Color.calendarInk : Color.calendarControl)
                    .disabled(!valid)
                    .accessibilityHint(valid ? "" : "Enter an amount and a name.")
                    .accessibilityIdentifier("spending.save")
            }
        }
        .alert("Couldn’t save changes", isPresented: $failedToSave) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your purchases are unchanged. Try again in a moment.")
        }
        .alert("Purchase changed", isPresented: $changedElsewhere) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("It was changed in another window, so your change wasn’t made. You’re now seeing the latest version.")
        }
        .alert("Purchase removed", isPresented: $removedElsewhere) {
            Button("OK", role: .cancel) { onFinished(nil) }
        } message: {
            Text("It was already removed in another window.")
        }
    }

    private static func amount(of purchase: Purchase) -> String {
        (Decimal(purchase.cents) / 100).formatted(.number.grouping(.never).precision(.fractionLength(2)))
    }

    private func show(_ latest: Purchase) {
        opened = latest
        amount = Self.amount(of: latest)
        name = latest.name
        date = latest.day.date(in: calendar) ?? date
        category = latest.category
    }

    private func apply(removing: Bool) {
        do {
            if removing {
                try store.remove(opened)
                onFinished(nil)
            } else if let cents, let clean = Renewal.cleanName(name) {
                var updated = opened
                updated.name = clean
                updated.cents = cents
                updated.day = BillingDay(date, in: calendar)
                if category != opened.category { updated.category = category }
                if editing { try store.edit(opened, to: updated) } else { try store.add(updated) }
                onFinished(!editing || updated.day != opened.day ? date : nil)
            }
        } catch PurchaseStore.Failure.changedEntry(let latest) {
            input = nil
            show(latest)
            changedElsewhere = true
        } catch PurchaseStore.Failure.missingEntry {
            removedElsewhere = true
        } catch {
            failedToSave = true
        }
    }
}
