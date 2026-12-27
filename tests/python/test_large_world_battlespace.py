"""Regression contracts for data-driven large-world gameplay tuning."""

from __future__ import annotations

from pathlib import Path
import re
import unittest


REPO = Path(__file__).resolve().parents[2]
LUA = REPO / "lua"


def simulate_missile(values, sample_times, dt=1 / 66):
    """Simplified straight-line ACE missile kinematics, without gravity or steering losses."""
    time = 0.0
    distance = 0.0
    velocity = values.get("launchkick", 0.0)
    samples = {}
    peak_velocity = velocity

    boost_delay = values.get("boostdelay", 0.0)
    boost_time = values.get("boostertime", 0.0)
    motor_start = boost_delay + boost_time if boost_time > 0 else 0.0
    burn_start = motor_start + values.get("startdelay", 0.0)
    burn_end = burn_start + values.get("burntime", 0.0)
    flight_end = motor_start + values.get("fusetime", 0.0)

    while time < flight_end:
        acceleration = 0.0
        if boost_time > 0 and boost_delay <= time < boost_delay + boost_time:
            acceleration = values.get("boostacceleration", 0.0)
        elif burn_start <= time < burn_end:
            acceleration = values.get("thrust", 0.0)

        velocity += acceleration * dt
        distance += velocity * dt
        velocity -= values.get("dragcoef", 0.0) * velocity * velocity * dt
        peak_velocity = max(peak_velocity, velocity)
        time += dt

        for target in sample_times:
            if target not in samples and time >= target:
                samples[target] = (distance, velocity)

    return samples, (distance, velocity, peak_velocity)


def missile_values(source, gun_id, keys):
    start = source.index(f'ACE.DefineGun("{gun_id}"')
    end = source.find("\nACE.DefineGun(", start + 1)
    gun = source[start:end if end != -1 else len(source)]
    match = re.search(r"largeworld\s*=\s*\{(?P<body>.*?)\n\s*\}", gun, re.S)
    if not match:
        raise AssertionError(f"{gun_id} has no largeworld override")

    override = match.group("body")
    base = gun[:match.start()]
    values = {}
    for key in keys:
        selected = re.search(rf"\b{key}\s*=\s*([0-9.]+)", override) or re.search(rf"\b{key}\s*=\s*([0-9.]+)", base)
        if selected:
            values[key] = float(selected.group(1))
    return values


