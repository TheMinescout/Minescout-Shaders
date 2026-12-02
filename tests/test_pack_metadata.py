import os
import subprocess
import sys
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))

import validate  # noqa: E402


class PackMetadataTest(unittest.TestCase):
    def setUp(self):
        self.problems = []
        self.options = validate.collect_options(self.problems)
        self.entries = validate.parse_properties(self.problems)
        self.profiles = validate.parse_profiles(
            self.entries, self.options, self.problems)
        self.screens, self.ui_options = validate.parse_screens(
            self.entries, self.options, self.problems)
        validate.check_sliders(self.entries, self.options, self.problems)
        validate.check_lang(
            self.options, self.screens, self.profiles, self.problems)
        validate.check_usage(self.options, self.problems)

    def test_metadata_is_consistent(self):
        self.assertEqual(self.problems, [])

    def test_five_profiles(self):
        self.assertEqual(
            set(self.profiles),
            {"POTATO", "LOW", "MEDIUM", "HIGH", "ULTRA"})

    def test_every_option_is_exposed_and_read(self):
        self.assertEqual(set(self.options) - self.ui_options, set())
        for option in self.options:
            self.assertTrue(
                any(option in self.profiles[name] for name in self.profiles),
                "%s is not set by any profile" % option)

    def test_profiles_set_every_option(self):
        for name, overrides in self.profiles.items():
            self.assertEqual(
                set(overrides), set(self.options),
                "%s does not set every option" % name)

    def test_shipped_defaults_match_low(self):
        defaults = validate.default_values(self.options)
        low = self.profiles["LOW"]
        for option, value in low.items():
            self.assertEqual(
                defaults[option], value,
                "%s: shipped default %r does not match LOW %r"
                % (option, defaults[option], value))

    def test_potato_is_the_lightest_tier(self):
        potato = self.profiles["POTATO"]
        self.assertFalse(potato["SHADOWS_ENABLED"])
        self.assertFalse(potato["WATER_WAVES"])
        self.assertFalse(potato["WATER_SPECULAR"])
        self.assertFalse(potato["WATER_FOAM"])
        self.assertFalse(potato["STARS"])
        self.assertFalse(potato["FXAA"])
        self.assertFalse(potato["DITHER"])
        self.assertEqual(potato["WATER_REFLECTION"], "0.0")
        self.assertEqual(potato["AO_QUALITY"], "0")
        self.assertEqual(potato["BLOOM_QUALITY"], "0")
        self.assertEqual(potato["SKY_QUALITY"], "1")
        self.assertEqual(potato["TONEMAP"], "1")

    def test_low_keeps_the_forward_shadow_baseline(self):
        low = self.profiles["LOW"]
        self.assertTrue(low["SHADOWS_ENABLED"])
        self.assertTrue(low["WATER_WAVES"])
        self.assertTrue(low["WATER_SPECULAR"])
        self.assertTrue(low["STARS"])
        self.assertEqual(low["AO_QUALITY"], "0")
        self.assertEqual(low["BLOOM_QUALITY"], "0")
        self.assertFalse(low["FXAA"])
        self.assertEqual(low["shadowMapResolution"], "1024")
        self.assertEqual(low["SHADOW_QUALITY"], "2")

    def test_high_and_ultra_add_visible_effects(self):
        high = self.profiles["HIGH"]
        ultra = self.profiles["ULTRA"]
        self.assertEqual(high["AO_QUALITY"], "2")
        self.assertTrue(high["FXAA"])
        self.assertEqual(high["BLOOM_QUALITY"], "1")
        self.assertEqual(ultra["AO_QUALITY"], "2")
        self.assertTrue(ultra["FXAA"])
        self.assertEqual(ultra["BLOOM_QUALITY"], "2")
        self.assertEqual(ultra["SHADOW_QUALITY"], "4")
        self.assertEqual(ultra["shadowMapResolution"], "4096")

    def test_shadow_sampler_is_gated_by_the_profile(self):
        path = os.path.join(ROOT, "shaders", "lib", "shadow.glsl")
        with open(path, encoding="utf-8") as handle:
            source = handle.read()
        gate = source.index("#ifdef SHADOWS_ENABLED")
        sampler = source.index("uniform sampler2D shadowtex0")
        self.assertLess(
            gate, sampler,
            "shadowtex0 must be declared inside #ifdef SHADOWS_ENABLED so "
            "Potato removes the sampler and Iris skips the shadow pass")

    def test_dimension_mirrors_are_current(self):
        result = subprocess.run(
            [sys.executable, os.path.join("tools", "sync_dimensions.py"), "--check"],
            cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_dist_archive_is_current(self):
        result = subprocess.run(
            [sys.executable, os.path.join("tools", "check_pack.py")],
            cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()
