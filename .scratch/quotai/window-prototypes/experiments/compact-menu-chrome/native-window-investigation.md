# Native menu window investigation

Updated 3 December 2026. Goal: match the smaller Grok Bot menu outline with the approved 12 pt continuous shape, preserving menu behavior and the independently approved 8 pt plot/card inset.

## Attempts and observed results

- rc.47 applied a 12 pt SwiftUI clip and made the underlying borderless window transparent. User screenshots showed the larger outer system contour. The interior shape alone did not control the visible system silhouette.
- rc.48 applied a CAShapeLayer mask to the window frame with a 5 pt clearance. The user observed the shadow at the old outer bounds and History appeared empty. An isolated NSWindow sizing check had passed but did not reproduce the real MenuBarExtra transition.
- rc.49 removed the clearance and changed the frame layer's continuous corner radius. An isolated NSWindow render passed and History appeared again, but rc.49/rc.51 screenshots show the system silhouette still has the larger radius. Live and History screenshot contours were identical.
- rc.51 aligned chart toolbar controls 8 pt inside the card but left the actual plot at 21 pt. User clarified that the plot itself needs 8 pt. rc.52 changes the plot width and card padding. Live verification is pending.
- Swift prototype floating preview uses an independently owned borderless NSPanel with a rounded SwiftUI surface. The user accepted its visual outline. It is a separate host and its behavior has not been verified as a production replacement.

Do not repeat these configurations as a fix. Any future experiment must identify the changed window host or system configuration and test the actual menu-bar window, its shadow, resize into History and back, outside-click and Escape dismissal, status-item toggling, keyboard access, settings and detached chart.

## Research

- Apple's MenuBarExtra documentation describes .window as a system popover-like window. Its documented API does not expose a corner-radius parameter: https://developer.apple.com/documentation/swiftui/menubarextra
- Apple documents invalidateShadow as recomputing the window shadow from the current window shape: https://developer.apple.com/documentation/appkit/nswindow/invalidateshadow()
- MenuBarExtraAccess documents status-item access, but its own discussion says it cannot style beyond MenuBarExtra's supported styling: https://github.com/orchetect/MenuBarExtraAccess/discussions/1
- MenuBarKit documents an independently owned, borderless non-activating NSPanel, including menu positioning, outside-click dismissal, and content sizing: https://github.com/gabriarceus/MenuBarKit
- DeepSeekStatus documents the same NSStatusItem/NSPanel pattern, with screen positioning and local/global event monitors: https://github.com/owenzhao/DeepSeekStatus/blob/main/Docs/DEVELOPMENT.md

Inference: hosting the existing SwiftUI content in an owned panel is a plausible next experiment because the accepted Swift prototype uses an owned panel. It is a host and event-handling change that must preserve the existing status item's rendering, opening, dismissal, focus, Settings, History and detached-window actions. A panel fitting-size test alone cannot establish that.

Context7: no Context7 connector/tool was available in this session. Web discovery did not return relevant Context7 documentation. Apple documentation and primary open-source project documentation were consulted directly.

## Owned status-item panel preview

- The Swift **QuotAI Menu Preview** replaced the system window host with an `NSStatusItem` and a borderless, transparent `NSPanel`. The SwiftUI content draws the single 12 pt continuous outline. AppKit derives the shadow from that surface. The preview reuses the live menu, chart, and History views with seeded data and uses a separate bundle identifier.
- The preview opened on the user's Mac. The user's 14:08 screenshot shows the Live menu at full size and they approved the window and corners. This validates the owned host as the visual reference for production.
- Before production promotion, verify menu-bar toggling, outside click and keyboard dismissal, screen anchoring, History and Compare, the detached chart round-trip, Settings, and preservation of the live status-item presentation and provider refresh lifecycle. The preview's small settings window and sample quota store are preview-only.
