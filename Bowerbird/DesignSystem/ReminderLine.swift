import SwiftUI

/// One reminder: what it is, the date line, and how far away it is.
struct ReminderLine: View {
    let reminder: Reminder
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .headline) private var badge: CGFloat = 32

    var body: some View {
        // The relative date sits beside the title when the whole title fits
        // there. In a narrow column (sidebar, Duo cover screen) or at
        // accessibility sizes it moves under the title, so the name is never
        // cut short to make room for it.
        Group {
            if typeSize.isAccessibilitySize {
                stacked
            } else {
                ViewThatFits(in: .horizontal) {
                    beside
                    stacked
                }
            }
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var beside: some View {
        HStack(alignment: .center, spacing: 12) {
            bell
            VStack(alignment: .leading, spacing: 2) {
                title.fixedSize()
                detail
            }
            Spacer(minLength: 0)
            when.fixedSize()
        }
    }

    private var stacked: some View {
        HStack(alignment: .top, spacing: 12) {
            bell
            VStack(alignment: .leading, spacing: 2) {
                title.lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                detail
                when
            }
            Spacer(minLength: 0)
        }
    }

    private var bell: some View {
        Image(systemName: "bell.fill")
            .font(.system(size: badge * 0.5))
            .foregroundStyle(Palette.time)
            .frame(width: badge, height: badge)
            .background(Palette.timeSoft, in: RoundedRectangle(cornerRadius: badge * 0.28, style: .continuous))
            .accessibilityHidden(true)
    }

    private var title: some View {
        Text(reminder.item?.displayTitle ?? reminder.title).font(.headline)
    }

    @ViewBuilder
    private var detail: some View {
        if let line = reminder.eventLine {
            Text(line).font(.subheadline).foregroundStyle(Palette.secondary)
        }
    }

    private var when: some View {
        Text(reminder.relativeWhen)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Palette.time)
    }
}
