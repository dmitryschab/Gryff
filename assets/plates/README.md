# Plate images

These are **AI-made placeholder photos**, not photos of the restaurants' real food.
Replace them with the restaurants' own photos before launch. Until then, do not present them as real dishes.

- One file per dish, `<image>.webp`: 720 x 720, transparent, one round plate seen from straight above, touching the edges.
  The names come from `image` in `assets/data/catalog.json`.
- Made on our own computer with `tool/plates/render_plates.py`. The text and seed for every plate are in `tool/plates/prompts.json`.
- Image model: [Tongyi-MAI/Z-Image-Turbo](https://huggingface.co/Tongyi-MAI/Z-Image-Turbo), Apache-2.0 licence.
- Checks for food over the rim, and cuts out the role pictures in `assets/sprites/`:
  [ZhengPeng7/BiRefNet](https://huggingface.co/ZhengPeng7/BiRefNet), MIT licence.

A photo of your own needs the same shape: straight from above, the whole rim visible, cut out as a circle, 720 x 720, WebP with transparency.
