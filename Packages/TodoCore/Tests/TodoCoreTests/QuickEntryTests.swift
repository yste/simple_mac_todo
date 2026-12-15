import Testing

@testable import TodoCore

@Suite struct QuickEntryTests {
    @Test func 井桁のジャンル名と内容に分ける() {
        #expect(QuickEntry.parse("#小説ネタ 何か考える") == QuickEntry(genre: "小説ネタ", title: "何か考える"))
    }

    @Test func 全角の井桁と全角スペースも使える() {
        #expect(QuickEntry.parse("＃小説ネタ　何か考える") == QuickEntry(genre: "小説ネタ", title: "何か考える"))
    }

    @Test func 区切りの空白は複数でもよく内容の途中の空白は残す() {
        #expect(QuickEntry.parse("#仕事   資料 作成") == QuickEntry(genre: "仕事", title: "資料 作成"))
    }

    @Test func 内容は複数行にできる() {
        #expect(QuickEntry.parse("#仕事 資料作成\n  2行目") == QuickEntry(genre: "仕事", title: "資料作成\n  2行目"))
        #expect(QuickEntry.parse("#仕事\n資料作成") == QuickEntry(genre: "仕事", title: "資料作成"))
    }

    @Test(arguments: ["", "#", "#仕事", "#仕事   ", "# 資料作成", "＃　資料作成", "仕事 資料作成", " #仕事 資料作成"])
    func 形式に合わなければnil(_ text: String) {
        #expect(QuickEntry.parse(text) == nil)
    }
}
