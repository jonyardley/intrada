import SwiftUI

/// A page's ground: the paper fade, pinned to the screen. A sheet is flat `paperTop`.
struct PaperBackground: View {
  @HotReload private var hotReload
  var body: some View {
    LinearGradient.paper
      .ignoresSafeArea()
  }
}

/// The ground of a bar fixed to the bottom of a page: the same fade lined up
/// with the screen, so the bar hides what scrolls behind it and shows no seam.
struct PinnedPaper: View {
  @HotReload private var hotReload
  var body: some View {
    GeometryReader { bar in
      let frame = bar.frame(in: .global)
      LinearGradient.paper
        .frame(height: frame.maxY)
        .offset(y: -frame.minY)
    }
    .clipped()
    .ignoresSafeArea(edges: .bottom)
  }
}

#if DEBUG
  #Preview {
    PaperBackground()
  }
#endif
