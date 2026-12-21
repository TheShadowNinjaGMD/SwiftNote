import SwiftUI

/// A quick reference for everything the editor understands. Opens from the "?" button in the format bar.
struct MarkdownHelpView: View {
    private struct Entry: Identifiable {
        let id = UUID()
        let syntax: String
        let result: String
    }

    private struct Section: Identifiable {
        let id = UUID()
        let title: String
        let entries: [Entry]
    }

    private static func e(_ syntax: String, _ result: String) -> Entry { Entry(syntax: syntax, result: result) }

    private let sections: [Section] = [
        Section(title: "Text", entries: [
            e("# Heading", "Headings, # to ######"),
            e("**bold**  *italic*  ~~strike~~", "Emphasis"),
            e("==highlight==", "Highlighted text"),
            e("`code`", "Inline code"),
            e("[title](https://…)", "Link"),
            e("#tag", "A tag you can search by"),
            e("text[^1]", "Footnote")
        ]),
        Section(title: "Lists and tasks", entries: [
            e("- item   1. item", "Bullet and numbered lists"),
            e("[ ] task", "To-do, click the box to tick it"),
            e("[x] task", "Done, becomes ✅"),
            e("[xx] task", "Cancelled, becomes ❌"),
            e("> quote", "Block quote"),
            e("> [!NOTE]", "Alerts: NOTE, TIP, IMPORTANT, WARNING, CAUTION")
        ]),
        Section(title: "Tables and code", entries: [
            e("| a | b |", "Tables line themselves up. Tab moves to the next cell, Enter adds a row"),
            e("```swift … ```", "Code block with a Copy button in the preview"),
            e("<details><summary>Title</summary> … </details>", "A section that folds open")
        ]),
        Section(title: "Math", entries: [
            e("$x^2 + y^2$", "Inline formula"),
            e("$$\\frac{a}{b}$$", "Formula on its own line"),
            e("\\alpha \\sum \\sqrt{x} \\int", "Greek letters, operators, roots, fractions")
        ]),
        Section(title: "Pictures and symbols", entries: [
            e("![alt](path-or-url)", "Image"),
            e(":smile:", "Emoji shortcode"),
            e("sf==pencil.fill", "SF Symbol")
        ])
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Markdown help").font(.headline)
                ForEach(sections) { section in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(section.title).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                        ForEach(section.entries) { entry in
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Text(entry.syntax)
                                    .font(.system(.caption, design: .monospaced))
                                    .textSelection(.enabled)
                                    .frame(width: 200, alignment: .leading)
                                Text(entry.result)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .frame(width: 520, height: 440)
    }
}
