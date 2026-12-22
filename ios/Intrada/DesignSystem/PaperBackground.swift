import SwiftUI

struct PaperBackground: View {
  @HotReload private var hotReload
  var body: some View {
    IntradaColor.paperTop
      .ignoresSafeArea()
  }
}

#if DEBUG
  #Preview {
    PaperBackground()
  }
#endif
