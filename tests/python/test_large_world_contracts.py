"""Regression contracts for ACE's large-world coordinate surface."""

from __future__ import annotations

from pathlib import Path
import re
import unittest


REPO = Path(__file__).resolve().parents[2]
LUA = REPO / "lua"


class LargeWorldContractTests(unittest.TestCase):
    def lua_files(self):
        return sorted(LUA.rglob("*.lua"))

    def test_positions_are_not_packed_as_float_vector_triplets(self):
        read_pattern = re.compile(
            r"Vector\s*\(\s*net\.ReadFloat\s*\(\s*\)\s*,"
            r"\s*net\.ReadFloat\s*\(\s*\)\s*,"
            r"\s*net\.ReadFloat\s*\(",
            re.IGNORECASE,
        )
        write_pattern = re.compile(
            r"net\.WriteFloat\s*\(\s*([A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*)\.x\s*\)"
            r"\s*net\.WriteFloat\s*\(\s*\1\.y\s*\)"
            r"\s*net\.WriteFloat\s*\(\s*\1\.z\s*\)",
            re.IGNORECASE,
        )
        nonpositional_triplets = {
            ("lua/entities/ace_scalability/init.lua", "scale"),
        }
        offenders = []

        for path in self.lua_files():
            relative = path.relative_to(REPO).as_posix()
            source = path.read_text(encoding="utf-8")

            for match in read_pattern.finditer(source):
                line_number = source.count("\n", 0, match.start()) + 1
                offenders.append(f"{relative}:{line_number}: position vector read as float components")

            for match in write_pattern.finditer(source):
                variable = match.group(1).lower()
                if (relative, variable) in nonpositional_triplets:
                    continue
                line_number = source.count("\n", 0, match.start()) + 1
                offenders.append(f"{relative}:{line_number}: {match.group(1)} written as float components")

        self.assertEqual([], offenders)

    def test_existing_world_position_networking_uses_vectors(self):
        sweps = (LUA / "ace" / "shared" / "sounds" / "sweps.lua").read_text(encoding="utf-8")
        mine_server = (LUA / "weapons" / "weapon_ace_minedetector" / "init.lua").read_text(encoding="utf-8")
        mine_client = (LUA / "weapons" / "weapon_ace_minedetector" / "cl_init.lua").read_text(encoding="utf-8")

        self.assertIn("net.WriteVector(shooter:GetPos())", sweps)
        self.assertIn("net.WriteVector(mineData.position)", mine_server)
        self.assertIn("position = net.ReadVector()", mine_client)

    def test_coordinate_globals_are_not_written_by_runtime_lua(self):
        pattern = re.compile(r"(?:MIN|MAX)_COORD_(?:FLOAT|INTEGER)\s*=(?!=)")
        offenders = []

        for path in self.lua_files():
            for line_number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                if pattern.search(line):
                    offenders.append(f"{path.relative_to(REPO)}:{line_number}: {line.strip()}")

        self.assertEqual([], offenders)

    def test_bullet_effect_uses_asymmetric_world_bounds(self):
        effect = (LUA / "effects" / "ace_bulleteffect" / "init.lua").read_text(encoding="utf-8")

        self.assertIn("setPos.x < WorldBoundsMin.x", effect)
        self.assertIn("setPos.x > WorldBoundsMax.x", effect)
        self.assertIn("setPos.y < WorldBoundsMin.y", effect)
        self.assertIn("setPos.y > WorldBoundsMax.y", effect)
        self.assertIn("setPos.z < WorldBoundsMin.z", effect)
        self.assertNotIn("math.abs(setPos.x) > WorldBoundsMax.x", effect)
        self.assertNotIn("math.abs(setPos.y) > WorldBoundsMax.y", effect)

    def test_stock_coordinate_limit_is_not_hardcoded_as_a_world_clamp(self):
        pattern = re.compile(r"math\.Clamp\s*\([^\n]*(?:16383|16384|32768)")
        offenders = []

        for path in self.lua_files():
            for line_number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                if pattern.search(line):
                    offenders.append(f"{path.relative_to(REPO)}:{line_number}: {line.strip()}")

        self.assertEqual([], offenders)


if __name__ == "__main__":
    unittest.main()
