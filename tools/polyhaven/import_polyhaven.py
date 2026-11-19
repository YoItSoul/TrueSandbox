import argparse
import glob
import hashlib
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
import tomllib
import urllib.error
import urllib.parse
import urllib.request

API_ADDRESS = "https://api.polyhaven.com"
DOWNLOAD_ADDRESS = "https://dl.polyhaven.org/"
ASSET_PAGE_ADDRESS = "https://polyhaven.com/a/"
USER_AGENT = "TrueSandbox-asset-importer"
TEXTURE_RESOLUTION = "1k"
MODEL_ASSET_TYPE = 2
COLLISION_KINDS = ("box", "convex")
DEFAULT_COLLISION = "box"
DEFAULT_MASS_KG = 10.0
MODEL_NAME_PATTERN = re.compile(r"^[a-z][a-z0-9_]*$")
HELPER_SCRIPT = pathlib.Path(__file__).with_name("glb_from_gltf.py")
DEFAULT_DOWNLOAD_FOLDER = pathlib.Path(tempfile.gettempdir()) / "polyhaven_downloads"
BLENDER_SEARCH_PLACES = [
    "C:/Program Files/Blender Foundation/*/blender.exe",
    "C:/Program Files (x86)/Steam/steamapps/common/Blender/blender.exe",
    *[f"{drive}:/{library}/steamapps/common/Blender/blender.exe" for drive in "CDEFG" for library in ("Steam", "SteamLibrary")],
    "/Applications/Blender.app/Contents/MacOS/Blender",
]
MODEL_FIELDS_IN_ORDER = ("name", "file", "collision", "mass")
CREDITS_INTRO = (
    "# Credits\n\n"
    "The models in this mod come from [Poly Haven](https://polyhaven.com). "
    "Every Poly Haven asset is CC0: free for any use, with no credit needed. "
    "We credit the authors anyway, with thanks.\n"
)


class ImportProblem(Exception):
    pass


class ModelRequest:
    def __init__(self, asset_id, name, collision, mass):
        self.asset_id = asset_id
        self.name = name
        self.collision = collision
        self.mass = mass


def read_arguments():
    parser = argparse.ArgumentParser(
        description="Import CC0 models from Poly Haven into a True Sandbox mod.",
        epilog="Example: import_polyhaven.py base/true barrel_03:name=oil_drum:collision=convex:mass=20",
    )
    parser.add_argument("mod_folder", type=pathlib.Path, help="The mod folder, the one with mod.toml in it.")
    parser.add_argument(
        "models",
        nargs="+",
        help="Poly Haven model ids, each with optional settings: id:name=...:collision=box|convex:mass=kg",
    )
    parser.add_argument("--blender", type=pathlib.Path, help="Path to blender.exe. Else BLENDER, then PATH is used.")
    parser.add_argument(
        "--download-folder",
        type=pathlib.Path,
        default=DEFAULT_DOWNLOAD_FOLDER,
        help="Where downloads go. Default: a folder in your temp folder.",
    )
    return parser.parse_args()


def read_model_request(text):
    asset_id, *settings = text.split(":")
    if not asset_id:
        raise ImportProblem(f'"{text}" has no Poly Haven id before the first ":".')
    values = {"name": asset_id.lower(), "collision": DEFAULT_COLLISION, "mass": str(DEFAULT_MASS_KG)}
    for setting in settings:
        key, equals, value = setting.partition("=")
        if not equals or key not in values:
            raise ImportProblem(f'"{setting}" in "{text}" is not a setting. Use name=, collision=, or mass=.')
        values[key] = value
    return ModelRequest(asset_id, values["name"], values["collision"], read_mass(values["mass"], text))


def read_mass(text, request_text):
    try:
        mass = float(text)
    except ValueError:
        raise ImportProblem(f'The mass in "{request_text}" is not a number.') from None
    if mass <= 0:
        raise ImportProblem(f'The mass in "{request_text}" must be above 0 kg.')
    return mass


def check_model_request(request):
    if not MODEL_NAME_PATTERN.match(request.name):
        raise ImportProblem(f'The name "{request.name}" must be snake_case: small letters, digits, and _.')
    if request.collision not in COLLISION_KINDS:
        raise ImportProblem(f'Collision "{request.collision}" for {request.name} must be "box" or "convex".')


