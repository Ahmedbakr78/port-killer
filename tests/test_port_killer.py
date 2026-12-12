"""Automated tests for Linux Port Killer v1.0.0 and packaging scripts."""

import csv
import json
import os
import re
import signal
import socket
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parent.parent
MAIN_SCRIPT = ROOT_DIR / "port-killer.sh"
INSTALL_SCRIPT = ROOT_DIR / "install.sh"
EMOJI_RE = re.compile(r"[\U0001F300-\U0001FAFF\u2600-\u27BF\u2300-\u23FF]")

GTK_MARKER = "# ======== GTK UI ========"


def _python_source() -> str:
    return MAIN_SCRIPT.read_text(encoding="utf-8")


def load_pure_module():
    """Extract and execute the GTK-free part of the embedded Python module."""
    match = re.search(r"<<'PYEOF'\n(.*?)\n" + re.escape(GTK_MARKER), _python_source(), re.S)
    if not match:
        raise AssertionError("Embedded Python pure-logic block not found in port-killer.sh")
    namespace = {"__name__": "port_killer_pure"}
    exec(compile(match.group(1), str(MAIN_SCRIPT), "exec"), namespace)
    return namespace


def gtk_available() -> bool:
    try:
        import gi
        gi.require_version("Gtk", "3.0")
        from gi.repository import Gtk  # noqa: F401
        return True
    except Exception:
        return False


def load_full_module():
    """Extract and execute the complete embedded Python module (requires GTK)."""
    match = re.search(r"<<'PYEOF'\n(.*?)\nPYEOF", _python_source(), re.S)
    if not match:
        raise AssertionError("Embedded Python block not found in port-killer.sh")
    namespace = {"__name__": "port_killer_embedded"}
    exec(compile(match.group(1), str(MAIN_SCRIPT), "exec"), namespace)
    return namespace


