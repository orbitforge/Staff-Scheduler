import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct WorkspaceHydrationRecoveryPresentation: Equatable, Sendable {
    let title: String
    let detail: String

    init?(error: WorkspaceHydrationError?) {
        guard let error else {
            return nil
        }

        title = "Workspace Recovery Required"
        switch error {
        case .malformedPayload:
            detail = "The saved workspace is malformed. Try loading it again or discard the saved workspace to start fresh."
        case .unsupportedSchemaVersion(let version):
            detail = "The saved workspace uses unsupported schema version " + String(version) + ". Try loading it again or discard the saved workspace to start fresh."
        }
    }
}

enum WorkspaceImportPresentationResult: Equatable, Sendable {
    case imported
    case malformedPayload
    case unsupportedSchemaVersion(Int)
}

struct WorkspaceImportPresentation: Identifiable, Equatable, Sendable {
    let result: WorkspaceImportPresentationResult

    var id: String {
        switch result {
        case .imported:
            return "imported"
        case .malformedPayload:
            return "malformed-payload"
        case .unsupportedSchemaVersion(let version):
            return "unsupported-schema-" + String(version)
        }
    }

    var title: String {
        switch result {
        case .imported:
            return "Workspace Imported"
        case .malformedPayload, .unsupportedSchemaVersion:
            return "Workspace Import Failed"
        }
    }

    var detail: String {
        switch result {
        case .imported:
            return "The validated workspace replaced the current workspace."
        case .malformedPayload:
            return "The selected workspace file is malformed. The current workspace was not changed."
        case .unsupportedSchemaVersion(let version):
            return "The selected workspace uses unsupported schema version " + String(version) + ". The current workspace was not changed."
        }
    }
}

enum WorkspaceImportActionState: Equatable, Sendable {
    case available
    case unavailable

    init(isHydrated: Bool, hydrationError: WorkspaceHydrationError?) {
        self = isHydrated && hydrationError == nil ? .available : .unavailable
    }

    var isEnabled: Bool {
        self == .available
    }
}

enum WorkspaceImportFileActionResult {
    case cancelled
    case prepared(WorkspaceImportCandidate)
    case malformedPayload
    case unsupportedSchemaVersion(Int)
    case failed(String)
}

struct WorkspaceImportFileAction {
    let readData: (URL) throws -> Data

    func prepare(
        selection: Result<[URL], Error>,
        prepareCandidate: (Data) throws -> WorkspaceImportCandidate
    ) -> WorkspaceImportFileActionResult {
        switch selection {
        case .failure(let error):
            if Self.isUserCancellation(error) {
                return .cancelled
            }
            return .failed(error.localizedDescription)
        case .success(let urls):
            guard let url = urls.first else {
                return .cancelled
            }

            do {
                return .prepared(try prepareCandidate(readData(url)))
            } catch WorkspaceStateStoreLoadError.malformedPayload {
                return .malformedPayload
            } catch WorkspaceStateStoreLoadError.unsupportedSchemaVersion(let version) {
                return .unsupportedSchemaVersion(version)
            } catch {
                return .failed(error.localizedDescription)
            }
        }
    }

