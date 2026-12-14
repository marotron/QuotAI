#!/usr/bin/env python3
"""Generate standalone SVGs for shapes A, G, and H at 4 levels each.

Mirrors the geometry in index.html so the static files and the live
prototype agree. Black on transparent, viewBox 0 0 72 78.
Run: python3 generate-primary-svg.py
"""
from pathlib import Path

OUT = Path(__file__).parent / "svg"
INK = "#111111"


def waves_for(level: int) -> int:
    return max(0, min(5, round(level / 20)))


def wave_path(x: float, y_bottom: float, h: float) -> str:
    return (
        f"M{x:.1f} {y_bottom:.1f} "
        f"C{x - 3.4:.1f} {y_bottom - h * .34:.1f} "
        f"{x + 3.4:.1f} {y_bottom - h * .66:.1f} "
        f"{x:.1f} {y_bottom - h:.1f}"
    )


def steam(level: int, cx: float, spacing: float, yb: float, h_max: float) -> str:
    n = waves_for(level)
    if not n:
        return ""
    mid = (n - 1) / 2
    paths = []
    for i in range(n):
        penalty = abs(i - mid) / mid if n > 1 else 0
        h = h_max * (1 - penalty * .22)
        paths.append(f'<path d="{wave_path(cx + (i - mid) * spacing, yb, h)}"/>')
    return (
        f'<g fill="none" stroke="{INK}" stroke-width="2.4" stroke-linecap="round">'
        + "".join(paths) + "</g>"
    )


def liquid(level: int, top: float, bottom: float) -> str:
    if level <= 0:
        return ""
    y = bottom - (level / 100) * (bottom - top)
    return (
        f'<g clip-path="url(#clip)"><rect x="4" y="{y:.1f}" width="64" '
        f'height="{bottom - y + 2:.1f}" fill="{INK}"/></g>'
    )


def body_path(d: str) -> str:
    return f'<path d="{d}" fill="none" stroke="{INK}" stroke-width="2.3" stroke-linejoin="round"/>'


def page(name: str, level: int, inner: str) -> str:
    n = waves_for(level)
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 72 78" width="72" height="78" role="img" aria-label="{name}, {level}% full, {n} steam waves">
{inner}
</svg>
"""


def svg_a(level: int) -> str:
    body = "M19 31 L24 66 Q24.5 70 28.5 70 L43.5 70 Q47.5 70 48 66 L53 31 Z"
    inner = "\n".join([
        f'  <clipPath id="clip"><path d="{body}"/></clipPath>',
        f"  {steam(level, 36, 8.5, 15, 11.0)}",
        f"  {liquid(level, 33, 68)}",
        f"  {body_path(body)}",
        f'  <rect x="24" y="17" width="24" height="6" rx="3" fill="none" stroke="{INK}" stroke-width="2.2"/>',
        f'  <rect x="18" y="23" width="36" height="7" rx="2" fill="none" stroke="{INK}" stroke-width="2.2"/>',
    ])
    return page("Long takeaway coffee cup with domed lid", level, inner)


def svg_g(level: int) -> str:
    body = "M18 28 Q36 33 54 28 L49 67 Q48.5 70.5 45 70.5 L27 70.5 Q23.5 70.5 23 67 Z"
    inner = "\n".join([
        f'  <clipPath id="clip"><path d="{body}"/></clipPath>',
        f"  {steam(level, 36, 8.5, 19, 11.5)}",
        f"  {liquid(level, 31, 68.5)}",
        f"  {body_path(body)}",
        f'  <path d="M18 28 Q36 22.5 54 28" fill="none" stroke="{INK}" stroke-width="2.2" stroke-linecap="round"/>',
    ])
    return page("Long open takeaway coffee cup without lid", level, inner)


def svg_h(level: int) -> str:
    body = "M15 24 L15 60 Q15 68 23 68 L44 68 Q52 68 52 60 L52 24 Q33.5 31.5 15 24 Z"
    surface_opacity = 0.10 + (level / 100) * 0.55
    inner = "\n".join([
        f'  <clipPath id="clip"><path d="{body}"/></clipPath>',
        f"  {steam(level, 33, 8.5, 15, 11.0)}",
        f"  {liquid(level, 30, 66)}",
        f"  {body_path(body)}",
        f'  <path d="M52 34 C63 34 63 54 52 56" fill="none" stroke="{INK}" stroke-width="3.4" stroke-linecap="round"/>',
        f'  <ellipse cx="33.5" cy="24" rx="18.5" ry="6.5" fill="{INK}" fill-opacity="{surface_opacity:.2f}" stroke="{INK}" stroke-width="2.3"/>',
    ])
    return page("Tilted mug seen from above with elliptical opening", level, inner)


def main() -> None:
    OUT.mkdir(exist_ok=True)
    jobs = [
        ("coffee-A-long-takeaway", svg_a),
        ("coffee-G-long-open-takeaway", svg_g),
        ("coffee-H-tilted-mug", svg_h),
    ]
    for prefix, fn in jobs:
        for level in (100, 66, 33, 0):
            name = f"{prefix}-{level}pct.svg"
            (OUT / name).write_text(fn(level), encoding="utf-8")
            print(f"wrote {OUT / name}")


if __name__ == "__main__":
    main()
