import SwiftUI

struct SubscriptionEditor: View {
    let store: RenewalStore
    let calendar: Calendar
    let review: SubscriptionReview
    let pushed: Bool
    let onFinished: (Date?) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    private enum Input { case name, price }
    private enum IconOption: Hashable { case logo, automatic, category(SubscriptionCategory) }
    @FocusState private var input: Input?
    private var valid: Bool { cents != nil && Renewal.cleanName(name) != nil }

    private var warningColor: Color { .calendarRemove }
    // Saving updates the store before the sheet finishes dismissing.
    // Keep the original title and actions for this presentation.
    @State private var editing: Bool
    // The day sheet passes in a newer plan when another window saves one.
    // Keep the version these fields came from, so that save is noticed.
    @State private var opened: Renewal
    @State private var name: String
    @State private var iconName: String
    @State private var iconChoice: SubscriptionCategory?
    @State private var hidesLogo: Bool?
    @State private var amount: String
    @State private var date: Date
    @State private var frequency: RenewalCadence
    @State private var confirmingRemoval = false
    @State private var failedToSave = false
    @State private var changedElsewhere = false
    @State private var removedElsewhere = false

    init(plan: Renewal, store: RenewalStore, calendar: Calendar,
         review: SubscriptionReview, pushed: Bool = false, onFinished: @escaping (Date?) -> Void) {
        self.store = store
        self.calendar = calendar
        self.review = review
        self.pushed = pushed
        self.onFinished = onFinished
        let editing = store.plans.contains { $0.id == plan.id }
        _editing = State(initialValue: editing)
        _opened = State(initialValue: plan)
        _name = State(initialValue: plan.name)
        _iconName = State(initialValue: plan.name)
        _iconChoice = State(initialValue: plan.savedIcon)
        _hidesLogo = State(initialValue: plan.hidesLogo)
        _amount = State(initialValue: editing ? Self.amount(of: plan) : "")
        _date = State(initialValue: plan.start.date(in: calendar) ?? Date())
        _frequency = State(initialValue: plan.cadence)
    }

    @Environment(\.locale) private var locale
    private var cents: Int? { Renewal.parseCents(amount, locale: locale) }

    private var merchant: SubscriptionMerchant { SubscriptionMerchant(name) }
    private var icon: SubscriptionCategory { iconChoice ?? review.icon(for: name) }

    private var savedLogo: UIImage? { review.logos[opened.id] }
    private var logo: UIImage? { hidesLogo == true ? nil : savedLogo }

    private var iconOption: Binding<IconOption> {
        Binding {
            logo == nil ? iconChoice.map(IconOption.category) ?? .automatic : .logo
        } set: { option in
            if savedLogo != nil { hidesLogo = option == .logo ? nil : true }
            switch option {
            case .logo: break
            case .automatic: iconChoice = nil
            case .category(let category): iconChoice = category
            }
        }
    }

