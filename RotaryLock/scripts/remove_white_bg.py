#!/usr/bin/env python3
"""
Convert RotaryLock 3-layer images on white backgrounds into crisp, anti-aliased
transparent RGBA PNGs using Pillow + NumPy (with optional SciPy acceleration).

Outputs in <output_dir>:
  - dial_wheel.png   : outer white background AND 10 finger hole interiors removed
  - dial_stopper.png : white background removed, metal bracket + screws + soft drop shadow preserved
  - dial_numbers.png : ONLY outer white corners outside the circular molded plate removed
"""

import argparse
from collections import deque
import math
import os
import numpy as np
from PIL import Image, ImageFilter

try:
    from scipy import ndimage
    HAS_SCIPY = True
except ImportError:
    HAS_SCIPY = False


def has_real_transparency(im: Image.Image) -> bool:
    if im.mode != "RGBA":
        return False
    alpha = np.asarray(im)[:, :, 3]
    return float((alpha < 128).mean()) > 0.05


def _flood_from_borders(mask: np.ndarray) -> np.ndarray:
    """Return boolean mask of True pixels in `mask` connected to image borders."""
    h, w = mask.shape
    if HAS_SCIPY:
        labeled, _ = ndimage.label(mask)
        border = (
            set(labeled[0, :].tolist())
            | set(labeled[h - 1, :].tolist())
            | set(labeled[:, 0].tolist())
            | set(labeled[:, w - 1].tolist())
        )
        border.discard(0)
        return np.isin(labeled, list(border))

    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        if mask[0, x] and not visited[0, x]:
            visited[0, x] = True
            q.append((0, x))
        if mask[h - 1, x] and not visited[h - 1, x]:
            visited[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if mask[y, 0] and not visited[y, 0]:
            visited[y, 0] = True
            q.append((y, 0))
        if mask[y, w - 1] and not visited[y, w - 1]:
            visited[y, w - 1] = True
            q.append((y, w - 1))
    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and mask[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))
    return visited


def _dilate(mask: np.ndarray, iterations: int = 1) -> np.ndarray:
    if HAS_SCIPY:
        return ndimage.binary_dilation(mask, iterations=iterations)
    out = mask.copy()
    for _ in range(iterations):
        p = np.pad(out, 1, mode="constant", constant_values=False)
        out = (
            p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:] | p[1:-1, 1:-1]
        )
    return out


def _erode(mask: np.ndarray, iterations: int = 1) -> np.ndarray:
    if HAS_SCIPY:
        return ndimage.binary_erosion(mask, iterations=iterations)
    out = mask.copy()
    for _ in range(iterations):
        p = np.pad(out, 1, mode="constant", constant_values=True)
        out = (
            p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:] & p[1:-1, 1:-1]
        )
    return out


def _gaussian_alpha(alpha: np.ndarray, radius: float = 0.8) -> np.ndarray:
    im = Image.fromarray(np.clip(alpha, 0, 255).astype(np.uint8), mode="L")
    return np.asarray(im.filter(ImageFilter.GaussianBlur(radius=radius)), dtype=np.float32)


def _label_components(mask: np.ndarray):
    if HAS_SCIPY:
        return ndimage.label(mask)
    h, w = mask.shape
    labeled = np.zeros((h, w), dtype=np.int32)
    cur = 0
    for y in range(h):
        for x in range(w):
            if mask[y, x] and labeled[y, x] == 0:
                cur += 1
                q = deque([(y, x)])
                labeled[y, x] = cur
                while q:
                    cy, cx = q.popleft()
                    for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                        if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and labeled[ny, nx] == 0:
                            labeled[ny, nx] = cur
                            q.append((ny, nx))
    return labeled, cur


