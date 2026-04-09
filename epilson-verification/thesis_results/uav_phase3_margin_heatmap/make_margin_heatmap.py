#!/usr/bin/env python3

import csv
import sys
from pathlib import Path


def verified(result: str) -> bool:
    return result.strip().lower() == "unsat"


def main() -> None:
    if len(sys.argv) != 3:
        raise SystemExit("Usage: make_margin_heatmap.py RESULTS_CSV OUTPUT_SVG")

    csv_path = Path(sys.argv[1])
    svg_path = Path(sys.argv[2])
    rows = list(csv.DictReader(csv_path.open()))

    margins = sorted({int(r["m"]) for r in rows})
    epsilons = sorted({int(r["epsilon"]) for r in rows})
    data = {(int(r["m"]), int(r["epsilon"])): verified(r["result"]) for r in rows}

    width, height = 980, 620
    left, right, top, bottom = 120, 50, 90, 120
    plot_w = width - left - right
    plot_h = height - top - bottom
    cell_w = plot_w / len(epsilons)
    cell_h = plot_h / len(margins)

    svg = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">',
        '<rect width="100%" height="100%" fill="#fffdf7"/>',
        '<text x="490" y="34" text-anchor="middle" font-size="24" font-family="Helvetica">UAV Margin vs Observation Error</text>',
        '<text x="490" y="58" text-anchor="middle" font-size="14" font-family="Helvetica" fill="#444">threshold_margin, tight band [480,520], delta_down = 8, delta_up = 2</text>',
    ]

    for row_idx, m in enumerate(margins):
        y = top + row_idx * cell_h
        svg.append(f'<text x="{left - 15}" y="{y + cell_h/2 + 5}" text-anchor="end" font-size="14" font-family="Helvetica">{m}</text>')
        for col_idx, eps in enumerate(epsilons):
            x = left + col_idx * cell_w
            ok = data[(m, eps)]
            fill = "#3a7d44" if ok else "#b23a48"
            label = "U" if ok else "S"
            svg.append(f'<rect x="{x}" y="{y}" width="{cell_w}" height="{cell_h}" fill="{fill}" stroke="#f5f0e6" stroke-width="2"/>')
            svg.append(f'<text x="{x + cell_w/2}" y="{y + cell_h/2 + 5}" text-anchor="middle" font-size="15" font-family="Helvetica" fill="white">{label}</text>')

    for col_idx, eps in enumerate(epsilons):
        x = left + col_idx * cell_w + cell_w / 2
        svg.append(f'<text x="{x}" y="{top + plot_h + 28}" text-anchor="middle" font-size="14" font-family="Helvetica">{eps}</text>')

    svg.append(f'<text x="{left + plot_w/2}" y="{height - 42}" text-anchor="middle" font-size="16" font-family="Helvetica">epsilon</text>')
    svg.append(f'<text x="34" y="{top + plot_h/2}" text-anchor="middle" font-size="16" font-family="Helvetica" transform="rotate(-90 34 {top + plot_h/2})">m</text>')

    legend_y = height - 78
    svg.append(f'<rect x="{left}" y="{legend_y}" width="20" height="20" fill="#3a7d44"/>')
    svg.append(f'<text x="{left + 28}" y="{legend_y + 15}" font-size="13" font-family="Helvetica">unsat (verified)</text>')
    svg.append(f'<rect x="{left + 190}" y="{legend_y}" width="20" height="20" fill="#b23a48"/>')
    svg.append(f'<text x="{left + 218}" y="{legend_y + 15}" font-size="13" font-family="Helvetica">sat (fails)</text>')

    svg.append("</svg>")
    svg_path.write_text("\n".join(svg))


if __name__ == "__main__":
    main()
