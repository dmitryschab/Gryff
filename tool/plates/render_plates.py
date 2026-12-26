"""Renders the Gryff plate photos and vehicle sprites on the local GPU.

Not shipped with the app. Runs in the studio environment outside the repo:

    C:/dev/gryff-asset-studio/.venv/Scripts/python.exe tool/plates/render_plates.py --sheet sheet.png

prompts.json:

    {"kiatoria_a": {                    file name without .webp
       "dish": "Eight pieces of ...",   what is on the plate, in English, first letter a capital
       "plate": "round black bowl",     optional, default is a white plate
       "color": "#FF9C8A",              optional, plate colour of the restaurant, for the sheet
       "seed": 12,                      optional, pins a better seed than the default one
       "kind": "plate"}}                plate (default), sprite (vehicle, 240 px) or object (role picture, 720 px)

Writing a dish: say what is visible from above. The layers of a cake or the side of a burger pull the camera
down, long things such as skewers run over the rim. Then change the words or try another seed.
For a drink the glass is the plate: "round drinking glass with a thick rim, seen exactly from above".

Options:
    --only a,b      only these names
    --seed 7        use this seed for everything selected (try it together with --only)
    --sheet x.png   contact sheet of the selected images on their restaurant colours
    --out DIR       where the .webp files go (default: out/ in the studio, NOT assets/)
    --recut         cut the stored raw renders again, no new render
    --redo          render again even when a raw render for this prompt and seed exists

A raw render is reused as long as prompt, seed and size are the same.
Lines marked CHECK need a look: tilted camera, plate out of frame, rim not found, food over the rim.

Models: Tongyi-MAI/Z-Image-Turbo (Apache-2.0), ZhengPeng7/BiRefNet (MIT).
"""

import argparse
import gc
import hashlib
import importlib
import importlib.util
import io
import json
import os
import subprocess
import sys
import time
import zlib
from pathlib import Path

STUDIO = Path(os.environ.get("GRYFF_STUDIO", "C:/dev/gryff-asset-studio"))
os.environ["HF_HOME"] = str(STUDIO / "hf")
os.environ["HF_HUB_OFFLINE"] = "1"  # download.py in the studio fetched everything

import cv2
import numpy as np
import torch
from PIL import Image, ImageDraw, ImageFont
from scipy.optimize import least_squares

HERE = Path(__file__).resolve().parent
RENDER_MODEL = ("Tongyi-MAI/Z-Image-Turbo", "f332072aa78be7aecdf3ee76d5c247082da564a6")
MATTE_MODEL = ("ZhengPeng7/BiRefNet", "ee8863f3d5a45cee9a24359528309b5b8b8ced06")

STEPS = 9  # model card: 9 steps are 8 passes, guidance 0
RENDER = 1280
PLATE = 720
SPRITE = 240
SOFT_EDGE = 2.0
MAX_BYTES = 90_000
KEEP_FREE_GB = 3.0

DEFAULT_PLATE = "round white ceramic plate with a thin raised rim"

# The house style. One template for every dish, so that all plates look like one shoot.
PLATE_STYLE = (
    "Top-down food photograph, camera pointing straight down at exactly 90 degrees, perfectly flat view. "
    "{dish}, served on one single {plate}. "
    "A big, generous portion that fills the well of the plate, the food is large in relation to the plate, "
    "with a clean narrow rim visible all the way round, nothing hangs over the edge. "
    "The plate is a perfect circle in the centre of the picture, the whole rim visible, white space around it. "
    "Shot with harsh direct flash: very bright, high contrast, deep saturated natural colours, "
    "small crisp dark shadows with hard edges between the pieces of food, sharp glints on oil and sauce. "
    "Editorial photo for a modern food magazine, tack sharp from edge to edge. "
    "Honest real food from a restaurant kitchen: uneven pieces, crumbs, a few drips, visible texture. "
    "Seamless pure white background with nothing else on it."
)

SPRITE_STYLE = (
    "Aerial drone photograph looking straight down at exactly 90 degrees, bird's-eye view from directly above. "
    "{dish}. "
    "The front points to the top edge of the picture, the vehicle is exactly vertical and centred, "
    "complete, with white space around it. Bright even daylight, crisp detail, strong clear colours. "
    "Seamless pure white background, no ground, no road, no text."
)