    static func live() -> WorkspaceImportFileAction {
        WorkspaceImportFileAction { url in
            let didStartSecurityScopedAccess = url.startAccessingSecurityScopedResource()
            defer {
                if didStartSecurityScopedAccess {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            return try Data(contentsOf: url)
        }
    }

    private static func isUserCancellation(_ error: Error) -> Bool {
        let cocoaError = error as NSError
        return cocoaError.domain == NSCocoaErrorDomain
            && cocoaError.code == CocoaError.Code.userCancelled.rawValue
    }
}

struct WorkspaceImportConfirmation: Identifiable {
    fileprivate let candidate: WorkspaceImportCandidate
    let summary: WorkspaceImportSummary

    init(candidate: WorkspaceImportCandidate) {
        self.candidate = candidate
        summary = candidate.summary
    }

    var id: String { "workspace-import-replacement" }
    let title = "Replace Current Workspace?"

    var detail: String {
        Self.detail(for: summary)
    }

    static func detail(for summary: WorkspaceImportSummary) -> String {
        let staffDescription = summary.staffCount == 1
            ? "1 staff member"
            : "\(summary.staffCount) staff members"
        let generatedScheduleDescription = summary.hasGeneratedSchedule ? "present" : "not present"
        let manualScheduleDescription = summary.hasManualSchedule ? "present" : "not present"

        return "The selected file is valid and contains \(staffDescription), a \(summary.generationWeekCount)-week generation horizon, generated schedule: \(generatedScheduleDescription), and manual schedule: \(manualScheduleDescription). Replacing the workspace will overwrite the current staff, settings, and saved schedules."
    }
}

enum WorkspaceImportConfirmationDecision: Equatable, Sendable {
    case confirm
    case cancel
}

enum WorkspaceImportConfirmationActionResult: Equatable, Sendable {
    case cancelled
    case imported
    case failed(String)
}

struct WorkspaceImportConfirmationAction {
    func perform(
        decision: WorkspaceImportConfirmationDecision,
        commit: () throws -> Void
    ) -> WorkspaceImportConfirmationActionResult {
        guard decision == .confirm else {
            return .cancelled
        }

        do {
            try commit()
            return .imported
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}

enum WorkspaceExportPresentationResult: Equatable, Sendable {
    case exported
    case failed
}

enum WorkspaceExportFileActionResult: Equatable, Sendable {
    case cancelled
    case exported
    case failed(String)
}

struct WorkspaceExportFileAction {
    let selectDestination: () -> URL?
    let write: (Data, URL) throws -> Void

    func perform(exportData: () throws -> Data) -> WorkspaceExportFileActionResult {
        guard let destination = selectDestination() else {
            return .cancelled
        }

        do {
            let data = try exportData()
            try write(data, destination)
            return .exported
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    static func live() -> WorkspaceExportFileAction {
        WorkspaceExportFileAction(
            selectDestination: {
                let savePanel = NSSavePanel()
                savePanel.nameFieldStringValue = "staff-scheduler-workspace.json"
                savePanel.allowedContentTypes = [.json]
                savePanel.canCreateDirectories = true
                savePanel.isExtensionHidden = false

                guard savePanel.runModal() == .OK else {
                    return nil
                }

                return savePanel.url
            },
            write: { data, url in
                try data.write(to: url, options: .atomic)
            }
        )
    }
}

struct WorkspaceExportPresentation: Identifiable, Equatable, Sendable {
    let result: WorkspaceExportPresentationResult

    init(result: WorkspaceExportPresentationResult) {
        self.result = result
    }

    init?(actionResult: WorkspaceExportFileActionResult) {
        switch actionResult {
        case .cancelled:
            return nil
        case .exported:
            result = .exported
        case .failed:
            result = .failed
        }
    }

    var id: String {
        switch result {
        case .exported:
            return "exported"
        case .failed:
            return "failed"
        }
    }

    var title: String {
        switch result {
        case .exported:
            return "Workspace Exported"
        case .failed:
            return "Workspace Export Failed"
        }
    }

    var detail: String {
        switch result {
        case .exported:
            return "The current workspace was saved as a validated JSON file."
        case .failed:
            return "The workspace could not be exported. The current workspace was not changed."
        }
    }
}

enum WorkspaceExportActionState: Equatable, Sendable {
    case available
    case unavailable

    init(isHydrated: Bool, hydrationError: WorkspaceHydrationError?) {
        self = isHydrated && hydrationError == nil ? .available : .unavailable
    }

    var isEnabled: Bool {
        self == .available
    }
}

struct RootWorkspaceView: View {
    private enum ScheduleViewMode: String, CaseIterable, Identifiable {
        case dayCards = "Day Cards"
        case grid = "Grid"
        case personGrid = "People Grid"
        case split = "Split"

        var id: Self { self }
    }

    @StateObject private var model: StaffSchedulerAppModel
    private let workspaceImportFileAction: WorkspaceImportFileAction
    private let workspaceExportFileAction: WorkspaceExportFileAction
    @State private var alertMessage: String?
    @State private var isWorkspaceImporterPresented = false
    @State private var workspaceImportConfirmation: WorkspaceImportConfirmation?
    @State private var workspaceImportPresentation: WorkspaceImportPresentation?
    @State private var workspaceExportPresentation: WorkspaceExportPresentation?
    @State private var humanReadableSchedulePayload: ActiveScheduleHumanReadablePayload?
    @State private var scheduleViewMode: ScheduleViewMode = .split

    init(
        model: StaffSchedulerAppModel = StaffSchedulerAppModel(),
        workspaceImportFileAction: WorkspaceImportFileAction = .live(),
        workspaceExportFileAction: WorkspaceExportFileAction = .live()
    ) {
        _model = StateObject(wrappedValue: model)
        self.workspaceImportFileAction = workspaceImportFileAction
        self.workspaceExportFileAction = workspaceExportFileAction
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { scrollProxy in
                List {
                    if let hydrationRecovery = WorkspaceHydrationRecoveryPresentation(error: model.hydrationError) {
                        hydrationRecoverySection(hydrationRecovery)
                    }
                    activeScheduleSection(scrollProxy: scrollProxy)
                    generationSettingsSection
                    daysSection
                    actionsSection
                }
            }
            .navigationTitle("Staff Scheduler")
            .sheet(item: $humanReadableSchedulePayload) { payload in
                HumanReadableScheduleSheet(payload: payload)
            }
            .task {
                guard model.isHydrated == false else {
                    return
                }

                runAction {
                    try model.hydrate()
                }
            }
            .alert("Operation Failed", isPresented: isAlertPresented) {
                Button("OK", role: .cancel) {
                    alertMessage = nil
                }
            } message: {
                Text(alertMessage ?? "")
            }
            .alert(item: $workspaceImportPresentation) { presentation in
                Alert(
                    title: Text(presentation.title),
                    message: Text(presentation.detail),
                    dismissButton: .default(Text("OK"))
                )
            }
            .alert(item: $workspaceImportConfirmation) { confirmation in
                Alert(
                    title: Text(confirmation.title),
                    message: Text(confirmation.detail),
                    primaryButton: .destructive(Text("Replace Workspace")) {
                        resolveWorkspaceImportConfirmation(
                            .confirm,
                            confirmation: confirmation
                        )
                    },
                    secondaryButton: .cancel(Text("Cancel")) {
                        resolveWorkspaceImportConfirmation(
                            .cancel,
                            confirmation: confirmation
                        )
                    }
                )
            }
            .alert(item: $workspaceExportPresentation) { presentation in
                Alert(
                    title: Text(presentation.title),
                    message: Text(presentation.detail),
                    dismissButton: .default(Text("OK"))
                )
            }
            .fileImporter(
                isPresented: $isWorkspaceImporterPresented,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false,
                onCompletion: handleWorkspaceImportSelection
            )
        }
    }

    private func hydrationRecoverySection(
        _ presentation: WorkspaceHydrationRecoveryPresentation
    ) -> some View {
        Section("Workspace Recovery") {
            Label(presentation.title, systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(.orange)

            Text(presentation.detail)
                .foregroundStyle(.secondary)

            HStack {
                Button("Try Again") {
                    runAction {
                        try model.hydrate()
                    }
                }

                Button("Discard Saved Workspace", role: .destructive) {
                    runAction {
                        try model.discardPersistedWorkspaceAfterHydrationFailure()
                    }
                }
            }
        }
    }

    private func activeScheduleSection(scrollProxy: ScrollViewProxy) -> some View {
        Section("Active Schedule") {
            if let overview = model.activeScheduleOverview {
                Text(overview.savedStateLabel)
                    .font(.subheadline.weight(.semibold))

                if model.hasStaleManualScheduleWarning {
                    staleManualScheduleWarning
                        .padding(.vertical, 2)
                }

                scheduleSnapshotMetrics(for: overview)
                    .padding(.vertical, 2)

                if let panel = model.activeScheduleAttentionPanel {
                    analyticsAttentionPanel(panel: panel, scrollProxy: scrollProxy)
                        .padding(.vertical, 2)
                }

                row(label: "Source", value: overview.sourceLabel)
                row(label: "Date Range", value: overview.dateRangeLabel)
                row(label: "Schedule Span", value: overview.scheduleSpanLabel)
                row(label: "Day Mix", value: overview.dayBreakdownLabel)
                row(label: "Assignments", value: overview.assignmentSummaryLabel)

                if model.activeScheduleAttentionPanel == nil, overview.hasAttentionItems {
                    attentionBadgeRow(
                        labels: [overview.attentionSummaryLabel],
                        tint: .orange
                    )
                    .padding(.top, 4)

                    attentionDayList(model.activeScheduleAttentionItems) { item in
                        guard model.focusScheduleDay(on: item.date) else {
                            return
                        }

                        withAnimation {
                            scrollProxy.scrollTo(item.id, anchor: .center)
                        }
                    }
                } else {
                    row(label: "Attention", value: overview.attentionSummaryLabel)
                }
            } else {
                Text("No active schedule.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var staffSection: some View {
        Section("Staff") {
            if model.staff.isEmpty {
                Text("No staff added.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(model.staff) { staff in
                    NavigationLink {
                        staffDetailDestination(for: staff.id)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(staff.name)
                                .font(.subheadline.weight(.semibold))

                            HStack(spacing: 6) {
                                Text(staff.role.rawValue)
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(.secondary.opacity(0.12), in: Capsule())
                                    .foregroundStyle(.secondary)

                                Text("\(staff.unavailableDates.count) PTO")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)

                                if staff.requestedDaysOn.isEmpty == false {
                                    Text("\(staff.requestedDaysOn.count) requests")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                if staff.isFloat {
                                    Text("Float")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                }
                .onMove { indices, newOffset in
                    runAction {
                        try model.moveStaff(fromOffsets: indices, toOffset: newOffset)
                    }
                }
            }

            Menu("Add Staff") {
                ForEach(Role.allCases, id: \.self) { role in
                    Button("Add \(role.rawValue)") {
                        runAction {
                            try model.addStaff(role: role)
                        }
                    }
                }
            }
        }
    }

    private var generationSettingsSection: some View {
        Section("Generation Settings") {
            DatePicker(
                "Start Date",
                selection: generationStartDateBinding,
                displayedComponents: [.date]
            )
            .datePickerStyle(.compact)

            Stepper(value: generationWeekCountBinding, in: 1...8) {
                row(label: "Weeks", value: "\(model.generationWeekCount)")
            }

            destinationLink(
                title: "Staff List",
                subtitle: "Add, edit, and remove team members"
            ) {
                staffDestination
            }

            destinationLink(
                title: "Daily Staffing Requirements",
                subtitle: "Set RN and PCT requirements by weekday"
            ) {
                staffingRequirementsDestination
            }
        }
    }

    private var staffDestination: some View {
        List {
            staffSection
        }
        .navigationTitle("Staff List")
    }

    private func staffDetailDestination(for staffID: String) -> some View {
        StaffDetailEditorView(model: model, staffID: staffID)
    }

    private var staffingRequirementsDestination: some View {
        List {
            Section("Daily Staffing Requirements") {
                ForEach(Weekday.allCases, id: \.self) { weekday in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(weekday.shortName)
                            .font(.subheadline.weight(.semibold))

                        Stepper(
                            value: dailyConstraintBinding(weekday: weekday, role: .rn),
                            in: 0...8
                        ) {
                            row(
                                label: "RN",
                                value: "\(model.dailyConstraintCount(weekday: weekday, role: .rn))"
                            )
                        }

                        Stepper(
                            value: dailyConstraintBinding(weekday: weekday, role: .pct),
                            in: 0...8
                        ) {
                            row(
                                label: "PCT",
                                value: "\(model.dailyConstraintCount(weekday: weekday, role: .pct))"
                            )
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle("Staffing Requirements")
    }

    private var actionsSection: some View {
        Section("Actions") {
            Button("Import Workspace…") {
                isWorkspaceImporterPresented = true
            }
            .disabled(WorkspaceImportActionState(
                isHydrated: model.isHydrated,
                hydrationError: model.hydrationError
            ).isEnabled == false)

            Button("Export Workspace…") {
                exportWorkspace()
            }
            .disabled(WorkspaceExportActionState(
                isHydrated: model.isHydrated,
                hydrationError: model.hydrationError
            ).isEnabled == false)

            Button("Generate Schedule") {
                runAction {
                    try model.generateSchedule()
                }
            }

            Button("Regenerate Full Schedule") {
                runAction {
                    try model.regenerateSchedule()
                }
            }
            .disabled(model.hasSchedule == false)

            Button("Export Schedule") {
                self.exportActiveSchedule()
            }
            .disabled(model.hasSchedule == false)

            Button("Print / Share Schedule") {
                self.presentHumanReadableSchedule()
            }
            .disabled(model.hasSchedule == false)

            Button("Clear Schedules", role: .destructive) {
                runAction {
                    try model.clearSchedules()
                }
            }
            .disabled(model.hasSchedule == false)
        }
    }

    private var daysSection: some View {
        Section("Schedule Days") {
            if model.activeScheduleWeekSections.isEmpty {
                Text("No active schedule.")
                    .foregroundStyle(.secondary)
            } else {
                Picker("Schedule View", selection: $scheduleViewMode) {
                    ForEach(ScheduleViewMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                if scheduleViewMode == .dayCards {
                    scheduleDayCardSections
                } else if scheduleViewMode == .grid {
                    scheduleGridSections
                } else if scheduleViewMode == .split {
                    scheduleSplitSections
                } else {
                    schedulePersonGridSection
                }
            }
        }
    }

    private var scheduleDayCardSections: some View {
        ForEach(model.activeScheduleWeekSections) { weekSection in
            VStack(alignment: .leading, spacing: 8) {
                weekSectionHeader(weekSection, isReadOnly: false)

                ForEach(weekSection.days) { day in
                    let isFocusedDay = model.focusedScheduleDayID == day.id
                    VStack(alignment: .leading, spacing: 8) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("\(day.weekdayShortName) \(day.dateISO)")
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Text(day.dayState.rawValue)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(day.dayState == .closed ? .red : .green)
                            }

                            Text(day.inspectionSummary)
                                .font(.caption)
                                .foregroundStyle(daySummaryColor(for: day))

                            if isFocusedDay {
                                Text("Focused from Attention Days")
                                    .font(.caption2.weight(.semibold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(.orange.opacity(0.14), in: Capsule())
                                    .foregroundStyle(.orange)
                            }

                            if day.attentionLabels.isEmpty == false {
                                attentionBadgeRow(
                                    labels: day.attentionLabels,
                                    tint: .orange
                                )
                            }

                            Button("Regenerate Day") {
                                runAction {
                                    try model.regenerateDay(on: day.date)
                                }
                            }
                            .buttonStyle(.bordered)
                            .font(.caption.weight(.semibold))
                        }

                        if day.assignments.isEmpty {
                            Text("No assignments")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(day.assignments) { assignment in
                                assignmentRow(assignment, for: day)
                            }
                        }
                    }
                    .padding(10)
                    .background(dayBackground(for: day, isFocused: isFocusedDay), in: RoundedRectangle(cornerRadius: 10))
                    .padding(.vertical, 4)
                    .id(day.id)
                }
            }
            .padding(.vertical, 6)
        }
    }

    private var scheduleGridSections: some View {
        ForEach(model.activeScheduleWeekSections) { weekSection in
            let scaffold = model.scheduleGridScaffold(for: weekSection)
            VStack(alignment: .leading, spacing: 8) {
                weekSectionHeader(weekSection, isReadOnly: true)

                ScrollView(.horizontal) {
                    LazyVGrid(columns: scheduleGridColumns, alignment: .leading, spacing: 8) {
                        ForEach(weekSection.days) { day in
                            let isFocusedDay = model.focusedScheduleDayID == day.id
                            scheduleGridDayCard(day, isFocusedDay: isFocusedDay, scaffold: scaffold)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            .padding(.vertical, 6)
        }
    }

    private var schedulePersonGridSection: some View {
        schedulePersonGridView(compact: true)
    }

    private var scheduleSplitSections: some View {
        Group {
            if let grid = model.activeSchedulePersonGrid {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Live split view")
                            .font(.headline)
                        Spacer()
                        Text("Day cards + people grid")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(.secondary.opacity(0.12), in: Capsule())
                            .foregroundStyle(.secondary)
                    }

                    HStack(alignment: .top, spacing: 12) {
                        splitPaneCard {
                            ScrollView(.vertical) {
                                scheduleDayCardStack
                                    .padding(.vertical, 6)
                            }
                        }
                        .frame(minWidth: 520, maxWidth: .infinity, minHeight: splitPaneHeight, maxHeight: splitPaneHeight, alignment: .topLeading)

                        splitPaneCard {
                            schedulePersonGridContent(grid: grid, compact: true)
                        }
                        .frame(minWidth: 520, maxWidth: .infinity, minHeight: splitPaneHeight, maxHeight: splitPaneHeight, alignment: .topLeading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 6)
            } else {
                Text("No active schedule.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private func schedulePersonGridView(compact: Bool) -> some View {
        Group {
            if let grid = model.activeSchedulePersonGrid {
                schedulePersonGridContent(grid: grid, compact: compact)
                    .padding(.vertical, 6)
            } else {
                Text("No active schedule.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func schedulePersonGridContent(
        grid: ActiveSchedulePersonGrid,
        compact: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("People-centric view")
                    .font(.headline)
                Spacer()
                Text(compact ? "Compact" : "Read-only")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                .background(.secondary.opacity(0.12), in: Capsule())
                    .foregroundStyle(.secondary)
            }

            if let quickGlanceGrid = model.activeScheduleQuickGlanceGrid {
                quickGlancePane(grid: quickGlanceGrid, compact: compact)
            }

            personGridPane(grid: grid, compact: compact)
        }
    }

    private var scheduleDayCardStack: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(model.activeScheduleWeekSections) { weekSection in
                VStack(alignment: .leading, spacing: 8) {
                    weekSectionHeader(weekSection, isReadOnly: false)

                    ForEach(weekSection.days) { day in
                        let isFocusedDay = model.focusedScheduleDayID == day.id
                        VStack(alignment: .leading, spacing: 8) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("\(day.weekdayShortName) \(day.dateISO)")
                                        .font(.subheadline.weight(.semibold))
                                    Spacer()
                                    Text(day.dayState.rawValue)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(day.dayState == .closed ? .red : .green)
                                }

                                Text(day.inspectionSummary)
                                    .font(.caption)
                                    .foregroundStyle(daySummaryColor(for: day))

                                if isFocusedDay {
                                    Text("Focused from Attention Days")
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(.orange.opacity(0.14), in: Capsule())
                                        .foregroundStyle(.orange)
                                }

                                if day.attentionLabels.isEmpty == false {
                                    attentionBadgeRow(
                                        labels: day.attentionLabels,
                                        tint: .orange
                                    )
                                }

                                Button("Regenerate Day") {
                                    runAction {
                                        try model.regenerateDay(on: day.date)
                                    }
                                }
                                .buttonStyle(.bordered)
                                .font(.caption.weight(.semibold))
                            }

                            if day.assignments.isEmpty {
                                Text("No assignments")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            } else {
                                ForEach(day.assignments) { assignment in
                                    assignmentRow(assignment, for: day)
                                }
                            }
                        }
                        .padding(10)
                        .background(dayBackground(for: day, isFocused: isFocusedDay), in: RoundedRectangle(cornerRadius: 10))
                        .padding(.vertical, 4)
                        .id(day.id)
                    }
                }
                .padding(.vertical, 6)
            }
        }
    }

    private var splitPaneHeight: CGFloat {
        680
    }

    private func splitPaneCard<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(10)
            .background(.background, in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(.secondary.opacity(0.22), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.08), radius: 12, x: 0, y: 3)
    }

    private func quickGlancePane(grid: ActiveScheduleQuickGlanceGrid, compact: Bool) -> some View {
        let rowSpacing = personGridRowSpacing(compact: compact)
        let staffWidth = quickGlanceStaffWidth(compact: compact)
        let countWidth = quickGlanceCountWidth(compact: compact)
        let weekWidth = quickGlanceWeekWidth(compact: compact)

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Quick glance")
                    .font(.headline)
                Spacer()
                Text("Sat / weeks / Fri")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.secondary.opacity(0.12), in: Capsule())
                    .foregroundStyle(.secondary)
            }

            if grid.rows.isEmpty {
                Text("No staff on file.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal) {
                    VStack(alignment: .leading, spacing: rowSpacing) {
                        HStack(alignment: .top, spacing: rowSpacing) {
                            quickGlanceHeaderCell(
                                title: "Staff",
                                subtitle: "Roster order",
                                width: staffWidth,
                                compact: compact,
                                centered: false
                            )
                            quickGlanceHeaderCell(
                                title: "Sat",
                                subtitle: "Full schedule",
                                width: countWidth,
                                compact: compact,
                                centered: true
                            )

                            ForEach(grid.weekColumns) { column in
                                quickGlanceHeaderCell(
                                    title: column.title,
                                    subtitle: nil,
                                    width: weekWidth,
                                    compact: compact,
                                    centered: true
                                )
                            }

                            quickGlanceHeaderCell(
                                title: "Fri",
                                subtitle: "Full schedule",
                                width: countWidth,
                                compact: compact,
                                centered: true
                            )
                        }

                        ForEach(Array(grid.rows.enumerated()), id: \.element.id) { index, row in
                            HStack(alignment: .top, spacing: rowSpacing) {
                                quickGlanceStaffCell(for: row, width: staffWidth, compact: compact)
                                quickGlanceCountCell(row.saturdayCount, width: countWidth, compact: compact)

                                ForEach(Array(row.weekShiftCounts.enumerated()), id: \.offset) { _, count in
                                    quickGlanceCountCell(count, width: weekWidth, compact: compact)
                                }

                                quickGlanceCountCell(row.fridayCount, width: countWidth, compact: compact)
                            }
                            .background(personGridRowStripeBackground(rowIndex: index), in: RoundedRectangle(cornerRadius: 10))
                        }
                    }
                    .padding(.leading, 8)
                    .padding(.trailing, 8)
                }
            }
        }
    }

    private func personGridPane(grid: ActiveSchedulePersonGrid, compact: Bool) -> some View {
        let rowSpacing = personGridRowSpacing(compact: compact)
        let staffWidth = personGridStaffWidth(compact: compact)
        let dateWidth = personGridDateWidth(compact: compact)
        let headerHeight = personGridHeaderHeight(compact: compact)

        return ScrollView(.vertical) {
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: rowSpacing) {
                    personGridStaffHeaderCell(grid: grid, compact: compact)
                        .frame(height: headerHeight)

                    ForEach(Array(grid.rows.enumerated()), id: \.element.id) { index, row in
                        personGridStaffCell(for: row, rowIndex: index, compact: compact)
                    }
                }
                .frame(width: staffWidth, alignment: .leading)
                .background(.regularMaterial)
                .overlay(alignment: .trailing) {
                    Rectangle()
                        .fill(.secondary.opacity(0.38))
                        .frame(width: 1.5)
                        .shadow(color: .black.opacity(0.16), radius: 2, x: 1, y: 0)
                }
                .zIndex(1)

                ScrollView(.horizontal) {
                    VStack(alignment: .leading, spacing: rowSpacing) {
                        HStack(alignment: .top, spacing: rowSpacing) {
                            ForEach(Array(grid.dates.enumerated()), id: \.element.id) { index, day in
                                personGridDateHeaderCell(
                                    day: day,
                                    previousDate: index > 0 ? grid.dates[index - 1].date : nil,
                                    compact: compact
                                )
                                .frame(width: dateWidth, height: headerHeight, alignment: .leading)
                            }
                        }

                        ForEach(Array(grid.rows.enumerated()), id: \.element.id) { index, row in
                            personGridDateRow(for: row, rowIndex: index, compact: compact)
                        }
                    }
                    .padding(.leading, 8)
                    .padding(.trailing, 8)
                }
                .scrollIndicators(.visible)
            }
        }
    }

    private func quickGlanceHeaderCell(
        title: String,
        subtitle: String?,
        width: CGFloat,
        compact: Bool,
        centered: Bool
    ) -> some View {
        VStack(alignment: centered ? .center : .leading, spacing: 2) {
            Text(title)
                .font(compact ? .caption.weight(.semibold) : .subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)

            if let subtitle {
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(
            width: width,
            height: quickGlanceHeaderHeight(compact: compact),
            alignment: centered ? .center : .leading
        )
        .padding(compact ? 7 : 9)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: compact ? 8 : 10))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 8 : 10)
                .strokeBorder(.secondary.opacity(0.14), lineWidth: 1)
        }
    }

    private func quickGlanceStaffCell(for row: ActiveScheduleQuickGlanceGridRow, width: CGFloat, compact: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(row.staffName)
                .font(compact ? .caption.weight(.semibold) : .subheadline.weight(.semibold))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(row.role.rawValue)
                .font(.caption2.weight(.semibold))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(.secondary.opacity(0.12), in: Capsule())
                .foregroundStyle(.secondary)
        }
        .frame(width: width, height: quickGlanceRowHeight(compact: compact), alignment: .leading)
        .padding(compact ? 6 : 8)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: compact ? 6 : 8))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 6 : 8)
                .strokeBorder(.secondary.opacity(0.14), lineWidth: 1)
        }
    }

    private func quickGlanceCountCell(_ count: Int, width: CGFloat, compact: Bool) -> some View {
        Text("\(count)")
            .font(compact ? .caption.weight(.semibold) : .subheadline.weight(.semibold))
            .frame(width: width, height: quickGlanceRowHeight(compact: compact), alignment: .center)
            .foregroundStyle(count == 0 ? .secondary : .primary)
            .padding(compact ? 6 : 8)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: compact ? 6 : 8))
            .overlay {
                RoundedRectangle(cornerRadius: compact ? 6 : 8)
                    .strokeBorder(.secondary.opacity(0.14), lineWidth: 1)
            }
    }

    private func personGridDateRow(for row: ActiveSchedulePersonGridRow, rowIndex: Int, compact: Bool) -> some View {
        let dateWidth = personGridDateWidth(compact: compact)
        let rowHeight = personGridRowHeight(compact: compact)
        let rowSpacing = personGridRowSpacing(compact: compact)

        return HStack(alignment: .top, spacing: rowSpacing) {
            ForEach(row.cells) { cell in
                personGridDayCell(cell, compact: compact)
                    .frame(width: dateWidth, height: rowHeight, alignment: .leading)
            }
        }
        .background(personGridRowStripeBackground(rowIndex: rowIndex), in: RoundedRectangle(cornerRadius: 10))
    }

    private func personGridStaffHeaderCell(grid: ActiveSchedulePersonGrid, compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Employee")
                .font(compact ? .caption.weight(.semibold) : .subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)

            Text("\(grid.rows.count) people")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(compact ? 8 : 10)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: compact ? 8 : 10))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 8 : 10)
                .strokeBorder(.secondary.opacity(0.14), lineWidth: 1)
        }
    }

    private func personGridStaffCell(for row: ActiveSchedulePersonGridRow, rowIndex: Int, compact: Bool) -> some View {
        let rowHeight = personGridRowHeight(compact: compact)

        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(row.staffName)
                .font(compact ? .caption.weight(.semibold) : .subheadline.weight(.semibold))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(row.role.rawValue)
                .font(.caption2.weight(.semibold))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(.secondary.opacity(0.12), in: Capsule())
                .foregroundStyle(.secondary)
        }
        .padding(compact ? 6 : 8)
        .frame(maxWidth: .infinity, minHeight: rowHeight, maxHeight: rowHeight, alignment: .leading)
        .background(personGridRowStripeBackground(rowIndex: rowIndex), in: RoundedRectangle(cornerRadius: compact ? 6 : 8))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 6 : 8)
                .strokeBorder(.secondary.opacity(0.14), lineWidth: 1)
        }
    }

    private func personGridDateHeaderCell(
        day: ActiveSchedulePersonGridDateItem,
        previousDate: Date?,
        compact: Bool
    ) -> some View {
        let monthLabel = personGridMonthLabel(for: day.date, previousDate: previousDate)

        return VStack(alignment: .leading, spacing: 2) {
            Text(monthLabel.isEmpty ? " " : monthLabel)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(monthLabel.isEmpty ? .clear : .secondary)
                .lineLimit(1)

            Text(day.weekdayShortName)
                .font(compact ? .caption.weight(.semibold) : .caption.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)

            Text(personGridDayNumber(for: day.date))
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(compact ? 6 : 8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: compact ? 6 : 8))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 6 : 8)
                .strokeBorder(.secondary.opacity(0.18), lineWidth: 1)
        }
    }

    private func personGridDayCell(_ cell: ActiveSchedulePersonGridCell, compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: compact ? 1 : 4) {
            Text(cell.primaryText)
                .font(cell.isBoldPrimaryText ? .caption.weight(.semibold) : .caption2.weight(.semibold))
                .foregroundStyle(personGridPrimaryColor(for: cell))
                .lineLimit(1)

            if compact == false, let secondaryText = cell.secondaryText {
                Text(secondaryText)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(personGridSecondaryColor(for: cell))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(compact ? 6 : 8)
        .background(personGridBackground(for: cell), in: RoundedRectangle(cornerRadius: compact ? 6 : 8))
        .overlay {
            if cell.isRequestedDay {
                RoundedRectangle(cornerRadius: compact ? 6 : 8)
                    .stroke(.blue.opacity(0.35), lineWidth: 1)
            }
        }
    }

    private func personGridMonthLabel(for date: Date, previousDate: Date?) -> String {
        let month = Self.personGridMonthFormatter.string(from: date)

        guard let previousDate else {
            return month
        }

        let currentMonth = DateMath.utcCalendar.component(.month, from: DateMath.startOfDay(date))
        let previousMonth = DateMath.utcCalendar.component(.month, from: DateMath.startOfDay(previousDate))

        return currentMonth == previousMonth ? "" : month
    }

    private func personGridDayNumber(for date: Date) -> String {
        String(DateMath.utcCalendar.component(.day, from: DateMath.startOfDay(date)))
    }

    private func personGridStaffWidth(compact: Bool) -> CGFloat {
        compact ? 176 : 228
    }

    private func personGridDateWidth(compact: Bool) -> CGFloat {
        compact ? 80 : 112
    }

    private func personGridHeaderHeight(compact: Bool) -> CGFloat {
        compact ? 58 : 68
    }

    private func personGridRowHeight(compact: Bool) -> CGFloat {
        compact ? 42 : 52
    }

    private func personGridRowSpacing(compact: Bool) -> CGFloat {
        compact ? 5 : 7
    }

    private func quickGlanceRowHeight(compact: Bool) -> CGFloat {
        compact ? 40 : 50
    }

    private func quickGlanceHeaderHeight(compact: Bool) -> CGFloat {
        compact ? 54 : 64
    }

    private func quickGlanceStaffWidth(compact: Bool) -> CGFloat {
        compact ? 176 : 228
    }

    private func quickGlanceCountWidth(compact: Bool) -> CGFloat {
        compact ? 58 : 68
    }

    private func quickGlanceWeekWidth(compact: Bool) -> CGFloat {
        compact ? 68 : 80
    }

    private func personGridRowStripeBackground(rowIndex: Int) -> Color {
        rowIndex.isMultiple(of: 2) ? .secondary.opacity(0.05) : .secondary.opacity(0.015)
    }

    private static let personGridMonthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = DateMath.utcCalendar
        formatter.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MMM"
        return formatter
    }()
    private var scheduleGridColumns: [GridItem] {
        Array(repeating: GridItem(.fixed(180), spacing: 8, alignment: .top), count: 7)
    }

    private func weekSectionHeader(_ weekSection: ActiveScheduleWeekSection, isReadOnly: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top) {
                Text(weekSection.title)
                    .font(.headline)

                Spacer()

                if isReadOnly {
                    Text("Read-only")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.secondary.opacity(0.12), in: Capsule())
                        .foregroundStyle(.secondary)
                } else {
                    Button("Regenerate Week") {
                        runAction {
                            try model.regenerateWeek(at: weekSection.weekIndex)
                        }
                    }
                    .buttonStyle(.bordered)
                    .font(.caption.weight(.semibold))
                }
            }
            Text(
                "\(weekSection.openDayCount) open • \(weekSection.closedDayCount) closed • \(weekSection.unfilledAssignmentCount) unfilled"
            )
            .font(.caption)
            .foregroundStyle(.secondary)

            if weekSection.attentionDayCount > 0 {
                attentionBadgeRow(
                    labels: [weekSection.attentionSummary],
                    tint: .orange
                )
            }
        }
    }

    private func scheduleGridDayCard(
        _ day: ActiveScheduleDayItem,
        isFocusedDay: Bool,
        scaffold: ActiveScheduleGridScaffold
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 4) {
                Text("\(day.weekdayShortName) \(day.dateISO)")
                    .font(.caption.weight(.semibold))

                Spacer(minLength: 4)

                Text(day.dayState.rawValue)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(day.dayState == .closed ? .red : .green)
            }

            Text(day.inspectionSummary)
                .font(.caption2)
                .foregroundStyle(daySummaryColor(for: day))

            if isFocusedDay {
                Text("Focused")
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.orange.opacity(0.14), in: Capsule())
                    .foregroundStyle(.orange)
            }

            if day.attentionLabels.isEmpty == false {
                attentionBadgeRow(labels: day.attentionLabels, tint: .orange)
            }

            if scaffold.rows.isEmpty {
                Text("No required slots")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(scaffold.rows) { row in
                        scheduleGridRow(row, for: day, scaffold: scaffold)
                    }
                }
            }
        }
        .padding(8)
        .frame(width: 180, alignment: .leading)
        .background(dayBackground(for: day, isFocused: isFocusedDay), in: RoundedRectangle(cornerRadius: 10))
        .overlay {
            if day.hasCoverageGap {
                RoundedRectangle(cornerRadius: 10)
                    .stroke(.red.opacity(0.35), lineWidth: 1)
            }
        }
    }

    @ViewBuilder
    private func scheduleGridRow(
        _ row: ActiveScheduleGridScaffoldRow,
        for day: ActiveScheduleDayItem,
        scaffold: ActiveScheduleGridScaffold
    ) -> some View {
        switch row {
        case .separator:
            HStack(spacing: 6) {
                Divider()
                Text("PCT")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Divider()
            }
            .padding(.vertical, 2)
        case .rnSlot, .pctSlot:
            let assignment = scaffold.assignment(for: day, row: row)
            scheduleGridAssignmentRow(
                slotLabel: row.slotLabel ?? "",
                assignment: assignment
            )
        }
    }

    private func scheduleGridAssignmentRow(
        slotLabel: String,
        assignment: ActiveScheduleAssignmentItem?
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(slotLabel)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)

            if let assignment {
                Text(assignment.staffDisplayName)
                    .font(.caption2)
                    .foregroundStyle(assignment.isUnfilled ? .red : .primary)
                    .lineLimit(1)
            } else {
                Text("—")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 2)

            if let assignment, assignment.statusLabels.isEmpty == false {
                HStack(spacing: 4) {
                    ForEach(assignment.statusLabels, id: \.self) { statusLabel in
                        Text(statusLabel)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(statusBackground(for: statusLabel), in: Capsule())
                            .foregroundStyle(statusForeground(for: statusLabel))
                    }
                }
            }
        }
    }

    private var isAlertPresented: Binding<Bool> {
        Binding(
            get: { alertMessage != nil },
            set: { isPresented in
                if isPresented == false {
                    alertMessage = nil
                }
            }
        )
    }

    private func runAction(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    private func exportActiveSchedule() {
        do {
            let payload = try model.exportActiveSchedule()
            let savePanel = NSSavePanel()
            savePanel.nameFieldStringValue = payload.fileName
            savePanel.allowedContentTypes = [.commaSeparatedText]
            savePanel.canCreateDirectories = true
            savePanel.isExtensionHidden = false

            guard savePanel.runModal() == .OK, let url = savePanel.url else {
                return
            }

            try payload.write(to: url)
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    private func presentHumanReadableSchedule() {
        do {
            humanReadableSchedulePayload = try model.exportHumanReadableActiveSchedule()
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    private func handleWorkspaceImportSelection(_ result: Result<[URL], Error>) {
        let actionResult = workspaceImportFileAction.prepare(
            selection: result,
            prepareCandidate: model.prepareWorkspaceImport
        )

        switch actionResult {
        case .cancelled:
            return
        case .prepared(let candidate):
            workspaceImportConfirmation = WorkspaceImportConfirmation(candidate: candidate)
        case .malformedPayload:
            workspaceImportPresentation = WorkspaceImportPresentation(result: .malformedPayload)
        case .unsupportedSchemaVersion(let version):
            workspaceImportPresentation = WorkspaceImportPresentation(
                result: .unsupportedSchemaVersion(version)
            )
        case .failed(let message):
            alertMessage = message
        }
    }

    private func resolveWorkspaceImportConfirmation(
        _ decision: WorkspaceImportConfirmationDecision,
        confirmation: WorkspaceImportConfirmation
    ) {
        workspaceImportConfirmation = nil
        let result = WorkspaceImportConfirmationAction().perform(decision: decision) {
            try model.commitWorkspaceImport(confirmation.candidate)
        }

        switch result {
        case .cancelled:
            return
        case .imported:
            workspaceImportPresentation = WorkspaceImportPresentation(result: .imported)
        case .failed(let message):
            alertMessage = message
        }
    }

    private func exportWorkspace() {
        let result = workspaceExportFileAction.perform {
            try model.exportWorkspaceState()
        }
        workspaceExportPresentation = WorkspaceExportPresentation(actionResult: result)
    }

    private func row(label: String, value: String) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
        }
    }

    private func destinationLink<Destination: View>(
        title: String,
        subtitle: String,
        @ViewBuilder destination: () -> Destination
    ) -> some View {
        NavigationLink {
            destination()
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(10)
            .background(.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }

    private func assignmentRow(_ assignment: ActiveScheduleAssignmentItem, for day: ActiveScheduleDayItem) -> some View {
        let sourceReference = ScheduleSlotReference(
            date: day.date,
            role: assignment.role,
            position: assignment.position
        )
        let moveOptions = model.manualMoveOptions(from: sourceReference)

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
                Text(assignment.slotLabel)
                    .font(.subheadline.weight(.semibold))

                Spacer(minLength: 8)

                if let hoursText = assignment.hoursText {
                    Text(hoursText)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.secondary.opacity(0.08), in: Capsule())
                        .foregroundStyle(.secondary)
                }

                if assignment.statusLabels.isEmpty == false {
                    HStack(spacing: 6) {
                        ForEach(assignment.statusLabels, id: \.self) { statusLabel in
                            Text(statusLabel)
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(statusBackground(for: statusLabel), in: Capsule())
                                .foregroundStyle(statusForeground(for: statusLabel))
                        }
                    }
                }
            }

            Text(assignment.staffDisplayName)
                .font(.subheadline)
                .foregroundStyle(assignment.isUnfilled ? .red : .primary)

            if let alertText = assignment.alertText {
                Text(alertText)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            assignmentActionBar(
                assignment: assignment,
                day: day,
                sourceReference: sourceReference,
                moveOptions: moveOptions
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 2)
        .padding(.horizontal, 8)
        .background(assignmentRowBackground(for: assignment), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            if assignment.isUnfilled {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(.red.opacity(0.35), lineWidth: 1)
            }
        }
    }

    private func assignmentActionBar(
        assignment: ActiveScheduleAssignmentItem,
        day: ActiveScheduleDayItem,
        sourceReference: ScheduleSlotReference,
        moveOptions: ManualScheduleMoveOptions
    ) -> some View {
        HStack(spacing: 8) {
            Menu {
                let matchingStaff = model.editableStaff(for: assignment.role)

                if matchingStaff.isEmpty {
                    Button("No \(assignment.role.rawValue) staff available") {}
                        .disabled(true)
                } else {
                    ForEach(matchingStaff) { staff in
                        Button(staff.name) {
                            runAction {
                                try model.assignStaff(
                                    withID: staff.id,
                                    toAssignmentOn: day.date,
                                    role: assignment.role,
                                    position: assignment.position
                                )
                            }
                        }
                    }
                }

                Button("Clear Assignment", role: .destructive) {
                    runAction {
                        try model.clearAssignment(
                            on: day.date,
                            role: assignment.role,
                            position: assignment.position
                        )
                    }
                }
                .disabled(assignment.isUnfilled)

                if assignment.isLocked {
                    Button("Unlock Assignment") {
                        runAction {
                            try model.unlockAssignment(
                                on: day.date,
                                role: assignment.role,
                                position: assignment.position
                            )
                        }
                    }
                } else {
                    Button("Lock Assignment") {
                        runAction {
                            try model.lockAssignment(
                                on: day.date,
                                role: assignment.role,
                                position: assignment.position
                            )
                        }
                    }
                }
            } label: {
                Label("Edit", systemImage: "slider.horizontal.3")
            }
            .font(.caption.weight(.semibold))

            Menu {
                if moveOptions.reassignments.isEmpty {
                    Button("No open \(assignment.role.rawValue) slot") {}
                        .disabled(true)
                } else {
                    ForEach(moveOptions.reassignments) { option in
                        Button(option.menuLabel) {
                            runAction {
                                try model.reassignAssignment(
                                    from: sourceReference,
                                    to: option.reference
                                )
                            }
                        }
                    }
                }
            } label: {
                Label("Reassign (\(moveOptions.reassignmentCount))", systemImage: "arrow.turn.up.right")
            }
            .font(.caption.weight(.semibold))
            .disabled(assignment.isUnfilled || assignment.isLocked)

            Menu {
                if moveOptions.swaps.isEmpty {
                    Button("No other \(assignment.role.rawValue) assignment") {}
                        .disabled(true)
                } else {
                    ForEach(moveOptions.swaps) { option in
                        Button(option.menuLabel) {
                            runAction {
                                try model.swapAssignments(
                                    sourceReference,
                                    with: option.reference
                                )
                            }
                        }
                    }
                }
            } label: {
                Label("Swap (\(moveOptions.swapCount))", systemImage: "arrow.left.arrow.right")
            }
            .font(.caption.weight(.semibold))
            .disabled(assignment.isUnfilled || assignment.isLocked)
        }
    }

    private func attentionBadgeRow(labels: [String], tint: Color) -> some View {
        HStack(spacing: 6) {
            ForEach(labels, id: \.self) { label in
                Text(label)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(tint.opacity(0.14), in: Capsule())
                    .foregroundStyle(tint)
            }
        }
    }

    private func scheduleSnapshotMetrics(for overview: ActiveScheduleOverview) -> some View {
        HStack(spacing: 8) {
            scheduleSnapshotMetric(
                title: "Weeks",
                value: overview.attentionWeekSummaryLabel,
                tint: overview.hasAttentionItems ? .orange : .green
            )
            scheduleSnapshotMetric(
                title: "Days",
                value: overview.staffingProgressLabel,
                tint: .blue
            )
            scheduleSnapshotMetric(
                title: "Assignments",
                value: overview.assignmentFillProgressLabel,
                tint: .secondary
            )
        }
    }

    private func scheduleSnapshotMetric(title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
            Text(value)
                .font(.caption)
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }

    private func analyticsAttentionPanel(
        panel: ActiveScheduleAttentionPanel,
        scrollProxy: ScrollViewProxy
    ) -> some View {
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Schedule Quality")
                    .font(.headline)

                Spacer(minLength: 12)

                Text(panel.hasAlerts ? "\(panel.alerts.count) items needing action" : "No current actions")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(panel.hasAlerts ? .orange : .green)
            }

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 150), spacing: 8, alignment: .top)],
                alignment: .leading,
                spacing: 8
            ) {
                ForEach(panel.metrics) { metric in
                    analyticsMetricCard(metric)
                }
            }

            if panel.hasAlerts {
                analyticsAlertList(panel.alerts) { item in
                    guard let date = item.date, model.focusScheduleDay(on: date) else {
                        return
                    }

                    withAnimation {
                        scrollProxy.scrollTo(item.id, anchor: .center)
                    }
                }
            }
        }
        .padding(12)
        .background(.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
    }

    private func analyticsMetricCard(_ metric: ActiveScheduleAnalyticsMetric) -> some View {
        let tint = metricToneColor(metric.tone)

        return VStack(alignment: .leading, spacing: 4) {
            Text(metric.title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
            Text(metric.value)
                .font(.caption)
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }

    private func metricToneColor(_ tone: ActiveScheduleAnalyticsMetric.Tone) -> Color {
        switch tone {
        case .positive:
            return .green
        case .info:
            return .blue
        case .warning:
            return .orange
        case .neutral:
            return .secondary
        }
    }

    private func attentionDayList(
        _ items: [ActiveScheduleAttentionItem],
        onSelect: @escaping (ActiveScheduleAttentionItem) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Attention Days")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.orange)

            ForEach(items) { item in
                Button {
                    onSelect(item)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("\(item.weekdayShortName) \(item.dateISO)")
                                .font(.caption.weight(.semibold))
                            Spacer()
                            Text(item.summaryLabel)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        attentionBadgeRow(labels: item.attentionLabels, tint: .orange)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .padding(10)
                .background(.orange.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding(.top, 4)
    }

    private func analyticsAlertList(
        _ items: [ActiveScheduleAnalyticsAlertItem],
        onSelect: @escaping (ActiveScheduleAnalyticsAlertItem) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Top Alerts")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.orange)

            ForEach(items) { item in
                Button {
                    onSelect(item)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(item.title)
                                .font(.caption.weight(.semibold))
                            Spacer()
                            Text(item.detail)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.trailing)
                        }

                        if item.labels.isEmpty == false {
                            attentionBadgeRow(
                                labels: item.labels,
                                tint: item.kind == .fairness ? .blue : .orange
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .disabled(item.date == nil)
                .padding(10)
                .background(
                    (item.kind == .fairness ? Color.blue : Color.orange).opacity(0.06),
                    in: RoundedRectangle(cornerRadius: 10)
                )
            }
        }
        .padding(.top, 4)
    }

    private var staleManualScheduleWarning: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Manual schedule may be stale after staff or settings changes.", systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.orange)

            HStack {
                Button("Regenerate") {
                    runAction {
                        try model.regenerateStaleManualSchedule()
                    }
                }

                Button("Clear Schedule", role: .destructive) {
                    runAction {
                        try model.clearSchedules()
                    }
                }
            }
        }
        .padding(12)
        .background(.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var generationStartDateBinding: Binding<Date> {
        Binding(
            get: { model.generationStartDate },
            set: { newValue in
                runAction {
                    try model.updateGenerationStartDate(newValue)
                }
            }
        )
    }

    private var generationWeekCountBinding: Binding<Int> {
        Binding(
            get: { model.generationWeekCount },
            set: { newValue in
                runAction {
                    try model.updateGenerationWeekCount(newValue)
                }
            }
        )
    }

    private func dailyConstraintBinding(weekday: Weekday, role: Role) -> Binding<Int> {
        Binding(
            get: {
                model.dailyConstraintCount(weekday: weekday, role: role)
            },
            set: { newValue in
                runAction {
                    try model.updateDailyConstraintCount(weekday: weekday, role: role, count: newValue)
                }
            }
        )
    }

    private func daySummaryColor(for day: ActiveScheduleDayItem) -> Color {
        if day.dayState == .closed {
            return .red
        }

        if day.hasCoverageGap {
            return .orange
        }

        return .secondary
    }

    private func dayBackground(for day: ActiveScheduleDayItem, isFocused: Bool) -> Color {
        if isFocused {
            return .orange.opacity(0.16)
        }

        if day.hasAttentionItems {
            return .orange.opacity(0.06)
        }

        if day.dayState == .closed {
            return .red.opacity(0.04)
        }

        return .secondary.opacity(0.03)
    }

    private func statusBackground(for statusLabel: String) -> Color {
        switch statusLabel {
        case "Unfilled":
            return .red.opacity(0.12)
        case "Locked":
            return .blue.opacity(0.12)
        case "Alert":
            return .orange.opacity(0.16)
        default:
            return .secondary.opacity(0.12)
        }
    }

    private func statusForeground(for statusLabel: String) -> Color {
        switch statusLabel {
        case "Unfilled":
            return .red
        case "Locked":
            return .blue
        case "Alert":
            return .orange
        default:
            return .secondary
        }
    }

    private func assignmentRowBackground(for assignment: ActiveScheduleAssignmentItem) -> Color {
        if assignment.isUnfilled {
            return .red.opacity(0.08)
        }

        return .clear
    }

    private func personGridBackground(for cell: ActiveSchedulePersonGridCell) -> Color {
        switch cell.kind {
        case .closed:
            return .secondary.opacity(0.08)
        case .pto:
            return .red.opacity(0.10)
        case .requested:
            return .blue.opacity(0.12)
        case .opener:
            return .green.opacity(0.14)
        case .closer:
            return .orange.opacity(0.16)
        case .standard:
            return .secondary.opacity(0.04)
        }
    }

    private func personGridPrimaryColor(for cell: ActiveSchedulePersonGridCell) -> Color {
        switch cell.kind {
        case .pto:
            return .red
        case .closed:
            return .secondary
        case .requested:
            return .blue
        case .opener:
            return .green
        case .closer:
            return .orange
        case .standard:
            return .primary
        }
    }

    private func personGridSecondaryColor(for cell: ActiveSchedulePersonGridCell) -> Color {
        switch cell.kind {
        case .requested:
            return .blue
        case .opener:
            return .green
        case .closer:
            return .orange
        case .pto, .closed, .standard:
            return .secondary
        }
    }
}

private struct StaffDetailEditorView: View {
    @ObservedObject var model: StaffSchedulerAppModel
    let staffID: String

    private let editorMaxWidth: CGFloat = 760

    @State private var newPTODate = Date()
    @State private var newRequestedDayDate = Date()
    @State private var newRequestedDayPreference: RequestedShiftPreference = .any
    @State private var alertMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let staff {
                    editorSection(
                        title: "Identity",
                        subtitle: "Core profile details for this staff member"
                    ) {
                        VStack(alignment: .leading, spacing: 12) {
                            TextField("Name", text: nameBinding)
                                .textFieldStyle(.roundedBorder)

                            Picker("Role", selection: roleBinding) {
                                ForEach(Role.allCases, id: \.self) { role in
                                    Text(role.rawValue).tag(role)
                                }
                            }
                            .pickerStyle(.menu)

                            LazyVGrid(
                                columns: [GridItem(.adaptive(minimum: 140), spacing: 10, alignment: .leading)],
                                alignment: .leading,
                                spacing: 10
                            ) {
                                detailPill(label: "PTO", value: "\(staff.unavailableDates.count)")
                                detailPill(label: "Requests", value: "\(staff.requestedDaysOn.count)")
                                detailPill(label: "Blocked", value: blockedDaysSummary(for: staff))
                                detailPill(label: "Float", value: floatDaysSummary(for: staff))
                            }
                        }
                    }

                    editorSection(
                        title: "Qualifications",
                        subtitle: "Coverage capabilities that affect assignment eligibility"
                    ) {
                        VStack(alignment: .leading, spacing: 10) {
                            Toggle("Can Open", isOn: canOpenBinding)
                            Toggle("Can Close", isOn: canCloseBinding)
                            Toggle("Float Staff", isOn: isFloatBinding)
                        }
                    }

                    editorSection(
                        title: "PTO",
                        subtitle: "Dates that should not be assigned"
                    ) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(alignment: .bottom, spacing: 12) {
                                DatePicker(
                                    "Add PTO Date",
                                    selection: $newPTODate,
                                    displayedComponents: [.date]
                                )
                                .datePickerStyle(.compact)

                                Button("Add") {
                                    runAction {
                                        try model.addStaffPTODate(id: staffID, date: newPTODate)
                                    }
                                }
                            }

                            if staff.unavailableDates.isEmpty {
                                Text("No PTO dates added.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                LazyVStack(alignment: .leading, spacing: 8) {
                                    ForEach(staff.unavailableDates.sorted(), id: \.self) { date in
                                        editorItemRow {
                                            Text(dateLabel(for: date))

                                            Spacer(minLength: 12)

                                            Button("Remove", role: .destructive) {
                                                runAction {
                                                    try model.removeStaffPTODate(id: staffID, date: date)
                                                }
                                            }
                                            .font(.caption.weight(.semibold))
                                        }
                                    }
                                }
                            }
                        }
                    }

                    editorSection(
                        title: "Preferences",
                        subtitle: "Staff-specific scheduling nudges"
                    ) {
                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 220), spacing: 12, alignment: .leading)],
                            alignment: .leading,
                            spacing: 10
                        ) {
                            preferenceToggle("Prefer Three Days", isOn: preferThreeDaysBinding)
                            preferenceToggle("Want Extra Shifts", isOn: wantExtraShiftsBinding)
                            preferenceToggle("Prefer Four Days in a Row", isOn: preferFourDaysInARowBinding)
                            preferenceToggle("Max Two Consecutive", isOn: maxTwoConsecutiveBinding)
                            preferenceToggle("Maximize Saturdays", isOn: maximizeSaturdaysBinding)
                        }
                    }

                    editorSection(
                        title: "Blocked Days",
                        subtitle: "Days this staff member should not be scheduled"
                    ) {
                        weekdayToggleGrid { weekday in
                            blockedDayBinding(for: weekday)
                        }
                    }

                    editorSection(
                        title: "Float Days",
                        subtitle: staff.isFloat
                            ? "Used when this staff member is treated as float coverage."
                            : "Shown here so existing values remain visible."
                    ) {
                        weekdayToggleGrid { weekday in
                            floatDayBinding(for: weekday)
                        }
                    }

                    editorSection(
                        title: "Requested Days",
                        subtitle: "Days this staff member wants to work and their preference"
                    ) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(alignment: .bottom, spacing: 12) {
                                DatePicker(
                                    "Add Requested Day",
                                    selection: $newRequestedDayDate,
                                    displayedComponents: [.date]
                                )
                                .datePickerStyle(.compact)

                                Picker("Preference", selection: $newRequestedDayPreference) {
                                    ForEach(RequestedShiftPreference.allCases, id: \.self) { preference in
                                        Text(preference.rawValue.capitalized).tag(preference)
                                    }
                                }
                                .pickerStyle(.menu)

                                Button("Add") {
                                    runAction {
                                        try model.addStaffRequestedDay(
                                            id: staffID,
                                            date: newRequestedDayDate,
                                            shiftPreference: newRequestedDayPreference
                                        )
                                    }
                                }
                            }

                            if staff.requestedDaysOn.isEmpty {
                                Text("No requested days on file.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                LazyVStack(alignment: .leading, spacing: 8) {
                                    ForEach(staff.requestedDaysOn.sorted(by: { $0.date < $1.date }), id: \.date) { requestedDay in
                                        editorItemRow {
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(dateLabel(for: requestedDay.date))
                                                Text("Requested")
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                            }

                                            Spacer(minLength: 12)

                                            Menu(requestedDay.shiftPreference.rawValue.capitalized) {
                                                ForEach(RequestedShiftPreference.allCases, id: \.self) { preference in
                                                    Button(preference.rawValue.capitalized) {
                                                        runAction {
                                                            try model.updateStaffRequestedDayPreference(
                                                                id: staffID,
                                                                date: requestedDay.date,
                                                                shiftPreference: preference
                                                            )
                                                        }
                                                    }
                                                }
                                            }

                                            Button("Remove", role: .destructive) {
                                                runAction {
                                                    try model.removeStaffRequestedDay(
                                                        id: staffID,
                                                        date: requestedDay.date
                                                    )
                                                }
                                            }
                                            .font(.caption.weight(.semibold))
                                        }
                                    }
                                }
                            }
                        }
                    }

                    editorSection(
                        title: "Staff Details",
                        subtitle: "Quick summary of stored values"
                    ) {
                        VStack(alignment: .leading, spacing: 8) {
                            detailRow(label: "PTO Count", value: "\(staff.unavailableDates.count)")
                            detailRow(label: "Blocked Days", value: blockedDaysSummary(for: staff))
                            detailRow(label: "Float Days", value: floatDaysSummary(for: staff))
                            detailRow(label: "Requested Days", value: "\(staff.requestedDaysOn.count)")
                        }
                    }

                    editorSection(
                        title: "Danger Zone",
                        subtitle: "This removes the staff member from the workspace"
                    ) {
                        Button("Remove Staff", role: .destructive) {
                            runAction {
                                try model.removeStaff(id: staffID)
                            }
                        }
                    }
                } else {
                    Text("This staff member is no longer available.")
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: editorMaxWidth)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
        }
        .navigationTitle(staff?.name ?? "Staff Editor")
        .alert("Operation Failed", isPresented: isAlertPresented) {
            Button("OK", role: .cancel) {
                alertMessage = nil
            }
        } message: {
            Text(alertMessage ?? "")
        }
    }

    private var staff: Staff? {
        model.staff.first(where: { $0.id == staffID })
    }

    private var nameBinding: Binding<String> {
        Binding(
            get: { staff?.name ?? "" },
            set: { newValue in
                runAction {
                    try model.updateStaffName(id: staffID, name: newValue)
                }
            }
        )
    }

    private var roleBinding: Binding<Role> {
        Binding(
            get: { staff?.role ?? .rn },
            set: { newValue in
                runAction {
                    try model.updateStaffRole(id: staffID, role: newValue)
                }
            }
        )
    }

    private var canOpenBinding: Binding<Bool> {
        Binding(
            get: { staff?.canOpen ?? true },
            set: { newValue in
                runAction {
                    try model.updateStaffCanOpen(id: staffID, canOpen: newValue)
                }
            }
        )
    }

    private var canCloseBinding: Binding<Bool> {
        Binding(
            get: { staff?.canClose ?? true },
            set: { newValue in
                runAction {
                    try model.updateStaffCanClose(id: staffID, canClose: newValue)
                }
            }
        )
    }

    private var isFloatBinding: Binding<Bool> {
        Binding(
            get: { staff?.isFloat ?? false },
            set: { newValue in
                runAction {
                    try model.updateStaffIsFloat(id: staffID, isFloat: newValue)
                }
            }
        )
    }

    private var preferThreeDaysBinding: Binding<Bool> {
        Binding(
            get: { staff?.preferences.preferThreeDays ?? false },
            set: { newValue in
                runAction {
                    try model.updateStaffPreferThreeDays(id: staffID, isEnabled: newValue)
                }
            }
        )
    }

    private var wantExtraShiftsBinding: Binding<Bool> {
        Binding(
            get: { staff?.preferences.wantExtraShifts ?? false },
            set: { newValue in
                runAction {
                    try model.updateStaffWantExtraShifts(id: staffID, isEnabled: newValue)
                }
            }
        )
    }

    private var preferFourDaysInARowBinding: Binding<Bool> {
        Binding(
            get: { staff?.preferences.preferFourDaysInARow ?? false },
            set: { newValue in
                runAction {
                    try model.updateStaffPreferFourDaysInARow(id: staffID, isEnabled: newValue)
                }
            }
        )
    }

    private var maxTwoConsecutiveBinding: Binding<Bool> {
        Binding(
            get: { staff?.preferences.maxTwoConsecutive ?? false },
            set: { newValue in
                runAction {
                    try model.updateStaffMaxTwoConsecutive(id: staffID, isEnabled: newValue)
                }
            }
        )
    }

    private var maximizeSaturdaysBinding: Binding<Bool> {
        Binding(
            get: { staff?.preferences.maximizeSaturdays ?? false },
            set: { newValue in
                runAction {
                    try model.updateStaffMaximizeSaturdays(id: staffID, isEnabled: newValue)
                }
            }
        )
    }

    private func blockedDayBinding(for weekday: Weekday) -> Binding<Bool> {
        Binding(
            get: { staff?.blockedDays.contains(weekday) ?? false },
            set: { newValue in
                runAction {
                    try model.updateStaffBlockedDay(id: staffID, weekday: weekday, isEnabled: newValue)
                }
            }
        )
    }

    private func floatDayBinding(for weekday: Weekday) -> Binding<Bool> {
        Binding(
            get: { staff?.floatDays.contains(weekday) ?? false },
            set: { newValue in
                runAction {
                    try model.updateStaffFloatDay(id: staffID, weekday: weekday, isEnabled: newValue)
                }
            }
        )
    }

    private var isAlertPresented: Binding<Bool> {
        Binding(
            get: { alertMessage != nil },
            set: { isPresented in
                if isPresented == false {
                    alertMessage = nil
                }
            }
        )
    }

    private func runAction(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    private func editorSection<Content: View>(
        title: String,
        subtitle: String? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)

                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(.secondary.opacity(0.12), lineWidth: 1)
        }
    }

    private func editorItemRow<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func preferenceToggle(
        _ title: String,
        isOn: Binding<Bool>
    ) -> some View {
        Toggle(title, isOn: isOn)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func weekdayToggleGrid(
        binding: @escaping (Weekday) -> Binding<Bool>
    ) -> some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 120), spacing: 10, alignment: .leading)],
            alignment: .leading,
            spacing: 10
        ) {
            ForEach(Weekday.allCases, id: \.self) { weekday in
                Toggle(weekday.shortName, isOn: binding(weekday))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
    }

    private func dateLabel(for date: Date) -> String {
        "\(DateMath.jsWeekday(for: date).shortName) \(DateMath.formatISODate(date))"
    }

    private func blockedDaysSummary(for staff: Staff) -> String {
        guard staff.blockedDays.isEmpty == false else {
            return "None"
        }

        return staff.blockedDays.map(\.shortName).joined(separator: ", ")
    }

    private func floatDaysSummary(for staff: Staff) -> String {
        guard staff.floatDays.isEmpty == false else {
            return "None"
        }

        return staff.floatDays.map(\.shortName).joined(separator: ", ")
    }

    private func detailRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
        }
    }

    private func detailPill(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)

            Text(value)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

}

