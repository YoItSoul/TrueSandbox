"""Lists the true mod's props in the TrenchBroom game setup.

The prop marker's model becomes a list of every shared prop, and TrenchBroom
shows the picked one in 3D. Run it after adding props to base/true:

    python tools/trenchbroom/list_shared_props.py
"""

import pathlib
import tomllib

HERE = pathlib.Path(__file__).resolve().parent
MODELS = HERE.parent.parent / "base" / "true" / "assets" / "models.toml"
DEFINITIONS = HERE / "TrueSandbox" / "TrueSandbox.fgd"
START = "// Shared props: made by list_shared_props.py, don't edit by hand.\n"
END = "// End of shared props.\n"
# Models are made in meters; TrenchBroom draws 32 units to the meter.
UNITS_PER_METER = 32


def prop_class(names):
    previews = ", ".join(
        f'model == "true:{name}" -> {{ "path": "true/models/{name}.glb", "scale": {UNITS_PER_METER} }}'
        for name in names
    )
    choices = "\n".join(f'        "true:{name}" : "{name.replace("_", " ")}"' for name in names)
    return (
        START
        + f"@PointClass size(-16 -16 -16, 16 16 16) color(255 128 0) model({{{{ {previews} }}}}) = prop :\n"
        + '    "A model from any loaded mod. Pick a shared one, or type another, like crates:crate_small"\n'
        + "[\n"
        + f'    model(choices) : "Model" : "true:{names[0]}" =\n'
        + "    [\n"
        + choices
        + "\n    ]\n"
        + '    frozen(choices) : "Frozen" : 0 =\n'
        + "    [\n"
        + '        0 : "No, it can be knocked over"\n'
        + '        1 : "Yes, it stays put"\n'
        + "    ]\n"
        + '    angle(integer) : "Facing" : 0\n'
        + "]\n"
        + END
    )


def main():
    names = sorted(model["name"] for model in tomllib.loads(MODELS.read_text(encoding="utf-8"))["model"])
    text = DEFINITIONS.read_text(encoding="utf-8")
    if START in text:
        before, rest = text.split(START, 1)
        after = rest.split(END, 1)[1]
    else:
        # The first time, the hand-written prop class makes way for the list.
        start = text.index("@PointClass size(-16 -16 -16, 16 16 16) color(255 128 0) = prop")
        # The class ends at the first bracket on a line of its own.
        end = text.index("\n]\n", start) + 3
        before, after = text[:start], text[end:]
    DEFINITIONS.write_text(before + prop_class(names) + after, encoding="utf-8", newline="\n")
    print(f"{len(names)} shared props listed")


main()
