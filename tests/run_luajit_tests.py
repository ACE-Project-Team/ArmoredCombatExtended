"""Run ACE's pure-model and shimmed lifecycle tests under LuaJIT."""

from pathlib import Path
import shutil
import subprocess
import sys


def main() -> int:
    repo = Path(__file__).resolve().parents[1]
    lua = shutil.which("luajit")
    if lua is None:
        print("luajit was not found on PATH", file=sys.stderr)
        return 2

    testdir = repo / "tests" / "lua"
    tests = sorted(testdir.glob("*_selftest.lua")) + sorted(testdir.glob("*_integration.lua"))
    if not tests:
        print("no LuaJIT self-tests found", file=sys.stderr)
        return 2

    # Compile-check the whole addon tree first. The self-tests only load the
    # files their models need, so a syntax error in a server entity file can
    # pass every suite while the entity is dead in-game. Wiremod E2 cores are
    # excluded: their e2function headers are preprocessor DSL, not plain Lua.
    excluded = (repo / "lua" / "entities" / "gmod_wire_expression2").resolve()
    sources = [
        path for path in sorted((repo / "lua").rglob("*.lua"))
        if excluded not in path.resolve().parents
    ]
    listing = "\n".join(path.relative_to(repo).as_posix() for path in sources)
    print("==> tests/lua/syntax_gate.lua", flush=True)
    gate = subprocess.run(
        [lua, str(testdir / "syntax_gate.lua")],
        cwd=repo,
        input=listing,
        capture_output=True,
        text=True,
    )
    sys.stdout.write(gate.stdout)
    if gate.returncode != 0:
        print("syntax gate failed; refusing to run model tests over uncompilable code", file=sys.stderr)
        return 1

    failures = []
    for test in tests:
        print(f"==> {test.relative_to(repo)}", flush=True)
        result = subprocess.run([lua, str(test), str(repo)], cwd=repo)
        if result.returncode != 0:
            failures.append((test.relative_to(repo), result.returncode))

    if failures:
        print("\nLuaJIT self-test failures:", file=sys.stderr)
        for test, returncode in failures:
            print(f"- {test}: exit code {returncode}", file=sys.stderr)
        return 1

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
