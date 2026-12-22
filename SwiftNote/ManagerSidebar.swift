import SwiftUI
import AppKit

/// The Manager window's sidebar: four pages on top, app links at the bottom.
/// Rows share one height and one icon column, the selected page is a quiet surface step,
/// and ⌘1 to ⌘4 jump between pages.
struct ManagerSidebar: View {
    @Binding var section: ManagerSection
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var notes = NoteManager.shared

    @ScaledMetric private var rowHeight: CGFloat = 34

    private var selection: Binding<ManagerSection?> {
        Binding(get: { section }, set: { if let page = $0 { animated { section = page } } })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("SwiftNote")
                .font(.title3.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.top, 36)
                .padding(.bottom, 8)
                .accessibilityAddTraits(.isHeader)
            // A real sidebar list: arrow keys move between pages and the system draws the selection.
            List(selection: selection) {
                ForEach(ManagerSection.allCases) { page in
                    Label(page.title, systemImage: page.symbol)
                        .tag(page)
                        .badge(page == .notes ? notes.notes.count : 0)
                        .accessibilityLabel(page == .notes && !notes.notes.isEmpty ? "Notes, \(notes.notes.count) notes" : page.title)
                }
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            .frame(height: rowHeight * CGFloat(ManagerSection.allCases.count) + 16)
            .background { pageShortcuts }
            Spacer(minLength: 16)
            Divider().opacity(0.4).padding(.horizontal, 10).padding(.bottom, 8)
            ManagerSidebarRow(title: "Settings", symbol: "gearshape", isSelected: false, accent: settings.accentColor) {
                Windows.advanced.show()
            }
            .keyboardShortcut(",", modifiers: .command)
            ManagerSidebarRow(title: "Help", symbol: "questionmark.circle", isSelected: false, accent: settings.accentColor) {
                Windows.help.show()
            }
            ManagerSidebarRow(title: "View on GitHub", isSelected: false, accent: settings.accentColor) {
                AppLinks.openRepo()
            } icon: { GitHubMark(size: 13) }
            ManagerSidebarRow(title: "Quit SwiftNote", symbol: "power", isSelected: false, accent: settings.accentColor, tint: .red) {
                NSApp.terminate(nil)
            }
            .help("Quit SwiftNote (⌘Q)")
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 8)
        .frame(minWidth: 180, idealWidth: 200, maxWidth: 240)
    }
}

extension ManagerSidebar {
    /// ⌘1 to ⌘4 jump to a page. Hidden buttons carry the shortcuts, because list rows can't.
    fileprivate var pageShortcuts: some View {
        ZStack {
            ForEach(Array(ManagerSection.allCases.enumerated()), id: \.element) { index, page in
                Button(page.title) { animated { section = page } }
                    .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
            }
        }
        .frame(width: 0, height: 0).opacity(0).accessibilityHidden(true)
    }
}

/// One row. The icon sits in a fixed 18pt column so labels line up.
struct ManagerSidebarRow<Icon: View>: View {
    let title: String
    let detail: String?
    let isSelected: Bool
    let accent: Color
    let tint: Color?
    let action: () -> Void
    let icon: Icon
    @State private var hovering = false

    init(title: String, detail: String? = nil, isSelected: Bool, accent: Color, tint: Color? = nil,
         action: @escaping () -> Void, @ViewBuilder icon: () -> Icon) {
        self.title = title
        self.detail = detail
        self.isSelected = isSelected
        self.accent = accent
        self.tint = tint
        self.action = action
        self.icon = icon()
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                icon.frame(width: 18)
                Text(title).lineLimit(1)
                Spacer(minLength: 0)
                if let detail {
                    Text(detail).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
            .foregroundStyle(tint ?? Color.primary)
            .padding(.horizontal, 10)
            .frame(minHeight: 32)
            .background(RoundedRectangle(cornerRadius: 8)
                .fill(isSelected ? accent.opacity(0.2) : (hovering ? Color.primary.opacity(0.06) : .clear)))
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

extension ManagerSidebarRow where Icon == Image {
    init(title: String, symbol: String, detail: String? = nil, isSelected: Bool, accent: Color, tint: Color? = nil,
         action: @escaping () -> Void) {
        self.init(title: title, detail: detail, isSelected: isSelected, accent: accent, tint: tint,
                  action: action) { Image(systemName: symbol) }
    }
}
