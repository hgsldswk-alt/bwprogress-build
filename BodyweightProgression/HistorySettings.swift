import SwiftUI
import Charts

struct HistoryView: View {
    @EnvironmentObject private var store: AppStoreModel
    @State private var showOlder = false
    var open: (Modal) -> Void

    var body: some View {
        let allSessions = store.state.history
        let cutoff = store.recentCutoff
        let canSeeOlder = store.pro || showOlder
        let sessions = canSeeOlder ? allSessions : allSessions.filter { $0.startedAt >= cutoff }
        let milestones = store.state.milestones.filter { canSeeOlder || $0.date >= cutoff }
        PageHeader(title: L.t("tab.history"), subtitle: nil) {
            ShareControl(title: L.t("history.export"), id: "history.export", style: .plain,
                         premium: .init(feature: .export, showPaywall: { open(.paywall) }, consumeOnConfirm: false)) {
                (.init(("\u{feff}" + TrainingCSV.render(allSessions)).utf8), L.t("csv.filename") + ".csv")
            }
            .disabled(allSessions.isEmpty)
        }
        if !allSessions.isEmpty {
            PremiumAction(title: L.t("premium.charts"), id: "history.charts",
                          access: .init(feature: .charts, showPaywall: { open(.paywall) })) { open(.charts) }
        }
        if !store.pro && allSessions.contains(where: { $0.startedAt < cutoff }) {
            if showOlder {
                Action(title: L.t("premium.history.recent"), id: "history.recent", style: .outline) { showOlder = false }
            } else {
                PremiumAction(title: L.t("premium.history.full"), id: "history.full",
                              access: .init(feature: .fullHistory, showPaywall: { open(.paywall) })) { showOlder = true }
            }
        }
        if sessions.isEmpty { Text(L.t("history.empty")).foregroundStyle(Palette.muted).padding(.vertical, 22) }
        if !milestones.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(milestones.reversed())) { milestone in
                    HStack {
                        Text(milestone.headline).font(.subheadline.weight(.semibold))
                        Spacer()
                        Action(title: L.t("card.history"), id: "history.card") { open(.card(milestone)) }
                    }
                    .padding(.horizontal, 12)
                }
            }
            .panel()
        }
        let days = Dictionary(grouping: sessions) { $0.day.key }
        ForEach(days.keys.sorted(by: >), id: \.self) { key in
            if let daySessions = days[key], let first = daySessions.first {
                VStack(alignment: .leading, spacing: 6) {
                    Text(first.day.label(at: first.startedAt))
                        .font(.headline).accessibilityAddTraits(.isHeader)
                    VStack(spacing: 0) {
                        ForEach(daySessions) { session in
                            sessionRow(session)
                            if session.id != daySessions.last?.id { Divider().overlay(Palette.line) }
                        }
                    }
                    .panel()
                }
            }
        }
    }

    private func sessionRow(_ session: Session) -> some View {
        Button {
            open(.history(session))
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(session.title).font(.subheadline.weight(.semibold))
                    Text(session.day.label(at: session.startedAt, timeOnly: true))
                        .font(.caption).foregroundStyle(Palette.muted)
                }
                Spacer()
                Text(L.f("history.movements", session.entries.count))
                    .font(.caption).foregroundStyle(Palette.muted)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.action).accessibilityHidden(true)
            }
            .padding(12)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("history.session")
    }
}

