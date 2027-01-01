# ACE tests

Green means ACE works for players. Red means something a player or server owner would
notice is broken.

A test belongs here only if its failure means one of these:

- ACE or part of it fails to load, on the server or on clients
- a part can't be spawned, pasted from a dupe, linked, or run
- shots stop doing damage, or damage stops being applied to props, players or vehicles
- the server errors, hangs or loops (for example spall or traces that never stop)
- saved dupes lose their armor or content, or old dupes throw errors
- legality lets known exploits through, or blocks normal builds

Not here: balance numbers, exact formula outputs, code layout, naming, which function calls
which, or anything that only changes when code is refactored. If a test goes red and the
game still plays the same, delete or fix the test.

## Where tests run

| Runner | Command | Use it for |
| --- | --- | --- |
| Native GLuaTest | `lua/tests/ace/*.lua`, run in CI on a real GMod server | anything that needs entities, hooks or GMod APIs |
| LuaJIT | `python tests/run_luajit_tests.py .` | ACE logic that can run outside GMod |
| Python | `python -m unittest discover -s tests/python -p 'test_*.py'` | load breakage a server can't see: missing files, client code, duplicate IDs |

Prefer a native test. Use LuaJIT or Python only when the native server can't observe the
failure.

`tests/gluatest_overrides/lua/autorun/ace_gluatest_guard.lua` fails the native run if any
file in `lua/tests/ace/` never ran, or if any server Lua error happens while the tests run.

## Keeping tests from failing on their own

A test must not go red because of a refactor, a new feature, new content, or another addon.

- **Check that the game survives, not how it works.** Ask "does it stop, does it error, does
  the thing still happen?", not "does this function return these values?" For example,
  `live_fire.lua` fires a real tank into layered armor and only checks that every shell and its
  spall stop, the target is hit, the tank isn't, and nothing errors. It never looks at spall
  itself. The shape of the result doesn't matter as long as the game doesn't break.
- **Watch for errors everywhere.** The guard fails the run on any server Lua error while tests
  run. `Lib.errorMark()` and `Lib.errorsSince()` let one case check its own window.
- **Use what players and other addons already depend on.** Saved dupe fields and class names,
  wire inputs and outputs, E2/Starfall-visible fields, and hooks named by event. Changing those
  breaks players anyway. Avoid internal helpers, hook identifiers, and file locations.
- **Make parts the way a paste does.** `lua/tests/ace/lib/dupe.lua` builds entities from saved
  dupe fields through the class's dupe registration, and picks content from the live registries,
  preferring a named part but falling back to any part that fits.
- **No exact numbers.** Use extremes ("a helmet stops a pistol
  round") so balance changes don't trip tests.
- **LuaJIT tests boot real ACE.** `tests/lua/gmod_env.lua` stands in for the GMod server: it loads
  ACE through `autorun/` like a server does, understands GMod's Lua syntax (`continue`, `!=`,
  `&&`), gives GMod enums numbers, and turns any other GMod or addon API into a harmless
  placeholder. Call `Env.boot()` and use ACE's real functions; never cut a function out of a file
  by searching its text.

## Writing a native test

One file per area, short named cases, and clean up whatever you spawn:

```lua
return {
	groupName = "ACE racks",
	beforeEach = function(State) State.Entities = {} end,
	afterEach = function(State)
		for _, Ent in ipairs(State.Entities) do
			if IsValid(Ent) then Ent:Remove() end
		end
	end,
	cases = {
		{
			name = "a rack loads a missile from linked ammo",
			func = function(State)
				-- spawn, act, then expect the thing a player would see
			end,
		},
	},
}
```

Name each case after what a player would notice if it broke. See
[GLuaTest](https://github.com/CFC-Servers/GLuaTest#writing-tests) for the expectation API.
