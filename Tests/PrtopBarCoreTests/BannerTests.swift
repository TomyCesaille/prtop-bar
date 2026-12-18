import Foundation
import Testing
@testable import PrtopBarCore

@Suite struct Banners {
    @Test func aBannerNamesTheMrItsStateAndItsSubject() {
        let mergeableNow = row("web!1", mark: .act, glyph: "✅", status: "mergeable, approved",
                               title: "Draft: feat(login): sign in with SSO")
        let banner = BannerContent.banners(for: [mergeableNow]).first
        #expect(banner?.title == "web!1 · ✅ mergeable")
        #expect(banner?.body == "sign in with SSO")
        #expect(banner?.url == mergeableNow.url)
    }

    @Test func upToThreeMrsGetABannerEach() {
        let rows = (1...3).map { row("web!\($0)", mark: .act, glyph: "💥", status: "conflicts") }
        #expect(BannerContent.banners(for: rows).count == 3)
    }

    @Test func moreThanThreeMrsShareOneBannerListingThem() {
        let rows = (1...4).map { row("web!\($0)", mark: .act, glyph: "💥", status: "conflicts") }
        let banners = BannerContent.banners(for: rows)
        #expect(banners.count == 1)
        #expect(banners[0].title == "4 merge requests turned to you")
        #expect(banners[0].body.split(separator: "\n").first == "web!1 · 💥 conflicts")
        #expect(banners[0].url == nil)
    }
}
