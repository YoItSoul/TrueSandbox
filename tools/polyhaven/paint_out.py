"""Paints writing off a mod's Poly Haven props, from the list in the mod's source/painted_out.json.

    python tools/polyhaven/paint_out.py base/true

Each entry names a Poly Haven texture set (the start of its pictures' names, like
metal_jerrycan for metal_jerrycan_diff_1k), the maps to paint (diff, nor_gl, arm, ...), and
patches. A patch covers a box with the same-sized piece of the picture that starts at `from`,
fully inside the box and blended over `feather` around it, so embossed or printed writing is
replaced by plain metal, wood, or cardboard from the same part of the prop. Painting every map
the same way keeps the colour, the bumps, and the shine in step.

Places are shares of the picture's width and height, so one list fits a picture of any size:
tools/hd_textures/find_sources.py in the engine repository paints Poly Haven's larger pictures
the same way for the HD textures pack, so they still match the shipped ones.

Every picture of each listed set, in every model in the mod's assets/models, is painted and put
back with replace_picture.py, losslessly: a second lossy save would blur the picture's channels
into each other, and a packed map's even ones (all 255) would no longer be even. Painting a
picture twice gives the same picture, so it's safe to run again after importing such a prop.
"""

import io
import json
import pathlib
import re
import sys

from PIL import Image, ImageFilter

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import replace_picture  # noqa: E402

LIST = pathlib.Path("source") / "painted_out.json"
SIZED_NAME = re.compile(r"^(?P<set>.+)_(?P<map>diff|nor_gl|arm|rough|ao|metal|opacity|emissive|emission)_\d+k$")


def read_list(mod):
    path = pathlib.Path(mod) / LIST
    return json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}


def patches_for(painted_out, name):
    """The patches for a picture named the way Poly Haven names them, if its set and map are listed."""
    sized = SIZED_NAME.match(name)
    entry = painted_out.get(sized["set"]) if sized else None
    if not isinstance(entry, dict) or sized["map"] not in entry.get("maps", []):
        return []
    return [dict(patch, feather=entry.get("feather", 0.0)) for patch in entry["patches"]]


def painted(picture, patches):
    """The picture with each patch's box covered by the piece at `from`, blended at its edges."""
    width, height = picture.size
    result = picture.copy()
    for patch in patches:
        feather = round(patch["feather"] * width)
        x0, y0, x1, y1 = (round(share * size) for share, size in
                          zip(patch["box"], (width, height, width, height)))
        fx, fy = round(patch["from"][0] * width), round(patch["from"][1] * height)
        x0, y0, x1, y1, fx, fy = x0 - feather, y0 - feather, x1 + feather, y1 + feather, fx - feather, fy - feather
        cover = picture.crop((fx, fy, fx + x1 - x0, fy + y1 - y0))
        mask = Image.new("L", (x1 - x0, y1 - y0), 0)
        mask.paste(255, (feather, feather, x1 - x0 - feather, y1 - y0 - feather))
        if feather > 0:
            mask = mask.filter(ImageFilter.GaussianBlur(feather / 2))
        result.paste(cover, (x0, y0), mask)
    return result


def picture_in(model, name):
    document, binary = replace_picture.read_glb(model)
    image = next(image for image in document["images"] if image.get("name") == name)
    return Image.open(io.BytesIO(replace_picture.view_bytes(binary, document["bufferViews"][image["bufferView"]])))


def paint_models(mod, painted_out):
    count = 0
    for model in sorted((pathlib.Path(mod) / "assets" / "models").glob("*.glb")):
        document, _ = replace_picture.read_glb(model)
        for name in [image.get("name", "") for image in document.get("images", [])]:
            patches = patches_for(painted_out, name)
            if patches:
                replace_picture.replace_picture(model, name, painted(picture_in(model, name), patches), lossless=True)
                print(f"Painted {name} in {model.name}")
                count += 1
    return count


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    mod = sys.argv[1]
    painted_out = read_list(mod)
    if not painted_out:
        sys.exit(f"{pathlib.Path(mod) / LIST} lists nothing to paint.")
    print(f"Painted {paint_models(mod, painted_out)} pictures.")


if __name__ == "__main__":
    main()
