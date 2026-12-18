import Foundation
import Testing
@testable import LernKarten

struct RichTextTests {
    @Test func runsWithTheSameStyleAreJoinedAndEmptyRunsDropped() {
        let text = RichText(runs: [TextRun("ich "), TextRun(""), TextRun("bin", isBold: true), TextRun(" müde", isBold: true)])
        #expect(text.runs == [TextRun("ich "), TextRun("bin müde", isBold: true)])
        #expect(text.plainText == "ich bin müde")
    }

    @Test func splittingKeepsStylesOnBothSides() {
        let text = RichText(runs: [TextRun("Ich "), TextRun("heiße", isItalic: true)])
        let (before, after) = text.split(atUTF16Offset: 6)
        #expect(before.runs == [TextRun("Ich "), TextRun("he", isItalic: true)])
        #expect(after.runs == [TextRun("iße", isItalic: true)])
        #expect(before + after == text)
    }

    @Test func encodesOnlyTheStylesThatAreOn() throws {
        let text = RichText(runs: [TextRun("der", isBold: true, isCode: true), TextRun(" Tisch")])
        let json = String(decoding: try JSONEncoder().encode(text), as: UTF8.self)
        #expect(!json.contains("italic"))
        #expect(try JSONDecoder().decode(RichText.self, from: Data(json.utf8)) == text)
    }
}

struct PageBlockCodingTests {
    @Test func everyKindSurvivesARoundTrip() throws {
        let blocks = PageBlock.Kind.allCases.enumerated().map { index, kind in
            var block = PageBlock(kind, text: RichText(runs: [TextRun("Block \(index)", isBold: index.isMultiple(of: 2))]), indent: index % 3, isChecked: kind == .todo)
            if kind == .toggle { block.isCollapsed = true }
            if kind == .table { block.table = TableContent(rows: [["", "sein"], ["ich", "bin"]], hasHeaderRow: true, hasHeaderColumn: true) }
            return block
        }
        let content = PageContent(blocks: blocks)
        #expect(PageContent.decode(content.encoded()) == content)
    }

    @Test func unknownKindsFromANewerVersionOpenAsText() {
        let json = #"{"version":2,"blocks":[{"id":"5D3A6A0B-1111-4F0B-8C55-0C1A2B3C4D5E","kind":"embed","text":[{"text":"Hallo"}],"future":true}]}"#
        let content = PageContent.decode(Data(json.utf8))
        #expect(content.blocks.count == 1)
        #expect(content.blocks[0].kind == .text)
        #expect(content.blocks[0].text.plainText == "Hallo")
    }

    @Test func emptyOrBrokenDataGivesAnEmptyPage() {
        #expect(PageContent.decode(Data()).blocks.isEmpty)
        #expect(PageContent.decode(Data("nope".utf8)).blocks.isEmpty)
        #expect(PageDocument(content: PageContent.decode(Data())).blocks.count == 1)
    }
}

struct PageDocumentTests {
    private func document(_ blocks: PageBlock...) -> PageDocument {
        PageDocument(blocks: blocks)
    }

    @Test func returnSplitsTheBlockAndListsContinue() throws {
        var doc = document(PageBlock(.bulletedList, text: "der Hund"))
        let id = doc.blocks[0].id
        let result1 = doc.splitBlock(id, atUTF16Offset: 3)
        let focus = try #require(result1)
        #expect(doc.blocks.map(\.text.plainText) == ["der", " Hund"])
        #expect(doc.blocks.map(\.kind) == [.bulletedList, .bulletedList])
        #expect(focus == BlockFocus(blockID: doc.blocks[1].id, offset: 0))
    }

    @Test func returnOnAHeadingStartsText() {
        var doc = document(PageBlock(.heading1, text: "Verben"))
        doc.splitBlock(doc.blocks[0].id, atUTF16Offset: 6)
        #expect(doc.blocks.map(\.kind) == [.heading1, .text])
    }

