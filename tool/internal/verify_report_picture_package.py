"""Check the selected EQR implementation in the final mobile application."""
import hashlib
import json
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

REPORT_ASSETS = {
    **{name: f"fonts/{name}" for name in (
        "mplus-2p-bold.ttf", "GenShinGothic-Bold.ttf", "NotoSansTC-Black.ttf"
    )},
    "third-party-notices.txt": "third-party-notices.txt",
    "rust-library-copyright.html": "COPYRIGHT-library.html",
}
BASEMAP = "d15da3febf0202b267481cecf179dfdffc9ff8fa89e48352a51ce22ffde511ca"


def check(condition, message):
    if not condition:
        raise ValueError(message)


def run(*args):
    return subprocess.check_output(args, text=True)


def check_assets(read, expected):
    for name, source in REPORT_ASSETS.items():
        check(
            hashlib.sha256(read(name)).hexdigest() == expected[source],
            f"Packaged report asset differs from the manifest: {name}",
        )
    for notice in ("OFL.txt", "README.md"):
        check(read(notice) == (Path("assets/fonts/report") / notice).read_bytes(),
              f"Packaged font notice differs from DPIP source: {notice}")


def approved_manifest(contents, revision, tree, digest, profile):
    check(hashlib.sha256(contents).hexdigest() == digest, "Unapproved renderer manifest")
    manifest = json.loads(contents)
    check(manifest["source_commit"] == revision, "Wrong renderer source revision")
    check(manifest["source_tree"] == tree, "Wrong renderer source tree")
    check(manifest["profile"] == profile in {"production", "qa"}, "Invalid renderer profile")
    check(manifest["abi_version"] == "0x00010004", "Wrong renderer ABI")
    mask, exports = ("0x1f1f", 13) if profile == "qa" else ("0xf1f", 11)
    check(manifest["capability_mask"] == mask, "Wrong capability mask")
    check(len(manifest["symbols"]) == exports, "Wrong renderer symbol count")
    check(manifest["source_assets_sha256"]["data/basemap.bin"] == BASEMAP, "Wrong embedded basemap")
    return manifest


def stage_production(candidate, trusted, root, revision, tree, digest):
    # The independently pinned manifest binds the exact ELF and XCFramework
    # bytes inspected by the upstream verifier on the reviewed source tree.
    # Runners can check that identity without access to the Rust checkout.
    check(candidate.is_dir() and not candidate.is_symlink(), "Missing production renderer package")
    candidate = candidate.resolve()
    check(candidate not in trusted.parents, "Trusted manifest must be outside the package")
    root.mkdir(parents=True, exist_ok=True)
    check(candidate != root and candidate not in root.parents and root not in candidate.parents,
          "Renderer input and stage must be separate")
    contents = trusted.read_bytes()
    manifest = approved_manifest(contents, revision, tree, digest, "production")
    expected = manifest["files_sha256"]
    destination = root / "production"
    with tempfile.TemporaryDirectory(dir=root, prefix=".eqr-stage-") as directory:
        snapshot = Path(directory) / "production"
        shutil.copytree(candidate, snapshot, symlinks=True)
        files = set()
        for path in snapshot.rglob("*"):
            check(not path.is_symlink(), f"Unexpected symlink in renderer package: {path.name}")
            if path.is_file():
                files.add(path.relative_to(snapshot).as_posix())
        check(files == set(expected) | {"manifest.json"}, "Unexpected renderer package inventory")
        check((snapshot / "manifest.json").read_bytes() == contents, "Package and trusted manifests differ")
        for path, sha256 in expected.items():
            with (snapshot / path).open("rb") as file:
                matches = hashlib.file_digest(file, "sha256").hexdigest() == sha256
            check(matches, f"Renderer artifact hash mismatch: {path}")
        destination.mkdir()
        try:
            snapshot.rename(destination)
        except OSError:
            destination.rmdir()
            raise
    print(f"Verified production renderer {revision} ({digest}) at {destination}")


