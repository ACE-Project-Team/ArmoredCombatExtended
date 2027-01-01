"""Two files defining the same content ID silently replace each other at load.

Only clashes between different files count: one file may define an ID more than once on
purpose (for example a variant picked by a setting)."""

from collections import defaultdict
from pathlib import Path
import unittest

from lua_source import iter_named_calls, iter_qualified_string_assignments


REPO = Path(__file__).resolve().parents[2]
SHARED_ROOT = REPO / "lua" / "ace" / "shared"
DEFINITION_FUNCTIONS = (
    "ACE.DefineEntity",
    "ACE.DefineCrewseat",
    "ACE.DefineExtras",
    "ACE.DefineMuzzleFlash",
    "ACE.DefineGunFireSound",
    "ACE.DefineGunClass",
    "ACE.DefineGun",
    "ACE.DefineAmmoCrate",
    "ACE.DefineLegacyAmmoCrate",
    "ACE.DefineRack",
    "ACE.DefineRackClass",
    "ACE.DefineEngine",
    "ACE.DefineGearbox",
    "ACE.DefineFuelTank",
    "ACE.DefineFuelTankSize",
    "ACE.DefineRadar",
    "ACE.DefineRadarClass",
    "ACE.DefineTrackRadar",
    "ACE.DefineTrackRadarClass",
    "ACE.DefineSonar",
    "ACE.DefineSonarClass",
    "ACE.DefineIRST",
    "ACE.DefineIRSTClass",
    "ACE.DefineVHeatSource",
    "ACE.DefineExplosive",
    "ACE.DefineMine",
)


def duplicates(entries):
    files = defaultdict(set)
    for identifier, path in entries:
        files[identifier].add(str(path.relative_to(REPO)))
    return {identifier: sorted(paths) for identifier, paths in files.items() if len(paths) > 1}


class RegistryDefinitionTests(unittest.TestCase):
    def test_definition_ids_are_unique(self):
        sources = [
            (path, path.read_text(encoding="utf-8", errors="replace"))
            for path in SHARED_ROOT.rglob("*.lua")
        ]
        for function in DEFINITION_FUNCTIONS:
            entries = [
                (identifier, path)
                for path, source in sources
                for identifier, _, _ in iter_named_calls(source, function)
            ]
            with self.subTest(function=function):
                self.assertEqual({}, duplicates(entries))

    def test_round_types_are_unique(self):
        entries = [
            (value, path)
            for path in sorted((SHARED_ROOT / "rounds").glob("round*.lua"))
            for value, _ in iter_qualified_string_assignments(
                path.read_text(encoding="utf-8", errors="replace"), "Round.Type"
            )
        ]
        self.assertEqual({}, duplicates(entries))


if __name__ == "__main__":
    unittest.main()