struct TrainingCharts: View {
    @EnvironmentObject private var store: AppStoreModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.trainingTheme) private var theme
    @State private var selectedMove: String?

    private struct Performance: Identifiable {
        let id: UUID
        let date: Date
        let entry: Entry
    }

    var body: some View {
        let history = store.state.history
        let zone = store.zone
        let weeks = Dictionary(grouping: history) {
            TrainingState.week(at: $0.startedAt, zone: zone)?.start ?? $0.startedAt
        }
        let activeHistory = history.filter { $0.sheetID == store.state.activeSheetID }
        let performances = activeHistory.flatMap { session in
            session.entries.map { Performance(id: session.id, date: session.startedAt, entry: $0) }
        }
        let byMove = Dictionary(grouping: performances) { $0.entry.id }
        let movements = byMove.values.compactMap { $0.first?.entry }.sorted {
            $0.movement.title.localizedStandardCompare($1.movement.title) == .orderedAscending
        }
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                PageHeader(title: L.t("premium.charts"), subtitle: nil) {
                    Action(title: L.t("done"), id: "history.charts.done") { dismiss() }
                }
                Text(L.f("premium.charts.total", history.count)).font(.headline)
                Text(L.t("premium.charts.week")).font(.subheadline.weight(.semibold))
                Chart(weeks.keys.sorted(), id: \.self) { week in
                    BarMark(x: .value(L.t("premium.charts.week"), week, unit: .weekOfYear),
                            y: .value(L.t("premium.charts.sessions"), weeks[week]?.count ?? 0))
                        .foregroundStyle(theme.action)
                }
                .frame(height: 225)
                .padding(12)
                .panel()
                if let selection = movements.first(where: { $0.id == selectedMove }) ?? movements.first {
                    Picker(L.t("premium.charts.movement"), selection: Binding(get: { selection.id }, set: { selectedMove = $0 })) {
                        ForEach(movements) { entry in Text(entry.movement.title).tag(entry.id) }
                    }
                    let scores = (byMove[selection.id] ?? []).sorted { $0.date < $1.date }
                    Text(L.t("premium.charts.best")).font(.subheadline.weight(.semibold))
                    Chart(scores) { score in
                        if let best = score.entry.bestSet {
                            LineMark(x: .value(L.t("tab.history"), score.date),
                                     y: .value(selection.movement.unit.spoken, best.value))
                                .foregroundStyle(theme.action)
                            PointMark(x: .value(L.t("tab.history"), score.date),
                                      y: .value(selection.movement.unit.spoken, best.value))
                                .foregroundStyle(theme.action)
                        }
                    }
                    .frame(height: 190)
                    .padding(12)
                    .panel()
                }
            }
            .page()
        }
    }
}

struct SessionView: View {
    @EnvironmentObject private var store: AppStoreModel
    @Environment(\.dismiss) private var dismiss
    var sessionID: UUID