# Role pictures: the light of the plates, but a thing instead of a dish.
OBJECT_STYLE = (
    "Top-down product photograph, camera pointing straight down at exactly 90 degrees, perfectly flat view. "
    "{dish}. "
    "Everything is complete and centred, with white space around it. "
    "Shot with harsh direct flash: very bright, high contrast, deep saturated natural colours, "
    "small crisp dark shadows with hard edges, sharp glints. "
    "Editorial photo for a modern magazine, tack sharp from edge to edge, real materials with visible texture. "
    "Seamless pure white background with nothing else on it, no text, no logo."
)

SHEET_COLORS = ["#FF9C8A", "#F7C548", "#A8E6CF", "#A9CCFF", "#FF7A5C", "#CDB7FF",
                "#C5DB7A", "#FFE08A", "#FFB3CC", "#9BE3E6", "#FFC49B", "#E8B79A"]


def build_prompt(item):
    if item.get("kind", "plate") == "sprite":
        return SPRITE_STYLE.format(dish=item["dish"])
    if item.get("kind") == "object":
        return OBJECT_STYLE.format(dish=item["dish"])
    return PLATE_STYLE.format(dish=item["dish"], plate=item.get("plate", DEFAULT_PLATE))


def seed_for(item, override):
    if override is not None:
        return override
    return item.get("seed", zlib.crc32(item["name"].encode()) % 1_000_000)


def raw_path(job):
    key = hashlib.sha1(f"{job['prompt']}|{job['size']}|{STEPS}".encode()).hexdigest()[:8]
    return STUDIO / "raw" / f"{job['name']}_{job['seed']}_{key}.png"


# --- rendering -------------------------------------------------------------

def free_gpu():
    gc.collect()
    torch.cuda.empty_cache()


