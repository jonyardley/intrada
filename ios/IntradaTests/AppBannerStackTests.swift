import Testing

@testable import Intrada

struct AppBannerStackTests {

  @Test func everyConditionShowsInShellOrder() {
    let banners = AppBanner.stack(
      halted: true, degraded: true, error: "Couldn't save that.", notice: "No tempo.",
      undoDelete: "Session deleted", undoPhoto: "Photo removed")
    #expect(
      banners == [
        .halted, .storageUnavailable, .error("Couldn't save that."), .notice("No tempo."),
        .undoDelete("Session deleted"), .undoPhoto("Photo removed"),
      ]
    )
  }

  @Test func storageFailureAloneStillShows() {
    #expect(
      AppBanner.stack(
        halted: false, degraded: true, error: nil, notice: nil, undoDelete: nil,
        undoPhoto: nil)
        == [.storageUnavailable])
  }

  @Test func nothingToShowIsEmpty() {
    #expect(
      AppBanner.stack(
        halted: false, degraded: false, error: nil, notice: nil, undoDelete: nil,
        undoPhoto: nil
      )
      .isEmpty)
  }
}
