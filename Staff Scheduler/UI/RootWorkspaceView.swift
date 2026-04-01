import SwiftUI

struct RootWorkspaceView: View {
    @StateObject private var model: StaffSchedulerAppModel
    @State private var alertMessage: String?

    init(model: StaffSchedulerAppModel = StaffSchedulerAppModel()) {
        _model = StateObject(wrappedValue: model)
    }

    var body: some View {
        NavigationStack {
            List {
                activeScheduleSection
                generationInputsSection
                daysSection
                actionsSection
            }
            .navigationTitle("Staff Scheduler")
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
        }
    }

    private var activeScheduleSection: some View {
        Section("Active Schedule") {
            if let overview = model.activeScheduleOverview {
                Text(overview.savedStateLabel)
                    .font(.subheadline.weight(.semibold))

                scheduleSnapshotMetrics(for: overview)
                    .padding(.vertical, 2)

                row(label: "Source", value: overview.sourceLabel)
                row(label: "Date Range", value: overview.dateRangeLabel)
                row(label: "Schedule Span", value: overview.scheduleSpanLabel)
                row(label: "Day Mix", value: overview.dayBreakdownLabel)
                row(label: "Assignments", value: overview.assignmentSummaryLabel)

                if overview.hasAttentionItems {
                    attentionBadgeRow(
                        labels: [overview.attentionSummaryLabel],
                        tint: .orange
                    )
                    .padding(.top, 4)
                } else {
                    row(label: "Attention", value: overview.attentionSummaryLabel)
                }
            } else {
                Text("No active schedule.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var generationInputsSection: some View {
        Section("Generation Inputs") {
            DatePicker(
                "Start Date",
                selection: generationStartDateBinding,
                displayedComponents: [.date]
            )
            .datePickerStyle(.compact)

            Stepper(value: generationWeekCountBinding, in: 1...8) {
                row(label: "Weeks", value: "\(model.generationWeekCount)")
            }
        }
    }

    private var actionsSection: some View {
        Section("Actions") {
            Button("Generate Schedule") {
                runAction {
                    try model.generateSchedule()
                }
            }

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
                ForEach(model.activeScheduleWeekSections) { weekSection in
                    VStack(alignment: .leading, spacing: 8) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(weekSection.title)
                                .font(.headline)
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

                        ForEach(weekSection.days) { day in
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

                                    if day.attentionLabels.isEmpty == false {
                                        attentionBadgeRow(
                                            labels: day.attentionLabels,
                                            tint: .orange
                                        )
                                    }
                                }

                                if day.assignments.isEmpty {
                                    Text("No assignments")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                } else {
                                    ForEach(day.assignments) { assignment in
                                        assignmentRow(assignment)
                                    }
                                }
                            }
                            .padding(10)
                            .background(dayBackground(for: day), in: RoundedRectangle(cornerRadius: 10))
                            .padding(.vertical, 4)
                        }
                    }
                    .padding(.vertical, 6)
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

    private func row(label: String, value: String) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
        }
    }

    private func assignmentRow(_ assignment: ActiveScheduleAssignmentItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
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
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 2)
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

    private var generationStartDateBinding: Binding<Date> {
        Binding(
            get: { model.generationStartDate },
            set: { model.updateGenerationStartDate($0) }
        )
    }

    private var generationWeekCountBinding: Binding<Int> {
        Binding(
            get: { model.generationWeekCount },
            set: { model.updateGenerationWeekCount($0) }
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

    private func dayBackground(for day: ActiveScheduleDayItem) -> Color {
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
}

#Preview {
    RootWorkspaceView()
}