private struct HumanReadableScheduleSheet: View {
    let payload: ActiveScheduleHumanReadablePayload

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Human-Readable Schedule")
                    .font(.title2.weight(.semibold))

                Text(payload.fileName)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            ScrollView {
                Text(payload.text)
                    .font(.system(.body, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .padding(16)
                    .background(.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            HStack {
                Button("Copy Text") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(payload.text, forType: .string)
                }

                ShareLink(item: payload.text) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }

                Button("Print") {
                    printSchedule(payload.text)
                }

                Spacer()

                Button("Close") {
                    dismiss()
                }
            }
        }
        .padding(20)
        .frame(minWidth: 760, minHeight: 680)
    }

    private func printSchedule(_ text: String) {
        let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: 612, height: 792))
        textView.isEditable = false
        textView.isSelectable = true
        textView.drawsBackground = false
        textView.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        textView.textColor = .labelColor
        textView.string = text
        textView.textContainerInset = NSSize(width: 24, height: 24)
        textView.isHorizontallyResizable = false
        textView.isVerticallyResizable = true
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.containerSize = NSSize(width: 564, height: CGFloat.greatestFiniteMagnitude)

        let printInfo = NSPrintInfo.shared.copy() as! NSPrintInfo
        let printOperation = NSPrintOperation(view: textView, printInfo: printInfo)
        printOperation.showsPrintPanel = true
        printOperation.showsProgressPanel = true
        printOperation.run()
    }
}