    var body: some View {
        ScrollView {
            if let session = store.state.sessions.first(where: { $0.id == sessionID }) {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(title: session.title, subtitle: session.day.label(at: session.startedAt)) {
                        Action(title: L.t("done"), id: "history.done") { dismiss() }
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(session.entries) { entry in
                            HStack {
                                Text(entry.movement.title).font(.body.weight(.semibold))
                                Spacer()
                                Text(entry.summary()).font(.body.monospacedDigit())
                                    .multilineTextAlignment(.trailing)
                                    .accessibilityLabel(entry.summary(spoken: true))
                                    .accessibilityIdentifier("history.sets.\(entry.movement.id)")
                            }
                            .padding(12)
                            if entry.id != session.entries.last?.id { Divider().overlay(Palette.line) }
                        }
                    }
                    .panel()
                }
                .page()
            }
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var store: AppStoreModel
    @State private var choosingPin = false
    @State private var choosingTheme = false
    @State private var widgetConfirm: PremiumFeature?
    @State private var confirmWidget = false
    var open: (Modal) -> Void
    @Binding var widgetOffer: PremiumFeature?

    var body: some View {
        PageHeader(title: L.t("tab.settings"), subtitle: nil) { EmptyView() }
        PremiumSettingsCard { open(.paywall) }
        VStack(alignment: .leading, spacing: 8) {
            Stepper(value: Binding(get: { store.state.goal }, set: { goal in
                store.change { $0.changeGoal(goal) }
            }), in: 1...7) {
                Text(L.f("settings.goal", store.state.goal)).font(.headline)
            }
            .accessibilityIdentifier("settings.goal")
            Text(L.t("settings.weekStart")).font(.caption).foregroundStyle(Palette.muted)
        }
        .padding(12).panel()

        RestSettings(timer: store.rest, openPaywall: { open(.paywall) })

        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("settings.sheets")).font(.headline).accessibilityAddTraits(.isHeader)
            ForEach(store.state.sheets) { sheet in
                HStack {
                    Text(sheet.title)
                    Spacer()
                    if sheet.id == store.state.activeSheetID {
                        Text(L.t("settings.active")).font(.caption.weight(.semibold)).foregroundStyle(Palette.action)
                    } else {
                        Action(title: L.t("settings.activate"), id: "settings.sheet.\(sheet.id)") { store.activate(sheet) }
                    }
                }
            }
            Action(title: L.t("settings.add"), id: "settings.new", style: .outline) {
                open(store.canAddSheet ? .editor(true) : .paywall)
            }
            Action(title: L.t("settings.edit"), id: "settings.edit", style: .outline) {
                open(.editor(false))
            }
        }
        .padding(12).panel()

        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("settings.widget")).font(.headline).accessibilityAddTraits(.isHeader)
            Text(L.t("settings.widget.help")).font(.caption).foregroundStyle(Palette.muted)
            if store.pro {
                Picker(selection: Binding<String?>(get: {
                    let pin = store.state.pinID
                    return store.sheet.currentMoves.contains { $0.id == pin } ? pin : nil
                }, set: { id in store.change { $0.pinID = id } })) {
                    Text(L.t("settings.widget.auto")).tag(nil as String?)
                    ForEach(store.sheet.currentMoves) { move in Text(move.title).tag(Optional(move.id)) }
                } label: {
                    Text(L.t("settings.widget.pin"))
                }
                .accessibilityIdentifier("settings.widget.pin")
                .frame(minHeight: 44)
            } else {
                PremiumAction(title: L.t("settings.widget.pin"), id: "settings.widget.locked",
                              access: .init(feature: .pin, showPaywall: { open(.paywall) },
                                            detailKey: "premium.preview.widget", consumeOnConfirm: false)) {
                    choosingPin = true
                }
                if choosingPin {
                    ForEach(store.sheet.currentMoves) { movement in
                        Action(title: movement.title, id: "widget.pin.\(movement.id)") {
                            store.usePreview(.pin, widgetPin: movement.id)
                            choosingPin = false
                        }
                    }
                }
            }
            widgetOption(.widgetStyles, title: "premium.widget.styles")
            widgetOption(.lockWidget, title: "premium.widget.lock")
        }
        .padding(12).panel()
        .onChange(of: widgetOffer, initial: true) { _, feature in
            guard let feature else { return }
            widgetOffer = nil
            requestWidget(feature)
        }
        .alert(L.t(store.pro ? "settings.widget" : "premium.preview.title"), isPresented: $confirmWidget,
               presenting: widgetConfirm) { feature in
            if !store.pro {
                Button(L.t("premium.preview.use")) { store.usePreview(feature) }
                    .accessibilityIdentifier("premium.preview.confirm")
                Button(L.t("cancel"), role: .cancel) {}
            } else {
                Button(L.t("done"), role: .cancel) {}
            }
        } message: { _ in
            Text(L.t(store.pro ? "premium.widget.guide" : "premium.preview.widget"))
        }

        PremiumAction(title: L.t("premium.theme"), id: "settings.theme",
                      access: .init(feature: .theme, showPaywall: { open(.paywall) },
                                    detailKey: "premium.preview.theme", consumeOnConfirm: false)) {
            choosingTheme = true
        }
        .confirmationDialog(L.t("premium.theme"), isPresented: $choosingTheme, titleVisibility: .visible) {
            ForEach(TrainingTheme.allCases.filter { store.pro || $0 != .ocean }) { theme in
                Button(theme.title) { store.setTheme(theme) }
            }
        }
        PremiumAction(title: L.t("settings.share"), id: "settings.customCard",
                      access: .init(feature: .card, showPaywall: { open(.paywall) })) {
            open(.card(Milestone(id: UUID().uuidString, kind: .custom, date: store.now, sheetID: store.sheet.id),
                       preview: !store.pro))
        }
        Link(destination: URL(string: "mailto:2522855586@qq.com?subject=Bodyweight%20Progression%20"
                              + (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                              + "%20Feedback")!) {
            Label(L.t("settings.feedback"), systemImage: "envelope").font(.headline).frame(minHeight: 44)
        }.accessibilityIdentifier("settings.feedback")
        Text("2522855586@qq.com").font(.caption).foregroundStyle(Palette.muted)
        if Launch.testing {
            Action(title: L.t("testing.advance"), id: "testing.advance") { store.advanceTestDay() }
        }
    }

    private func widgetOption(_ feature: PremiumFeature, title: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Action(title: L.t(title), id: "settings.\(feature.rawValue)", style: .outline) {
                requestWidget(feature)
            }
            if store.previews.widgetExpirations[feature].map({ store.now < $0 }) == true && !store.pro {
                Text(L.t("premium.widget.ready")).font(.caption).foregroundStyle(Palette.muted)
            }
        }
    }

    private func requestWidget(_ feature: PremiumFeature) {
        if store.pro {
            widgetConfirm = feature
            confirmWidget = true
        } else if store.previews.available(feature) {
            widgetConfirm = feature
            confirmWidget = true
        } else {
            open(.paywall)
        }
    }
}

struct SheetEditor: View {
    @EnvironmentObject private var store: AppStoreModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft: TrainingSheet?
    @State private var newName = ""
    @State private var unit: Measurement = .reps
    @State private var groupID = ""
    @State private var showPaywall = false
    var isNew: Bool

