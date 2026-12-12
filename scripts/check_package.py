"""Verify a locally built, unsigned TinyShift beta before copying it out of staging."""
from collections import Counter
import os
from pathlib import Path
import plistlib
import re
import stat
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET

from check_privacy import ASSETS, ROOT, scan_content

SOURCE = ROOT / "Packaging"
INFO = plistlib.loads((SOURCE / "Info.plist").read_bytes())
VERSION = INFO["CFBundleShortVersionString"]
BUILD = INFO["CFBundleVersion"]
MINIMUM = INFO["LSMinimumSystemVersion"]
APP_ID = "com.kyrieoakes.TinyShift"
APP = "TinyShift.app"
COMPONENT = "TinyShift.pkg"
MAIN = f"{APP}/Contents/MacOS/TinyShift"


def require(ok, message):
    if not ok:
        raise ValueError(message)


def run(*args, status=0, cwd=None, diagnostics=False):
    result = subprocess.run(args, cwd=cwd, env=dict(os.environ, LC_ALL="C"), capture_output=True)
    require(result.returncode == status, f"{Path(args[0]).name} returned {result.returncode}")
    output = result.stdout + result.stderr if diagnostics else result.stdout
    return output.decode()


def template(name):
    return ((SOURCE / name).read_text().replace("@VERSION@", VERSION)
            .replace("@BUILD@", BUILD).replace("@MINIMUM@", MINIMUM).encode())


def check_xar(pkg, work):
    toc = work / "toc.xml"
    run("xar", "-f", pkg, "--dump-toc=" + str(toc))
    xml = ET.parse(toc)
    forbidden = {"user", "uid", "group", "gid", "ea", "inode", "deviceno", "signature"}
    require(not any(item.tag in forbidden for item in xml.iter()), "XAR contains private or unexpected metadata")
    require(xml.find("toc/checksum").get("style") == "sha256", "Invalid XAR checksum format")
    expected = ["Distribution", "Resources", "Resources/Welcome.html", "Resources/Conclusion.html",
                COMPONENT, *(COMPONENT + "/" + n for n in ("PackageInfo", "Bom", "Payload", "Scripts"))]
    require(sorted(run("xar", "-tf", pkg).splitlines()) == sorted(expected), "Unexpected XAR entries")
    for item in xml.iter("file"):
        kind = "directory" if item.findtext("name") in ("Resources", COMPONENT) else "file"
        require(item.findtext("type") == kind, "Invalid XAR entry type")
    require("no signature" in run("pkgutil", "--check-signature", pkg, status=1, diagnostics=True).lower(),
            "Expected an unsigned package for the private beta")
    run("xar", "-xf", pkg, COMPONENT + "/Payload", COMPONENT + "/Scripts", cwd=work)


def check_installer(expanded, count):
    for name in ("Welcome.html", "Conclusion.html"):
        require((expanded / "Resources" / name).read_bytes() == template(name), "Unexpected installer text")
    dist = ET.parse(expanded / "Distribution")
    require(dist.find("domains").attrib == {"enable_anywhere": "false", "enable_currentUserHome": "true",
            "enable_localSystem": "false"}, "Installation must be limited to the current account")
    require(dist.find("options").get("hostArchitectures") == "arm64,x86_64"
            and dist.find(".//os-version").get("min") == MINIMUM
            and dist.find(".//must-close/app").get("id") == APP_ID, "Invalid install requirements")
    require({r.get("id") for r in dist.iter("pkg-ref")} == {APP_ID + ".pkg"}
            and dist.find("pkg-ref").get("version") == BUILD
            and dist.findtext("pkg-ref") == "#" + COMPONENT, "Invalid component reference")
    # productbuild adds size estimates and the application version to the last pkg-ref.
    reference = dist.findall("pkg-ref")[-1]
    reference.attrib.pop("installKBytes", None)
    reference.attrib.pop("updateKBytes", None)
    bundle = {"CFBundleShortVersionString": VERSION, "CFBundleVersion": BUILD, "id": APP_ID}
    require(reference.find("bundle-version/bundle").attrib == dict(bundle, path=APP), "Invalid app version")
    reference.remove(reference.find("bundle-version"))
    require(ET.canonicalize(ET.tostring(dist.getroot()), strip_text=True) ==
            ET.canonicalize(template("Distribution.xml"), strip_text=True), "Distribution differs from template")
    info = ET.parse(expanded / COMPONENT / "PackageInfo").getroot()
    require(info.get("identifier") == APP_ID + ".pkg" and info.get("version") == BUILD
            and info.get("install-location") == "/Applications" and info.get("relocatable") == "false"
            and info.find("payload").get("numberOfFiles") == str(count)
            and [b.attrib for b in info.findall("bundle")] == [dict(bundle, path="./" + APP)],
            "Invalid component package")
    for name in ("bundle-version", "upgrade-bundle", "strict-identifier"):
        require([b.attrib for b in info.find(name)] == [{"id": APP_ID}], f"Invalid {name}")
    require(not info.findall("relocate/*") and not info.findall("update-bundle/*")
            and [(s.tag, s.get("file")) for s in info.findall("scripts/*")] == [("preinstall", "./preinstall")],
            "Unexpected installation behavior")


