"""Checks that every part of the API has a docs page, and that every page names real parts.

Each member page (site/src/content/docs/api/<area>/<name>.mdx) names the part of the API it's
about in its frontmatter's `member`, and the other parts it documents in `covers`, the way
site/src/data/api.json names them (tools/api_members.py writes it). A page that covers a type
covers that type's fields too; a type's methods, and a global's functions and fields, each need a
page of their own. A global like `UI` is covered once a page covers one of its functions.

This fails when a part of the API has no page, when a page names a part that isn't in the API,
when two pages claim the same part, or when `related` names a part with no page.

Areas move to member pages one at a time. Until every area has, only the parts whose owner (the
global or type before the first . or :) is in OWNERS_WITH_PAGES must have a page; a name ending
in * stands for every owner that starts with it.

    docs_members.py <api.json> <docs folder>
"""

import json
import re
import sys
from pathlib import Path

OWNERS_WITH_PAGES = (
    "UI*",
    "Entities", "Entity", "EntityBone", "EntityRegistry", "EntityRestoreOptions", "EntitySaveOptions",
    "EntitySpawnOptions", "ServerEntities", "ServerEntity", "ServerEntityBone",
    "Players", "Player", "ServerPlayer", "PlayerRegistry", "PlayerBindings", "PlayerSight", "PlayerThrowOptions",
    "PlayerValueOptions", "PlayerView", "LocalPlayer", "Bans", "Ban", "BanOptions", "BanAddOptions",
    "Events", "CommonEvents", "ServerEvents", "ClientEvents", "Signal", "Connection",
    "Net", "NetDefinitions", "ClientNet", "ServerNet", "EventDescriptor", "PayloadSchema", "PayloadFieldType",
    "Weapons", "WeaponsService", "Weapon", "ServerWeapon", "WeaponDefinition", "WeaponDescriptor", "Shot", "Projectile",
    "AttachmentDefinition", "AttachmentDescriptor", "HoldDefinition", "WeaponSlots", "ServerWeaponSlots", "WeaponSlotRule",
    "WeaponSlotStyle", "WeaponSlot", "WeaponPositions", "CurrentWeaponPositions", "WeaponPositionSettings",
    "WeaponEffectSettings", "WeaponAction", "WeaponInSlot", "GiveWeaponOptions",
    "Damage", "DamageOptions", "DamageTarget", "DamageHit", "DamageRuleOptions", "DamageKind", "DamageKindDescriptor", "HitKind",
    "BodyPart", "ExplosionOptions", "BloodSettings", "CurrentBlood", "RagdollSettings", "CurrentRagdolls", "PropDamageSettings",
    "CurrentPropDamage", "PlayerHit", "CharacterHit", "EntityHit", "Hit",
    "Physics", "PhysicsQueries", "ServerPhysics", "RaycastOptions", "RaycastHit", "ServerRaycastHit", "ServerHit", "PushOptions",
    "Water", "WaterOptions", "Joint", "ServerJoint", "JointKind", "JointBreak", "JointBreakReason", "WeldOptions", "RopeOptions",
    "HingeOptions", "PistonOptions",
    "Camera*", "ViewOptions",
    "Animation*", "Character", "Characters", "CharacterOptions",
    "Sound*", "CurrentSoundMix", "SurfaceSound*",
    "Input*", "KeyName", "KeyChoice", "ControllerButton", "DefaultKeySettings", "LookSettings",
    "Material*", "ShaderPreset",
    "Log", "LogService", "LogFunction", "LogLine",
    "Timers", "Cooldown", "Profiler", "ProfileReport", "ProfileTiming", "ModProfileTiming",
    "Storage", "DataChange", "Database*",
    "Files", "FileChange", "FileContents", "FileEntry", "Sql*",
    "Config", "ConfigFile", "Mod", "ModKind", "Game",
    "Messages", "MessageDescriptor", "MessageHandler", "MessageShape", "TakeSettingsOptions", "SettingRange",
    "Permission*", "Translation*",
    "Saved*", "RestoredEntities", "Use", "Interaction*", "OfferedInteraction", "RequestAnswer",
    "Zone*", "ServerZone", "Seat", "SeatDefinition", "VehicleSeat", "Navigation", "WalkerSizeOptions",
    "Status*", "AppliedStatus", "Effect*", "Beam*", "Spawnlist", "SharedSpawnlist", "Spawn*", "Undo*", "Maps", "MapPoint",
    "Http*", "Voice*",
    "Session*", "GameModeDescriptor", "MapDescriptor", "NamedMod", "AgeRating", "NextMatchOptions", "RecentServer", "ServerAddress",
    "ServerList", "ServerListState", "ListedServer",
    "Text", "Lights", "LightHandle", "LightOptions", "Lines", "LineOptions", "Arms", "Console*",
    "Models", "ModelDescriptor", "ModelFacts", "ModelLookup", "ModelPartDescriptor", "ModelPreview*", "BoneDescriptor", "ClipDescriptor",
)
FRONTMATTER = re.compile(r"\A---\n(?P<body>.*?)\n---\n", re.DOTALL)
FIELD = re.compile(r"^(?P<key>member|covers|related):\s*(?P<value>.*?)\s*$", re.MULTILINE)
OWNER = re.compile(r"[.:\[]")


