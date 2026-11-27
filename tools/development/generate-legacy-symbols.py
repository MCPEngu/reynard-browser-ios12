#!/usr/bin/env python3
"""Generate browser/Reynard/Resources/LegacySymbols.json from SF Symbol SVGs.

Extracts the Regular-M template path geometry from every .symbolset/*.svg
under browser/Reynard/Resources/Assets.xcassets/symbols and normalizes it
into a unit [0..1] coordinate space for iOS 12 runtime rendering.
"""

from __future__ import annotations

import json
import math
import os
import re
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parents[2]
SYMBOLS_DIR = ROOT_DIR / "browser/Reynard/Resources/Assets.xcassets/symbols"
OUTPUT_PATH = ROOT_DIR / "browser/Reynard/Resources/LegacySymbols.json"

TOKEN_RE = re.compile(r"[A-Za-z]|[-+]?(?:\d*\.\d+|\d+\.?)(?:[eE][-+]?\d+)?")
TRANSFORM_TRANSLATE_RE = re.compile(r"translate\(\s*([^,\s)]+)(?:[,\s]+([^)]+))?\s*\)")
TRANSFORM_MATRIX_RE = re.compile(
    r"matrix\(\s*([^,\s)]+)[,\s]+([^,\s)]+)[,\s]+([^,\s)]+)[,\s]+([^,\s)]+)[,\s]+([^,\s)]+)[,\s]+([^)]+)\s*\)"
)


def parse_transform(transform_str: str | None) -> tuple[float, float, float, float, float, float]:
    if not transform_str:
        return (1.0, 0.0, 0.0, 1.0, 0.0, 0.0)
    m = TRANSFORM_MATRIX_RE.search(transform_str)
    if m:
        return tuple(float(m.group(i)) for i in range(1, 7))  # type: ignore[return-value]
    m = TRANSFORM_TRANSLATE_RE.search(transform_str)
    if m:
        tx = float(m.group(1))
        ty = float(m.group(2)) if m.group(2) is not None else 0.0
        return (1.0, 0.0, 0.0, 1.0, tx, ty)
    return (1.0, 0.0, 0.0, 1.0, 0.0, 0.0)


def apply_matrix(mat: tuple[float, float, float, float, float, float], x: float, y: float) -> tuple[float, float]:
    a, b, c, d, e, f = mat
    return (a * x + c * y + e, b * x + d * y + f)