    @Test func returnOnAnEmptyListItemEndsTheList() {
        var doc = document(PageBlock(.todo, text: "lernen"), PageBlock(.todo))
        doc.splitBlock(doc.blocks[1].id, atUTF16Offset: 0)
        #expect(doc.blocks.map(\.kind) == [.todo, .text])

        var nested = document(PageBlock(.bulletedList, text: "a"), PageBlock(.bulletedList, indent: 1))
        nested.splitBlock(nested.blocks[1].id, atUTF16Offset: 0)
        #expect(nested.blocks[1].indent == 0)
        #expect(nested.blocks[1].kind == .bulletedList)
    }

    @Test func returnInAnOpenToggleAddsAChild() {
        var doc = document(PageBlock(.toggle, text: "Ausnahmen"))
        doc.splitBlock(doc.blocks[0].id, atUTF16Offset: 9)
        #expect(doc.blocks[1].indent == 1)
        #expect(doc.blocks[1].kind == .text)
    }

    @Test func backspaceAtStartConvertsThenOutdentsThenMerges() throws {
        var doc = document(PageBlock(.text, text: "Ich "), PageBlock(.bulletedList, text: "bin", indent: 1))
        let id = doc.blocks[1].id
        doc.backspaceAtStart(of: id)
        #expect(doc.blocks[1].kind == .text)
        doc.backspaceAtStart(of: id)
        #expect(doc.blocks[1].indent == 0)
        let result2 = doc.backspaceAtStart(of: id)
        let focus = try #require(result2)
        #expect(doc.blocks.count == 1)
        #expect(doc.blocks[0].text.plainText == "Ich bin")
        #expect(focus == BlockFocus(blockID: doc.blocks[0].id, offset: 4))
    }

    @Test func backspaceAfterADividerRemovesTheDivider() {
        var doc = document(PageBlock(.text, text: "a"), PageBlock(.divider), PageBlock(.text, text: "b"))
        doc.backspaceAtStart(of: doc.blocks[2].id)
        #expect(doc.blocks.map(\.kind) == [.text, .text])
    }

    @Test func markdownShortcutsConvertTextBlocks() {
        let cases: [(String, PageBlock.Kind)] = [
            ("# ", .heading1), ("## ", .heading2), ("### ", .heading3), ("- ", .bulletedList), ("1. ", .numberedList),
            ("[] ", .todo), ("> ", .toggle), ("\" ", .quote), ("```", .code),
        ]
        for (prefix, kind) in cases {
            var doc = document(PageBlock(.text, text: RichText(prefix + "Wort")))
            doc.applyMarkdownShortcut(to: doc.blocks[0].id)
            #expect(doc.blocks[0].kind == kind, "\(prefix)")
            #expect(doc.blocks[0].text.plainText == "Wort", "\(prefix)")
        }
        var divider = document(PageBlock(.text, text: "---"))
        divider.applyMarkdownShortcut(to: divider.blocks[0].id)
        #expect(divider.blocks.map(\.kind) == [.divider, .text])
    }

    @Test func convertingKeepsTheTextAndMakesTablesFromLines() {
        var doc = document(PageBlock(.text, text: RichText(runs: [TextRun("ich", isBold: true)])))
        let id = doc.blocks[0].id
        doc.convert(id, to: .code)
        #expect(doc.blocks[0].text.runs == [TextRun("ich")])
        doc.convert(id, to: .callout)
        #expect(doc.blocks[0].calloutIcon == PageBlock.defaultCalloutIcon)

        var lines = document(PageBlock(.text, text: "ich\ndu\ner"))
        lines.convert(lines.blocks[0].id, to: .table)
        #expect(lines.blocks[0].table?.rows.map(\.first) == ["ich", "du", "er"])
        lines.convert(lines.blocks[0].id, to: .text)
        #expect(lines.blocks[0].table == nil)
        #expect(lines.blocks[0].text.plainText.contains("du"))
    }