def check_ios(app, link_map, stage, manifest):
    metadata = plistlib.loads((app / "Info.plist").read_bytes())
    executable = app / metadata["CFBundleExecutable"]
    subprocess.run(["codesign", "--verify", "--strict", str(app)], check=True)
    expected = set(manifest["symbols"])
    exports = run("xcrun", "dyld_info", "-exports", executable)
    actual = set(re.findall(r"\b_(eqr_\w+)\b", exports))
    check(actual == expected,
          f"Wrong Mach-O exports: missing {sorted(expected - actual)}, unexpected {sorted(actual - expected)}")
    stem = "libeq_report_pic_story_qa" if manifest["profile"] == "qa" else "libeq_report_pic"
    roots = set(re.findall(r"\s(/[^\n]+libeq_report_pic\w*\.a)\(", link_map.read_text(errors="replace")))
    check(len(roots) == 1, f"Expected one renderer archive in link map, found {roots}")
    archive = Path(roots.pop())
    check(archive.name == stem + ".a", f"Wrong linked archive: {archive}")
    relative = archive.relative_to(stage)
    platform = metadata["DTPlatformName"]
    check(platform in {"iphoneos", "iphonesimulator"}, f"Unexpected iOS platform: {platform}")
    sdk_slice = "ios-arm64" if platform == "iphoneos" else "ios-arm64_x86_64-simulator"
    check(relative.parent.name == sdk_slice, f"Wrong linked XCFramework slice: {relative}")
    architectures = set(run("xcrun", "lipo", "-archs", executable).split())
    allowed = {"arm64"} if platform == "iphoneos" else {"arm64", "x86_64"}
    check(bool(architectures) and architectures <= allowed, f"Wrong iOS architectures: {architectures}")
    check(
        hashlib.sha256(archive.read_bytes()).hexdigest() == manifest["files_sha256"][relative.as_posix()],
        "Linked archive differs from its verified stage",
    )
    fonts = app / "Frameworks/App.framework/flutter_assets/assets/fonts/report"
    check_assets(lambda name: (fonts / name).read_bytes(), manifest["files_sha256"])
    return f"{executable}, {platform} {', '.join(sorted(architectures))}, {len(expected)} exports, {relative}"


def check_android(artifact, inspection, manifest, *, bundle=False):
    stem = "libeq_report_pic_story_qa" if manifest["profile"] == "qa" else "libeq_report_pic"
    module = "base/" if bundle else ""
    expected_libraries = {
        f"{module}lib/{abi}/{stem}.so" for abi in ("arm64-v8a", "x86_64")
    }
    with zipfile.ZipFile(artifact) as package:
        names = package.namelist()
        check(len(names) == len(set(names)), "Duplicate Android ZIP entries")
        libraries = sorted(name for name in names if re.search(r"(?:^|/)libeq_report_pic[^/]*\.so$", name))
        check(set(libraries) == expected_libraries, f"Unexpected Android renderer libraries: {libraries}")
        for library in libraries:
            _, abi, name = library.removeprefix(module).split("/")
            expected = manifest["files_sha256"][f"android/{abi}/{name}"]
            actual = hashlib.sha256(package.read(library)).hexdigest()
            check(actual == expected, f"Unexpected ELF: {library}")
            if not bundle:
                check(package.getinfo(library).compress_type == zipfile.ZIP_STORED, f"Compressed ELF: {library}")
        prefix = f"{module}assets/flutter_assets/assets/fonts/report/"
        check_assets(lambda name: package.read(prefix + name), manifest["files_sha256"])
    if bundle:
        config = run("java", "-jar", inspection, "dump", "config", f"--bundle={artifact}")
        check(re.search(r'(?:"alignment"|\balignment)\s*:\s*"?PAGE_ALIGNMENT_16K\b', config),
              "The AAB does not request 16 KiB page alignment")
        alignment = "PAGE_ALIGNMENT_16K"
    else:
        subprocess.run([inspection, "-c", "-P", "16", "4", artifact], check=True)
        alignment = "zipalign -P 16 OK"
    return f"{artifact}, {', '.join(libraries)}, {alignment}"


if __name__ == "__main__":
    platform, artifact, directory, inspection, revision, tree, digest = sys.argv[1:]
    if platform == "stage-production":
        stage_production(Path(artifact).absolute(), Path(inspection).resolve(),
                         Path(directory).resolve(), revision, tree, digest)
        sys.exit(0)
    stage = Path(directory).resolve()
    manifest = approved_manifest((stage / "manifest.json").read_bytes(),
                                 revision, tree, digest, stage.name)
    if platform == "ios":
        result = check_ios(Path(artifact), Path(inspection), stage, manifest)
    else:
        result = check_android(Path(artifact), Path(inspection), manifest, bundle=platform == "aab")
    print(f'{platform} {stage.name} {revision}: {result}')