def limit_gpu():
    """Leave KEEP_FREE_GB for the desktop on top of what is in use now.

    nvidia-smi, because on Windows torch.cuda.mem_get_info leaves out what other programs use."""
    answer = subprocess.run(["nvidia-smi", "--query-gpu=memory.free,memory.total", "--format=csv,noheader,nounits"],
                            capture_output=True, text=True, check=True, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    free, total = map(float, answer.stdout.splitlines()[0].split(","))
    share = (free - (KEEP_FREE_GB + 0.7) * 1024) / total  # 0.7 for CUDA itself
    torch.cuda.set_per_process_memory_fraction(max(0.1, min(share, 1.0)))


def render(jobs):
    from diffusers import ZImagePipeline

    repo, revision = RENDER_MODEL
    common = dict(revision=revision, torch_dtype=torch.bfloat16)

    # Text encoder and image model do not fit side by side: first all texts, then all images.
    pipe = ZImagePipeline.from_pretrained(repo, transformer=None, vae=None, **common).to("cuda")
    with torch.no_grad():
        for job in jobs:
            embeds, _ = pipe.encode_prompt(job["prompt"], device="cuda", do_classifier_free_guidance=False)
            job["embeds"] = [e.cpu() for e in embeds]
    del pipe
    free_gpu()

    pipe = ZImagePipeline.from_pretrained(repo, text_encoder=None, tokenizer=None, **common).to("cuda")
    pipe.set_progress_bar_config(disable=True)
    pipe.vae.enable_tiling()  # decoding in one piece needs 7 GB more
    for job in jobs:
        start = time.time()
        image = pipe(
            prompt_embeds=[e.to("cuda") for e in job.pop("embeds")],
            height=job["size"], width=job["size"],
            num_inference_steps=STEPS, guidance_scale=0.0,
            generator=torch.Generator("cuda").manual_seed(job["seed"]),
        ).images[0]
        job["raw"].parent.mkdir(parents=True, exist_ok=True)
        image.save(job["raw"])
        print(f"rendered {job['name']} seed {job['seed']} in {time.time() - start:.1f} s", flush=True)
    print(f"GPU peak {torch.cuda.max_memory_reserved() / 1024**3:.1f} GB", flush=True)
    del pipe
    free_gpu()


# --- cutting ---------------------------------------------------------------

class Matte:
    """Foreground mask from BiRefNet, 0..1 in the size of the image."""

    def __init__(self):
        from huggingface_hub import snapshot_download
        from safetensors.torch import load_file

        folder = Path(snapshot_download(MATTE_MODEL[0], revision=MATTE_MODEL[1],
                                        allow_patterns=["birefnet.py", "BiRefNet_config.py", "model.safetensors"]))
        spec = importlib.util.spec_from_loader("birefnet_pkg", loader=None, is_package=True)
        package = importlib.util.module_from_spec(spec)
        package.__path__ = [str(folder)]
        sys.modules["birefnet_pkg"] = package
        module = importlib.import_module("birefnet_pkg.birefnet")
        config = importlib.import_module("birefnet_pkg.BiRefNet_config").BiRefNetConfig(bb_pretrained=False)
        self.net = module.BiRefNet(config=config)
        self.net.load_state_dict(load_file(folder / "model.safetensors"))
        self.net.to("cuda").eval().half()

    @torch.no_grad()
    def __call__(self, image):
        small = np.asarray(image.resize((1024, 1024), Image.LANCZOS), np.float32) / 255
        small = (small - [0.485, 0.456, 0.406]) / [0.229, 0.224, 0.225]
        x = torch.from_numpy(small.astype(np.float32)).permute(2, 0, 1)[None].to("cuda").half()
        mask = self.net(x)[-1].sigmoid()[0, 0].float().cpu().numpy()
        return cv2.resize(mask, image.size, interpolation=cv2.INTER_LINEAR)


def sharp_edges(rays, window):
    """Edge strength along each ray, in Lab colour. Wide ramps such as soft shadows cancel out, only sharp edges stay."""
    change = np.linalg.norm(np.gradient(rays, axis=1), axis=2).astype(np.float32)
    return np.maximum(change - 1.5 * cv2.blur(change, (window, 1), borderType=cv2.BORDER_REPLICATE), 0)


def outside_share(mask, fit):
    """Foreground outside the ellipse, in parts of its area. Large when the circle is only the soup in a dark bowl."""
    cx, cy, a, b = fit[:4]
    y, x = np.mgrid[0:mask.shape[0]:4, 0:mask.shape[1]:4]
    outside = np.hypot(x - cx, y - cy) > max(a, b) * 1.02
    return float((mask[::4, ::4][outside] > 0.5).sum() * 16 / (np.pi * a * b))


def find_rim(image, mask):
    """Finds the outer rim of a round plate, also a white one on white.

    Matting models cut out the food and skip the plate, so this looks for the shape itself. Every circle that
    is backed by sharp edges is tried and fitted. The rim is backed all the way round; the lip of the plate too,
    but it lies further in; a circle through the edge of the shadow misses the plate on part of the way.
    Returns cx, cy, a, b, angle and the share of the rim that has an edge exactly on the fitted ellipse."""
    lab = cv2.cvtColor(np.asarray(image), cv2.COLOR_RGB2LAB).astype(np.float32)
    size = lab.shape[0]

    # Rough search on a half-size copy: centre and radius. Strong edges are capped,
    # so that a faint white rim on white counts as much as dark sauce.
    half = 640
    rough = cv2.GaussianBlur(cv2.resize(lab, (half, half), interpolation=cv2.INTER_AREA), (0, 0), 1)
    radii = np.arange(0.25, 0.499, 1 / half) * half
    t = np.linspace(0, 2 * np.pi, 180, endpoint=False)[:, None]
    found = []
    for cy in range(half // 2 - 60, half // 2 + 61, 6):
        for cx in range(half // 2 - 60, half // 2 + 61, 6):
            x, y = (cx + radii * np.cos(t)).astype(np.float32), (cy + radii * np.sin(t)).astype(np.float32)
            rays = cv2.remap(rough, x, y, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
            edges = np.minimum(sharp_edges(rays, 15) / 0.8, 1)
            score = cv2.dilate(edges, np.ones((1, 7))).mean(axis=0)  # an edge within 3 px counts
            found += [(score[i], cx, cy, radii[i]) for i in range(0, len(radii), 2)]
    found = np.array(found)
    found = found[found[:, 0] > 0.5 * found[:, 0].max()]
    starts = []
    while len(found) and len(starts) < 30:
        best = found[found[:, 0].argmax()]
        starts.append(best[1:] * size / half)
        apart = np.hypot(found[:, 1] - best[1], found[:, 2] - best[2]) + np.abs(found[:, 3] - best[3])
        found = found[apart > 9]

    smooth = cv2.GaussianBlur(lab, (0, 0), 1.2)
    fits = [fit for fit in (fit_ellipse(smooth, start) for start in starts) if fit]
    if not fits:
        raise ValueError("no rim found")

    def score(fit):
        return (fit[5] - 2 * shadow_share(smooth, fit) - 2 * outside_share(mask, fit)
                - plate_outside(smooth, fit))

    # Nudge the best ones: a fit can hang between the rim and the edge of a pizza that lies close to it.
    refined = []
    for fit in sorted(fits, key=score, reverse=True)[:4]:
        for step in (0.025, 0.012):
            radius = (fit[2] + fit[3]) / 2
            for dx, dy, dr in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (.7, .7, 0), (.7, -.7, 0), (-.7, .7, 0),
                               (-.7, -.7, 0), (0, 0, 1), (0, 0, -1)):
                moved = fit_ellipse(smooth, (fit[0] + dx * step * radius, fit[1] + dy * step * radius,
                                             radius * (1 + dr * step)))
                if moved and score(moved) > score(fit) + 0.005:
                    fit = moved
        refined.append(fit)
    best = max(map(score, refined))
    return max((fit for fit in refined if score(fit) >= 0.94 * best), key=lambda fit: fit[2] * fit[3])


def shadow_share(lab, fit):
    """Share of the way on which a strip just inside the ellipse is grey and much lighter or darker than the strip
    on the opposite side.

    That is the shadow of the plate: such an ellipse is too large. A shadow lies on one side, a rim goes round.
    Two depths, because a thin dark rim and the shade inside a raised rim are narrower than the shadow."""
    cx, cy, a, b, angle, _ = fit
    t = np.linspace(0, 2 * np.pi, 360, endpoint=False)
    base = a * b / np.hypot(b * np.cos(t - angle), a * np.sin(t - angle))
    steps = np.array([0.98, 0.965])
    x = (cx + np.outer(base * np.cos(t), steps)).astype(np.float32)
    y = (cy + np.outer(base * np.sin(t), steps)).astype(np.float32)
    rays = cv2.remap(lab, x, y, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
    light = rays[..., 0]
    grey = np.hypot(rays[..., 1] - 128, rays[..., 2] - 128) < 14
    between = (light > 45) & (light < 215)  # neither the black of a plate nor white
    return float((grey & between & (np.abs(light - np.roll(light, 180, axis=0)) > 25)).all(axis=1).mean())


def plate_outside(lab, fit):
    """How much a strip just outside the ellipse still looks like plate: coloured, or dark nearly all the way round.

    Then the ellipse is the inner edge of a coloured rim, or a pizza on a dark plate. The background is white,
    and the shadow on it is grey and lies on one side only."""
    cx, cy, a, b, angle, _ = fit
    t = np.linspace(0, 2 * np.pi, 360, endpoint=False)
    base = a * b / np.hypot(b * np.cos(t - angle), a * np.sin(t - angle))
    x = (cx + np.outer(base * np.cos(t), [1.012, 1.02])).astype(np.float32)
    y = (cy + np.outer(base * np.sin(t), [1.012, 1.02])).astype(np.float32)
    strip = cv2.remap(lab, x, y, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
    coloured = (np.hypot(strip[..., 1] - 128, strip[..., 2] - 128) > 14).all(axis=1).mean()
    dark = (strip[..., 0] < 150).all(axis=1).mean()
    return float(max(coloured - 0.1, 2 * (dark - 0.55), 0))


def fit_ellipse(lab, start):
    """Pulls a rough circle onto the nearest sharp edges, three times in a narrower band."""
    cx, cy, radius = start
    p = np.array([cx, cy, radius, radius, 0.1])
    t = np.linspace(0, 2 * np.pi, 720, endpoint=False)
    for band in (0.03, 0.015, 0.008):
        steps = np.linspace(1 - band - 0.03, 1 + band + 0.03, 2 * int((band + 0.03) * radius) + 1)
        base = p[2] * p[3] / np.hypot(p[3] * np.cos(t - p[4]), p[2] * np.sin(t - p[4]))
        x = (p[0] + np.outer(base * np.cos(t), steps)).astype(np.float32)
        y = (p[1] + np.outer(base * np.sin(t), steps)).astype(np.float32)
        edges = sharp_edges(cv2.remap(lab, x, y, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE), 25)
        clear = (edges > 0.25) & (edges > 0.2 * edges.max(axis=1, keepdims=True))
        clear &= edges >= cv2.dilate(edges, np.ones((1, 5)))  # only the top of each edge
        away = np.where(clear, np.abs(steps - 1), 1)
        rows = np.where(away.min(axis=1) < band)[0]
        if len(rows) < 240:
            return None
        columns = away[rows].argmin(axis=1)
        px, py = x[rows, columns], y[rows, columns]

        def distance(q):
            dx, dy = px - q[0], py - q[1]
            u = (dx * np.cos(q[4]) + dy * np.sin(q[4])) / q[2]
            v = (-dx * np.sin(q[4]) + dy * np.cos(q[4])) / q[3]
            return np.hypot(u, v) - 1

        p = least_squares(distance, p, loss="cauchy", f_scale=0.002, x_scale=[radius] * 4 + [1.0]).x
        if not 0.8 * radius < min(p[2], p[3]) <= max(p[2], p[3]) < 1.2 * radius:
            return None
    return (*map(float, p), float((np.abs(distance(p)) < 0.005).sum() / len(t)))


def cut_plate(image, mask):
    """Crops to the rim, rounds a slightly oval plate, returns RGBA of PLATE size and a list of doubts."""
    cx, cy, a, b, angle, on_rim = fit = find_rim(image, mask)
    height, width = mask.shape
    reach = max(a, b)
    doubts = []
    if min(a, b) / reach < 0.93:
        doubts.append(f"oval {min(a, b) / reach:.2f}")
    if cx - reach < -2 or cy - reach < -2 or cx + reach > width + 2 or cy + reach > height + 2:
        doubts.append("out of frame")
    if on_rim < 0.65:
        doubts.append(f"rim unsure {on_rim:.2f}")
    if outside_share(mask, fit) > 0.002:
        doubts.append("something outside the rim")

    # One matrix does crop, scale and the small correction to a true circle.
    # The rim goes 0.6 % over the edge, so that no background is left on it.
    big = PLATE * 2
    scale = big / 2 * 1.006
    c, s = np.cos(angle), np.sin(angle)
    turn = np.array([[c, s], [-s, c]])
    linear = turn.T @ np.diag([scale / a, scale / b]) @ turn
    shift = np.array([big / 2, big / 2]) - linear @ np.array([cx, cy])
    matrix = np.hstack([linear, shift[:, None]])
    pixels = cv2.warpAffine(np.asarray(image), matrix, (big, big), flags=cv2.INTER_CUBIC,
                            borderMode=cv2.BORDER_REPLICATE)
    pixels = cv2.resize(pixels, (PLATE, PLATE), interpolation=cv2.INTER_AREA)

    y, x = np.mgrid[0:PLATE, 0:PLATE] + 0.5
    distance = PLATE / 2 - np.hypot(x - PLATE / 2, y - PLATE / 2)
    t = np.clip(distance / SOFT_EDGE, 0, 1)
    alpha = np.round(255 * t * t * (3 - 2 * t)).astype(np.uint8)
    return Image.fromarray(np.dstack([pixels, alpha])), doubts


def cut_sprite(image, mask, long_side=SPRITE):
    """Crops to the vehicle or object and takes the white background out of the soft edge."""
    ys, xs = np.where(mask > 0.1)
    if len(xs) == 0:
        raise ValueError("nothing found")
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    doubts = []
    if min(x0, y0) <= 1 or x1 >= mask.shape[1] - 1 or y1 >= mask.shape[0] - 1:
        doubts.append("out of frame")
    alpha = mask[y0:y1, x0:x1, None]
    rgb = np.asarray(image, np.float32)[y0:y1, x0:x1]
    rgb = np.clip((rgb - 255 * (1 - alpha)) / np.maximum(alpha, 0.15), 0, 255)
    # Resize with premultiplied colour, otherwise the edge turns grey.
    factor = long_side / max(alpha.shape[:2])
    size = (max(1, round(alpha.shape[1] * factor)), max(1, round(alpha.shape[0] * factor)))
    premultiplied = cv2.resize(np.dstack([rgb * alpha, alpha]), size, interpolation=cv2.INTER_AREA)
    a = premultiplied[..., 3:]
    rgb = np.clip(premultiplied[..., :3] / np.maximum(a, 1e-3), 0, 255)
    return Image.fromarray(np.dstack([rgb, a * 255]).round().astype(np.uint8)), doubts


def save_webp(image, path):
    """Best quality that stays under MAX_BYTES."""
    path.parent.mkdir(parents=True, exist_ok=True)
    for quality in range(90, 49, -4):
        buffer = io.BytesIO()
        image.save(buffer, "WEBP", quality=quality, method=6, alpha_quality=100)
        if buffer.tell() <= MAX_BYTES:
            break
    path.write_bytes(buffer.getvalue())
    return buffer.tell(), quality


# --- contact sheet ---------------------------------------------------------

def contact_sheet(jobs, path):
    """Large on top to judge detail, small below as a dish looks in a list on the phone."""
    columns = min(4, len(jobs))
    tile, plate, small = 400, 330, 112
    rows = -(-len(jobs) // columns)
    font = ImageFont.load_default(16)
    sheet = Image.new("RGB", (columns * tile, rows * (tile + 34) + rows * (small + 28)), "white")
    draw = ImageDraw.Draw(sheet)
    for i, job in enumerate(jobs):
        color = job["color"] or SHEET_COLORS[i % len(SHEET_COLORS)]
        image = Image.open(job["file"]).convert("RGBA")
        for size, box, left, top in [
            (plate, tile, i % columns * tile, i // columns * (tile + 34)),
            (small, None, i % columns * (small + 28), rows * (tile + 34) + i // columns * (small + 28)),
        ]:
            box = box or small + 28
            fitted = image.copy()
            fitted.thumbnail((size, size), Image.LANCZOS)
            draw.rectangle([left, top, left + box - 1, top + box - 1], fill=color)
            sheet.paste(fitted, (left + (box - fitted.width) // 2, top + (box - fitted.height) // 2), fitted)
        note = f"{job['name']}  {job['seed']}" + ("  CHECK" if job["doubts"] else "")
        draw.text((i % columns * tile + 8, i // columns * (tile + 34) + tile + 7), note, fill="black", font=font)
    path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(path)
    print(f"sheet {path}")


def main():
    parser = argparse.ArgumentParser(description="Renders plate photos and sprites, see the top of this file.")
    parser.add_argument("--prompts", type=Path, default=HERE / "prompts.json")
    parser.add_argument("--out", type=Path, default=STUDIO / "out")
    parser.add_argument("--only", help="names, separated by commas")
    parser.add_argument("--seed", type=int)
    parser.add_argument("--size", type=int, default=RENDER, help="render size, a multiple of 16, at least 1024")
    parser.add_argument("--sheet", type=Path)
    parser.add_argument("--recut", action="store_true")
    parser.add_argument("--redo", action="store_true")
    args = parser.parse_args()
    if args.size < 1024 or args.size % 16:
        parser.error("--size must be at least 1024 and a multiple of 16")

    prompts = json.loads(args.prompts.read_text(encoding="utf-8"))
    items = [dict(entry, name=name) for name, entry in prompts.items()]
    if args.only:
        wanted = [name.strip() for name in args.only.split(",") if name.strip()]
        missing = set(wanted) - {item["name"] for item in items}
        if missing:
            parser.error(f"not in {args.prompts}: {', '.join(sorted(missing))}")
        items = [item for item in items if item["name"] in wanted]

    jobs = []
    for item in items:
        job = dict(name=item["name"], kind=item.get("kind", "plate"), color=item.get("color"),
                   prompt=build_prompt(item), seed=seed_for(item, args.seed), size=args.size)
        job["raw"] = raw_path(job)
        jobs.append(job)

    todo = [] if args.recut else [job for job in jobs if args.redo or not job["raw"].exists()]
    limit_gpu()
    if todo:
        render(todo)

    matte = Matte()
    done = []
    for job in jobs:
        if not job["raw"].exists():
            print(f"CHECK {job['name']}: no raw render for this prompt and seed")
            continue
        image = Image.open(job["raw"]).convert("RGB")
        try:
            mask = matte(image)
            if job["kind"] == "plate":
                result, job["doubts"] = cut_plate(image, mask)
            else:
                result, job["doubts"] = cut_sprite(image, mask, PLATE if job["kind"] == "object" else SPRITE)
        except ValueError as error:
            print(f"CHECK {job['name']}: {error}")
            continue
        job["file"] = args.out / f"{job['name']}.webp"
        size, quality = save_webp(result, job["file"])
        mark = "CHECK " + ", ".join(job["doubts"]) if job["doubts"] else "ok"
        print(f"{job['name']}: seed {job['seed']}, {result.width}x{result.height}, {size // 1000} kB, q{quality}, {mark}")
        done.append(job)
    if args.sheet and done:
        contact_sheet(done, args.sheet)
    return 0 if len(done) == len(jobs) else 1


if __name__ == "__main__":
    sys.exit(main())
