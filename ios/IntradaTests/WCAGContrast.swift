import SwiftUI
import UIKit

/// Contrast by WCAG 2.x relative luminance.
func contrast(_ a: [Double], _ b: [Double]) -> Double {
  let (hi, lo) = (max(luminance(a), luminance(b)), min(luminance(a), luminance(b)))
  return (hi + 0.05) / (lo + 0.05)
}

func rgb(_ color: Color) -> [Double] {
  var r: CGFloat = 0
  var g: CGFloat = 0
  var b: CGFloat = 0
  var a: CGFloat = 0
  UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
  return [r, g, b].map(Double.init)
}

private func luminance(_ c: [Double]) -> Double {
  let linear = c.map { $0 <= 0.03928 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
  return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
}