def arc_to_cubic(
    x1: float,
    y1: float,
    rx: float,
    ry: float,
    phi_deg: float,
    large_arc: int,
    sweep: int,
    x2: float,
    y2: float,
) -> list[tuple[float, float, float, float, float, float]]:
    if x1 == x2 and y1 == y2:
        return []
    rx = abs(rx)
    ry = abs(ry)
    if rx == 0 or ry == 0:
        return [(x1, y1, x2, y2, x2, y2)]

    phi = math.radians(phi_deg % 360.0)
    cos_phi = math.cos(phi)
    sin_phi = math.sin(phi)

    dx2 = (x1 - x2) / 2.0
    dy2 = (y1 - y2) / 2.0
    x1p = cos_phi * dx2 + sin_phi * dy2
    y1p = -sin_phi * dx2 + cos_phi * dy2

    lam = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
    if lam > 1.0:
        scale = math.sqrt(lam)
        rx *= scale
        ry *= scale

    rx2 = rx * rx
    ry2 = ry * ry
    x1p2 = x1p * x1p
    y1p2 = y1p * y1p

    num = max(0.0, rx2 * ry2 - rx2 * y1p2 - ry2 * x1p2)
    den = rx2 * y1p2 + ry2 * x1p2
    factor = math.sqrt(num / den) if den != 0 else 0.0
    if large_arc == sweep:
        factor = -factor

    cxp = factor * (rx * y1p) / ry
    cyp = factor * -(ry * x1p) / rx

    cx = cos_phi * cxp - sin_phi * cyp + (x1 + x2) / 2.0
    cy = sin_phi * cxp + cos_phi * cyp + (y1 + y2) / 2.0

    def vec_angle(ux: float, uy: float, vx: float, vy: float) -> float:
        dot = ux * vx + uy * vy
        mag = math.hypot(ux, uy) * math.hypot(vx, vy)
        if mag == 0:
            return 0.0
        cos_val = max(-1.0, min(1.0, dot / mag))
        ang = math.acos(cos_val)
        if ux * vy - uy * vx < 0:
            ang = -ang
        return ang

    theta1 = vec_angle(1.0, 0.0, (x1p - cxp) / rx, (y1p - cyp) / ry)
    dtheta = vec_angle((x1p - cxp) / rx, (y1p - cyp) / ry, (-x1p - cxp) / rx, (-y1p - cyp) / ry)
    if sweep == 0 and dtheta > 0:
        dtheta -= 2.0 * math.pi
    elif sweep == 1 and dtheta < 0:
        dtheta += 2.0 * math.pi

    segments = max(1, int(math.ceil(abs(dtheta) / (math.pi / 2.0))))
    delta = dtheta / segments
    alpha = (4.0 / 3.0) * math.tan(delta / 4.0)

    cubics: list[tuple[float, float, float, float, float, float]] = []
    t = theta1
    for _ in range(segments):
        t2 = t + delta
        cos1, sin1 = math.cos(t), math.sin(t)
        cos2, sin2 = math.cos(t2), math.sin(t2)

        ep1x = cos1 - alpha * sin1
        ep1y = sin1 + alpha * cos1
        ep2x = cos2 + alpha * sin2
        ep2y = sin2 - alpha * cos2

        c1x = cos_phi * (rx * ep1x) - sin_phi * (ry * ep1y) + cx
        c1y = sin_phi * (rx * ep1x) + cos_phi * (ry * ep1y) + cy
        c2x = cos_phi * (rx * ep2x) - sin_phi * (ry * ep2y) + cx
        c2y = sin_phi * (rx * ep2x) + cos_phi * (ry * ep2y) + cy
        ex = cos_phi * (rx * cos2) - sin_phi * (ry * sin2) + cx
        ey = sin_phi * (rx * cos2) + cos_phi * (ry * sin2) + cy

        cubics.append((c1x, c1y, c2x, c2y, ex, ey))
        t = t2
    return cubics


