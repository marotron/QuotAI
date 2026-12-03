# Compact menu corners and spacing

The 3 December 2026 references show continuous window and action-highlight corners on the Grok Bot and input-source menus. The screenshots correspond to approximately 12 pt and 8 pt respectively at the same text scale as QuotAI. The example highlights sit 5 pt inside the menu edge. The QuotAI screenshot measures 14 pt from the window edge to the cards and chart. The candidate uses 7 pt.

The [previous](index.html?chrome=previous) and [reference](index.html?chrome=compact) views use the same dropdown baseline and differ in geometry. The HTML approximates the continuous curves. The copy came from the working dropdown baseline at SHA-256 `b436eb11e045d4166763b0148cd55394285d0f373988e793db9ab5a0e87a8cb5`.

The rc.47 screenshot confirmed the padding and showed the system window frame still using its legacy contour. Build 247 (0.26.1-rc.48) applies the 12 pt shape to the outer AppKit frame and uses 5 pt corners on the compact header. The app built, all 420 tests passed, and the AppKit frame mask was checked at two content heights. Visual comparison of the running status-item menu is pending.

Build 248 (0.26.1-rc.49) aligns the header and warnings with the Cards text at 17 pt. Compare [the earlier row edges](index.html?alignment=previous) with [the aligned rows](index.html?alignment=cards). The frame now uses the visible panel dimensions, and continuous layer corners follow the frame during resizing. A seeded AppKit check rendered Live Pace, History, Compare and the return to Live Pace. The menu-bar shadow awaits visual comparison in the running app.

Build 249 (0.26.1-rc.50) puts the [header highlights at the card borders](index.html?alignment=card-edges) and rounds the larger refresh button to 6 pt. All four outer-corner profiles matched pixel for pixel in the supplied rc.49 Live Pace and History screenshots, so both modes keep the same curve. The seeded AppKit render measured the new header highlight edges at the 7 pt card inset and verified the mode transitions again.

Approved 2026-12-03: 12 pt window, 8 pt cards and actions, 6 pt compact/header controls. Live chart toolbar 8 pt side and bottom insets, 22 pt plot gap, 20 pt chips. Candidate rc.51 builds and passes 420 tests. Seeded AppKit rendering checked Live Pace, History, Compare and return. Live menu visual comparison remains pending.