class ShellAndCliTests(unittest.TestCase):
    def test_bash_syntax(self):
        scripts = [MAIN_SCRIPT, INSTALL_SCRIPT]
        scripts += sorted((ROOT_DIR / "packaging").glob("*.sh"))
        for script in scripts:
            res = subprocess.run(["bash", "-n", str(script)], capture_output=True, text=True)
            self.assertEqual(res.returncode, 0, f"{script.name}: {res.stderr}")

    def test_no_emojis_in_app_or_docs(self):
        targets = [
            MAIN_SCRIPT,
            INSTALL_SCRIPT,
            ROOT_DIR / "README.md",
            ROOT_DIR / "CHANGELOG.md",
            ROOT_DIR / "docs" / "USAGE.md",
            ROOT_DIR / "docs" / "ARCHITECTURE.md",
            ROOT_DIR / "docs" / "SAFETY.md",
            ROOT_DIR / "docs" / "PACKAGING.md",
            ROOT_DIR / "docs" / "DEVELOPMENT.md",
            ROOT_DIR / "docs" / "index.html",
        ]
        for path in targets:
            if not path.exists():
                continue
            found = EMOJI_RE.findall(path.read_text(encoding="utf-8"))
            self.assertEqual(found, [], f"Unexpected emojis in {path.name}: {found}")

    def test_cli_help_and_version(self):
        res = subprocess.run([str(MAIN_SCRIPT), "--help"], capture_output=True, text=True)
        self.assertEqual(res.returncode, 0, res.stderr)
        self.assertIn("--install", res.stdout)
        self.assertIn("--uninstall", res.stdout)
        self.assertIn("--theme=MODE", res.stdout)
        self.assertIn("--port=PORT", res.stdout)
        self.assertIn("--list", res.stdout)
        self.assertIn("--json", res.stdout)
        self.assertIn("--kill-port=PORT", res.stdout)

        ver = subprocess.run([str(MAIN_SCRIPT), "--version"], capture_output=True, text=True)
        self.assertEqual(ver.returncode, 0, ver.stderr)
        self.assertIn("1.2.0", ver.stdout)

        inst = subprocess.run([str(INSTALL_SCRIPT), "--help"], capture_output=True, text=True)
        self.assertEqual(inst.returncode, 0, inst.stderr)
        self.assertIn("Usage:", inst.stdout)

    def test_cli_rejects_invalid_arguments(self):
        for args in (["--port=notaport"], ["--kill-port=notaport"], ["--theme=neon"], ["--bogus"]):
            res = subprocess.run([str(MAIN_SCRIPT)] + args, capture_output=True, text=True)
            self.assertEqual(res.returncode, 2, f"{args}: {res.stdout}{res.stderr}")

    def test_user_install_and_uninstall_in_temp_home(self):
        with tempfile.TemporaryDirectory() as fake_home:
            env = os.environ.copy()
            env["HOME"] = fake_home

            res_in = subprocess.run(
                [str(MAIN_SCRIPT), "--install"],
                env=env,
                capture_output=True,
                text=True,
            )
            self.assertEqual(res_in.returncode, 0, res_in.stderr)

            bin_path = Path(fake_home) / ".local" / "bin" / "port-killer"
            desktop_path = (
                Path(fake_home)
                / ".local"
                / "share"
                / "applications"
                / "io.github.ahmedbakr78.PortKiller.desktop"
            )
            icon_path = (
                Path(fake_home)
                / ".local"
                / "share"
                / "icons"
                / "hicolor"
                / "512x512"
                / "apps"
                / "io.github.ahmedbakr78.PortKiller.png"
            )
            self.assertTrue(bin_path.is_file() and os.access(bin_path, os.X_OK))
            self.assertTrue(desktop_path.is_file())
            self.assertTrue(icon_path.is_file())
            self.assertIn(str(bin_path), desktop_path.read_text(encoding="utf-8"))

            if subprocess.run(["which", "desktop-file-validate"], capture_output=True).returncode == 0:
                val = subprocess.run(
                    ["desktop-file-validate", str(desktop_path)],
                    capture_output=True,
                    text=True,
                )
                self.assertEqual(val.returncode, 0, val.stdout + val.stderr)

            res_out = subprocess.run(
                [str(MAIN_SCRIPT), "--uninstall"],
                env=env,
                capture_output=True,
                text=True,
            )
            self.assertEqual(res_out.returncode, 0, res_out.stderr)
            self.assertFalse(bin_path.exists())
            self.assertFalse(desktop_path.exists())
            self.assertFalse(icon_path.exists())

    def test_headless_cli_list_json_and_kill(self):
        listener_code = (
            "import socket, time\n"
            "s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)\n"
            "s.bind(('127.0.0.1', 0)); s.listen(5)\n"
            "print(s.getsockname()[1], flush=True)\n"
            "time.sleep(60)\n"
        )
        listener = subprocess.Popen([sys.executable, "-c", listener_code], stdout=subprocess.PIPE, text=True)
        try:
            port = listener.stdout.readline().strip()

            res = subprocess.run(
                [str(MAIN_SCRIPT), "--list", f"--port={port}"],
                capture_output=True, text=True,
            )
            self.assertEqual(res.returncode, 0, res.stderr)
            self.assertIn(port, res.stdout)

            resj = subprocess.run(
                [str(MAIN_SCRIPT), "--json", f"--port={port}"],
                capture_output=True, text=True,
            )
            self.assertEqual(resj.returncode, 0, resj.stderr)
            data = json.loads(resj.stdout)
            self.assertTrue(any(str(item["port"]) == port for item in data))

            resq = subprocess.run(
                [str(MAIN_SCRIPT), "--list", "--query=port:>1", "--tcp"],
                capture_output=True, text=True,
            )
            self.assertEqual(resq.returncode, 0, resq.stderr)

            rescsv = subprocess.run(
                [str(MAIN_SCRIPT), "--csv", f"--port={port}"],
                capture_output=True, text=True,
            )
            self.assertEqual(rescsv.returncode, 0, rescsv.stderr)
            self.assertIn("Port,Protocol", rescsv.stdout)

            resmd = subprocess.run(
                [str(MAIN_SCRIPT), "--markdown", f"--port={port}"],
                capture_output=True, text=True,
            )
            self.assertEqual(resmd.returncode, 0, resmd.stderr)
            self.assertIn("| Port |", resmd.stdout)

            reshtml = subprocess.run(
                [str(MAIN_SCRIPT), "--html", f"--port={port}"],
                capture_output=True, text=True,
            )
            self.assertEqual(reshtml.returncode, 0, reshtml.stderr)
            self.assertIn("<!DOCTYPE html>", reshtml.stdout)

            refused = subprocess.run(
                [str(MAIN_SCRIPT), f"--kill-port={port}"],
                capture_output=True, text=True, stdin=subprocess.DEVNULL,
            )
            self.assertEqual(refused.returncode, 1)
            self.assertIn("--yes", refused.stderr)

            resk = subprocess.run(
                [str(MAIN_SCRIPT), f"--kill-port={port}", "--yes", "--force"],
                capture_output=True, text=True,
            )
            self.assertEqual(resk.returncode, 0, resk.stderr + resk.stdout)
            listener.wait(timeout=5)
            self.assertIsNotNone(listener.poll())
        finally:
            if listener.poll() is None:
                listener.kill()
                listener.wait()
            if listener.stdout is not None:
                listener.stdout.close()

    def test_packaging_metadata(self):
        import xml.etree.ElementTree as ET

        desktop = (ROOT_DIR / "packaging" / "io.github.ahmedbakr78.PortKiller.desktop").read_text(encoding="utf-8")
        self.assertIn("Exec=port-killer", desktop)
        self.assertIn("Icon=io.github.ahmedbakr78.PortKiller", desktop)

        meta_path = ROOT_DIR / "packaging" / "io.github.ahmedbakr78.PortKiller.metainfo.xml"
        root = ET.parse(meta_path).getroot()
        self.assertEqual(root.findtext("id"), "io.github.ahmedbakr78.PortKiller")
        self.assertEqual(root.findtext("name"), "Linux Port Killer")
        self.assertIsNotNone(root.find("releases/release"))

        icon_path = ROOT_DIR / "packaging" / "io.github.ahmedbakr78.PortKiller.png"
        self.assertTrue(icon_path.is_file())
        self.assertGreater(icon_path.stat().st_size, 1000)


class PureLogicTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.mod = load_pure_module()

    def test_address_decoding(self):
        decode = self.mod["decode_proc_address"]
        self.assertEqual(decode("0100007F", socket.AF_INET), "127.0.0.1")
        self.assertEqual(decode("00000000", socket.AF_INET), "0.0.0.0")
        self.assertEqual(decode("0201A8C0", socket.AF_INET), "192.168.1.2")
        self.assertEqual(decode("00000000000000000000000001000000", socket.AF_INET6), "::1")
        self.assertEqual(decode("00000000000000000000000000000000", socket.AF_INET6), "::")

    def test_socket_state_helpers(self):
        label = self.mod["socket_state_label"]
        listening = self.mod["is_listening_socket"]
        self.assertEqual(label("tcp", "0A"), "LISTEN")
        self.assertEqual(label("tcp", "01"), "ESTABLISHED")
        self.assertEqual(label("udp", "07"), "LISTEN")
        self.assertEqual(label("udp", "01"), "ESTABLISHED")
        self.assertTrue(listening("tcp", "0A"))
        self.assertFalse(listening("tcp", "01"))
        self.assertTrue(listening("udp", "07"))
        self.assertFalse(listening("udp6", "01"))

    def test_parse_proc_net_line(self):
        parse = self.mod["parse_proc_net_line"]
        line = (
            "   0: 0100007F:1F90 00000000:0000 0A 00000000:00000000 "
            "00:00000000 00000000  1000        0 123456 1 0000000000000000 100 0 0 10 0"
        )
        sock = parse(line, "tcp", socket.AF_INET)
        self.assertIsNotNone(sock)
        self.assertEqual(sock.local_addr, "127.0.0.1")
        self.assertEqual(sock.local_port, 8080)
        self.assertEqual(sock.proto, "tcp")
        self.assertEqual(sock.state_label, "LISTEN")
        self.assertTrue(sock.is_listening)
        self.assertEqual(sock.uid, 1000)
        self.assertEqual(sock.inode, 123456)
        self.assertEqual(sock.user, self.mod["user_name"](1000))

        header = parse("  sl  local_address rem_address   st tx_queue rx_queue tr tm->when retrnsmt   uid  timeout inode", "tcp", socket.AF_INET)
        self.assertIsNone(header)
        self.assertIsNone(parse("garbage", "tcp", socket.AF_INET))

    def test_live_proc_socket_tables(self):
        socks = self.mod["read_all_sockets"]()
        self.assertIsInstance(socks, list)
        for sock in socks:
            self.assertGreater(sock.inode, 0)
            self.assertTrue(sock.proto.startswith(("tcp", "udp")))
            self.assertGreaterEqual(sock.local_port, 0)

    def test_helpers_and_formatting(self):
        self.assertEqual(
            self.mod["systemd_unescape"](r"org.gnome.Evolution\x2dalarm\x2dnotify"),
            "org.gnome.Evolution-alarm-notify",
        )
        self.assertEqual(self.mod["format_memory"](512), "512 KB")
        self.assertEqual(self.mod["format_memory"](2048), "2.0 MB")
        self.assertEqual(self.mod["format_memory"](2 * 1024 * 1024), "2.00 GB")
        self.assertEqual(self.mod["format_duration"](42), "42s")
        self.assertEqual(self.mod["format_duration"](125), "2m 05s")
        self.assertEqual(self.mod["format_duration"](3665), "1h 01m")
        self.assertEqual(self.mod["format_duration"](90000), "1d 1h")
        self.assertEqual(self.mod["endpoint_text"]("127.0.0.1", 80), "127.0.0.1:80")
        self.assertEqual(self.mod["endpoint_text"]("::1", 80), "[::1]:80")

    def test_service_lookup(self):
        service_name = self.mod["service_name"]
        try:
            expected = socket.getservbyport(8080, "tcp")
        except OSError:
            expected = ""
        self.assertEqual(service_name(8080, "tcp"), expected)

    def test_parse_cgroup_app(self):
        parse = self.mod["parse_cgroup_app"]
        self.assertEqual(
            parse("0::/user.slice/user-1000.slice/user@1000.service/app.slice/app-flatpak-ca.andyholmes.Valent-986597901.scope"),
            "ca.andyholmes.Valent",
        )
        self.assertEqual(
            parse("0::/user.slice/user-1000.slice/user@1000.service/app.slice/app-gnome-org.gnome.Software-2850.scope"),
            "org.gnome.Software",
        )
        self.assertEqual(
            parse("0::/user.slice/user-1000.slice/user@1000.service/app.slice/app-antigravity-5286.scope"),
            "antigravity",
        )
        self.assertEqual(
            parse("0::/user.slice/user-1000.slice/user@1000.service/app.slice/snap.firefox.firefox-1234.scope"),
            "firefox",
        )
        self.assertIsNone(parse("0::/user.slice/user-1000.slice/user@1000.service/init.scope"))

    def _sample_data(self):
        SocketInfo = self.mod["SocketInfo"]
        ProcessInfo = self.mod["ProcessInfo"]

        proc = ProcessInfo(
            pid=101, ppid=1, pgrp=101, state="S", cpu=2.0, rss_kb=2048, threads=4,
            nice=0, uptime_sec=10.0, name="python3", cmd="python3 -m http.server 8080",
            exe_path="/usr/bin/python3", app_id=None, display_name="python3",
            icon_name="application-x-executable", is_critical=False, is_infra=False,
            is_ancestor=False, user="tester",
        )
        procs = {101: proc}
        s1 = SocketInfo(
            proto="tcp", family=socket.AF_INET, local_addr="127.0.0.1", local_port=8080,
            remote_addr="0.0.0.0", remote_port=0, state_code="0A", state_label="LISTEN",
            uid=1000, user="tester", inode=111, is_listening=True, pids=(101,),
        )
        s2 = SocketInfo(
            proto="udp", family=socket.AF_INET6, local_addr="::", local_port=5353,
            remote_addr="::", remote_port=0, state_code="07", state_label="LISTEN",
            uid=0, user="root", inode=222, is_listening=True, pids=(),
        )
        s3 = SocketInfo(
            proto="tcp", family=socket.AF_INET, local_addr="10.0.0.5", local_port=50000,
            remote_addr="93.184.216.34", remote_port=443, state_code="01",
            state_label="ESTABLISHED", uid=1000, user="tester", inode=333,
            is_listening=False, pids=(101,),
        )
        return procs, s1, s2, s3

    def test_build_port_rows_synthetic(self):
        build = self.mod["build_port_rows"]
        service_name = self.mod["service_name"]
        procs, s1, s2, s3 = self._sample_data()

        ports = build([s1, s2, s3], procs, "ports")
        self.assertEqual(len(ports), 2)
        row = next(r for r in ports if r.port == 8080)
        self.assertEqual(row.root_pids, (101,))
        self.assertEqual(row.pids, (101,))
        self.assertEqual(row.service, service_name(8080, "tcp"))
        self.assertTrue(row.port_text.startswith("8080"))
        self.assertFalse(row.is_ipv6)
        self.assertEqual(row.socket_state, "LISTEN")

        root_row = next(r for r in ports if r.port == 5353)
        self.assertEqual(root_row.main_pid, 0)
        self.assertEqual(root_row.root_pids, ())
        self.assertEqual(root_row.user, "root")
        self.assertTrue(root_row.is_ipv6)

        apps = build([s1, s2, s3], procs, "apps")
        self.assertEqual(len(apps), 1)
        self.assertEqual(apps[0].root_pids, (101,))

        all_rows = build([s1, s2, s3], procs, "all")
        self.assertEqual(len(all_rows), 3)
        keys = {r.key for r in all_rows}
        self.assertEqual(len(keys), 3)
        established = next(r for r in all_rows if r.socket_state == "ESTABLISHED")
        self.assertEqual(established.port, 50000)

    def test_advanced_query_and_quick_filters(self):
        procs, s1, s2, s3 = self._sample_data()
        rows = self.mod["build_port_rows"]([s1, s2, s3], procs, "ports")
        row = next(r for r in rows if r.port == 8080)
        udp_row = next(r for r in rows if r.port == 5353)

        match = self.mod["match_query"]
        matches = self.mod["row_matches_filters"]

        self.assertTrue(match(row, "port:8080"))
        self.assertTrue(match(row, "port:8000-9000"))
        self.assertTrue(match(row, "port:>=8080"))
        self.assertFalse(match(row, "port:<1024"))
        self.assertTrue(match(row, "pid:101"))
        self.assertFalse(match(row, "pid:999"))
        self.assertTrue(match(row, "user:tester"))
        self.assertTrue(match(row, "proto:tcp"))
        self.assertTrue(match(row, "state:listen"))
        self.assertTrue(match(row, "cmd:http.server"))
        self.assertTrue(match(row, "mem:>1M"))
        self.assertFalse(match(row, "mem:>4M"))
        self.assertTrue(match(row, "cpu:>1"))
        self.assertTrue(match(row, "port:8080 user:tester"))
        self.assertFalse(match(row, "port:8080 user:nobody"))

        self.assertTrue(matches(row, "", "tcp"))
        self.assertFalse(matches(row, "", "udp"))
        self.assertTrue(matches(row, "port:8080", "mine"))
        self.assertFalse(matches(udp_row, "", "mine"))
        self.assertTrue(matches(udp_row, "", "udp"))
        self.assertTrue(matches(udp_row, "port:5353", "ipv6"))

    def test_probe_tcp_port(self):
        listener_code = (
            "import socket, time\n"
            "s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)\n"
            "s.bind(('127.0.0.1', 0)); s.listen(5)\n"
            "print(s.getsockname()[1], flush=True)\n"
            "time.sleep(30)\n"
        )
        child = subprocess.Popen([sys.executable, "-c", listener_code], stdout=subprocess.PIPE, text=True)
        try:
            port = int(child.stdout.readline().strip())
            ok, elapsed, err = self.mod["probe_tcp_port"]("127.0.0.1", port)
            self.assertTrue(ok)
            self.assertEqual(err, "")
            self.assertGreaterEqual(elapsed, 0.0)

            tmp = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
            tmp.bind(("127.0.0.1", 0))
            closed_port = tmp.getsockname()[1]
            tmp.close()
            ok2, _elapsed2, err2 = self.mod["probe_tcp_port"]("127.0.0.1", closed_port, timeout=0.2)
            self.assertFalse(ok2)
            self.assertNotEqual(err2, "")
        finally:
            child.terminate()
            try:
                child.wait(timeout=5)
            except subprocess.TimeoutExpired:
                child.kill()
                child.wait()
            if child.stdout is not None:
                child.stdout.close()

    def test_export_serializers(self):
        procs, s1, s2, _s3 = self._sample_data()
        rows = self.mod["build_port_rows"]([s1, s2], procs, "ports")

        payload = self.mod["rows_to_json_payload"](rows)
        self.assertEqual(len(payload), 2)
        self.assertIn("port", payload[0])
        self.assertIn("pids", payload[0])
        json.dumps(payload)

        matrix = self.mod["rows_to_csv_matrix"](rows)
        self.assertEqual(matrix[0][0], "Port")
        self.assertEqual(len(matrix), 3)

        markdown = self.mod["rows_to_markdown"](rows)
        lines = [line for line in markdown.splitlines() if line.strip()]
        self.assertTrue(lines[0].startswith("| Port |"))
        self.assertEqual(len(lines), 4)

        html_doc = self.mod["rows_to_html"](rows, "Test Snapshot")
        self.assertIn("<!DOCTYPE html>", html_doc)
        self.assertIn("<table>", html_doc)
        self.assertIn("Test Snapshot", html_doc)
        self.assertEqual(html_doc.count("<tr>"), len(rows) + 1)

    def test_browser_url(self):
        browser_url = self.mod["browser_url"]
        self.assertEqual(browser_url(8080, "http-alt"), "http://localhost:8080/")
        self.assertEqual(browser_url(443, "https"), "https://localhost:443/")
        self.assertEqual(browser_url(8443, ""), "https://localhost:8443/")
        self.assertEqual(browser_url(0), "")

    def _make_proc(self, pid: int, ppid: int):
        ProcessInfo = self.mod["ProcessInfo"]
        return ProcessInfo(
            pid=pid, ppid=ppid, pgrp=pid, state="S", cpu=0.0, rss_kb=0, threads=1,
            nice=0, uptime_sec=1.0, name=f"p{pid}", cmd=f"p{pid}", exe_path="",
            app_id=None, display_name=f"p{pid}", icon_name="x", is_critical=False,
            is_infra=False, is_ancestor=False, user="tester",
        )

    def test_collect_descendant_pids(self):
        procs = [self._make_proc(1, 0), self._make_proc(2, 1), self._make_proc(3, 2), self._make_proc(4, 1)]
        result = self.mod["collect_descendant_pids"](procs, [1])
        self.assertEqual(set(result), {1, 2, 3, 4})
        self.assertEqual(result[0], 1)
        self.assertEqual(set(self.mod["collect_descendant_pids"](procs, [2])), {2, 3})

    def test_settings_roundtrip(self):
        mod = self.mod
        with tempfile.TemporaryDirectory() as tmpdir:
            old_dir, old_path = mod["CONFIG_DIR"], mod["SETTINGS_PATH"]
            mod["CONFIG_DIR"] = os.path.join(tmpdir, "port-killer")
            mod["SETTINGS_PATH"] = os.path.join(mod["CONFIG_DIR"], "settings.json")
            try:
                mod["save_settings"]({"theme": "dark", "view": "apps", "refresh_sec": 1})
                loaded = mod["load_settings"]()
                self.assertEqual(loaded["theme"], "dark")
                self.assertEqual(loaded["view"], "apps")
                self.assertEqual(loaded["refresh_sec"], 1)
                self.assertEqual(loaded["inspector"], False)
                self.assertEqual(loaded["animations"], False)
                self.assertEqual(loaded["columns"], {})
            finally:
                mod["CONFIG_DIR"], mod["SETTINGS_PATH"] = old_dir, old_path

    def test_scanner_maps_live_listener_to_pid(self):
        listener_code = (
            "import socket, time\n"
            "s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)\n"
            "s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)\n"
            "s.bind(('127.0.0.1', 0)); s.listen(5)\n"
            "print(s.getsockname()[1], flush=True)\n"
            "time.sleep(60)\n"
        )
        child = subprocess.Popen([sys.executable, "-c", listener_code], stdout=subprocess.PIPE, text=True)
        try:
            port = int(child.stdout.readline().strip())
            scanner = self.mod["PortScanner"]()
            socks, procs, tel = scanner.sample()
            self.assertGreater(tel.mem_total_kb, 0)
            self.assertGreater(tel.ncpus, 0)
            matches = [s for s in socks if s.local_port == port and s.is_listening]
            self.assertTrue(matches, f"listener on {port} not found")
            self.assertIn(child.pid, matches[0].pids)
            self.assertIn(child.pid, procs)
            self.assertTrue(procs[child.pid].cmd)

            rows = self.mod["build_port_rows"](socks, procs, "ports")
            row = next(r for r in rows if r.port == port)
            self.assertEqual(row.root_pids, (child.pid,))
        finally:
            child.terminate()
            try:
                child.wait(timeout=5)
            except subprocess.TimeoutExpired:
                child.kill()
                child.wait()
            if child.stdout is not None:
                child.stdout.close()


