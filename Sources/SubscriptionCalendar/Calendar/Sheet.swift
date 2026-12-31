import SwiftUI

extension View {
    func calendarPage() -> some View {
        foregroundStyle(Color.calendarInk)
            .background(Color.calendarCanvas.ignoresSafeArea())
    }

    func calendarSurface() -> some View {
        background(Color.calendarPaper, in: .rect(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.calendarEdge, lineWidth: 0.75)
                    .allowsHitTesting(false)
            }
    }

    func calendarFill() -> some View {
        background(Color.calendarInk.opacity(0.08), in: .rect(cornerRadius: 16, style: .continuous))
    }
}

struct CloseButton: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Button("Close", systemImage: "xmark") { dismiss() }
    }
}