def parse_svg_path(d: str, mat: tuple[float, float, float, float, float, float]) -> list[tuple[str, list[float]]]:
    tokens = TOKEN_RE.findall(d)
    idx = 0
    cmds: list[tuple[str, list[float]]] = []
    cx = cy = 0.0
    sx = sy = 0.0
    last_ctrl: tuple[float, float] | None = None
    last_cmd = ""

    def next_float() -> float:
        nonlocal idx
        val = float(tokens[idx])
        idx += 1
        return val

    def is_num() -> bool:
        return idx < len(tokens) and not tokens[idx].isalpha()

    cmd = ""
    while idx < len(tokens):
        if tokens[idx].isalpha():
            cmd = tokens[idx]
            idx += 1
        elif not cmd:
            break

        if cmd in ("M", "m"):
            first = True
            while is_num():
                nx = next_float()
                ny = next_float()
                if cmd == "m":
                    nx += cx
                    ny += cy
                cx, cy = nx, ny
                if first:
                    sx, sy = cx, cy
                    px, py = apply_matrix(mat, cx, cy)
                    cmds.append(("M", [px, py]))
                    first = False
                    cmd = "l" if cmd == "m" else "L"
                else:
                    px, py = apply_matrix(mat, cx, cy)
                    cmds.append(("L", [px, py]))
            last_ctrl = None
            last_cmd = "M"
        elif cmd in ("L", "l"):
            while is_num():
                nx = next_float()
                ny = next_float()
                if cmd == "l":
                    nx += cx
                    ny += cy
                cx, cy = nx, ny
                px, py = apply_matrix(mat, cx, cy)
                cmds.append(("L", [px, py]))
            last_ctrl = None
            last_cmd = "L"
        elif cmd in ("H", "h"):
            while is_num():
                nx = next_float()
                if cmd == "h":
                    nx += cx
                cx = nx
                px, py = apply_matrix(mat, cx, cy)
                cmds.append(("L", [px, py]))
            last_ctrl = None
            last_cmd = "L"
        elif cmd in ("V", "v"):
            while is_num():
                ny = next_float()
                if cmd == "v":
                    ny += cy
                cy = ny
                px, py = apply_matrix(mat, cx, cy)
                cmds.append(("L", [px, py]))
            last_ctrl = None
            last_cmd = "L"
        elif cmd in ("C", "c"):
            while is_num():
                x1, y1 = next_float(), next_float()
                x2, y2 = next_float(), next_float()
                x, y = next_float(), next_float()
                if cmd == "c":
                    x1 += cx; y1 += cy
                    x2 += cx; y2 += cy
                    x += cx; y += cy
                last_ctrl = (x2, y2)
                cx, cy = x, y
                p1 = apply_matrix(mat, x1, y1)
                p2 = apply_matrix(mat, x2, y2)
                p = apply_matrix(mat, x, y)
                cmds.append(("C", [p1[0], p1[1], p2[0], p2[1], p[0], p[1]]))
            last_cmd = "C"
        elif cmd in ("S", "s"):
            while is_num():
                if last_cmd in ("C", "S") and last_ctrl is not None:
                    x1 = 2 * cx - last_ctrl[0]
                    y1 = 2 * cy - last_ctrl[1]
                else:
                    x1, y1 = cx, cy
                x2, y2 = next_float(), next_float()
                x, y = next_float(), next_float()
                if cmd == "s":
                    x2 += cx; y2 += cy
                    x += cx; y += cy
                last_ctrl = (x2, y2)
                cx, cy = x, y
                p1 = apply_matrix(mat, x1, y1)
                p2 = apply_matrix(mat, x2, y2)
                p = apply_matrix(mat, x, y)
                cmds.append(("C", [p1[0], p1[1], p2[0], p2[1], p[0], p[1]]))
            last_cmd = "S"
        elif cmd in ("Q", "q"):
            while is_num():
                x1, y1 = next_float(), next_float()
                x, y = next_float(), next_float()
                if cmd == "q":
                    x1 += cx; y1 += cy
                    x += cx; y += cy
                last_ctrl = (x1, y1)
                cx, cy = x, y
                p1 = apply_matrix(mat, x1, y1)
                p = apply_matrix(mat, x, y)
                cmds.append(("Q", [p1[0], p1[1], p[0], p[1]]))
            last_cmd = "Q"
        elif cmd in ("T", "t"):
            while is_num():
                if last_cmd in ("Q", "T") and last_ctrl is not None:
                    x1 = 2 * cx - last_ctrl[0]
                    y1 = 2 * cy - last_ctrl[1]
                else:
                    x1, y1 = cx, cy
                x, y = next_float(), next_float()
                if cmd == "t":
                    x += cx; y += cy
                last_ctrl = (x1, y1)
                cx, cy = x, y
                p1 = apply_matrix(mat, x1, y1)
                p = apply_matrix(mat, x, y)
                cmds.append(("Q", [p1[0], p1[1], p[0], p[1]]))
            last_cmd = "T"
        elif cmd in ("A", "a"):
            while is_num():
                rx = next_float()
                ry = next_float()
                rot = next_float()
                large = int(next_float())
                sweep = int(next_float())
                x = next_float()
                y = next_float()
                if cmd == "a":
                    x += cx
                    y += cy
                for c1x, c1y, c2x, c2y, ex, ey in arc_to_cubic(cx, cy, rx, ry, rot, large, sweep, x, y):
                    p1 = apply_matrix(mat, c1x, c1y)
                    p2 = apply_matrix(mat, c2x, c2y)
                    p = apply_matrix(mat, ex, ey)
                    cmds.append(("C", [p1[0], p1[1], p2[0], p2[1], p[0], p[1]]))
                cx, cy = x, y
            last_ctrl = None
            last_cmd = "A"
        elif cmd in ("Z", "z"):
            cmds.append(("Z", []))
            cx, cy = sx, sy
            last_ctrl = None
            last_cmd = "Z"
        else:
            break
    return cmds


