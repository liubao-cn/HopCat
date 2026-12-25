import Testing
@testable import HopCatCore

@Suite("一天的作息") struct RoutineTests {
    @Test("中午和傍晚到点才饿；喂过就不饿，到下一顿再饿") func meals() {
        var r = Clock.fresh(); #expect(!r.look(Clock.at(11, 59)).hungry); #expect(r.look(Clock.at(12)).hungry && r.look(Clock.at(13, 20)).hungry)
        r.ate(Clock.at(13, 21)); #expect(!r.look(Clock.at(13, 25)).hungry && !r.look(Clock.at(17, 59)).hungry); #expect(r.look(Clock.at(18, 1)).hungry); #expect(r.look(Clock.at(12, day: 26)).hungry)
    }
    @Test("没人喂，饭点一过就自己翻粮吃了，不会一直饿着催你") func alone() {
        var r = Clock.fresh(); #expect(r.look(Clock.at(12, 30)).hungry); let late = r.look(Clock.at(13, 31)); #expect(!late.hungry && late.ateAlone); #expect(!r.look(Clock.at(13, 32)).ateAlone)
        var off = Clock.fresh(); #expect(!off.look(Clock.at(15)).ateAlone)   // 饭点电脑没开，不补
    }
    @Test("吃完过一阵才想上厕所，先嘘嘘后拉臭臭；解决了就不再找；太久没机会就算了") func toilet() {
        var r = Clock.fresh(); r.ate(Clock.at(12, 5)); #expect(r.look(Clock.at(12, 10)).need == nil); #expect(r.look(Clock.at(12, 20)).need == .pee); r.relieved(.pee); #expect(r.look(Clock.at(12, 25)).need == nil)
        #expect(r.look(Clock.at(12, 45)).need == .poop); #expect(r.look(Clock.at(16)).need == .poop); #expect(r.look(Clock.at(18, 30)).need == nil); r.ate(Clock.at(18, 31)); #expect(r.look(Clock.at(19, 10)).need == .pee)
    }
    @Test("重启软件后还记得吃没吃过") func remembers() {
        var r = Clock.fresh(); r.ate(Clock.at(12, 5)); var q = Clock.reopened(r); #expect(!q.look(Clock.at(12, 30)).hungry && q.look(Clock.at(12, 30)).need == .pee)
    }
}