    @ViewBuilder
    private var iconPicker: some View {
        Menu {
            Picker("Icon", selection: iconOption) {
                if savedLogo != nil {
                    Label("Brand logo", systemImage: "photo").tag(IconOption.logo)
                }
                Label("Automatic", systemImage: "sparkles").tag(IconOption.automatic)
                ForEach(SubscriptionCategory.allCases, id: \.self) { category in
                    Label(category.label, systemImage: category.symbol ?? "textformat")
                        .tag(IconOption.category(category))
                }
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 6) {
                if iconName.isEmpty && iconChoice == nil && logo == nil {
                    Image(systemName: "square.grid.2x2.fill")
                        .font(.title2)
                        .frame(width: 48, height: 48)
                        .background(Color.calendarPaper, in: .rect(cornerRadius: 15))
                } else {
                    SubscriptionIcon(name: iconName, size: 48, category: iconChoice ?? review.icon(for: iconName), logo: logo)
                }
                Image(systemName: "chevron.down")
                    .font(.footnote.bold())
                    .foregroundStyle(Color.calendarDetail)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Subscription icon")
        .accessibilityValue(logo == nil ? icon.label : "Brand logo")
        .accessibilityIdentifier("subscriptions.icon")
    }

    private var stacked: Bool { typeSize > .large }

    private func field(_ title: LocalizedStringKey, @ViewBuilder control: () -> some View) -> some View {
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            Text(title)
                .fixedSize(horizontal: !stacked, vertical: true)
                .accessibilityHidden(true) // The native control announces its own label.
            if !stacked { Spacer(minLength: 0) }
            control()
        }
        .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
        .padding(.vertical, stacked ? 12 : 0)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(spacing: 16) {
                    let controls = stacked
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                        : AnyLayout(HStackLayout(spacing: 16))
                    controls {
                        iconPicker
                        TextField("Subscription name", text: $name,
                                  prompt: Text(stacked ? "Name" : "Subscription name").foregroundColor(.calendarDetail))
                            .textInputAutocapitalization(.words)
                            .accessibilityLabel("Subscription name")
                            .font(.headline)
                            .frame(minHeight: 44)
                            .focused($input, equals: .name)
                            .submitLabel(.next)
                            .onSubmit { input = .price }
                            .accessibilityIdentifier("subscriptions.name")
                    }
                    Divider()
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Price (USD)")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.calendarDetail)
                            .accessibilityHidden(true)
                        HStack(spacing: 5) {
                            Text("$").accessibilityHidden(true)
                            TextField("Price", text: $amount,
                                      prompt: Text("0.00").foregroundColor(.calendarDetail))
                                .keyboardType(.decimalPad)
                                .monospacedDigit()
                                .focused($input, equals: .price)
                                .accessibilityLabel("Price in US dollars")
                                .accessibilityIdentifier("subscriptions.price")
                        }
                        .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                        .frame(minHeight: 48)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { input = .price }
                }
                .padding(20)
                .calendarSurface()

                if !name.isEmpty && Renewal.cleanName(name) == nil {
                    Text("Use a name of 1 to 80 characters on one line.")
                        .font(.footnote)
                        .foregroundStyle(warningColor)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !amount.isEmpty && cents == nil {
                    Text("Enter a price with up to eight digits and two decimal places.")
                        .font(.footnote)
                        .foregroundStyle(warningColor)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(spacing: 0) {
                    field("First renewal") {
                        DatePicker("First renewal", selection: $date, displayedComponents: .date)
                            .environment(\.calendar, calendar)
                            .datePickerStyle(.compact)
                            .labelsHidden()
                            .accessibilityIdentifier("subscriptions.firstRenewal")
                    }
                    Divider()
                    field("Repeats") {
                        Picker("Repeats", selection: $frequency) {
                            ForEach(RenewalCadence.allCases) { Text($0.name).tag($0) }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("subscriptions.frequency")
                    }
                }
                .padding(.horizontal, 20)
                .calendarSurface()

                if editing {
                    Button(role: .destructive) { confirmingRemoval = true } label: {
                        Text("Remove from calendar")
                            .font(.body.weight(.medium))
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(warningColor)
                    .accessibilityIdentifier("subscriptions.remove")
                    .alert("Remove from calendar?", isPresented: $confirmingRemoval) {
                        Button("Cancel", role: .cancel) {}
                        Button("Remove", role: .destructive) { apply(removing: true) }
                    } message: {
                        Text("All its renewals will disappear. This won’t cancel your subscription.")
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
        .task(id: merchant) {
            // The initial responds immediately. Wait for a pause before
            // recoloring the icon so its palette doesn't cycle as you type.
            if merchant.name.first == SubscriptionMerchant(iconName).name.first {
                do { try await Task.sleep(for: .milliseconds(220)) } catch { return }
            }
            iconName = name
        }
        .foregroundStyle(Color.calendarInk)
        .background(Color.calendarCanvas.ignoresSafeArea())
        .navigationTitle(editing ? "Edit subscription" : "Add subscription")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { input = nil }
                    .accessibilityLabel("Dismiss keyboard")
            }
            if !pushed {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", systemImage: "checkmark") { apply(removing: false) }
                    .tint(valid ? Color.calendarInk : Color.calendarControl)
                    .disabled(!valid)
                    .accessibilityHint(valid ? "" : "Enter a name and a positive price.")
                    .accessibilityIdentifier("subscriptions.save")
            }
        }
        .alert("Couldn’t save changes", isPresented: $failedToSave) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your calendar is unchanged. Try again in a moment.")
        }
        .alert("Subscription changed", isPresented: $changedElsewhere) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("It was changed in another window, so your change wasn’t made. You’re now seeing the latest version.")
        }
        .alert("Subscription removed", isPresented: $removedElsewhere) {
            Button("OK", role: .cancel) { onFinished(nil) }
        } message: {
            Text("It was already removed from your calendar in another window.")
        }
    }

    private static func amount(of plan: Renewal) -> String {
        plan.price.formatted(.number.grouping(.never).precision(.fractionLength(2)))
    }

    private func show(_ latest: Renewal) {
        opened = latest
        name = latest.name
        iconName = latest.name
        iconChoice = latest.savedIcon
        hidesLogo = latest.hidesLogo
        amount = Self.amount(of: latest)
        date = latest.start.date(in: calendar) ?? Date()
        frequency = latest.cadence
    }

    private func apply(removing: Bool) {
        do {
            if removing {
                try store.remove(opened)
                onFinished(nil)
            } else if let cents, let clean = Renewal.cleanName(name) {
                var updated = Renewal(id: opened.id, name: clean, cents: cents, start: BillingDay(date, in: calendar),
                                      cadence: frequency, kind: icon.renewalKind)
                updated.iconKey = iconChoice?.rawValue ?? "automatic"
                updated.hidesLogo = hidesLogo
                if editing { try store.edit(opened, to: updated) } else { try store.add(updated) }
                onFinished(!editing || updated.start != opened.start ? date : nil)
            }
        } catch RenewalStore.Failure.changedEntry(let latest) {
            input = nil
            show(latest)
            changedElsewhere = true
        } catch RenewalStore.Failure.missingEntry {
            removedElsewhere = true
        } catch {
            failedToSave = true
        }
    }
}

private extension View {
    @ViewBuilder func softCalendarEdges() -> some View {
        if #available(iOS 26, *) { scrollEdgeEffectStyle(.soft, for: .all) }
        else { self }
    }
}
