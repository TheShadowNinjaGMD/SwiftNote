import SwiftUI

/// A quick reference for everything the editor understands. Opens from the "?" button in the format bar.
struct MarkdownHelpView: View {
    private struct Entry: Identifiable {
        var id: String { syntax }
        let syntax: String
        let result: String
    }

    private struct Section: Identifiable {
        var id: String { title }
        let title: String
        let entries: [Entry]
    }

    private static func e(_ syntax: String, _ result: String) -> Entry { Entry(syntax: syntax, result: result) }

    private static let sections: [Section] = [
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
            e("```swift … ```", "Code block with a Copy button in the rendered view"),
            e("```mermaid … ```", "Diagram: flowchart, sequence, gantt and more"),
            e("<details><summary>Title</summary> … </details>", "A section that folds open"),
            e("<u>text</u> <sub>2</sub> <sup>2</sup> <mark>x</mark> <kbd>⌘</kbd>", "Inline HTML: u, sub, sup, mark, kbd, br and more")
        ]),
        Section(title: "Math", entries: [
            e("$x^2 + y^2$", "Inline formula"),
            e("$$\\frac{a}{b}$$", "Formula on its own line"),
            e("\\alpha \\sum \\sqrt{x} \\int", "Greek letters, operators, roots, fractions (KaTeX)")
        ]),
        Section(title: "Pictures and symbols", entries: [
            e("![alt](path)", "Image from your attachments. Web pictures stay links"),
            e(":smile:", "Emoji shortcode"),
            e("sf==pencil.fill", "SF Symbol")
        ])
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Markdown help").font(.headline).accessibilityAddTraits(.isHeader)
                ForEach(Self.sections) { section in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(section.title).font(.subheadline.weight(.medium)).foregroundStyle(.secondary).accessibilityAddTraits(.isHeader)
                        ForEach(section.entries) { entry in
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Text(entry.syntax)
                                    .font(.system(.callout, design: .monospaced))
                                    .textSelection(.enabled)
                                    .frame(minWidth: 220, idealWidth: 260, alignment: .leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(entry.result)
                                    .font(.callout)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(entry.result)
                            .accessibilityValue(entry.syntax)
                        }
                    }
                }
            }
            .padding(16)
        }
        .frame(minWidth: 480, idealWidth: 600, maxWidth: 680, minHeight: 320, idealHeight: 460)
    }
}
