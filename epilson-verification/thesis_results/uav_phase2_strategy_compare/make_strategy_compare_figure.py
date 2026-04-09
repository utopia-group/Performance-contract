#!/usr/bin/env python3

import csv
import sys
from pathlib import Path


def verified(result: str) -> int:
    return 1 if result.strip().lower() == "unsat" else 0


def main() -> None:
    if len(sys.argv) != 3:
        raise SystemExit("Usage: make_strategy_compare_figure.py RESULTS_CSV OUTPUT_SVG")

    csv_path = Path(sys.argv[1])
    svg_path = Path(sys.argv[2])
    rows = list(csv.DictReader(csv_path.open()))

    strategies = ["threshold_margin", "threshold_no_hold", "biased_threshold"]
    epsilons = [4, 6, 8]
    labels = {
        "threshold_margin": "threshold_margin (m=8)",
        "threshold_no_hold": "threshold_no_hold",
        "biased_threshold": "biased_threshold (m_up=10, m_down=2)",
    }
    colors = {
        "threshold_margin": "#c84c09",
        "threshold_no_hold": "#b22222",
        "biased_threshold": "#0b6e4f",
    }

    data = {(row["strategy_kind"], int(row["epsilon"])): verified(row["result"]) for row in rows}

    width, height = 980, 540
    left, right, top, bottom = 120, 40, 70, 110
    plot_w = width - left - right
    plot_h = height - top - bottom

    x_positions = {eps: left + i * (plot_w / (len(epsilons) - 1)) for i, eps in enumerate(epsilons)}
    def y_pos(val: int) -> float:
        return top + (1 - val) * plot_h

    svg = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">',
        '<rect width="100%" height="100%" fill="#fffdf7"/>',
        '<text x="490" y="30" text-anchor="middle" font-size="24" font-family="Helvetica">UAV Strategy Comparison</text>',
        '<text x="490" y="52" text-anchor="middle" font-size="14" font-family="Helvetica" fill="#444">Tight safety band with gravity-biased disturbance</text>',
        f'<line x1="{left}" y1="{top}" x2="{left}" y2="{top + plot_h}" stroke="#222" stroke-width="2"/>',
        f'<line x1="{left}" y1="{top + plot_h}" x2="{left + plot_w}" y2="{top + plot_h}" stroke="#222" stroke-width="2"/>',
    ]

    for y_val in [0, 1]:
        y = y_pos(y_val)
        svg.append(f'<line x1="{left}" y1="{y}" x2="{left + plot_w}" y2="{y}" stroke="#ddd" stroke-width="1"/>')
        svg.append(f'<text x="{left - 15}" y="{y + 5}" text-anchor="end" font-size="14" font-family="Helvetica">{y_val}</text>')

    for eps in epsilons:
        x = x_positions[eps]
        svg.append(f'<line x1="{x}" y1="{top}" x2="{x}" y2="{top + plot_h}" stroke="#eee" stroke-width="1"/>')
        svg.append(f'<text x="{x}" y="{top + plot_h + 25}" text-anchor="middle" font-size="14" font-family="Helvetica">{eps}</text>')

    svg.append(f'<text x="{left + plot_w / 2}" y="{height - 35}" text-anchor="middle" font-size="16" font-family="Helvetica">epsilon</text>')
    svg.append(f'<text x="35" y="{top + plot_h / 2}" text-anchor="middle" font-size="16" font-family="Helvetica" transform="rotate(-90 35 {top + plot_h / 2})">verified (1 = unsat, 0 = sat)</text>')

    legend_y = height - 70
    legend_x = left
    for i, strategy in enumerate(strategies):
        x = legend_x + i * 250
        color = colors[strategy]
        svg.append(f'<line x1="{x}" y1="{legend_y}" x2="{x + 28}" y2="{legend_y}" stroke="{color}" stroke-width="4"/>')
        svg.append(f'<text x="{x + 36}" y="{legend_y + 5}" font-size="13" font-family="Helvetica">{labels[strategy]}</text>')

    for strategy in strategies:
        color = colors[strategy]
        points = " ".join(f"{x_positions[eps]},{y_pos(data[(strategy, eps)])}" for eps in epsilons)
        svg.append(f'<polyline fill="none" stroke="{color}" stroke-width="4" points="{points}"/>')
        for eps in epsilons:
            svg.append(f'<circle cx="{x_positions[eps]}" cy="{y_pos(data[(strategy, eps)])}" r="5" fill="{color}"/>')

    svg.append("</svg>")
    svg_path.write_text("\n".join(svg))


if __name__ == "__main__":
    main()
