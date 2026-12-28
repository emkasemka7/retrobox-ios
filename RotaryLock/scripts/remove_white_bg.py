#!/usr/bin/env python3
"""
Convert RotaryLock dial_wheel and dial_numbers images on white backgrounds
into clean, anti-aliased transparent RGBA PNGs.

If an input image already contains a valid alpha channel (transparent background
and holes), the script preserves it cleanly and only resizes/optimizes.
"""

import argparse
import math
import os
import numpy as np
from PIL import Image
from scipy import ndimage


def has_real_transparency(im: Image.Image) -> bool:
    if im.mode != "RGBA":
        return False
    alpha = np.asarray(im)[:, :, 3]
    return float((alpha < 128).mean()) > 0.05


def report_holes_from_alpha(alpha: np.ndarray) -> list:
    h, w = alpha.shape
    cx, cy = w * 0.5, h * 0.5
    half = min(w, h) * 0.5
    trans = alpha < 64
    labeled, n = ndimage.label(trans)
    border = set(labeled[0, :]) | set(labeled[-1, :]) | set(labeled[:, 0]) | set(labeled[:, -1])
    border.discard(0)
    counts = np.bincount(labeled.ravel())
    holes = []
    for lbl in range(1, n + 1):
        if lbl in border:
            continue
        area = int(counts[lbl])
        if area < int(0.004 * w * h):
            continue
        ys, xs = np.where(labeled == lbl)
        mx, my = float(xs.mean()), float(ys.mean())
        dist = math.hypot(mx - cx, my - cy) / half
        if 0.45 <= dist <= 0.88:
            ang = math.degrees(math.atan2(my - cy, mx - cx))
            holes.append((round(ang, 1), round(dist, 3), area))
    holes.sort(key=lambda t: t[0])
    print(f"Detected {len(holes)} transparent finger holes:")
    for info in holes:
        print(" ", info)
    return holes


def process_dial_wheel(src_path: str, dst_path: str, out_size: int = 1024) -> list:
    raw = Image.open(src_path)
    if has_real_transparency(raw):
        out = raw.convert("RGBA")
        holes = report_holes_from_alpha(np.asarray(out)[:, :, 3])
    else:
        im = raw.convert("RGB")
        arr = np.asarray(im, dtype=np.float32)
        h, w, _ = arr.shape
        luma = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
        sat = arr.max(axis=2) - arr.min(axis=2)
        white_core = (luma >= 242.0) & (sat <= 16.0)
        labeled, num_features = ndimage.label(white_core)
        border_labels = set()
        border_labels.update(labeled[0, :].tolist())
        border_labels.update(labeled[h - 1, :].tolist())
        border_labels.update(labeled[:, 0].tolist())
        border_labels.update(labeled[:, w - 1].tolist())
        border_labels.discard(0)
        remove_mask = np.isin(labeled, list(border_labels))
        cx, cy = w * 0.5, h * 0.5
        half = min(w, h) * 0.5
        counts = np.bincount(labeled.ravel())
        hole_candidates = []
        for lbl in range(1, num_features + 1):
            if lbl in border_labels or int(counts[lbl]) < int(0.004 * w * h):
                continue
            ys, xs = np.where(labeled == lbl)
            mx, my = float(xs.mean()), float(ys.mean())
            dist = math.hypot(mx - cx, my - cy) / half
            if 0.45 <= dist <= 0.88:
                bw = float(xs.max() - xs.min() + 1)
                bh = float(ys.max() - ys.min() + 1)
                if min(bw, bh) / max(bw, bh) >= 0.72:
                    hole_candidates.append((int(counts[lbl]), lbl, mx, my, dist))
        hole_candidates.sort(reverse=True, key=lambda x: x[0])
        for area, lbl, mx, my, dist in hole_candidates[:10]:
            remove_mask |= (labeled == lbl)
        alpha = np.where(remove_mask, 0.0, 255.0).astype(np.float32)
        dilated = ndimage.binary_dilation(remove_mask, iterations=3)
        edge_ring = dilated & (~remove_mask)
        edge_alpha = np.clip((252.0 - luma) / 30.0, 0.0, 1.0) * 255.0
        alpha[edge_ring] = np.minimum(alpha[edge_ring], edge_alpha[edge_ring])
        smooth_alpha = ndimage.gaussian_filter(alpha, sigma=0.7)
        soft_band = ndimage.binary_dilation(remove_mask, iterations=2) & (~ndimage.binary_erosion(remove_mask, iterations=2))
        alpha = np.clip(np.where(soft_band, smooth_alpha, alpha), 0, 255).astype(np.uint8)
        out = Image.fromarray(np.dstack([arr.astype(np.uint8), alpha]), mode="RGBA")
        holes = report_holes_from_alpha(alpha)

    if out_size and (out.size[0] != out_size or out.size[1] != out_size):
        out = out.resize((out_size, out_size), Image.LANCZOS)
    os.makedirs(os.path.dirname(dst_path), exist_ok=True)
    out.save(dst_path, "PNG", optimize=True)
    return holes


def process_dial_numbers(src_path: str, dst_path: str, out_size: int = 1024) -> None:
    raw = Image.open(src_path)
    if has_real_transparency(raw):
        out = raw.convert("RGBA")
    else:
        im = raw.convert("RGB")
        arr = np.asarray(im, dtype=np.float32)
        luma = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
        alpha = np.clip((245.0 - luma) / (245.0 - 180.0), 0.0, 1.0) * 255.0
        rgb = np.empty_like(arr)
        for c in range(3):
            a = np.maximum(alpha / 255.0, 0.08)
            fg = (arr[:, :, c] - (1.0 - (alpha / 255.0)) * 255.0) / a
            rgb[:, :, c] = np.clip(fg, 0.0, 255.0)
        out = Image.fromarray(np.dstack([rgb.astype(np.uint8), alpha.astype(np.uint8)]), mode="RGBA")
    if out_size and (out.size[0] != out_size or out.size[1] != out_size):
        out = out.resize((out_size, out_size), Image.LANCZOS)
    os.makedirs(os.path.dirname(dst_path), exist_ok=True)
    out.save(dst_path, "PNG", optimize=True)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("wheel_input")
    parser.add_argument("numbers_input")
    parser.add_argument("output_dir")
    parser.add_argument("--size", type=int, default=1024)
    args = parser.parse_args()
    process_dial_wheel(args.wheel_input, os.path.join(args.output_dir, "dial_wheel.png"), out_size=args.size)
    process_dial_numbers(args.numbers_input, os.path.join(args.output_dir, "dial_numbers.png"), out_size=args.size)


if __name__ == "__main__":
    main()
