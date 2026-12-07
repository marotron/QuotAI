#!/usr/bin/env python3
"""Fetch CursorBench table → full top-N JSON (no cost ceiling) for Rankings."""

from __future__ import annotations

import argparse
import json
import re
import sys
import urllib.request
from datetime import date
from html.parser import HTMLParser
from pathlib import Path

URL = "https://cursor.com/cursorbench"
ROOT = Path(__file__).resolve().parents[1]
DEFAULT_OUT = (
    ROOT
    / ".scratch/quotai/window-prototypes/experiments/other-models-rankings/cursorbench-top80.json"
)
APP_RESOURCE_OUT = ROOT / "QuotAI/Resources/cursorbench-top80.json"
# Bundled full list: best N by score; Rankings settings filter cost + count at runtime.
DEFAULT_TOP = 80
USER_AGENT = (
    "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
    "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
)


class BenchTableParser(HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self._depth = 0
        self._in_table = False
        self._in_tr = False
        self._in_cell = False
        self._cell: list[str] = []
        self._row: list[str] = []
        self.headers: list[str] = []
        self.rows: list[list[str]] = []

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        if tag == "table":
            self._depth += 1
            if self._depth == 1:
                self._in_table = True
        elif self._in_table and tag == "tr":
            self._in_tr = True
            self._row = []
        elif self._in_table and self._in_tr and tag in ("td", "th"):
            self._in_cell = True
            self._cell = []

    def handle_endtag(self, tag: str) -> None:
        if tag == "table" and self._in_table:
            self._depth -= 1
            if self._depth == 0:
                self._in_table = False
        elif self._in_table and tag == "tr" and self._in_tr:
            self._in_tr = False
            if not self._row:
                return
            if not self.headers and any(
                c.lower() in ("model", "score") or "cost" in c.lower() for c in self._row
            ):
                self.headers = self._row
            else:
                self.rows.append(self._row)
        elif self._in_table and tag in ("td", "th") and self._in_cell:
            text = re.sub(r"\s+", " ", "".join(self._cell)).strip()
            self._row.append(text)
            self._in_cell = False

    def handle_data(self, data: str) -> None:
        if self._in_cell:
            self._cell.append(data)


def _parse_money(value: str) -> float:
    return float(value.replace("$", "").replace(",", "").strip())


def _parse_pct(value: str) -> float:
    return float(value.replace("%", "").strip())


def _parse_int(value: str) -> int:
    return int(float(value.replace(",", "").strip()))


def parse_models(html: str) -> list[dict]:
    parser = BenchTableParser()
    parser.feed(html)
    models: list[dict] = []
    for row in parser.rows:
        if len(row) >= 6:
            rank_s, model, score_s, cost_s, tokens_s, steps_s = row[:6]
        elif len(row) == 5:
            model, score_s, cost_s, tokens_s, steps_s = row
            rank_s = ""
        else:
            continue
        rank = None
        digits = re.sub(r"\D", "", rank_s)
        if digits:
            rank = int(digits)
        models.append(
            {
                "rank": rank,
                "model": model,
                "score": _parse_pct(score_s),
                "costPerTask": _parse_money(cost_s),
                "tokensPerTask": _parse_int(tokens_s),
                "stepsPerTask": _parse_int(steps_s),
            }
        )
    models.sort(key=lambda m: (-m["score"], m["costPerTask"], m["model"]))
    for index, model in enumerate(models, start=1):
        if model["rank"] is None:
            model["rank"] = index
    return models


def fetch_html(url: str) -> str:
    request = urllib.request.Request(
        url,
        headers={
            "User-Agent": USER_AGENT,
            "Accept": "text/html,application/xhtml+xml",
            "Accept-Language": "en-US,en;q=0.9",
        },
    )
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.read().decode("utf-8", errors="replace")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("-o", "--output", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--top", type=int, default=DEFAULT_TOP)
    parser.add_argument(
        "--max-cost",
        type=float,
        default=None,
        help="Optional cost/task ceiling before taking top N (default: no ceiling)",
    )
    parser.add_argument("--from-file", type=Path, help="Parse a saved HTML file instead of fetching")
    args = parser.parse_args()

    html = args.from_file.read_text(encoding="utf-8", errors="replace") if args.from_file else fetch_html(URL)
    models = parse_models(html)
    if not models:
        print("error: no CursorBench rows parsed", file=sys.stderr)
        return 1

    pool = models
    if args.max_cost is not None:
        pool = [m for m in models if m["costPerTask"] <= args.max_cost]
        if not pool:
            print(f"error: no models with cost/task ≤ ${args.max_cost:g}", file=sys.stderr)
            return 1

    top = pool[: max(1, args.top)]
    payload = {
        "source": URL,
        "benchmark": "CursorBench 4.1",
        "asOf": date.today().isoformat(),
        "models": top,
    }
    if args.max_cost is not None:
        payload["maxCostPerTask"] = args.max_cost

    args.output.parent.mkdir(parents=True, exist_ok=True)
    text = json.dumps(payload, indent=2) + "\n"
    args.output.write_text(text, encoding="utf-8")
    # Companion .js so the HTML prototype can load offline via file://.
    js_out = args.output.with_suffix(".js")
    js_out.write_text(
        "window.__CURSORBENCH__ = " + json.dumps(payload) + ";\n",
        encoding="utf-8",
    )
    print(f"wrote {len(top)} models → {args.output}")
    print(f"wrote companion → {js_out}")

    # Also refresh the shipped app bundle fixture when writing the default experiment path.
    if args.output.resolve() == DEFAULT_OUT.resolve():
        APP_RESOURCE_OUT.parent.mkdir(parents=True, exist_ok=True)
        APP_RESOURCE_OUT.write_text(text, encoding="utf-8")
        print(f"wrote app resource → {APP_RESOURCE_OUT}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