class LargeWorldBattlespaceTests(unittest.TestCase):
    def test_large_world_mode_is_controllable_and_replicated(self):
        globals_source = (LUA / "autorun" / "acf_globals.lua").read_text(encoding="utf-8")
        shared_source = (LUA / "ace" / "shared" / "sh_ace_functions.lua").read_text(encoding="utf-8")
        settings_source = (LUA / "ace" / "server" / "sv_adminsettings.lua").read_text(encoding="utf-8")

        self.assertIn('CreateConVar("ace_largeworld_mode", 1, FCVAR_ARCHIVE)', globals_source)
        self.assertIn('SetGlobal2Bool("ACE.LargeWorldActive", active)', globals_source)
        self.assertIn("if not ACE.GetLargeWorldMode or not ACE.IsLargeWorldActive then return end", globals_source)
        self.assertIn("function ACE.IsLargeWorldActive()", shared_source)
        self.assertIn("ACE.HasExtendedCoordinateSpace()", shared_source)
        self.assertIn('ace_largeworld_mode = GetConVar("ace_largeworld_mode"):GetFloat()', settings_source)

    def test_definition_getters_prefer_large_world_overrides(self):
        getters = (LUA / "ace" / "shared" / "sh_acfm_getters.lua").read_text(encoding="utf-8")

        self.assertIn("function ACE.GetLargeWorldValue(data, val)", getters)
        self.assertIn("GetLargeWorldOverride(class.round, val, largeWorldActive)", getters)
        self.assertIn("GetLargeWorldOverride(gunClass, val, largeWorldActive)", getters)
        self.assertIn("GetLargeWorldOverride(rackClass, val, largeWorldActive)", getters)

    def test_guidance_range_limits_are_data_driven(self):
        infrared = (LUA / "ace" / "shared" / "guidances" / "d_infrared.lua").read_text(encoding="utf-8")
        radar = (LUA / "ace" / "shared" / "guidances" / "f_radar.lua").read_text(encoding="utf-8")
        terrain = (LUA / "ace" / "shared" / "guidances" / "n_gps_terrain_avoiding.lua").read_text(encoding="utf-8")
        wire = (LUA / "ace" / "shared" / "guidances" / "b_wire.lua").read_text(encoding="utf-8")

        self.assertIn('ACE.GetGunValue(missile.SeekerGunId or missile.BulletData, "irseekrange")', infrared)
        self.assertIn('ACE.GetGunValue(missile.SeekerGunId or missile.BulletData, "irheatrange")', infrared)
        self.assertIn("dist / self.HeatRange", infrared)
        self.assertIn('ACE.GetGunValue(missile.BulletData, "radarseekrange")', radar)
        self.assertIn("if dist > self.MaximumDistance then continue end", radar)
        self.assertIn('ACE.GetGunValue(missile.BulletData, "terrainlookahead")', terrain)
        self.assertIn('ACE.GetGunValue(missile.BulletData, "terrainlookaheadtime")', terrain)
        self.assertIn('ACE.GetGunValue(missile.BulletData, "terrainclearance")', terrain)
        self.assertIn("self.LookaheadDist", terrain)
        self.assertIn('ACE.GetGunValue(missile.BulletData, "wirelength")', wire)
        self.assertIn("self.WireLength = wireLength", wire)

    def test_radar_and_gun_balance_values_are_data_driven(self):
        search = (LUA / "entities" / "ace_searchradar" / "init.lua").read_text(encoding="utf-8")
        tracking = (LUA / "entities" / "ace_trackingradar" / "init.lua").read_text(encoding="utf-8")
        antimissile = (LUA / "entities" / "acf_missileradar" / "init.lua").read_text(encoding="utf-8")
        gun = (LUA / "entities" / "acf_gun" / "init.lua").read_text(encoding="utf-8")

        self.assertIn('ACE.GetLargeWorldValue(radar, "maxrange")', search)
        self.assertIn('ACE.GetLargeWorldValue(radar, "missilemaxrange")', search)
        self.assertIn('ACE.GetLargeWorldValue(radar, "burnthrough")', search)
        self.assertIn("self.RadarInaccuracy * 39.37", search)
        self.assertIn("if MissileDistance > self.MissileMaxRange then continue end", search)
        self.assertIn('ACE.GetLargeWorldValue(radar, "burnthrough")', tracking)
        self.assertIn('ACE.GetLargeWorldValue(radar, "maxrange")', tracking)
        self.assertIn('ACE.GetLargeWorldValue(radar, "missilemaxrange")', tracking)
        self.assertIn('ACE.GetLargeWorldValue(radar, "offborefactor")', tracking)
        self.assertIn("self.RadarInaccuracy * 39.37", tracking)
        self.assertIn("if BaseDistance > self.MaxRange then continue end", tracking)
        self.assertIn("if MissileDistance > self.MissileMaxRange then continue end", tracking)
        self.assertIn('ACE.GetLargeWorldValue(radar, "range")', antimissile)
        self.assertEqual(2, gun.count('ACE.GetGunSpread(ClassData, Stats.calscale)'))

    def test_gun_spread_scales_with_caliber_only_in_large_worlds(self):
        getters = (LUA / "ace" / "shared" / "sh_acfm_getters.lua").read_text(encoding="utf-8")

        self.assertIn("function ACE.GetGunSpread(classData, calscale)", getters)
        self.assertIn('ACE.GetLargeWorldValue(classData, "spread")', getters)
        self.assertIn("calscale ^ (-ACE.GunSpreadCaliberExp)", getters)
        self.assertIn("ResolveLargeWorldActive()", getters)

    def test_directional_antimissile_radar_supports_optional_range(self):
        countermeasures = (LUA / "autorun" / "acf_missile" / "countermeasure" / "cm_globals.lua").read_text(encoding="utf-8")
        behaviours = (LUA / "entities" / "acf_missileradar" / "radar_types_support.lua").read_text(encoding="utf-8")

        self.assertIn("function ACE.Missile_GetMissilesInCone(radar, dir, degs, range)", countermeasures)
        self.assertIn("if pos:DistToSqr(missilePos) > rangeSqr then continue end", countermeasures)
        self.assertIn("self.ConeDegs, self.Range", behaviours)

    def test_radar_large_world_definitions_use_documented_detection_bands(self):
        radar_dir = LUA / "ace" / "shared" / "radars"
        spherical = (radar_dir / "radar_spherical.lua").read_text(encoding="utf-8")
        directional = (radar_dir / "radar_directional.lua").read_text(encoding="utf-8")
        search = (radar_dir / "radar_search.lua").read_text(encoding="utf-8")
        tracking = (radar_dir / "radar_tracking.lua").read_text(encoding="utf-8")

        def has_pair(source, key, value):
            return re.search(rf"\b{key}\s*=\s*{value}\b", source) is not None

        for source in (spherical, directional):
            for value in (157480, 551181, 944882):
                self.assertTrue(has_pair(source, "range", value), f"missing anti-missile range {value}")

        for key, value in (
            ("maxrange", 250000), ("missilemaxrange", 70000),
            ("maxrange", 120000), ("missilemaxrange", 30000),
            ("maxrange", 50000), ("missilemaxrange", 15000),
            ("missilemaxrange", 6000),
        ):
            self.assertTrue(has_pair(search, key, value), f"missing search {key}={value}")

        for key, value in (
            ("maxrange", 300000), ("missilemaxrange", 100000),
            ("maxrange", 80000), ("missilemaxrange", 25000),
            ("maxrange", 25000), ("missilemaxrange", 10000),
        ):
            self.assertTrue(has_pair(tracking, key, value), f"missing tracking {key}={value}")

    def test_shell_spread_large_world_values_are_statistic_aware(self):
        smoothbore = (LUA / "ace" / "shared" / "guns" / "smoothcannon.lua").read_text(encoding="utf-8")
        autocannon = (LUA / "ace" / "shared" / "guns" / "autocannon.lua").read_text(encoding="utf-8")

        self.assertIn("spread = 0.034", smoothbore)
        self.assertIn("0.30 NATO mil", smoothbore)
        self.assertIn("spread = 0.098", autocannon)
        self.assertIn("0.87 NATO mil", autocannon)

    def test_tow_large_world_fit_matches_public_flight_envelope(self):
        atgm = (LUA / "ace" / "shared" / "missiles" / "missile_atgm.lua").read_text(encoding="utf-8")
        values = missile_values(atgm, "BGM-71E ASM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "wirelength",
            "boostacceleration", "boostertime", "startdelay",
        ))

        self.assertAlmostEqual(76.2, values["launchkick"], delta=0.2)
        self.assertAlmostEqual(1.6, values["burntime"], delta=0.01)
        self.assertAlmostEqual(20.5, values["fusetime"], delta=0.01)
        self.assertEqual(3750, values["wirelength"])
        self.assertEqual(0, values["boostacceleration"])
        self.assertEqual(0, values["boostertime"])

        samples, _ = simulate_missile(values, (1.6, 20.5))

        self.assertAlmostEqual(329.184, samples[1.6][1], delta=7.0)
        self.assertAlmostEqual(350, samples[1.6][0], delta=30.0)
        self.assertAlmostEqual(3750, samples[20.5][0], delta=30.0)
        self.assertAlmostEqual(114.3, samples[20.5][1], delta=8.0)

    def test_konkurs_large_world_fit_matches_public_flight_envelope(self):
        atgm = (LUA / "ace" / "shared" / "missiles" / "missile_atgm.lua").read_text(encoding="utf-8")
        values = missile_values(atgm, "9M113 ATGM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "wirelength",
            "boostacceleration", "boostertime", "startdelay",
        ))

        self.assertEqual(4000, values["wirelength"])

        samples, _ = simulate_missile(values, (19.0,))

        self.assertAlmostEqual(4000, samples[19.0][0], delta=80.0)
        self.assertGreaterEqual(values["burntime"], 19.0)

    def test_javelin_large_world_fit_matches_public_flight_envelope(self):
        atgm = (LUA / "ace" / "shared" / "missiles" / "missile_atgm.lua").read_text(encoding="utf-8")
        values = missile_values(atgm, "FGM-148 ASM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef",
            "boostacceleration", "boostertime", "startdelay", "irseekrange",
        ))

        self.assertEqual(2000, values["irseekrange"])
        self.assertAlmostEqual(20.0, values["fusetime"], delta=0.01)

        samples, final = simulate_missile(values, (14.0,))

        self.assertAlmostEqual(2000, samples[14.0][0], delta=50.0)
        self.assertAlmostEqual(300, final[2], delta=15.0)

    def test_hellfire_large_world_fit_matches_public_flight_envelope(self):
        atgm = (LUA / "ace" / "shared" / "missiles" / "missile_atgm.lua").read_text(encoding="utf-8")
        values = missile_values(atgm, "AGM-114 ASM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef",
            "boostacceleration", "boostertime", "startdelay", "radarseekrange",
        ))

        self.assertEqual(8000, values["radarseekrange"])
        self.assertGreaterEqual(values["fusetime"], 21.3)
        self.assertLessEqual(values["burntime"], 3.0)

        samples, final = simulate_missile(values, (21.3,))

        self.assertAlmostEqual(8000, samples[21.3][0], delta=100.0)
        self.assertGreaterEqual(final[2], 440)
        self.assertLessEqual(final[2], 480)

    def test_stinger_large_world_fit_matches_public_flight_envelope(self):
        sam = (LUA / "ace" / "shared" / "missiles" / "missile_sam.lua").read_text(encoding="utf-8")
        values = missile_values(sam, "FIM-92 SAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef",
            "boostacceleration", "boostertime", "boostdelay", "startdelay",
            "irseekrange", "irheatrange",
        ))

        self.assertEqual(4800, values["irseekrange"])
        self.assertEqual(7000, values["irheatrange"])
        self.assertAlmostEqual(17.0, values["boostdelay"] + values["boostertime"] + values["fusetime"], delta=0.05)

        samples, final = simulate_missile(values, (0.45, 2.45, 17.0))

        self.assertAlmostEqual(9.0, samples[0.45][0], delta=0.75)
        self.assertAlmostEqual(745, samples[2.45][1], delta=15.0)
        self.assertGreater(final[0], 7500)
        self.assertGreater(final[1], 250)



    def test_kornet_large_world_fit_matches_public_flight_envelope(self):
        atgm = (LUA / "ace" / "shared" / "missiles" / "missile_atgm.lua").read_text(encoding="utf-8")
        values = missile_values(atgm, "9M133 ASM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        samples, final = simulate_missile(values, (23.0,))

        self.assertAlmostEqual(5500, samples[23.0][0], delta=275.0)
        self.assertAlmostEqual(250, samples[23.0][1], delta=30.0)
        self.assertAlmostEqual(250, final[2], delta=30.0)

    def test_sagger_large_world_fit_matches_public_flight_envelope(self):
        atgm = (LUA / "ace" / "shared" / "missiles" / "missile_atgm.lua").read_text(encoding="utf-8")
        values = missile_values(atgm, "AT-3 ASM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay", "wirelength",
        ))

        self.assertEqual(3000, values["wirelength"])

        samples, _ = simulate_missile(values, (26.0,))

        self.assertAlmostEqual(3000, samples[26.0][0], delta=150.0)

    def test_fleyta_large_world_fit_matches_public_flight_envelope(self):
        atgm = (LUA / "ace" / "shared" / "missiles" / "missile_atgm.lua").read_text(encoding="utf-8")
        values = missile_values(atgm, "AT-2 ASM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        samples, _ = simulate_missile(values, (22.0,))

        self.assertAlmostEqual(3500, samples[22.0][0], delta=175.0)

    def test_spike_lr_large_world_fit_matches_public_flight_envelope(self):
        atgm = (LUA / "ace" / "shared" / "missiles" / "missile_atgm.lua").read_text(encoding="utf-8")
        values = missile_values(atgm, "Spike-LR ASM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay", "irseekrange",
        ))

        self.assertEqual(4000, values["irseekrange"])

        samples, _ = simulate_missile(values, (27.0,))

        self.assertAlmostEqual(4000, samples[27.0][0], delta=200.0)

    def test_kh39_large_world_fit_matches_public_flight_envelope(self):
        atgm = (LUA / "ace" / "shared" / "missiles" / "missile_atgm.lua").read_text(encoding="utf-8")
        values = missile_values(atgm, "Kh-39 LMUR", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay", "irseekrange",
        ))

        self.assertEqual(14500, values["irseekrange"])

        samples, _ = simulate_missile(values, (65.0,))

        self.assertAlmostEqual(14500, samples[65.0][0], delta=725.0)
        self.assertAlmostEqual(225, samples[65.0][1], delta=35.0)

    def test_ataka_large_world_fit_matches_public_flight_envelope(self):
        atgm = (LUA / "ace" / "shared" / "missiles" / "missile_atgm.lua").read_text(encoding="utf-8")
        values = missile_values(atgm, "Ataka ASM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        samples, final = simulate_missile(values, (15.0,))

        self.assertAlmostEqual(6000, samples[15.0][0], delta=300.0)
        self.assertAlmostEqual(550, final[2], delta=30.0)

    def test_vikhr_large_world_fit_matches_public_flight_envelope(self):
        atgm = (LUA / "ace" / "shared" / "missiles" / "missile_atgm.lua").read_text(encoding="utf-8")
        values = missile_values(atgm, "Vikhr ASM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        samples, final = simulate_missile(values, (25.0,))

        self.assertAlmostEqual(10000, samples[25.0][0], delta=500.0)
        self.assertAlmostEqual(610, final[2], delta=30.0)

    def test_mgm166_large_world_fit_matches_public_flight_envelope(self):
        atgm = (LUA / "ace" / "shared" / "missiles" / "missile_atgm.lua").read_text(encoding="utf-8")
        values = missile_values(atgm, "MGM-166", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        samples, final = simulate_missile(values, (4.5,))

        self.assertAlmostEqual(5000, samples[4.5][0], delta=250.0)
        self.assertAlmostEqual(1524, final[2], delta=80.0)

    def test_mim146_large_world_fit_matches_public_flight_envelope(self):
        atgm = (LUA / "ace" / "shared" / "missiles" / "missile_atgm.lua").read_text(encoding="utf-8")
        values = missile_values(atgm, "MIM-146", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        samples, final = simulate_missile(values, (20.0,))

        self.assertAlmostEqual(10000, samples[20.0][0], delta=500.0)
        self.assertAlmostEqual(1020, final[2], delta=60.0)



    def test_mistral_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_sam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "Mistral SAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay", "irseekrange",
        ))

        self.assertAlmostEqual(14, values["fusetime"], delta=0.01)
        self.assertEqual(6500, values["irseekrange"])
        samples, final = simulate_missile(values, (9.0,))

        self.assertAlmostEqual(6000, samples[9.0][0], delta=400.0)

    def test_ty90_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_sam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "TY-90 AAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay", "irseekrange",
        ))

        self.assertEqual(6000, values["irseekrange"])
        samples, final = simulate_missile(values, (11.0,))

        self.assertAlmostEqual(6000, samples[11.0][0], delta=300.0)

    def test_strela1_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_sam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "Strela-1 SAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay", "irseekrange",
        ))

        self.assertEqual(4200, values["irseekrange"])
        samples, final = simulate_missile(values, (10.0,))

        self.assertAlmostEqual(4200, samples[10.0][0], delta=250.0)

    def test_vt1_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_sam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "VT-1 SAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        samples, final = simulate_missile(values, (10.3,))

        self.assertAlmostEqual(8000, samples[10.3][0], delta=400.0)

    def test_ninem311_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_sam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "9M311 SAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        self.assertEqual(0, values["thrust"])
        samples, final = simulate_missile(values, (13.0,))

        self.assertAlmostEqual(8000, samples[13.0][0], delta=400.0)

    def test_ninem331_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_sam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "9M331 SAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        samples, final = simulate_missile(values, (15.0,))

        self.assertAlmostEqual(12000, samples[15.0][0], delta=600.0)

    def test_ninem38m1_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_sam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "9M38M1 SAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        self.assertAlmostEqual(15, values["burntime"], delta=0.01)
        samples, final = simulate_missile(values, (50.0,))

        self.assertAlmostEqual(32000, samples[50.0][0], delta=1600.0)

    def test_five55_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_sam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "5V55 SAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        samples, final = simulate_missile(values, (62.0,))

        self.assertAlmostEqual(75000, samples[62.0][0], delta=3750.0)

    def test_starstreak_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_sam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "StarstreakHVM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        self.assertEqual(8, values["fusetime"])
        self.assertEqual(0, values["thrust"])
        samples, final = simulate_missile(values, (8.0,))

        self.assertAlmostEqual(5500, samples[8.0][0], delta=300.0)


    def test_aim9_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_aam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "AIM-9 AAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay", "irseekrange",
        ))

        self.assertAlmostEqual(5, values["burntime"], delta=0.01)
        self.assertEqual(18000, values["irseekrange"])
        samples, final = simulate_missile(values, (26.0,))

        self.assertAlmostEqual(18000, samples[26.0][0], delta=900.0)

    def test_aim7_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_aam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "AIM-7 AAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay", "radarseekrange",
        ))

        self.assertEqual(70000, values["radarseekrange"])
        samples, final = simulate_missile(values, (60.0,))

        self.assertAlmostEqual(70000, samples[60.0][0], delta=3500.0)

    def test_aim120_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_aam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "AIM-120 AAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay", "radarseekrange",
        ))

        self.assertEqual(90000, values["radarseekrange"])
        samples, final = simulate_missile(values, (70.0,))

        self.assertAlmostEqual(90000, samples[70.0][0], delta=4500.0)

    def test_aim54_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_aam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "AIM-54 AAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay", "radarseekrange",
        ))

        self.assertAlmostEqual(27, values["burntime"], delta=0.01)
        samples, final = simulate_missile(values, (130.0,))

        self.assertAlmostEqual(184000, samples[130.0][0], delta=9200.0)

    def test_magic_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_aam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "Magic AAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay", "irseekrange",
        ))

        samples, final = simulate_missile(values, (20.0,))

        self.assertAlmostEqual(15000, samples[20.0][0], delta=750.0)

    def test_mica_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_aam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "MICA AAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay", "irseekrange",
        ))

        samples, final = simulate_missile(values, (55.0,))

        self.assertAlmostEqual(60000, samples[55.0][0], delta=3000.0)

    def test_meteor_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_aam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "Meteor AAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay", "radarseekrange",
        ))

        self.assertGreaterEqual(values["burntime"], 90)
        samples, final = simulate_missile(values, (110.0,))

        self.assertAlmostEqual(150000, samples[110.0][0], delta=12000.0)

    def test_r60_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_aam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "R-60 AAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay", "irseekrange",
        ))

        self.assertAlmostEqual(23, values["fusetime"], delta=0.01)
        samples, final = simulate_missile(values, (16.0,))

        self.assertAlmostEqual(10000, samples[16.0][0], delta=600.0)

    def test_r73_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_aam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "R-73 AAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay", "irseekrange",
        ))

        samples, final = simulate_missile(values, (37.0,))

        self.assertAlmostEqual(30000, samples[37.0][0], delta=1500.0)

    def test_r77_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_aam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "R-77 AAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay", "radarseekrange",
        ))

        self.assertEqual(80000, values["radarseekrange"])
        samples, final = simulate_missile(values, (65.0,))

        self.assertAlmostEqual(80000, samples[65.0][0], delta=4000.0)

    def test_r27_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_aam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "R-27 AAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay", "radarseekrange",
        ))

        self.assertEqual(60000, values["radarseekrange"])
        samples, final = simulate_missile(values, (50.0,))

        self.assertAlmostEqual(60000, samples[50.0][0], delta=3000.0)

    def test_r33_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_aam.lua").read_text(encoding="utf-8")
        values = missile_values(data, "R-33 AAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay", "radarseekrange",
        ))

        self.assertEqual(120000, values["radarseekrange"])
        samples, final = simulate_missile(values, (85.0,))

        self.assertAlmostEqual(120000, samples[85.0][0], delta=6000.0)


    def test_agm122_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_asm.lua").read_text(encoding="utf-8")
        values = missile_values(data, "AGM-122 ASM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        samples, final = simulate_missile(values, (25.0,))

        self.assertAlmostEqual(16500, samples[25.0][0], delta=900.0)

    def test_agm45_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_asm.lua").read_text(encoding="utf-8")
        values = missile_values(data, "AGM-45 ASM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        samples, final = simulate_missile(values, (85.0,))

        self.assertAlmostEqual(40000, samples[85.0][0], delta=2000.0)

    def test_agm88_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_asm.lua").read_text(encoding="utf-8")
        values = missile_values(data, "AGM-88 ASM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        samples, final = simulate_missile(values, (95.0,))

        self.assertAlmostEqual(80000, samples[95.0][0], delta=4000.0)

    def test_kh31_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_asm.lua").read_text(encoding="utf-8")
        values = missile_values(data, "KH-31 ASM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        self.assertGreaterEqual(values["burntime"], 50)
        samples, final = simulate_missile(values, (110.0,))

        self.assertAlmostEqual(110000, samples[110.0][0], delta=5500.0)

    def test_agm65_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_asm.lua").read_text(encoding="utf-8")
        values = missile_values(data, "AGM-65 ASM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        self.assertAlmostEqual(3.5, values["burntime"], delta=0.01)
        samples, final = simulate_missile(values, (65.0,))

        self.assertAlmostEqual(22000, samples[65.0][0], delta=1600.0)

    def test_as30_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_asm.lua").read_text(encoding="utf-8")
        values = missile_values(data, "AS-30 ASM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        self.assertAlmostEqual(22, values["fusetime"], delta=0.01)
        samples, final = simulate_missile(values, (22.0,))

        self.assertAlmostEqual(11000, samples[22.0][0], delta=550.0)

    def test_kh23_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_asm.lua").read_text(encoding="utf-8")
        values = missile_values(data, "KH-23 ASM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        samples, final = simulate_missile(values, (18.0,))

        self.assertAlmostEqual(10000, samples[18.0][0], delta=500.0)

    def test_kh25_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_asm.lua").read_text(encoding="utf-8")
        values = missile_values(data, "KH-25 ASM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        samples, final = simulate_missile(values, (17.0,))

        self.assertAlmostEqual(10000, samples[17.0][0], delta=500.0)

    def test_kh29_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_asm.lua").read_text(encoding="utf-8")
        values = missile_values(data, "KH-29 ASM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))

        samples, final = simulate_missile(values, (22.0,))

        self.assertAlmostEqual(12000, samples[22.0][0], delta=600.0)


    def test_tomahawk_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_naval.lua").read_text(encoding="utf-8")
        values = missile_values(data, "BGM-109 Tomahawk", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))
        samples, final = simulate_missile(values, (300.0, 6560.0,))

        self.assertAlmostEqual(1600000, samples[6560.0][0], delta=80000.0)
        self.assertAlmostEqual(244, samples[300.0][1], delta=15.0)

    def test_harpoon_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_naval.lua").read_text(encoding="utf-8")
        values = missile_values(data, "AGM-84 Harpoon", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))
        samples, final = simulate_missile(values, (200.0, 430.0,))

        self.assertAlmostEqual(124000, samples[430.0][0], delta=6200.0)
        self.assertAlmostEqual(290, samples[200.0][1], delta=15.0)

    def test_stormshadow_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_naval.lua").read_text(encoding="utf-8")
        values = missile_values(data, "Storm Shadow ASM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))
        samples, final = simulate_missile(values, (450.0, 900.0,))

        self.assertAlmostEqual(244000, samples[900.0][0], delta=12000.0)
        self.assertAlmostEqual(270, samples[450.0][1], delta=20.0)

    def test_kalibr_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_naval.lua").read_text(encoding="utf-8")
        values = missile_values(data, "3M-54 Kalibr", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))
        samples, final = simulate_missile(values, (300.0, 1280.0,))

        self.assertAlmostEqual(300000, samples[1280.0][0], delta=15000.0)
        self.assertAlmostEqual(235, samples[300.0][1], delta=15.0)

    def test_blackshark_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_naval.lua").read_text(encoding="utf-8")
        values = missile_values(data, "Black Shark Torp", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))
        samples, final = simulate_missile(values, (1000.0, 1945.0,))

        self.assertAlmostEqual(50000, samples[1945.0][0], delta=2500.0)
        self.assertAlmostEqual(25.7, samples[1000.0][1], delta=2.0)

    def test_g7a_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_naval.lua").read_text(encoding="utf-8")
        values = missile_values(data, "G7a Torp", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))
        samples, final = simulate_missile(values, (200.0, 388.0,))

        self.assertAlmostEqual(8000, samples[388.0][0], delta=400.0)
        self.assertAlmostEqual(20.6, samples[200.0][1], delta=2.0)

    def test_mk13_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_naval.lua").read_text(encoding="utf-8")
        values = missile_values(data, "Mk13 Torp", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))
        samples, final = simulate_missile(values, (170.0, 333.0,))

        self.assertAlmostEqual(5760, samples[333.0][0], delta=300.0)
        self.assertAlmostEqual(17.2, samples[170.0][1], delta=2.0)

    def test_mk54_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_naval.lua").read_text(encoding="utf-8")
        values = missile_values(data, "Mk54 Torp", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))
        samples, final = simulate_missile(values, (220.0, 440.0,))

        self.assertAlmostEqual(9100, samples[440.0][0], delta=500.0)
        self.assertAlmostEqual(20.6, samples[220.0][1], delta=2.0)

    def test_ninem317me_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_naval.lua").read_text(encoding="utf-8")
        values = missile_values(data, "9M317ME SAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))
        samples, final = simulate_missile(values, (50.0,))

        self.assertAlmostEqual(50000, samples[50.0][0], delta=2500.0)

    def test_scaled_5v55_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_mininaval.lua").read_text(encoding="utf-8")
        values = missile_values(data, "Scaled 5V55 SAM", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))
        samples, final = simulate_missile(values, (62.0,))

        self.assertAlmostEqual(75000, samples[62.0][0], delta=3750.0)

    def test_scaled_tomahawk_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_mininaval.lua").read_text(encoding="utf-8")
        values = missile_values(data, "Scaled BGM-109 Tomahawk", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))
        samples, final = simulate_missile(values, (300.0, 600.0,))

        self.assertAlmostEqual(145000, samples[600.0][0], delta=7000.0)
        self.assertAlmostEqual(244, samples[300.0][1], delta=15.0)


    def test_atacms_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_arty.lua").read_text(encoding="utf-8")
        values = missile_values(data, "ATACMS RA", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))
        samples, final = simulate_missile(values, (370.0,))

        self.assertAlmostEqual(300000, samples[370.0][0], delta=15000.0)

    def test_ninem79_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_arty.lua").read_text(encoding="utf-8")
        values = missile_values(data, "9M79-1", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))
        samples, final = simulate_missile(values, (150.0,))

        self.assertAlmostEqual(120000, samples[150.0][0], delta=6000.0)


    def test_m31_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_arty.lua").read_text(encoding="utf-8")
        values = missile_values(data, "M31 RA", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))
        samples, final = simulate_missile(values, (105.0,))

        self.assertAlmostEqual(84000, samples[105.0][0], delta=4200.0)

    def test_ss40_large_world_fit_matches_public_flight_envelope(self):
        data = (LUA / "ace" / "shared" / "missiles" / "missile_arty.lua").read_text(encoding="utf-8")
        values = missile_values(data, "SS-40 RA", (
            "launchkick", "thrust", "burntime", "fusetime", "dragcoef", "boostacceleration", "boostertime", "startdelay",
        ))
        samples, final = simulate_missile(values, (60.0,))

        self.assertAlmostEqual(35000, samples[60.0][0], delta=1750.0)

if __name__ == "__main__":
    unittest.main()
