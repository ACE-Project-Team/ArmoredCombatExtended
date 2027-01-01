"""Load-time breakage the native server tests cannot see: missing files and client code."""

from pathlib import Path
import re
import unittest

from lua_source import iter_named_calls


REPO = Path(__file__).resolve().parents[2]
LUA_ROOT = REPO / "lua"
ENTITY_ROOT = LUA_ROOT / "entities"


def lua_files():
    for path in sorted(LUA_ROOT.rglob("*.lua")):
        yield path, path.read_text(encoding="utf-8", errors="replace")


def literal_calls(source, function):
    """String-literal first arguments of real calls (comments and strings are skipped)."""
    return [argument for argument, _, _ in iter_named_calls(source, function)]


def sends_to_clients(entity_dir, file_name):
    """True if some code sends entities/<name>/<file_name> to clients."""
    full = f"entities/{entity_dir.name}/{file_name}"
    own = entity_dir / file_name
    for path in entity_dir.rglob("*.lua"):
        source = path.read_text(encoding="utf-8", errors="replace")
        targets = literal_calls(source, "AddCSLuaFile")
        if file_name in targets or full in targets:
            return True
        # A bare AddCSLuaFile() sends the file it's written in.
        if path == own and re.search(r"\bAddCSLuaFile\s*\(\s*\)", source):
            return True
        # A computed path (a loop or helper) can't be checked statically; trust it.
        if re.search(r"\bAddCSLuaFile\s*\(\s*[^\"')\s]", source):
            return True
    for _, source in lua_files():
        if full in literal_calls(source, "AddCSLuaFile"):
            return True
    return False


class RepositoryStructureTests(unittest.TestCase):
    def test_every_entity_sends_its_client_code(self):
        # Without this the entity spawns on the server but is broken for every client.
        for entity_dir in sorted(p for p in ENTITY_ROOT.iterdir() if p.is_dir()):
            if not (entity_dir / "init.lua").is_file():
                continue  # not a server entity of ACE's (or loaded some other way)
            for file_name in ("shared.lua", "cl_init.lua"):
                if (entity_dir / file_name).is_file():
                    with self.subTest(entity=entity_dir.name, file=file_name):
                        self.assertTrue(
                            sends_to_clients(entity_dir, file_name),
                            f"nothing sends entities/{entity_dir.name}/{file_name} to clients",
                        )

    def test_dupe_classes_exist(self):
        # A dupe registration for a class that doesn't exist pastes nothing.
        defined = {p.name for p in ENTITY_ROOT.iterdir() if p.is_dir()}
        defined |= {p.stem for p in ENTITY_ROOT.glob("*.lua")}
        registered = []
        for path, source in lua_files():
            # scripted_ents.Register(ENT_TABLE, "class"): the class is the last argument
            for match in re.finditer(r"scripted_ents\.Register\s*\(.*?,\s*[\"']([^\"']+)[\"']\s*\)", source, re.DOTALL):
                defined.add(match.group(1))
            registered.extend((name, path) for name in literal_calls(source, "duplicator.RegisterEntityClass"))

        for class_name, path in registered:
            with self.subTest(class_name=class_name, source=str(path.relative_to(REPO))):
                self.assertIn(class_name, defined, f"{class_name} has a dupe registration but no entity")

    def test_included_files_exist(self):
        # A missing include or AddCSLuaFile target stops the file that asks for it from loading.
        missing = []
        for path, source in lua_files():
            for function in ("include", "AddCSLuaFile"):
                for target in literal_calls(source, function):
                    if target.endswith("/") or not target.endswith(".lua"):
                        continue  # a loader directory prefix, not a file
                    relative = path.parent / target
                    absolute = LUA_ROOT / target
                    if relative.is_file() or absolute.is_file():
                        continue
                    if "/" in target and not absolute.parent.is_dir() and not relative.parent.is_dir():
                        continue  # a folder ACE doesn't have: another addon's file
                    if re.search(r"file\.Exists\s*\(\s*[\"']" + re.escape(target), source):
                        continue  # loaded only if present
                    if "/" not in target and function == "include":
                        continue  # bare include() names resolve through GMod's search path
                    missing.append(f"{path.relative_to(REPO)} -> {target}")

        self.assertEqual([], missing)


if __name__ == "__main__":
    unittest.main()
