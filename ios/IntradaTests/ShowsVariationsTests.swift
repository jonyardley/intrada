import SharedTypes
import Testing

@testable import Intrada

struct ShowsVariationsTests {
  private let key = Key(letter: .e, accidental: .flat, mode: .major)

  @Test("variations are off for this release")
  func switchIsOff() {
    #expect(VariationVisibility.showsVariations == false)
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