def entries(files):
    # Include every directory and the archive root. No spaces or links in this allowlist.
    result = {"./" + name: (0o100755 if name in (MAIN, "check", "preinstall") else 0o100644)
              for name in files}
    for name in files:
        for parent in Path(name).parents:
            result["." if parent == Path(".") else "./" + str(parent)] = 0o40755
    return result


def check_archive(archive, modes):
    # Inspect both raw CPIOs before pkgutil can fold AppleDouble files back into xattrs.
    remaining = modes.copy()
    for row in run("tar", "--numeric-owner", "-tvf", archive).splitlines():
        fields = row.split()
        mode = remaining.pop(fields[-1], None)
        require(len(fields) == 9 and fields[2:4] == ["0", "0"] and mode
                and fields[0] == stat.filemode(mode), "Unexpected CPIO path, mode or owner")
    require(not remaining, "Missing CPIO entries")


def check_bom(payload, modes):
    rows = run("lsbom", payload.parent / "Bom").splitlines()
    expected = []
    for path, mode in modes.items():
        row = f"{path}\t{mode:o}\t0/0"
        if stat.S_ISREG(mode):
            crc, size, _ = run("cksum", payload / path).split(maxsplit=2)
            row += f"\t{size}\t{crc}"
        expected.append(row)
    require(sorted(rows) == sorted(expected), "BOM paths, permissions or checksums differ")


def check_code(signed, executable):
    run("bash", ROOT / "scripts/check-binary.sh", executable)
    run("codesign", "--verify", "--strict", "--all-architectures", signed)
    require(sorted(run("lipo", "-archs", executable).split()) == ["arm64", "x86_64"], "Not universal")
    versions = run("xcrun", "vtool", "-show-build", executable)
    require(re.findall(r"platform MACOS\s+minos (\S+)", versions) == [MINIMUM] * 2, "Wrong OS target")
    for arch in ("arm64", "x86_64"):
        lines = run("codesign", "-dv", "--verbose=2", "--arch", arch, signed, diagnostics=True).splitlines()
        require("Signature=adhoc" in lines, "Expected ad hoc code signing")


def check(pkg, app, hooks, work):
    require(not pkg.is_symlink() and pkg.is_file() and app.name == APP, "Invalid release inputs")
    check_xar(pkg, work)
    assets = (SOURCE / "Assets.txt").read_text().splitlines()
    resources = {f"{APP}/Contents/Resources/" + ("Completion.wav" if n == "Sound/Completion.wav" else n):
                 ASSETS / n for n in assets}
    payload = {**resources, f"{APP}/Contents/Info.plist": SOURCE / "Info.plist",
               MAIN: None, f"{APP}/Contents/Resources/AppIcon.icns": None,
               f"{APP}/Contents/_CodeSignature/CodeResources": None}
    modes = entries(payload)
    check_archive(work / COMPONENT / "Payload", modes)
    check_archive(work / COMPONENT / "Scripts", entries(["check", "preinstall"]))
    expanded = work / "expanded"
    run("pkgutil", "--expand-full", pkg, expanded)
    component = expanded / COMPONENT
    files = component / "Payload"
    scripts = component / "Scripts"
    counts = Counter()
    for path in expanded.rglob("*"):
        require(not path.is_symlink() and (path.is_dir() or path.is_file()), "Unexpected file type")
        if path.is_file():
            scan_content(path.read_bytes(), counts)
    require(not counts, "Private content detected by release hygiene checks")
    check_installer(expanded, len(modes))
    check_bom(files, modes)
    for path, source in payload.items():
        actual = (files / path).read_bytes()
        require(actual == (app.parent / path).read_bytes(), "Payload differs from the staged app")
        if source:
            require(actual == source.read_bytes(), "Resource differs from the source")
    for name in ("check", "preinstall"):
        require((scripts / name).read_bytes() == (hooks / name).read_bytes(), "Installer hook mismatch")
    require((scripts / "preinstall").read_bytes() == template("preinstall"), "Unexpected preinstall script")
    check_code(files / APP, files / MAIN)
    check_code(scripts / "check", scripts / "check")
    print(f"Verified TinyShift {VERSION} ({BUILD}), {len(resources)} assets, "
          f"current user only, universal macOS {MINIMUM}+, ad hoc app and checks, unsigned PKG.")


if __name__ == "__main__":
    if len(sys.argv) != 4:
        raise SystemExit("Usage: check_package.py <pkg> <staged.app> <hooks>")
    try:
        with tempfile.TemporaryDirectory(prefix="TinyShift.audit.") as tmp:
            check(*(Path(p).absolute() for p in sys.argv[1:]), Path(tmp))
    except ValueError as exc:
        raise SystemExit(f"Package check failed: {exc}") from None