def _display_ready() -> bool:
    return bool(os.environ.get("DISPLAY") or os.environ.get("WAYLAND_DISPLAY"))


@unittest.skipUnless(gtk_available() and _display_ready(), "Requires GTK 3 and an active X11 or Wayland display")
class GuiTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.mod = load_full_module()

    @staticmethod
    def _start_listener(sock_type: int):
        code = (
            "import socket, time\n"
            f"s = socket.socket(socket.AF_INET, {int(sock_type)})\n"
            "s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)\n"
            "s.bind(('127.0.0.1', 0))\n"
            + ("s.listen(5)\n" if sock_type == socket.SOCK_STREAM else "")
            + "print(s.getsockname()[1], flush=True)\n"
            "time.sleep(60)\n"
        )
        proc = subprocess.Popen([sys.executable, "-c", code], stdout=subprocess.PIPE, text=True)
        port = int(proc.stdout.readline().strip())
        return proc, port

    def test_css_parses_without_errors(self):
        from gi.repository import Gtk

        css_errors = []
        for css_bytes in (self.mod["LIGHT_CSS"], self.mod["DARK_CSS"]):
            prov = Gtk.CssProvider()
            prov.connect("parsing-error", lambda _p, _s, err: css_errors.append(err.message))
            prov.load_from_data(css_bytes)
        self.assertEqual(css_errors, [], f"CSS parsing errors: {css_errors}")

    def test_window_views_multiselect_pause_export_and_kill(self):
        from gi.repository import Gtk

        p1, port1 = self._start_listener(socket.SOCK_STREAM)
        p2, port2 = self._start_listener(socket.SOCK_DGRAM)
        win = None
        with tempfile.TemporaryDirectory() as tmpdir:
            old_xdg = os.environ.get("XDG_CONFIG_HOME")
            os.environ["XDG_CONFIG_HOME"] = tmpdir
            self.mod["XDG_CONFIG_HOME"] = tmpdir
            self.mod["CONFIG_DIR"] = os.path.join(tmpdir, "port-killer")
            self.mod["SETTINGS_PATH"] = os.path.join(tmpdir, "port-killer", "settings.json")
            try:
                win = self.mod["PortKillerWindow"](start_view="all", start_theme="light")
                win.show_all()
                win._sync_optional_panels()
                while Gtk.events_pending():
                    Gtk.main_iteration()

                self.assertEqual(win.theme_mode, "light")
                self.assertTrue(win.btn_theme_light.get_active())
                win.btn_theme_dark.set_active(True)
                self.assertEqual(win.theme_mode, "dark")
                win.btn_theme_system.set_active(True)
                self.assertEqual(win.theme_mode, "system")
                win.apply_theme("light", persist=False)

                def find_key(pid: int):
                    for key, row in win.rows_by_key.items():
                        if pid in row.pids:
                            return key
                    return None

                k1 = find_key(p1.pid)
                k2 = find_key(p2.pid)
                self.assertIsNotNone(k1)
                self.assertIsNotNone(k2)

                # Toggle one via the checkbox renderer path, the other programmatically.
                sort_iter = win.sort_model.get_iter_first()
                found_path = None
                while sort_iter is not None:
                    if win.sort_model.get_value(sort_iter, win.COL_KEY) == k1:
                        found_path = win.sort_model.get_path(sort_iter).to_string()
                        break
                    sort_iter = win.sort_model.iter_next(sort_iter)
                self.assertIsNotNone(found_path)
                win._on_row_toggled(None, found_path)
                self.assertIn(k1, win.checked_keys)

                win._toggle_row_by_key(k2, checked=True)
                self.assertEqual(win.checked_keys, {k1, k2})
                self.assertEqual(win.kill_btn._btn_label.get_text(), "Kill 2 Ports...")

                # Pause and resume every checked process.
                win.toggle_pause_selected()
                win.refresh_tasks()
                self.assertEqual(win.rows_by_key[k1].state, "T")
                self.assertEqual(win.pause_btn._btn_label.get_text(), "Resume")
                win.toggle_pause_selected()
                win.refresh_tasks()
                self.assertNotEqual(win.rows_by_key[k1].state, "T")

                # Quick filters.
                win.qf_buttons["tcp"].set_active(True)
                visible = win._collect_visible_keys()
                self.assertIn(k1, visible)
                self.assertNotIn(k2, visible)
                win.qf_buttons["udp"].set_active(True)
                visible = win._collect_visible_keys()
                self.assertIn(k2, visible)
                self.assertNotIn(k1, visible)
                win.qf_buttons["all"].set_active(True)

                # View switching.
                win.btn_ports.set_active(True)
                self.assertEqual(win.view_mode, "ports")
                p1_key = next(r.key for r in win.rows_by_key.values() if port1 in [r.port] or p1.pid in r.pids)
                self.assertIn(str(port1), win.rows_by_key[p1_key].port_text)
                win.btn_apps.set_active(True)
                self.assertEqual(win.view_mode, "apps")
                win.btn_all.set_active(True)
                self.assertEqual(win.view_mode, "all")

                # Search.
                win.search_entry.set_text(str(port1))
                self.assertTrue(any(port1 == win.rows_by_key[k].port for k in win._collect_visible_keys()))
                win.search_entry.set_text("")

                # Export.
                csv_path = os.path.join(tmpdir, "ports.csv")
                json_path = os.path.join(tmpdir, "ports.json")
                win.export_snapshot("csv", target_path=csv_path)
                win.export_snapshot("json", target_path=json_path)
                with open(csv_path, newline="", encoding="utf-8") as fh:
                    self.assertGreater(len(list(csv.reader(fh))), 2)
                with open(json_path, encoding="utf-8") as fh:
                    self.assertGreater(len(json.load(fh)), 1)

                # Select-all on visible rows.
                win.set_all_visible_checked(False, clear_all=True)
                self.assertEqual(len(win.checked_keys), 0)
                win.search_entry.set_text(str(port1))
                win.set_all_visible_checked(True)
                self.assertIn(k1, win.checked_keys)
                win.search_entry.set_text("")

                # Signal delivery and liveness detection.
                targets = [win.rows_by_key[k1], win.rows_by_key[k2]]
                sent, errs = self.mod["send_signal_to_pids"](
                    [(r.main_pid, r.name) for r in targets],
                    signal.SIGTERM,
                )
                self.assertEqual(set(sent), {p1.pid, p2.pid})
                self.assertEqual(errs, [])
                p1.wait(timeout=3)
                p2.wait(timeout=3)
                self.assertFalse(self.mod["is_pid_alive"](p1.pid))
                self.assertFalse(self.mod["is_pid_alive"](p2.pid))
            finally:
                if win is not None:
                    win.destroy()
                for proc in (p1, p2):
                    if proc.poll() is None:
                        proc.kill()
                        proc.wait()
                if old_xdg is None:
                    os.environ.pop("XDG_CONFIG_HOME", None)
                else:
                    os.environ["XDG_CONFIG_HOME"] = old_xdg


if __name__ == "__main__":
    unittest.main()
