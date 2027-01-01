# Contributing to ACE

ACE is maintained by a small volunteer team, so keep pull requests easy to review.

- Discord: https://discord.gg/Y8aEYU6 — discuss non-trivial changes first
- Wiki: https://acegmod.com/wiki
- Issues: https://github.com/ACE-Project-Team/ArmoredCombatExtended/issues

## Workflow

- Branch off `dev` and open PRs against `dev` (not `master`).
- One issue, or a closely related set, per PR. Split unrelated work.
- Say what changed, why, and how you verified it — in your own words.
- Gameplay changes (damage, penetration, mobility, cost) need before/after numbers or a repro.

## Code style

Follow the [ACE style guide](https://acegmod.com/wiki/general-coding-and-style-guidelines) and
the [CFC GLua guidelines](https://github.com/CFC-Servers/cfc_glua_style_guidelines) it builds
on. Lint rules live in [`.glualint.json`](.glualint.json) and are enforced by CI. Use LF line
endings and keep diffs free of unrelated whitespace changes.

## Documenting code (LDoc)

Public functions you add or change (on `ACE.` / `ACF.`, or entity/SWEP methods) get an
[LDoc](https://stevedonovan.github.io/ldoc/) `---` doc-comment:

```lua
--- Computes kinetic penetration for a projectile impact.
-- @param velocity number Impact speed in source units/s.
-- @param mass number Projectile mass in kg.
-- @return number Penetration depth in mm RHA.
function ACE.CalcPenetration( velocity, mass )
```

Summary line, then `@param name type description` per argument and `@return type description`.
Keep annotations truthful; document what you touch rather than backfilling everything.

## Large-world coordinates

ACE supports large-coordinate builds such as GMX through the engine's vector,
trace, and networking surface rather than addon-specific `if gmx` branches.
When writing position code:

- Never hardcode the stock ±2^14 coordinate limit as a world boundary. Use
  `ACE.GetWorldBounds()` for world lifetime checks. When the coordinate-space
  limit itself is needed, read `MIN_COORD_FLOAT`/`MAX_COORD_FLOAT` with the
  stock ±2^14 fallback. Never write those globals.
- Send world positions with `net.WriteVector`/`net.ReadVector`; do not split them
  into `net.WriteFloat` component triplets.
- Prefer existing vector and trace APIs over custom position packing. Large-world
  builds are responsible for making those stock APIs carry full precision.

## Large-world gameplay tuning

Coordinate compatibility and gameplay balance are separate concerns. ACE's
gameplay tuning is controlled by `ace_largeworld_mode`: `0` disables it, `1`
enables it automatically when extended coordinates are active, and `2` forces it
on for testing. Do not branch on a `gmx` table or use large-world mode for
coordinate math; use it only to select balance data.

Definitions may add a `largeworld` table containing large-world replacements for
ordinary definition keys:

```lua
round = {
    thrust = 10,
    largeworld = {
        thrust = 20,
        irseekrange = 10000,
    },
}
```

Large-world values form their own precedence layer and are resolved before
stock values: round override, weapon override, class override, then round,
weapon, and class stock values. A class-level realistic default therefore
applies even when the weapon has a compressed stock value; use a round- or
weapon-level override when that munition needs a different realistic value.

Overrides use the same units as the base key unless documented otherwise:

| Key | Unit |
| --- | --- |
| `irseekrange`, `irheatrange`, `radarseekrange` | meters |
| `terrainlookahead`, `wirelength` | meters |
| search/tracking radar `maxrange`, `missilemaxrange`, `burnthrough` | meters |
| search/tracking radar `inaccuracy` | positional error ratio (meters of error per meter of range) |
| antimissile radar `range` | source units, matching its stock definition |
| gun-class `spread` | degrees |
| tracking radar `offborefactor` | dimensionless multiplier |

Prefer source-backed real-world values where they are available, with a concise
source citation in an inline comment. When sources publish performance outcomes
but not the parameters ACE needs, effective values may be derived from those
outcomes; identify them as fits or derived values and cite the performance
anchors used. Do not present derived values as directly published specifications.
When neither a source nor a defensible derivation exists, omit the override
rather than inventing one. Stock behavior must remain unchanged when large-world
tuning is disabled. Overrides are generally read when an entity is spawned or a
missile is launched; changing the mode does not retrofit existing entities.

## Testing

| What | Command / where |
|------|-----------------|
| Lint (glualint) | CI `.github/workflows/glualint.yml`, config `.glualint.json` |
| Native GMod tests | GLuaTest specs in `lua/tests/ace/*.lua`, run in CI on a real server |
| LuaJIT tests | `python tests/run_luajit_tests.py .` |
| Python load checks | `python -m unittest discover -s tests/python -p 'test_*.py'` |

Tests only cover things a player would notice as broken; see [`tests/README.md`](tests/README.md)
before adding one. Prefer a GLuaTest spec in `lua/tests/ace/`.

## AI-assisted Contributions

AI tools may be used as coding tools, but they must not replace the author's own understanding or judgment.

Authors must:

- Be honest and disclose when AI tools were used.
- Use AI only to help with coding. PR text and replies must be written by the author; maintainers need to be talking to the contributor, not an AI toolchain.
- Understand the submitted code well enough to explain it, justify it, audit it for side effects, and make requested changes themselves.
- Make requested changes that actually fix the problem, rather than blindly resubmitting tool output.
- Keep each contribution focused on one issue or a closely related set of issues per PR. Large all-in-one PRs are not accepted when AI is doing the coding.

AI use does not relax ACE's style, cleanliness, or review requirements. Slop is slop regardless of how it was made.

Maintainers are not LLM code auditors. Breaking these rules, or giving maintainers reason to believe they are being broken, may result in a repository ban.

If you develop with an agent, see [`AGENTS.md`](AGENTS.md).