def report_holes_from_alpha(alpha: np.ndarray) -> list:
    h, w = alpha.shape
    cx, cy = w * 0.5, h * 0.5
    half = min(w, h) * 0.5
    trans = alpha < 64
    labeled, n = _label_components(trans)
    border = (
        set(labeled[0, :].tolist())
        | set(labeled[-1, :].tolist())
        | set(labeled[:, 0].tolist())
        | set(labeled[:, -1].tolist())
    )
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

        white_core = (luma >= 242.0) & (sat <= 15.0)
        labeled, num_features = _label_components(white_core)
        border_labels = (
            set(labeled[0, :].tolist())
            | set(labeled[h - 1, :].tolist())
            | set(labeled[:, 0].tolist())
            | set(labeled[:, w - 1].tolist())
        )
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
                    hole_candidates.append((int(counts[lbl]), lbl))
        hole_candidates.sort(reverse=True, key=lambda x: x[0])
        for _, lbl in hole_candidates[:10]:
            remove_mask |= (labeled == lbl)

        alpha = np.where(remove_mask, 0.0, 255.0).astype(np.float32)
        dilated = _dilate(remove_mask, iterations=3)
        edge_ring = dilated & (~remove_mask)
        edge_alpha = np.clip((252.0 - luma) / 36.0, 0.0, 1.0) * 255.0
        alpha[edge_ring] = np.minimum(alpha[edge_ring], edge_alpha[edge_ring])

        smooth_alpha = _gaussian_alpha(alpha, radius=0.75)
        soft_band = _dilate(remove_mask, iterations=2) & (~_erode(remove_mask, iterations=2))
        alpha = np.clip(np.where(soft_band, smooth_alpha, alpha), 0, 255).astype(np.uint8)

        # Remove white fringe inside semi-transparent outer/hole edge pixels
        rgb = arr.copy()
        semi = (alpha > 0) & (alpha < 245)
        if np.any(semi):
            a_norm = np.maximum(alpha[semi] / 255.0, 0.12)[:, None]
            rgb[semi] = np.clip((arr[semi] - (1.0 - a_norm) * 255.0) / a_norm, 0.0, 255.0)

        out = Image.fromarray(np.dstack([rgb.astype(np.uint8), alpha]), mode="RGBA")
        holes = report_holes_from_alpha(alpha)

    if out_size and (out.size[0] != out_size or out.size[1] != out_size):
        out = out.resize((out_size, out_size), Image.LANCZOS)
    os.makedirs(os.path.dirname(dst_path), exist_ok=True)
    out.save(dst_path, "PNG", optimize=True)
    return holes


def process_dial_stopper(src_path: str, dst_path: str, crop_pad: int = 12) -> None:
    """
    Remove white background from the metallic finger stop bracket while preserving
    the bracket, screws, and soft drop shadow cleanly as translucent pixels.
    """
    raw = Image.open(src_path)
    if has_real_transparency(raw):
        out = raw.convert("RGBA")
    else:
        im = raw.convert("RGB")
        arr = np.asarray(im, dtype=np.float32)
        luma = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
        sat = arr.max(axis=2) - arr.min(axis=2)

        # Pure white background connected to borders
        pure_bg = (luma >= 250.0) & (sat <= 8.0)
        outer_bg = _flood_from_borders(pure_bg)

        # Identify definite solid metal body (darker or clearly bounded from shadow)
        solid_seed = (luma < 208.0) | (sat > 14.0)
        # Flood fill exterior soft shadow/white zone (anything lighter than the metal outline)
        exterior = _flood_from_borders(~solid_seed)
        interior = ~exterior

        alpha = np.full(luma.shape, 255.0, dtype=np.float32)
        rgb = arr.copy()

        # In exterior pixels, convert luminance deviation from pure white into a clean
        # natural dark drop shadow (zero milky/white halo on dark or light backgrounds).
        shadow_strength = np.clip((249.0 - luma) / 85.0, 0.0, 1.0)
        shadow_alpha = np.power(shadow_strength, 1.15) * 195.0
        shadow_alpha[outer_bg] = 0.0
        alpha[exterior] = shadow_alpha[exterior]
        alpha = _gaussian_alpha(alpha, radius=0.7)
        alpha[interior] = 255.0
        alpha[outer_bg] = 0.0

        # Render exterior soft shadow pixels as neutral dark charcoal instead of milky white
        semi = exterior & (alpha > 0)
        if np.any(semi):
            rgb[semi] = np.array([10.0, 12.0, 16.0], dtype=np.float32)

        out = Image.fromarray(np.dstack([rgb.astype(np.uint8), alpha.astype(np.uint8)]), mode="RGBA")

    # Tightly crop to non-transparent content with small padding
    bbox = out.getbbox()
    if bbox:
        x0 = max(0, bbox[0] - crop_pad)
        y0 = max(0, bbox[1] - crop_pad)
        x1 = min(out.size[0], bbox[2] + crop_pad)
        y1 = min(out.size[1], bbox[3] + crop_pad)
        out = out.crop((x0, y0, x1, y1))

    os.makedirs(os.path.dirname(dst_path), exist_ok=True)
    out.save(dst_path, "PNG", optimize=True)
    print(f"Saved stopper RGBA: {out.size} -> {dst_path}")


