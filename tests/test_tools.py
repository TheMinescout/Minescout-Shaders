import os
import sys
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))

import benchmark  # noqa: E402
import gpu_report  # noqa: E402


class BenchmarkTest(unittest.TestCase):
    def write_csv(self, text):
        handle = tempfile.NamedTemporaryFile(
            "w", suffix=".csv", delete=False, encoding="utf-8")
        handle.write(text)
        handle.close()
        self.addCleanup(os.unlink, handle.name)
        return handle.name

    def test_loads_frametime_column(self):
        path = self.write_csv("frametime,cpu_load\n16.0,10\n16.0,20\n33.0,30\n")
        self.assertEqual(
            benchmark.load_frame_times(path), [16.0, 16.0, 33.0])

    def test_converts_fps_column(self):
        path = self.write_csv("fps,gpu_load\n60,10\n30,20\n")
        times = benchmark.load_frame_times(path)
        self.assertAlmostEqual(times[0], 1000.0 / 60.0)
        self.assertAlmostEqual(times[1], 1000.0 / 30.0)

    def test_drop_first(self):
        path = self.write_csv("frametime\n1\n2\n3\n4\n")
        self.assertEqual(
            benchmark.load_frame_times(path, drop_first=2), [3.0, 4.0])

    def test_percentile(self):
        self.assertEqual(benchmark.percentile([1, 2, 3, 4, 5], 0.5), 3)
        self.assertEqual(benchmark.percentile([1, 2, 3, 4, 5], 0.0), 1)
        self.assertEqual(benchmark.percentile([1, 2, 3, 4, 5], 1.0), 5)

    def test_summary(self):
        stats = benchmark.summarize([16.0] * 100)
        self.assertEqual(stats["frames"], 100)
        self.assertAlmostEqual(stats["avg_fps"], 62.5)
        self.assertAlmostEqual(stats["avg_frame_ms"], 16.0)
        self.assertAlmostEqual(stats["fps_1pct_low"], 62.5)

    def test_summary_has_a_worse_one_percent_low(self):
        stats = benchmark.summarize([10.0] * 99 + [100.0])
        self.assertLess(stats["fps_1pct_low"], stats["avg_fps"])
        self.assertGreater(stats["p99_frame_ms"], 10.0)

    def test_empty_summary(self):
        stats = benchmark.summarize([])
        self.assertEqual(stats["frames"], 0)
        self.assertEqual(stats["avg_fps"], 0.0)


class GpuReportTest(unittest.TestCase):
    def test_classifies_software_renderers(self):
        self.assertEqual(
            gpu_report.classify_renderer("llvmpipe (LLVM 19.1.7, 256 bits)"),
            "software")
        self.assertEqual(
            gpu_report.classify_renderer("softpipe"), "software")
        self.assertEqual(
            gpu_report.classify_renderer("SwiftShader"), "software")

    def test_classifies_hardware_renderers(self):
        self.assertEqual(
            gpu_report.classify_renderer("AMD Radeon 680M (RADV REMBRANDT)"),
            "hardware")
        self.assertEqual(
            gpu_report.classify_renderer("NVIDIA GeForce RTX 4070"),
            "hardware")

    def test_unknown_renderer(self):
        self.assertEqual(gpu_report.classify_renderer(""), "unknown")

    def test_parse_glxinfo(self):
        fields = gpu_report.parse_glxinfo(
            "OpenGL vendor string: AMD\n"
            "OpenGL renderer string: AMD Radeon 680M\n"
            "OpenGL core profile version string: 4.6\n"
            "Video memory: 4096MB\n")
        self.assertEqual(fields["vendor"], "AMD")
        self.assertEqual(fields["renderer"], "AMD Radeon 680M")
        self.assertEqual(fields["core_version"], "4.6")
        self.assertEqual(fields["video_memory"], "4096MB")

    def test_parse_vulkan(self):
        fields = gpu_report.parse_vulkan(
            "deviceName = AMD Radeon 680M\n"
            "driverName = radv\n"
            "driverInfo = Mesa 25\n"
            "apiVersion = 1.3.0\n")
        self.assertEqual(fields["device"], "AMD Radeon 680M")
        self.assertEqual(fields["driver"], "radv")
        self.assertEqual(fields["api_version"], "1.3.0")


if __name__ == "__main__":
    unittest.main()
