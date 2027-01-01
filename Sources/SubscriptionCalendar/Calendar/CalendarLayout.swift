import SwiftUI

/// A light month over a dark list, with floating controls in the bottom corner.
struct CalendarLayout<Navigation: View, Heading: View, List: View, Controls: View>: View {
    @ViewBuilder let navigation: Navigation
    @ViewBuilder let heading: Heading
    /// The list, told whether the month stays put while the list scrolls.
    @ViewBuilder let list: (Bool) -> List
    @ViewBuilder let controls: Controls

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GeometryReader { geometry in
            // Keep the calendar stationary when the list scrolls. Short viewports
            // and larger type need a single scroll surface to reach every row.
            let inset = min(24, max(10, (geometry.size.width - 342) / 2))
            let pinned = geometry.size.height >= 680 && typeSize <= .xLarge

            VStack(spacing: 0) {
                navigation
                    .background {
                        // The dark list is wider than the column. Cover all of it when it scrolls under the title.
                        Color.calendarPaper
                            .ignoresSafeArea(edges: .top)
                            .padding(.horizontal, -geometry.size.width)
                    }
                    .zIndex(2)
                if pinned {
                    paper(screen: geometry.size)
                        .zIndex(1)
                    canvas(pinned: true, screen: geometry.size)
                        .padding(.horizontal, inset + 1)
                } else {
                    ScrollView {
                        VStack(spacing: 0) {
                            paper(screen: geometry.size)
                                .zIndex(1)
                            canvas(pinned: false, screen: geometry.size)
                                .padding(.horizontal, inset + 1)
                        }
                        .padding(.bottom, 24)
                    }
                    .scrollClipDisabled()
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 12) {
                HStack(spacing: 12) {
                    Spacer(minLength: 0)
                    controls
                }
                .foregroundStyle(.primary)
                .environment(\.colorScheme, .dark)
                .padding(.horizontal, 28)
                .padding(.bottom, 28 - geometry.safeAreaInsets.bottom)
            }
            .frame(maxWidth: 540)
            .frame(maxWidth: .infinity)
        }
    }

    private func paper(screen: CGSize) -> some View {
        heading
            .padding(.bottom, 6)
            .background {
                // Reach the screen edges from the centered column, and stay light when the page bounces.
                Color.calendarPaper
                    .padding(.horizontal, -screen.width)
                    .padding(.top, -screen.height)
            }
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The list is always dark. In light appearance the calendar stays light above it.
    private func canvas(pinned: Bool, screen: CGSize) -> some View {
        list(pinned)
            .background {
                // Reach the screen edges from the centered column, and stay dark when the list bounces.
                Color.calendarCanvas
                    .padding(.horizontal, -screen.width)
                    .padding(.bottom, -screen.height)
            }
            .environment(\.colorScheme, .dark)
    }
}

struct AddButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: 21, weight: .medium))
                .frame(width: 48, height: 48)
                .glass(in: .circle)
                .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
    }
}

extension View {
    @ViewBuilder
    func glass(in shape: some Shape) -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular.interactive(), in: shape)
                .contentShape(shape)
        } else {
            background(.ultraThinMaterial, in: shape)
                .contentShape(shape)
        }
    }
}
