import SharedTypes
import Testing

@testable import Intrada

struct ShowsVariationsTests {
  private let key = Key(letter: .e, accidental: .flat, mode: .major)

  @Test("hidden, plays differing only by variation are counted, not shown as twins")
  func hiddenRepeatsAreNumbered() {
    let titles = VariationVisibility.hiddenTitles(["C major", "C major", "D major", nil, nil])

    #expect(
      titles == [
        "C major, 1 of 2", "C major, 2 of 2", "D major", "Played, 1 of 2", "Played, 2 of 2",
      ])
    #expect(VariationVisibility.hiddenTitles(["C major"]) == ["C major"])
    #expect(VariationVisibility.hiddenTitles([]) == [])
  }

  @Test("hidden, a play is named by its key, or Played when it has none")
  func hiddenPlaysNameTheKey() {
    let keyed = PlayView.fixture(
      key: key, variationIds: ["v1"], label: "E♭ major · Hands separately")
    let plain = PlayView.fixture(variationIds: ["v1"], label: "Hands separately")

    #expect(keyed.displayLabel(showingVariations: false) == KeyHelper.display(key))
    #expect(plain.displayLabel(showingVariations: false) == "Played")
    #expect(!plain.namesWay(showingVariations: false))
    #expect(keyed.namesWay(showingVariations: false))
  }

  @Test("shown, a play keeps the variation label the core gave it")
  func shownPlaysKeepTheirLabel() {
    let named = PlayView.fixture(key: key, label: "E♭ major · Hands separately")
    let bare = PlayView.fixture()

    #expect(named.displayLabel(showingVariations: true) == "E♭ major · Hands separately")
    #expect(bare.displayLabel(showingVariations: true) == "No variation")
    #expect(!bare.namesWay(showingVariations: true))
  }
}