    private var cleanedName: String { newName.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PageHeader(title: L.t(isNew ? "settings.add" : "settings.edit"), subtitle: nil) {
                    Action(title: L.t("close"), id: "editor.close") { dismiss() }
                }
                if let draft {
                    let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
                    TextField(L.t("editor.name"), text: Binding(get: { draft.title }, set: { self.draft?.name = String($0.prefix(60)) }))
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("editor.name")
                    VStack(spacing: 4) {
                        ForEach(Array(draft.groups.enumerated()), id: \.element.id) { index, group in
                            HStack {
                                Text(group.title).frame(maxWidth: .infinity, alignment: .leading)
                                Action(title: L.t("editor.up"), id: "editor.up.\(index)") { move(index, by: -1) }
                                    .disabled(index == 0)
                                Action(title: L.t("editor.down"), id: "editor.down.\(index)") { move(index, by: 1) }
                                    .disabled(index == draft.groups.count - 1)
                            }
                            ForEach(group.moves) { move in
                                if !move.id.hasPrefix("builtin.") {
                                    TextField(L.t("editor.move.name"), text: moveName(move, in: group.id))
                                        .textFieldStyle(.roundedBorder)
                                }
                            }
                        }
                    }
                    .padding(12).panel()
                    customMove(groups: draft.groups)
                    Action(title: L.t("save"), id: "editor.save", style: .prominent) {
                        guard var edited = self.draft else { return }
                        let existingCount = isNew ? 0 : store.sheet.customMoveCount
                        guard store.pro || ((!isNew || store.canAddSheet)
                            && edited.customMoveCount <= max(FreePlan.customMoveLimit, existingCount)) else {
                            showPaywall = true
                            return
                        }
                        if edited.name != "sheet.starter" || edited.id != "starter" { edited.name = title }
                        if isNew { store.activate(edited) } else { store.updateSheet { $0 = edited } }
                        dismiss()
                    }
                    .disabled(title.isEmpty || title.rangeOfCharacter(from: .controlCharacters) != nil
                              || draft.groups.flatMap(\.moves).contains {
                                  $0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                      || $0.name.rangeOfCharacter(from: .controlCharacters) != nil
                              })
                }
            }
            .page()
        }
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .onAppear {
            var sheet = store.sheet
            if isNew {
                sheet.id = UUID().uuidString
                sheet.name = L.t("editor.default")
            }
            draft = sheet
            groupID = sheet.groups.first?.id ?? ""
        }
    }

    private func customMove(groups: [MovementGroup]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("editor.custom")).font(.headline)
            TextField(L.t("editor.move.name"), text: $newName)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("editor.move.name")
            Picker(selection: $groupID) {
                ForEach(groups) { group in Text(group.title).tag(group.id) }
            } label: {
                Text(L.t("editor.group"))
            }
            .accessibilityIdentifier("editor.group")
            Picker(selection: $unit) {
                ForEach(Measurement.allCases) { measurement in Text(measurement.spoken).tag(measurement) }
            } label: {
                Text(L.t("editor.unit"))
            }
            .accessibilityIdentifier("editor.unit")
            Action(title: L.t("editor.add"), id: "editor.move.add", style: .outline) {
                let movement = Movement(id: UUID().uuidString, name: cleanedName, unit: unit)
                guard let draft, let index = draft.groups.firstIndex(where: { $0.id == groupID }) else { return }
                guard store.pro || draft.customMoveCount < FreePlan.customMoveLimit else {
                    showPaywall = true
                    return
                }
                self.draft?.groups[index].moves.append(movement)
                self.draft?.groups[index].currentID = movement.id
                newName = ""
            }
            .disabled(cleanedName.isEmpty || cleanedName.count > 60
                      || cleanedName.rangeOfCharacter(from: .controlCharacters) != nil)
            Text(L.t("editor.unit.help")).font(.caption).foregroundStyle(Palette.muted)
        }
        .padding(12).panel()
    }

    private func move(_ index: Int, by offset: Int) {
        guard let draft, draft.groups.indices.contains(index + offset) else { return }
        self.draft?.groups.swapAt(index, index + offset)
    }

    private func moveName(_ movement: Movement, in groupID: String) -> Binding<String> {
        Binding(get: {
            draft?.groups.first { $0.id == groupID }?.moves.first { $0.id == movement.id }?.name ?? movement.name
        }, set: { value in
            guard let draft, let group = draft.groups.firstIndex(where: { $0.id == groupID }),
                  let move = draft.groups[group].moves.firstIndex(where: { $0.id == movement.id }) else { return }
            self.draft?.groups[group].moves[move].name = String(value.prefix(60))
        })
    }
}
