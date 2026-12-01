import SwiftUI
import WidgetKit

struct TodayEntry: TimelineEntry {
    var date: Date
    var data: WidgetSnapshot
}

struct TodayProvider: TimelineProvider {
    private func fallback(at date: Date) -> WidgetSnapshot {
        WidgetSnapshot(state: TrainingState(), entitlement: Entitlement(firstOpen: .distantPast),
                       now: date, zone: .current)
    }

    func placeholder(in context: Context) -> TodayEntry {
        let date = Date()
        return TodayEntry(date: date, data: fallback(at: date))
    }

    private func read(at date: Date) -> WidgetSnapshot {
        guard let url = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: WidgetSnapshot.group)?
            .appendingPathComponent(WidgetSnapshot.filename),
              let data = try? Data(contentsOf: url),
              let snapshot = try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
        else { return fallback(at: date) }
        return snapshot
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let date = Date()
            completion(TodayEntry(date: date, data: read(at: date)))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        DispatchQueue.global(qos: .utility).async {
            let date = Date()
            let data = read(at: date)
            let times = Set([data.weekEnd, data.expires, data.nextMidnight, data.premiumExpires,
                             data.stylesPreviewExpires, data.lockPreviewExpires]
                .compactMap { $0 }.filter { $0 > date }).sorted()
            let entries = ([date] + times).map { TodayEntry(date: $0, data: data) }
            let next = (times.first ?? date).addingTimeInterval(3_600)
            completion(Timeline(entries: entries, policy: .after(next)))
        }
    }
}

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var entry: TodayEntry

    private var feature: PremiumFeature? {
        switch family {
        case .systemSmall: return nil
        case .accessoryCircular, .accessoryInline, .accessoryRectangular: return .lockWidget
        default: return .widgetStyles
        }
    }
    private var allowed: Bool { feature.map { entry.data.allows($0, at: entry.date) } ?? true }
    private var progress: String { L.f("widget.count", entry.data.count(at: entry.date), entry.data.goal) }
    private var destination: URL {
        guard !allowed else { return WidgetSnapshot.destination }
        return feature == .lockWidget ? WidgetSnapshot.lockDestination : WidgetSnapshot.stylesDestination
    }

    var body: some View {
        Group {
            if !allowed {
                if family == .accessoryCircular {
                    Image(systemName: "lock.fill").accessibilityLabel(L.t("shop.title"))
                } else {
                    Label(L.t("shop.title"), systemImage: "lock.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(feature == .lockWidget ? Color.primary : .white)
                }
            } else if feature == .lockWidget {
                lockScreen
            } else {
                homeScreen
            }
        }
        .containerBackground(for: .widget) {
            if feature != .lockWidget { Color(red: 13/255, green: 106/255, blue: 130/255) }
        }
        .widgetURL(destination)
    }

    private var homeScreen: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(L.t("week.title"), systemImage: "list.bullet.rectangle")
                .font(.caption.weight(.semibold)).foregroundStyle(.white)
            Text(progress)
                .font(.title2.weight(.bold).monospacedDigit()).foregroundStyle(.white)
            if family != .systemSmall {
                ProgressView(value: Double(entry.data.count(at: entry.date)), total: Double(max(1, entry.data.goal)))
                    .tint(.white)
            }
            if let movement = entry.data.movement(at: entry.date) {
                Spacer(minLength: 0)
                Text(movement.title).font(.caption.weight(.semibold)).lineLimit(2)
                Text(L.f("table.last.value", entry.data.value(at: entry.date).map(movement.unit.format) ?? L.t("value.empty")))
                    .font(.caption2.monospacedDigit()).lineLimit(1)
            } else {
                Spacer(minLength: 0)
                Text(L.t("widget.open")).font(.caption.weight(.semibold)).lineLimit(2)
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder private var lockScreen: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: Double(entry.data.count(at: entry.date)), in: 0...Double(max(1, entry.data.goal))) {
                Image(systemName: "figure.strengthtraining.traditional")
            } currentValueLabel: {
                Text("\(entry.data.count(at: entry.date))").monospacedDigit()
            }
            .gaugeStyle(.accessoryCircularCapacity)
        case .accessoryInline:
            Label(progress, systemImage: "figure.strengthtraining.traditional")
        default:
            VStack(alignment: .leading, spacing: 2) {
                Label(L.t("week.title"), systemImage: "figure.strengthtraining.traditional").font(.caption)
                Text(progress).font(.headline.monospacedDigit())
            }
        }
    }
}

@main
struct BodyweightProgressionWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSnapshot.kind, provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
        }
        .configurationDisplayName(L.t("widget.name"))
        .description(L.t("widget.description"))
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge,
                            .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}
