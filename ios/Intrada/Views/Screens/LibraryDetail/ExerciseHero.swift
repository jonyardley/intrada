import SharedTypes
import SwiftUI

struct ExerciseHero: View {
  @HotReload private var hotReload
  let item: LibraryItemView

  var body: some View {
    VStack(spacing: IntradaSpacing.small) {
      ScoreRing(
        score: item.practice?.latestScore.map(Int.init), size: 132, showsScale: true,
        drawsIn: true)
      // Names the hero as the score across every piece, so it can't be read as
      // one piece's: the distinction the "Used in" rows below make (#1087 B2).
      if !item.usedIn.isEmpty {
        SectionTitle("Overall")
      }
    }
    .frame(maxWidth: .infinity)
    .padding(.vertical, IntradaSpacing.controlGap)
  }
}