    @Test func indentingFollowsTheBlockAboveAndCarriesChildren() {
        var doc = document(PageBlock(.bulletedList, text: "a"), PageBlock(.bulletedList, text: "b"), PageBlock(.bulletedList, text: "c", indent: 1))
        let b = doc.blocks[1].id
        let result4 = doc.indent(b)
        #expect(result4)
        #expect(doc.blocks.map(\.indent) == [0, 1, 2])
        let result5 = doc.indent(b)
        #expect(!result5)
        let result6 = doc.outdent(b)
        #expect(result6)
        #expect(doc.blocks.map(\.indent) == [0, 0, 1])
        let result7 = doc.indent(doc.blocks[0].id)
        #expect(!result7)
    }

    @Test func movingABlockTakesItsChildren() {
        var doc = document(
            PageBlock(.text, text: "A"),
            PageBlock(.toggle, text: "B"),
            PageBlock(.text, text: "B1", indent: 1),
            PageBlock(.text, text: "C")
        )
        let b = doc.blocks[1].id
        let result8 = doc.moveBlock(b, up: true)
        #expect(result8)
        #expect(doc.blocks.map(\.text.plainText) == ["B", "B1", "A", "C"])
        let result9 = doc.moveBlock(b, up: false)
        #expect(result9)
        let result10 = doc.moveBlock(b, up: false)
        #expect(result10)
        #expect(doc.blocks.map(\.text.plainText) == ["A", "C", "B", "B1"])
        let result11 = doc.moveBlock(b, up: false)
        #expect(!result11)

        doc.moveBlock(b, before: doc.blocks[0].id)
        #expect(doc.blocks.map(\.text.plainText) == ["B", "B1", "A", "C"])
    }

    @Test func collapsedTogglesHideTheirChildren() {
        var toggle = PageBlock(.toggle, text: "Mehr")
        toggle.isCollapsed = true
        let doc = document(toggle, PageBlock(.text, text: "versteckt", indent: 1), PageBlock(.text, text: "sichtbar"))
        #expect(doc.visibleBlocks.map(\.text.plainText) == ["Mehr", "sichtbar"])
        #expect(doc.hasChildren(toggle.id))
    }

    @Test func numberedListsCountPerLevel() {
        let doc = document(
            PageBlock(.numberedList, text: "a"),
            PageBlock(.numberedList, text: "a.1", indent: 1),
            PageBlock(.numberedList, text: "b"),
            PageBlock(.text, text: "Pause"),
            PageBlock(.numberedList, text: "neu")
        )
        #expect(doc.blocks.filter { $0.kind == .numberedList }.map { doc.listNumber(of: $0.id) } == [1, 1, 2, 1])
    }

    @Test func visibleRowsMatchTheSingleBlockQueries() {
        var collapsed = PageBlock(.toggle, text: "zu")
        collapsed.isCollapsed = true
        let doc = document(
            PageBlock(.numberedList, text: "a"),
            PageBlock(.numberedList, text: "a.1", indent: 1),
            PageBlock(.text, text: "a.1 text", indent: 2),
            PageBlock(.numberedList, text: "a.2", indent: 1),
            PageBlock(.numberedList, text: "b"),
            PageBlock(.toggle, text: "offen"),
            PageBlock(.numberedList, text: "innen", indent: 1),
            collapsed,
            PageBlock(.text, text: "versteckt", indent: 1),
            PageBlock(.toggle, text: "leer"),
            PageBlock(.numberedList, text: "neu")
        )
        let rows = doc.visibleRows
        #expect(rows.map(\.block) == doc.visibleBlocks)
        for row in rows {
            #expect(row.listNumber == (row.block.kind == .numberedList ? doc.listNumber(of: row.id) : 0))
            #expect(row.hasChildren == (row.block.kind == .toggle && doc.hasChildren(row.id)))
        }
    }

    @Test func deletingTheLastBlockLeavesAnEmptyLine() {
        var doc = document(PageBlock(.heading2, text: "x"))
        doc.deleteBlock(doc.blocks[0].id)
        #expect(doc.blocks.count == 1)
        #expect(doc.blocks[0].kind == .text)
    }

