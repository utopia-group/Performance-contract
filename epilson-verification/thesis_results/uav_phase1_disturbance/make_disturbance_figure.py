#!/usr/bin/env python3

import csv
import sys
from pathlib import Path


def verified(result: str) -> int:
    return 1 if result.strip().lower() == "unsat" else 0


def main() -> None:
    if len(sys.argv) != 3:
        raise SystemExit("Usage: make_disturbance_figure.py RESULTS_CSV OUTPUT_SVG")

    csv_path = Path(sys.argv[1])
    svg_path = Path(sys.argv[2])

    rows = list(csv.DictReader(csv_path.open()))
    rows.sort(key=lambda row: int(row["delta"]))

    width, height = 860, 500
    left, right, top, bottom = 90, 40, 60, 90
    plot_w = width - left - right
    plot_h = height - top - bottom

    deltas = [int(row["delta"]) for row in rows]
    vals = [verified(row["result"]) for row in rows]
    x_min, x_max = min(deltas), max(deltas)

    def x_pos(delta: int) -> float:
        if x_max == x_min:
            return left + plot_w / 2
        return left + (delta - x_min) * plot_w / (x_max - x_min)

    def y_pos(val: int) -> float:
        return top + (1 - val) * plot_h

    points = " ".join(f"{x_pos(d)},{y_pos(v)}" for d, v in zip(deltas, vals))
    threshold = next((d for d, v in zip(deltas, vals) if v == 0), None)

    svg = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">',
        '<rect width="100%" height="100%" fill="#fffdf7"/>',
        '<text x="430" y="30" text-anchor="middle" font-size="24" font-family="Helvetica">UAV Disturbance Sweep</text>',
        '<text x="430" y="50" text-anchor="middle" font-size="14" font-family="Helvetica" fill="#444">Threshold-margin strategy with epsilon = 4 and m = 8</text>',
        f'<line x1="{left}" y1="{top}" x2="{left}" y2="{top + plot_h}" stroke="#222" stroke-width="2"/>',
        f'<line x1="{left}" y1="{top + plot_h}" x2="{left + plot_w}" y2="{top + plot_h}" stroke="#222" stroke-width="2"/>',
    ]

    for y_val in [0, 1]:
        y = y_pos(y_val)
        svg.append(f'<line x1="{left}" y1="{y}" x2="{left + plot_w}" y2="{y}" stroke="#ddd" stroke-width="1"/>')
        svg.append(f'<text x="{left - 15}" y="{y + 5}" text-anchor="end" font-size="14" font-family="Helvetica">{y_val}</text>')

    for delta in deltas:
        x = x_pos(delta)
        svg.append(f'<line x1="{x}" y1="{top}" x2="{x}" y2="{top + plot_h}" stroke="#eee" stroke-width="1"/>')
        svg.append(f'<text x="{x}" y="{top + plot_h + 25}" text-anchor="middle" font-size="14" font-family="Helvetica">{delta}</text>')

    svg.append(f'<text x="{left + plot_w / 2}" y="{height - 25}" text-anchor="middle" font-size="16" font-family="Helvetica">delta (disturbance bound)</text>')
    svg.append(f'<text x="25" y="{top + plot_h / 2}" text-anchor="middle" font-size="16" font-family="Helvetica" transform="rotate(-90 25 {top + plot_h / 2})">verified (1 = unsat, 0 = sat)</text>')

    if threshold is not None:
        x = x_pos(threshold)
        svg.append(f'<line x1="{x}" y1="{top}" x2="{x}" y2="{top + plot_h}" stroke="#b22222" stroke-width="2" stroke-dasharray="6,6"/>')
        svg.append(f'<text x="{min(x + 8, width - 10)}" y="{top + 18}" font-size="13" font-family="Helvetica" fill="#b22222">first failing delta = {threshold}</text>')

    svg.append(f'<polyline fill="none" stroke="#0b6e4f" stroke-width="4" points="{points}"/>')
    for delta, val in zip(deltas, vals):
        svg.append(f'<circle cx="{x_pos(delta)}" cy="{y_pos(val)}" r="5" fill="#0b6e4f"/>')

    svg.append("</svg>")
    svg_path.write_text("\n".join(svg))


if __name__ == "__main__":
    main()