def names_in(value: str) -> list[str]:
    value = value.strip()
    if value.startswith("[") and value.endswith("]"):
        value = value[1:-1]
    return [name.strip().strip("'\"") for name in value.split(",") if name.strip()]


def frontmatter_of(page: Path) -> dict[str, list[str]]:
    found = FRONTMATTER.match(page.read_text(encoding="utf-8").replace("\r\n", "\n"))
    fields: dict[str, list[str]] = {"member": [], "covers": [], "related": []}
    if found:
        for field in FIELD.finditer(found["body"]):
            fields[field["key"]] = names_in(field["value"])
    return fields


def resolved(name: str, api: dict) -> str:
    return name if name in api or f"type {name}" not in api else f"type {name}"


def owner_of(subject: str) -> str:
    return OWNER.split(subject.removeprefix("type "))[0]


def is_global(name: str, api: dict) -> bool:
    return name in api and any(form["declaration"].startswith("declare ") and "extern" not in form["declaration"] for form in api[name])


def covered(subject: str, claimed: set[str], api: dict) -> bool:
    if subject in claimed:
        return True
    if subject.startswith("type ") or ":" in subject:
        return False
    owner = owner_of(subject)
    if subject == owner:
        return is_global(owner, api) and any(owner_of(name) == owner and name != owner for name in claimed)
    return f"type {owner}" in claimed


def must_have_page(subject: str) -> bool:
    owner = owner_of(subject)
    return any(owner.startswith(name[:-1]) if name.endswith("*") else owner == name for name in OWNERS_WITH_PAGES)


def problems_in(api: dict, docs: Path) -> list[str]:
    problems, claimed_by, related = [], {}, []
    for page in sorted(docs.rglob("*.md*")):
        fields = frontmatter_of(page)
        shown = page.relative_to(docs).as_posix()
        for name in fields["member"] + fields["covers"]:
            subject = resolved(name, api)
            if subject not in api:
                problems.append(f"{shown} names {name}, which isn't in the API.")
            elif subject in claimed_by:
                problems.append(f"{shown} and {claimed_by[subject]} both document {name}: keep it on one page.")
            else:
                claimed_by[subject] = shown
        related += [(shown, name) for name in fields["related"]]
    claimed = set(claimed_by)
    for shown, name in related:
        if resolved(name, api) not in claimed:
            problems.append(f"{shown} lists {name} as related, but no page documents it.")
    missing = sorted(subject for subject in api if must_have_page(subject) and not covered(subject, claimed, api))
    problems += [f"{subject} has no docs page. Add one, or name it in a page's covers." for subject in missing]
    return problems


def main(arguments: list[str]) -> int:
    if len(arguments) != 2:
        print("Usage: docs_members.py <api.json> <docs folder>")
        return 2
    api = json.loads(Path(arguments[0]).read_text(encoding="utf-8"))
    problems = problems_in(api, Path(arguments[1]))
    for problem in problems:
        print(problem)
    if not problems:
        print("Every part of the API in the areas with member pages has a docs page")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