def find_regular_m_paths(svg_path: Path) -> list[tuple[str, tuple[float, float, float, float, float, float]]]:
    tree = ET.parse(svg_path)
    root = tree.getroot()

    def iter_paths(elem: ET.Element, parent_mat: tuple[float, float, float, float, float, float]):
        mat = parent_mat
        t = elem.attrib.get("transform")
        if t:
            m = parse_transform(t)
            a1, b1, c1, d1, e1, f1 = parent_mat
            a2, b2, c2, d2, e2, f2 = m
            mat = (
                a1 * a2 + c1 * b2,
                b1 * a2 + d1 * b2,
                a1 * c2 + c1 * d2,
                b1 * c2 + d1 * d2,
                a1 * e2 + c1 * f2 + e1,
                b1 * e2 + d1 * f2 + f1,
            )
        tag = elem.tag.split("}")[-1]
        if tag == "path" and elem.attrib.get("d"):
            yield (elem.attrib["d"], mat)
        for child in elem:
            yield from iter_paths(child, mat)

    def find_group(elem: ET.Element, target_id: str) -> ET.Element | None:
        if elem.attrib.get("id") == target_id:
            return elem
        for child in elem:
            found = find_group(child, target_id)
            if found is not None:
                return found
        return None

    group = find_group(root, "Regular-M")
    if group is None:
        group = find_group(root, "Regular-S")
    if group is None:
        group = find_group(root, "Symbols")
    if group is None:
        return []
    return list(iter_paths(group, (1.0, 0.0, 0.0, 1.0, 0.0, 0.0)))


def normalize_commands(raw_cmds: list[tuple[str, list[float]]]) -> list[str]:
    xs: list[float] = []
    ys: list[float] = []
    for _, coords in raw_cmds:
        for i in range(0, len(coords), 2):
            xs.append(coords[i])
            ys.append(coords[i + 1])
    if not xs or not ys:
        return []
    min_x, max_x = min(xs), max(xs)
    min_y, max_y = min(ys), max(ys)
    w = max_x - min_x
    h = max_y - min_y
    size = max(w, h, 1e-6)
    ox = min_x - (size - w) / 2.0
    oy = min_y - (size - h) / 2.0

    out: list[str] = []
    for op, coords in raw_cmds:
        if op == "Z":
            out.append("Z")
        else:
            norm = []
            for i in range(0, len(coords), 2):
                nx = (coords[i] - ox) / size
                ny = (coords[i + 1] - oy) / size
                norm.append(f"{nx:.5f}")
                norm.append(f"{ny:.5f}")
            out.append(op + " " + " ".join(norm))
    return out


def main() -> None:
    symbols: dict[str, list[str]] = {}
    for symbolset in sorted(SYMBOLS_DIR.glob("*/*.symbolset")):
        symbol_name = symbolset.stem
        contents_file = symbolset / "Contents.json"
        svg_file: Path | None = None
        if contents_file.exists():
            contents = json.loads(contents_file.read_text(encoding="utf-8"))
            for item in contents.get("symbols", []):
                fn = item.get("filename")
                if fn and (symbolset / fn).exists():
                    svg_file = symbolset / fn
                    break
        if svg_file is None:
            svgs = sorted(symbolset.glob("*.svg"))
            if svgs:
                svg_file = svgs[0]
        if svg_file is None:
            raise RuntimeError(f"No SVG found in {symbolset}")

        raw_paths = find_regular_m_paths(svg_file)
        all_cmds: list[tuple[str, list[float]]] = []
        for d, mat in raw_paths:
            all_cmds.extend(parse_svg_path(d, mat))
        norm = normalize_commands(all_cmds)
        if not norm:
            raise RuntimeError(f"Empty normalized geometry for {symbol_name} ({svg_file})")
        symbols[symbol_name] = norm

    OUTPUT_PATH.write_text(json.dumps(symbols, separators=(",", ":"), sort_keys=True), encoding="utf-8")
    print(f"Generated {len(symbols)} legacy symbols -> {OUTPUT_PATH}")


if __name__ == "__main__":
    main()