def check_unique_names(requests):
    seen = set()
    for request in requests:
        if request.name in seen:
            raise ImportProblem(f'The name "{request.name}" is used twice. Give one of them name=...')
        seen.add(request.name)


def check_mod_folder(mod_folder):
    if not (mod_folder / "mod.toml").is_file():
        raise ImportProblem(f"{mod_folder} has no mod.toml. Point at a mod folder.")


def find_blender(given_path):
    choices = [given_path, os.environ.get("BLENDER"), shutil.which("blender")]
    for place in BLENDER_SEARCH_PLACES:
        choices.extend(sorted(glob.glob(place), reverse=True))
    for choice in choices:
        if choice and pathlib.Path(choice).is_file():
            return pathlib.Path(choice)
    if given_path:
        raise ImportProblem(f"Blender was not found at {given_path}.")
    raise ImportProblem("Blender was not found. Install it, or pass --blender path/to/blender.exe.")


def fetch(address, message_when_missing=None):
    request = urllib.request.Request(address, headers={"User-Agent": USER_AGENT})
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            return response.read()
    except urllib.error.HTTPError as error:
        if error.code == 404 and message_when_missing:
            raise ImportProblem(message_when_missing) from None
        raise ImportProblem(f"{address} answered with error {error.code}.") from None
    except urllib.error.URLError as error:
        raise ImportProblem(f"Could not reach {address}: {error.reason}.") from None


def fetch_from_api(path, asset_id):
    address = f"{API_ADDRESS}/{path}/{urllib.parse.quote(asset_id)}"
    message_when_missing = f'Poly Haven has no asset with the id "{asset_id}". Ids are case sensitive.'
    return json.loads(fetch(address, message_when_missing))


def fetch_asset_info(asset_id):
    info = fetch_from_api("info", asset_id)
    if info.get("type") != MODEL_ASSET_TYPE:
        raise ImportProblem(f'"{asset_id}" is a Poly Haven texture or HDRI, not a model.')
    return info


def find_gltf_files(asset_id):
    files = fetch_from_api("files", asset_id)
    gltf = files.get("gltf", {}).get(TEXTURE_RESOLUTION, {}).get("gltf")
    if not gltf:
        raise ImportProblem(f'"{asset_id}" has no glTF download at {TEXTURE_RESOLUTION} texture size.')
    return gltf


def check_download_address(address):
    if not address.startswith(DOWNLOAD_ADDRESS):
        raise ImportProblem(f"Refusing to download {address}: it is not on {DOWNLOAD_ADDRESS}.")


def safe_place_inside(folder, relative_path):
    place = (folder / relative_path).resolve()
    if not place.is_relative_to(folder.resolve()):
        raise ImportProblem(f'The download lists a file "{relative_path}" outside its own folder.')
    return place


def download_file(address, expected_md5, place):
    check_download_address(address)
    data = fetch(address)
    if hashlib.md5(data).hexdigest() != expected_md5:
        raise ImportProblem(f"{address} did not download correctly. Try again.")
    place.parent.mkdir(parents=True, exist_ok=True)
    place.write_bytes(data)


def download_gltf(asset_id, gltf, download_folder):
    asset_folder = download_folder / asset_id
    if asset_folder.exists():
        shutil.rmtree(asset_folder)
    asset_folder.mkdir(parents=True)
    gltf_place = asset_folder / f"{asset_id}.gltf"
    download_file(gltf["url"], gltf["md5"], gltf_place)
    for relative_path, included in gltf.get("include", {}).items():
        download_file(included["url"], included["md5"], safe_place_inside(asset_folder, relative_path))
    return gltf_place


def convert_to_glb(blender, gltf_place, name):
    glb_place = gltf_place.parent / f"{name}.glb"
    command = [
        str(blender),
        "--background",
        "--factory-startup",
        "--python-exit-code",
        "1",
        "--python",
        str(HELPER_SCRIPT),
        "--",
        str(gltf_place),
        str(glb_place),
        name,
    ]
    result = subprocess.run(command, capture_output=True, text=True, encoding="utf-8", errors="replace")
    if result.returncode != 0 or not glb_place.is_file():
        print(result.stdout[-3000:], result.stderr[-3000:], sep="\n", file=sys.stderr)
        raise ImportProblem(f"Blender could not turn {gltf_place.name} into a .glb. Its output is above.")
    return glb_place, read_size(result.stdout)