    @Test func pastingMarkdownMakesBlocksAndTables() throws {
        var doc = document(PageBlock(.text, text: "Start  Ende"))
        let id = doc.blocks[0].id
        let pasted = """
        hier
        # Präsens
        - ich bin
          - du bist
        1. eins
        - [x] gelernt
        | Person | sein |
        | --- | --- |
        | ich | bin |
        weiter
        """
        let result3 = doc.paste(pasted, into: id, atUTF16Offset: 6)
        let focus = try #require(result3)
        #expect(doc.blocks.map(\.kind) == [.text, .heading1, .bulletedList, .bulletedList, .numberedList, .todo, .table, .text])
        #expect(doc.blocks[0].text.plainText == "Start hier")
        #expect(doc.blocks[3].indent == 1)
        #expect(doc.blocks[5].isChecked)
        #expect(doc.blocks[6].table?.rows == [["Person", "sein"], ["ich", "bin"]])
        #expect(doc.blocks[7].text.plainText == "weiter Ende")
        #expect(focus == BlockFocus(blockID: doc.blocks[7].id, offset: 6))
    }

    @Test func markdownExportReadsBackTheSameStructure() {
        let doc = document(
            PageBlock(.heading1, text: "Modalverben"),
            PageBlock(.bulletedList, text: RichText(runs: [TextRun("können", isBold: true), TextRun(" — có thể")])),
            PageBlock(.todo, text: "üben", isChecked: true)
        )
        let markdown = doc.markdown
        #expect(markdown.contains("**können**"))
        let parsed = PageDocument.blocks(fromMarkdownLines: markdown.components(separatedBy: "\n"))
        #expect(parsed.map(\.kind) == [.heading1, .bulletedList, .todo])
    }

    @Test func tablesAddAndRemoveRowsAndColumns() {
        var table = TableContent(rows: [["a", "b"]], hasHeaderRow: false)
        table.insertRow(at: 1)
        table.insertColumn(at: 1)
        #expect(table.rows == [["a", "", "b"], ["", "", ""]])
        table.removeColumn(at: 0)
        table.removeRow(at: 1)
        table.removeRow(at: 0)
        #expect(table.rows == [["", "b"]])
    }
}

struct PageCardExtractorTests {
    @Test func tablesBecomeCardsWithLabelledColumns() {
        let table = TableContent(rows: [["Person", "sein", "haben"], ["ich", "bin", "habe"], ["du", "bist", ""]], hasHeaderRow: true)
        #expect(PageCardExtractor.cards(from: table) == [
            ParsedCard(term: "ich", definition: "sein: bin · haben: habe"),
            ParsedCard(term: "du", definition: "sein: bist"),
        ])
        let twoColumns = TableContent(rows: [["der Hund", "con chó"]], hasHeaderRow: false)
        #expect(PageCardExtractor.cards(from: twoColumns) == [ParsedCard(term: "der Hund", definition: "con chó")])
    }

    @Test func listItemsSplitAtTheFirstSeparator() {
        let blocks = [
            PageBlock(.bulletedList, text: "die Katze — con mèo"),
            PageBlock(.bulletedList, text: "Guten Tag: xin chào"),
            PageBlock(.bulletedList, text: "ohne Trennzeichen"),
            PageBlock(.heading1, text: "Titel: nein"),
        ]
        #expect(PageCardExtractor.cards(from: blocks) == [
            ParsedCard(term: "die Katze", definition: "con mèo"),
            ParsedCard(term: "Guten Tag", definition: "xin chào"),
        ])
    }

    @Test func aListBlockTakesItsWholeList() {
        let doc = PageDocument(blocks: [
            PageBlock(.text, text: "Intro"),
            PageBlock(.bulletedList, text: "a — 1"),
            PageBlock(.bulletedList, text: "b — 2"),
            PageBlock(.text, text: "Ende — x"),
        ])
        let blocks = PageCardExtractor.blocksForCards(around: doc.blocks[2].id, in: doc)
        #expect(blocks.map(\.text.plainText) == ["a — 1", "b — 2"])
    }
}