def process_dial_numbers(src_path: str, dst_path: str, out_size: int = 1024) -> None:
    """
    Keep the white molded circular baseplate AND dark digits 1-0 completely intact.
    Remove ONLY the outer white corners outside the circular plate.
    """
    raw = Image.open(src_path)
    if has_real_transparency(raw):
        out = raw.convert("RGBA")
    else:
        im = raw.convert("RGB")
        arr = np.asarray(im, dtype=np.float32)
        h, w, _ = arr.shape
        luma = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]

        # Find the outer edge of the circular white molded baseplate (its faint bevel/shadow rim)
        plate_mask = luma < 248.0
        outside = _flood_from_borders(~plate_mask)
        inside = ~outside

        ys, xs = np.where(inside)
        x0, x1 = float(xs.min()), float(xs.max())
        y0, y1 = float(ys.min()), float(ys.max())
        cx = (x0 + x1) * 0.5
        cy = (y0 + y1) * 0.5
        r_est = 0.5 * min(x1 - x0, y1 - y0)

        # Build a crisp anti-aliased circular mask matching the baseplate perimeter
        yy, xx = np.ogrid[:h, :w]
        dist = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
        # Keep everything inside the circle fully opaque; fade smoothly across a 2px rim
        circle_alpha = np.clip((r_est - dist + 0.5) / 2.0, 0.0, 1.0) * 255.0

        # Also preserve the very soft outer rim shadow where non-white pixels exist
        # just outside r_est? No, keep it clean & tight so zero white corners remain.
        alpha = circle_alpha.astype(np.uint8)
        out = Image.fromarray(np.dstack([arr.astype(np.uint8), alpha]), mode="RGBA")
        print(f"Numbers circular mask: center=({cx:.1f}, {cy:.1f}), radius={r_est:.1f}")

    if out_size and (out.size[0] != out_size or out.size[1] != out_size):
        out = out.resize((out_size, out_size), Image.LANCZOS)
    os.makedirs(os.path.dirname(dst_path), exist_ok=True)
    out.save(dst_path, "PNG", optimize=True)
    print(f"Saved numbers RGBA: {out.size} -> {dst_path}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Remove white backgrounds for 3-layer RotaryLock assets.")
    parser.add_argument("wheel_input", help="Path to dial wheel image (image 1)")
    parser.add_argument("stopper_input", help="Path to finger stop bracket image (image 2)")
    parser.add_argument("numbers_input", help="Path to dial numbers baseplate image (image 3)")
    parser.add_argument("output_dir", help="Destination directory for transparent RGBA PNGs")
    parser.add_argument("--size", type=int, default=1024, help="Output square size for wheel/numbers PNGs")
    args = parser.parse_args()

    process_dial_wheel(args.wheel_input, os.path.join(args.output_dir, "dial_wheel.png"), out_size=args.size)
    process_dial_stopper(args.stopper_input, os.path.join(args.output_dir, "dial_stopper.png"))
    process_dial_numbers(args.numbers_input, os.path.join(args.output_dir, "dial_numbers.png"), out_size=args.size)


if __name__ == "__main__":
    main()
