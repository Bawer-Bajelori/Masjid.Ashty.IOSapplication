import SwiftUI

struct CalendarView: View {
    @ObservedObject var viewModel: CalenderViewModel
    @Environment(\.colorScheme) private var colorScheme

    @State private var showError = false
    @State private var errorMsg: String = ""

    private let paddingH: CGFloat = 16
    private let rowCorner: CGFloat = 10
    private let rowHeight: CGFloat = 48
    private let legendHeight: CGFloat = 40
    private let vSpacing: CGFloat = 10

    private let dayColWidth: CGFloat = 74
    private let timeColWidth: CGFloat = 96
    private let timeCols = 6

    private let highlightColor: Color = Color.blue.opacity(0.8)

    var body: some View {
        VStack(spacing: 0) {
            header

            GeometryReader { geo in
                let availableWidth = geo.size.width
                let tableMinWidth = dayColWidth + (timeColWidth * CGFloat(timeCols))
                let needsHorizontalScroll = tableMinWidth + (paddingH * 2) > availableWidth
                let tableWidth = max(tableMinWidth, availableWidth - (needsHorizontalScroll ? 0 : paddingH * 2))

                ScrollView(.horizontal, showsIndicators: needsHorizontalScroll) {
                    VStack(spacing: 0) {
                        legend(tableWidth: tableWidth)

                        ScrollView(.vertical, showsIndicators: true) {
                            LazyVStack(spacing: vSpacing, pinnedViews: []) {
                                ForEach(Array(viewModel.state.days.enumerated()), id: \.1.id) { index, day in
                                    row(index: index, day: day, tableWidth: tableWidth)
                                }
                            }
                            .padding(.horizontal, needsHorizontalScroll ? 0 : paddingH)
                            .padding(.vertical, 12)
                        }
                    }
                    .frame(width: tableWidth + (needsHorizontalScroll ? 0 : paddingH * 2))
                    .padding(.horizontal, needsHorizontalScroll ? 0 : paddingH)
                }
            }
        }
        .background(Color(.systemGroupedBackground))
        .overlay(loadingOverlay)
        .onChange(of: viewModel.state.loadingState) { ls in
            if case .error(let msg) = ls {
                errorMsg = msg
                showError = true
            }
        }
        .alert("Error", isPresented: $showError) {
            Button(viewModel.state.errorButtonMessage) {
                showError = false
                viewModel.errorButtonOnClick()
            }
        } message: {
            Text(errorMsg)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 12) {

            Button(action: { viewModel.calendarTypeButtonOnClick() }) {
                HStack(spacing: 8) {
                    Image(systemName: "calendar")
                    Text(viewModel.state.buttonText)
                        .font(.subheadline.weight(.semibold))
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(colorScheme == .dark ? Color.accentColor.opacity(0.12) : .black)
                .foregroundColor(colorScheme == .dark ? .accentColor : .white)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(colorScheme == .dark ? Color.accentColor : .black, lineWidth: 1)
                )
            }

            Spacer(minLength: 8)

            // Arrows: black in Light mode, default in Dark
            Button(action: { viewModel.previousButtonOnClick() }) {
                Image(systemName: "chevron.left")
                    .padding(8)
                    .foregroundColor(colorScheme == .dark ? .primary : .black)
            }

            Text(viewModel.state.calendarTitle)
                .font(.headline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundColor(.primary)

            Button(action: { viewModel.nextButtonOnClick() }) {
                Image(systemName: "chevron.right")
                    .padding(8)
                    .foregroundColor(colorScheme == .dark ? .primary : .black)
            }
        }
        .padding(.horizontal, paddingH)
        .padding(.top, 12)
        .padding(.bottom, 6)
    }

    // MARK: - Legend

    private func legend(tableWidth: CGFloat) -> some View {
        HStack(spacing: 0) {
            legendCell(text: "Day", width: dayColWidth)

            legendCell(text: "Fajr",    width: timeColWidth)
            legendCell(text: "Sunrise", width: timeColWidth)
            legendCell(text: "Dhuhr",   width: timeColWidth)
            legendCell(text: "Asr",     width: timeColWidth)
            legendCell(text: "Maghrib", width: timeColWidth)
            legendCell(text: "Isha",    width: timeColWidth)
        }
        .frame(width: tableWidth, height: legendHeight)
        .background(Material.ultraThin)
        .clipShape(RoundedRectangle(cornerRadius: rowCorner))
        .overlay(
            RoundedRectangle(cornerRadius: rowCorner)
                .stroke(Color.secondary.opacity(0.25), lineWidth: 0.6)
        )
        .padding(.horizontal, paddingH)
        .padding(.top, 6)
    }

    private func legendCell(text: String, width: CGFloat) -> some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .frame(width: width, height: legendHeight)
            .multilineTextAlignment(.center)
            .foregroundColor(.primary)
    }

    // MARK: - Row

    private func row(index: Int, day: Day, tableWidth: CGFloat) -> some View {
        let isToday = (index == day.currentDayIndex)

        return HStack(spacing: 0) {
            // Day column (two-line: big number + small weekday)
            dayCell(text: day.weekDayCellText, width: dayColWidth, highlight: isToday)

            // Time columns
            ForEach(day.prayerTimes, id: \.name) { pt in
                timeCell(text: pt.prayerTime, width: timeColWidth, highlight: isToday)
            }
        }
        .frame(width: tableWidth, height: rowHeight)
        .background(
            Group {
                if isToday {
                    highlightColor
                } else {
                    (index % 2 == 0 ? Color(.secondarySystemGroupedBackground) : Color(.systemBackground))
                }
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: rowCorner))
        .overlay(
            RoundedRectangle(cornerRadius: rowCorner)
                .stroke(Color.secondary.opacity(0.15), lineWidth: 0.5)
        )
        .shadow(color: Color.black.opacity(0.03), radius: 2, x: 0, y: 1)
    }

    // MARK: - Cells

    private func dayCell(text: String, width: CGFloat, highlight: Bool) -> some View {
        let parts = text.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
        let dayNumber = parts.first.map(String.init) ?? text
        let weekday = parts.count > 1 ? String(parts[1]) : ""

        return VStack(spacing: 2) {
            Text(dayNumber)
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)

            Text(weekday)
                .font(.caption2)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
        }
        .frame(width: width, height: rowHeight)
        .multilineTextAlignment(.center)
        .foregroundColor(highlight ? .white : .primary)
    }

    private func timeCell(text: String, width: CGFloat, highlight: Bool) -> some View {
        Text(text)
            .font(.subheadline.monospacedDigit())
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .multilineTextAlignment(.center)
            .frame(width: width, height: rowHeight)
            .foregroundColor(highlight ? .white : .primary)
    }

    // MARK: - Loading overlay

    @ViewBuilder
    private var loadingOverlay: some View {
        if case .loading = viewModel.state.loadingState {
            ZStack {
                Color.black.opacity(0.05).ignoresSafeArea()
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle())
                    .padding()
                    .background(Color(.systemBackground))
                    .cornerRadius(10)
            }
        } else {
            EmptyView()
        }
    }
}

private extension Color {
    static var separator: Color { Color(UIColor.separator) }
}