def read_size(blender_output):
    for line in blender_output.splitlines():
        if line.startswith("MODEL_SIZE_METERS "):
            return [float(part) for part in line.split()[1:]]
    return None


def install_glb(glb_place, mod_folder, name):
    models_folder = mod_folder / "assets" / "models"
    models_folder.mkdir(parents=True, exist_ok=True)
    final_place = models_folder / f"{name}.glb"
    shutil.copyfile(glb_place, final_place)
    return final_place


def format_value(value):
    if isinstance(value, str):
        return json.dumps(value)
    if isinstance(value, bool):
        return "true" if value else "false"
    return repr(value)


def format_model_entry(entry):
    keys = [key for key in MODEL_FIELDS_IN_ORDER if key in entry]
    keys += [key for key in entry if key not in MODEL_FIELDS_IN_ORDER]
    lines = ["[[model]]"] + [f"{key} = {format_value(entry[key])}" for key in keys]
    return "\n".join(lines) + "\n"


def read_model_list(list_place):
    if not list_place.is_file():
        return []
    try:
        return tomllib.loads(list_place.read_text(encoding="utf-8")).get("model", [])
    except tomllib.TOMLDecodeError as error:
        raise ImportProblem(f"{list_place} could not be read: {error}.") from None


def update_model_list(mod_folder, request):
    list_place = mod_folder / "assets" / "models.toml"
    entries = [entry for entry in read_model_list(list_place) if entry.get("name") != request.name]
    entries.append(
        {"name": request.name, "file": f"models/{request.name}.glb", "collision": request.collision, "mass": request.mass}
    )
    text = "\n".join(format_model_entry(entry) for entry in entries)
    list_place.write_text(text, encoding="utf-8", newline="\n")


def credit_section(request, info):
    authors = ", ".join(info.get("authors", {})) or "Unknown"
    return (
        f"## {request.name}\n\n"
        f"- Asset: {info.get('name', request.asset_id)}\n"
        f"- Authors: {authors}\n"
        f"- License: CC0\n"
        f"- Link: {ASSET_PAGE_ADDRESS}{request.asset_id}\n"
    )


def read_credit_sections(credits_place):
    if not credits_place.is_file():
        return {}
    sections = {}
    current_name = None
    for line in credits_place.read_text(encoding="utf-8").splitlines(keepends=True):
        if line.startswith("## "):
            current_name = line[3:].strip()
            sections[current_name] = line
        elif current_name:
            sections[current_name] += line
    return {name: text.rstrip("\n") + "\n" for name, text in sections.items()}


def update_credits(mod_folder, request, info):
    credits_place = mod_folder / "CREDITS.md"
    sections = read_credit_sections(credits_place)
    sections[request.name] = credit_section(request, info)
    text = "\n".join([CREDITS_INTRO] + list(sections.values()))
    credits_place.write_text(text, encoding="utf-8", newline="\n")


def describe_size(size):
    if not size:
        return "size unknown"
    return " x ".join(f"{round(part * 100)}" for part in size) + " cm"


def import_model(request, mod_folder, blender, download_folder):
    print(f"Importing {request.asset_id} as {request.name}...", flush=True)
    info = fetch_asset_info(request.asset_id)
    gltf = find_gltf_files(request.asset_id)
    gltf_place = download_gltf(request.asset_id, gltf, download_folder)
    glb_place, size = convert_to_glb(blender, gltf_place, request.name)
    final_place = install_glb(glb_place, mod_folder, request.name)
    update_model_list(mod_folder, request)
    update_credits(mod_folder, request, info)
    megabytes = final_place.stat().st_size / 1_000_000
    print(f"  {request.name}: {describe_size(size)}, {request.mass:g} kg, {request.collision}, {megabytes:.2f} MB")


def main():
    arguments = read_arguments()
    try:
        mod_folder = arguments.mod_folder.resolve()
        check_mod_folder(mod_folder)
        requests = [read_model_request(text) for text in arguments.models]
        for request in requests:
            check_model_request(request)
        check_unique_names(requests)
        blender = find_blender(arguments.blender)
        for request in requests:
            import_model(request, mod_folder, blender, arguments.download_folder.resolve())
    except ImportProblem as problem:
        print(f"Error: {problem}", file=sys.stderr)
        sys.exit(1)
    print(f"Done. Imported {len(requests)} model(s) into {mod_folder}.")


main()
