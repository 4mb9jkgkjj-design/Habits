import ActivityKit
import SwiftUI
import WidgetKit

/// Séance en cours : écran verrouillé + Dynamic Island.
struct WorkoutLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
            LockScreenWorkoutView(attributes: context.attributes, state: context.state)
                .padding(16)
                .activityBackgroundTint(Color.black.opacity(0.8))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.attributes.title, systemImage: context.attributes.symbol)
                        .font(.headline)
                        .foregroundStyle(.orange)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.attributes.startedAt, style: .timer)
                        .font(.headline.monospacedDigit())
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 80, alignment: .trailing)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    WorkoutDetail(state: context.state)
                        .padding(.horizontal, 4)
                }
            } compactLeading: {
                Image(systemName: context.attributes.symbol)
                    .foregroundStyle(.orange)
            } compactTrailing: {
                if let rest = context.state.rest {
                    Text(timerInterval: rest, countsDown: true)
                        .monospacedDigit()
                        .foregroundStyle(.orange)
                        .frame(maxWidth: 44)
                } else {
                    Text("\(context.state.doneSets)/\(context.state.totalSets)")
                        .monospacedDigit()
                }
            } minimal: {
                if let rest = context.state.rest {
                    ProgressView(timerInterval: rest, countsDown: true) {
                        EmptyView()
                    } currentValueLabel: {
                        Image(systemName: "timer")
                    }
                    .progressViewStyle(.circular)
                    .tint(.orange)
                } else {
                    Image(systemName: "dumbbell.fill").foregroundStyle(.orange)
                }
            }
            .keylineTint(.orange)
        }
    }
}

struct LockScreenWorkoutView: View {
    let attributes: WorkoutActivityAttributes
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(attributes.title, systemImage: attributes.symbol)
                    .font(.headline)
                    .foregroundStyle(.orange)
                Spacer()
                Text(attributes.startedAt, style: .timer)
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 90, alignment: .trailing)
            }
            WorkoutDetail(state: state)
        }
        .foregroundStyle(.white)
    }
}

/// Exercice en cours, séries et repos.
struct WorkoutDetail: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(state.exercise)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Spacer()
                Text("\(state.doneSets)/\(state.totalSets) séries")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            if let rest = state.rest {
                HStack(spacing: 8) {
                    Image(systemName: "timer").foregroundStyle(.orange)
                    Text("Repos")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    ProgressView(timerInterval: rest, countsDown: true) {
                        EmptyView()
                    } currentValueLabel: {
                        EmptyView()
                    }
                    .tint(.orange)
                    Text(timerInterval: rest, countsDown: true)
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                        .frame(width: 48, alignment: .trailing)
                }
            } else {
                ProgressView(value: state.progress)
                    .tint(.orange)
            }
        }
    }
}