#if DEBUG
private struct PreviewWorkspaceStateRepository: AppRepository {
    let workspaceState: WorkspaceState

    func loadWorkspaceState() throws -> WorkspaceState {
        workspaceState
    }

    func saveWorkspaceState(_ state: WorkspaceState) throws {}

    func saveGeneratedSchedule(_ schedule: ScheduleBlock, savedAt: Date) throws {}

    func saveManualSchedule(_ schedule: ScheduleBlock, savedAt: Date) throws {}

    func clearSchedules() throws {}
}

private enum RootWorkspacePreviewData {
    static let startDate = try! DateMath.parseISODate("2026-03-29")

    static let workspaceState: WorkspaceState = {
        let staff = WorkspaceState.defaultStaff
        let settings = WorkspaceSettings(
            generationStartDate: startDate,
            generationWeekCount: 1,
            dailyConstraints: WorkspaceState.defaultDailyConstraints
        )
        let schedule = ScheduleGenerator().generateScheduleBlock(
            startingAt: startDate,
            weekCount: 1,
            dailyConstraints: settings.dailyConstraints,
            staffPool: staff
        )

        return WorkspaceState(
            referenceDate: startDate,
            staff: staff,
            settings: settings,
            generatedSchedule: SavedSchedule(schedule: schedule, savedAt: startDate)
        )
    }()

    static let model: StaffSchedulerAppModel = {
        let repository = PreviewWorkspaceStateRepository(workspaceState: workspaceState)
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: repository,
            workspaceState: workspaceState
        )

        return StaffSchedulerAppModel(coordinator: coordinator)
    }()
}

#Preview("Workspace") {
    RootWorkspaceView(model: RootWorkspacePreviewData.model)
}
#endif
