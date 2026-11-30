import SwiftUI

/// Optional current-elapsed tick on Cards bars — same color/chrome as monthly billing Now.
struct CardsBarNowMark: View {
    var x: CGFloat
    var barHeight: CGFloat
    /// Usage bars dash like Ideal pace (elapsed % as the even-pace reference on used %).
    var dashed: Bool = false

    var body: some View {
        let extend = CardsBarMarkerMetrics.extend
        let height = barHeight + extend * 2
        CardsBarMarkChrome(fill: Color.primary, height: height, dashed: dashed)
            .offset(x: x - CardsBarMarkerMetrics.haloWidth / 2, y: -extend)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
