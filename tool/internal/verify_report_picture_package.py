"""Check the earthquake and year-review renderers in the final mobile application."""
import hashlib
import io
import json
import plistlib
import re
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
ROOT = Path(__file__).resolve().parents[2]
NATIVE_ROOT = ROOT / "native/eq_report_pic"
VENDORED = NATIVE_ROOT / "production"
REVIEW = ROOT / "native/dpip_review_pic"
ASSETS = ROOT / "assets/fonts/report"
SUPPLEMENTAL_NOTICES = ("GenShinGothic-OFL.txt", "NotoSansTC-OFL.txt", "README.md")
BASEMAP = "d15da3febf0202b267481cecf179dfdffc9ff8fa89e48352a51ce22ffde511ca"


def check(condition, message):
    if not condition:
        raise ValueError(message)


def run(*args):
    return subprocess.check_output(args, text=True)


def sha256(path):
    with path.open("rb") as stream:
        digest = hashlib.sha256()
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
        return digest.hexdigest()


def check_assets(read, expected):
    for name, source in REPORT_ASSETS.items():
        check(
            hashlib.sha256(read(name)).hexdigest() == expected[source],
            f"Packaged report asset differs from the manifest: {name}",
        )
    for notice in SUPPLEMENTAL_NOTICES:
        check(read(notice) == (ASSETS / notice).read_bytes(),
              f"Packaged font notice differs from DPIP source: {notice}")


def approved_manifest(contents, revision, tree, digest, profile):
    check(hashlib.sha256(contents).hexdigest() == digest, "Unapproved renderer manifest")
    manifest = json.loads(contents)
    check(manifest["source_commit"] == revision, "Wrong renderer source revision")
    check(manifest["source_tree"] == tree, "Wrong renderer source tree")
    check(manifest["profile"] == profile in {"production", "qa"}, "Invalid renderer profile")
    check(manifest["abi_version"] == "0x00010004", "Wrong renderer ABI")
    mask, exports = ("0x3f1f", 13) if profile == "qa" else ("0x2f1f", 11)
    check(manifest["capability_mask"] == mask, "Wrong capability mask")
    check(len(manifest["symbols"]) == exports, "Wrong renderer symbol count")
    check(manifest["source_assets_sha256"]["data/basemap.bin"] == BASEMAP, "Wrong embedded basemap")
    return manifest


def review_hashes():
    """The year-review renderer's files and hashes, from its SHA256SUMS."""
    lines = (REVIEW / "SHA256SUMS").read_text().splitlines()
    return {name: digest for digest, name in (line.split("  ", 1) for line in lines)}


def verify_review():
    expected = review_hashes()
    files = {path.relative_to(REVIEW).as_posix() for path in REVIEW.rglob("*") if not path.is_dir()}
    check(files == set(expected) | {"SHA256SUMS"},
          f"Unexpected year-review renderer files: {sorted(files ^ set(expected) ^ {'SHA256SUMS'})}")
    for name, digest in expected.items():
        check(sha256(REVIEW / name) == digest, f"Year-review renderer hash mismatch: {name}")


def verify_vendored(manifest):
    # Upstream inspected ABI metadata and native symbol inventories on these
    # exact bytes. Validate all manifest files even when building one platform.
    expected = manifest["files_sha256"]
    packaged_assets = set(REPORT_ASSETS.values())
    native_files = set(expected) - packaged_assets
    files = set()
    check(VENDORED.is_dir() and not VENDORED.is_symlink(),
          f"Missing production renderer: {VENDORED}")
    for path in VENDORED.rglob("*"):
        name = path.relative_to(VENDORED).as_posix()
        check(not path.is_symlink(), f"Unexpected renderer symlink: {name}")
        if path.is_file():
            files.add(name)
    check(files == native_files | {"manifest.json"},
          f"Unexpected renderer inventory: missing {sorted(native_files - files)}, "
          f"extra {sorted(files - native_files - {'manifest.json'})}")
    for name in sorted(native_files):
        check(sha256(VENDORED / name) == expected[name],
              f"Renderer artifact hash mismatch: {name}")
    for name in REPORT_ASSETS.keys() | set(SUPPLEMENTAL_NOTICES):
        check(not (ASSETS / name).is_symlink(), f"Unexpected renderer asset symlink: {name}")
    check_assets(lambda name: (ASSETS / name).read_bytes(), expected)
    xcconfig = ROOT / "ios/Flutter/ReportPicture.xcconfig"
    strip_list = ROOT / "ios/Flutter/ReportPictureExports.txt"
    symbols = [f"_{symbol}" for symbol in manifest["symbols"]]
    # The year-review renderer shares the list: `strip` accepts only one.
    listed = [line for line in strip_list.read_text().splitlines() if not line.startswith("_drp_")]
    check(listed == symbols, "Wrong Xcode strip symbol list")
    check(re.findall(r"-Wl,-u,(_eqr_\w+)", xcconfig.read_text()) == symbols,
          "Wrong Xcode renderer linker roots")


def check_ios(app, link_map, stage, manifest, *, signed):
    metadata = plistlib.loads((app / "Info.plist").read_bytes())
    executable = app / metadata["CFBundleExecutable"]
    if signed:
        subprocess.run(["codesign", "--verify", "--strict", str(app)], check=True)
    expected = set(manifest["symbols"])
    exports = run("xcrun", "dyld_info", "-exports", executable)
    actual = set(re.findall(r"\b_(eqr_\w+)\b", exports))
    check(actual == expected,
          f"Wrong Mach-O exports: missing {sorted(expected - actual)}, unexpected {sorted(actual - expected)}")
    review = set(re.findall(r"^_(drp_\w+)$", (ROOT / "ios/Flutter/ReportPictureExports.txt").read_text(), re.M))
    linked = set(re.findall(r"\b_(drp_\w+)\b", exports))
    check(linked == review, f"Wrong year-review renderer exports: {sorted(linked ^ review)}")
    stem = "libeq_report_pic_story_qa" if manifest["profile"] == "qa" else "libeq_report_pic"
    roots = set(re.findall(r"\s(/[^\n]+libeq_report_pic\w*\.a)\(", link_map.read_text(errors="replace")))
    check(len(roots) == 1, f"Expected one renderer archive in link map, found {roots}")
    archive = Path(roots.pop()).resolve()
    check(archive.name == stem + ".a", f"Wrong linked archive: {archive}")
    relative = archive.relative_to(stage)
    review_archives = set(re.findall(r"\s(/[^\n]+libdpip_review_pic\.a)[(\[]", link_map.read_text(errors="replace")))
    check(len(review_archives) == 1, f"Expected one year-review archive in link map, found {review_archives}")
    review_archive = Path(review_archives.pop()).resolve()
    platform = metadata["DTPlatformName"]
    check(platform in {"iphoneos", "iphonesimulator"}, f"Unexpected iOS platform: {platform}")
    sdk_slice = "ios-arm64" if platform == "iphoneos" else "ios-arm64_x86_64-simulator"
    check(relative.parent.name == sdk_slice, f"Wrong linked XCFramework slice: {relative}")
    architectures = set(run("xcrun", "lipo", "-archs", executable).split())
    allowed = {"arm64"} if platform == "iphoneos" else {"arm64", "x86_64"}
    check(bool(architectures) and architectures <= allowed, f"Wrong iOS architectures: {architectures}")
    check(
        sha256(archive) == manifest["files_sha256"][relative.as_posix()],
        "Linked archive differs from its verified stage",
    )
    check(sha256(review_archive) == review_hashes()[f"ios/{sdk_slice}/libdpip_review_pic.a"],
          f"Wrong linked year-review archive: {review_archive}")
    fonts = app / "Frameworks/App.framework/flutter_assets/assets/fonts/report"
    check_assets(lambda name: (fonts / name).read_bytes(), manifest["files_sha256"])
    return f"{executable}, {platform} {', '.join(sorted(architectures))}, {len(expected)} exports, {relative}"


ANDROID_ABIS = ("arm64-v8a", "x86_64")


def check_android_entries(package, manifest, *, abis, module="", assets=False, stored=True):
    stem = "libeq_report_pic_story_qa" if manifest["profile"] == "qa" else "libeq_report_pic"
    expected_libraries = {f"{module}lib/{abi}/{stem}.so" for abi in abis}
    names = package.namelist()
    check(len(names) == len(set(names)), "Duplicate Android ZIP entries")
    libraries = {name for name in names if re.search(r"(?:^|/)libeq_report_pic[^/]*\.so$", name)}
    check(libraries == expected_libraries, f"Unexpected Android renderer libraries: {sorted(libraries)}")
    for library in sorted(libraries):
        _, abi, name = library.removeprefix(module).split("/")
        expected = manifest["files_sha256"][f"android/{abi}/{name}"]
        actual = hashlib.sha256(package.read(library)).hexdigest()
        check(actual == expected, f"Unexpected ELF: {library}")
        if stored:
            check(package.getinfo(library).compress_type == zipfile.ZIP_STORED, f"Compressed ELF: {library}")
    review = {name for name in names if re.search(r"(?:^|/)libdpip_review_pic[^/]*\.so$", name)}
    check(review == {f"{module}lib/{abi}/libdpip_review_pic.so" for abi in abis},
          f"Unexpected Android year-review libraries: {sorted(review)}")
    for library in sorted(review):
        relative = library.removeprefix(f"{module}lib/")
        check(hashlib.sha256(package.read(library)).hexdigest() == review_hashes()[f"android/{relative}"],
              f"Unexpected ELF: {library}")
        if stored:
            check(package.getinfo(library).compress_type == zipfile.ZIP_STORED, f"Compressed ELF: {library}")
    if assets:
        prefix = f"{module}assets/flutter_assets/assets/fonts/report/"
        check_assets(lambda name: package.read(prefix + name), manifest["files_sha256"])
    return ", ".join(sorted(libraries | review))


def check_android(artifact, inspection, manifest, *, bundle=False):
    with zipfile.ZipFile(artifact) as package:
        libraries = check_android_entries(package, manifest, abis=ANDROID_ABIS,
                                          module="base/" if bundle else "", assets=True, stored=not bundle)
    if bundle:
        config = json.loads(run("java", "-jar", inspection, "dump", "config", f"--bundle={artifact}"))
        native = config["optimizations"]["uncompressNativeLibraries"]
        check(native.get("enabled") is True and native.get("alignment") == "PAGE_ALIGNMENT_16K",
              "The AAB does not request uncompressed native libraries with 16 KiB page alignment")
        alignment = "PAGE_ALIGNMENT_16K"
    else:
        subprocess.run([inspection, "-c", "-P", "16", "4", artifact], check=True)
        alignment = "zipalign -P 16 OK"
    return f"{artifact}, {libraries}, {alignment}"


def check_android_splits(artifact, inspection, manifest):
    targets = {"master": (), **{abi.replace("-", "_"): (abi,) for abi in ANDROID_ABIS}}
    split_name = re.compile(r"splits/base-(master|arm64_v8a|x86_64)(_\d+)?\.apk")
    variants = {}
    with zipfile.ZipFile(artifact) as apks, tempfile.TemporaryDirectory(prefix="dpip-eqr-splits-") as directory:
        names = apks.namelist()
        check(len(names) == len(set(names)), "Duplicate bundletool APK entries")
        for name in names:
            if not name.endswith(".apk"):
                continue
            contents = apks.read(name)
            split = split_name.fullmatch(name)
            target = split[1] if split else None
            with zipfile.ZipFile(io.BytesIO(contents)) as package:
                check_android_entries(package, manifest, abis=targets.get(target, ()),
                                      assets=target == "master")
            if split:
                variants.setdefault(split[2], set()).add(target)
                apk = Path(directory) / Path(name).name
                apk.write_bytes(contents)
                subprocess.run([inspection, "-c", "-P", "16", "4", apk], check=True)
    check(variants and all(variant == targets.keys() for variant in variants.values()),
          f"Missing base master or ABI APK splits: {variants}")
    return f"{artifact}, {len(variants)} sets of base master and ABI splits, zipalign -P 16 OK"


def main():
    identity = json.loads((NATIVE_ROOT / "approved.json").read_bytes())
    revision, tree = identity["revision"], identity["tree"]
    command, *args = sys.argv[1:]
    if command == "identity" and not args:
        print(revision, tree, identity["production"], identity["qa"])
        return
    if command == "vendored" and not args:
        manifest = approved_manifest((VENDORED / "manifest.json").read_bytes(),
                                     revision, tree, identity["production"], "production")
        verify_vendored(manifest)
        verify_review()
        print(f"Verified vendored production renderer {revision} and the year-review renderer")
        return

    check(command in {"ios", "ios-unsigned", "android", "aab", "apks"} and len(args) == 3,
          "Expected vendored or {ios|ios-unsigned|android|aab|apks} <app or package> <profile directory> <inspection tool>")
    artifact, directory, inspection = args
    stage = Path(directory).resolve()
    profile = stage.name
    check(profile in {"production", "qa"}, f"Invalid renderer profile: {profile}")
    manifest = approved_manifest((stage / "manifest.json").read_bytes(),
                                 revision, tree, identity[profile], profile)
    if command in {"ios", "ios-unsigned"}:
        result = check_ios(Path(artifact), Path(inspection), stage, manifest, signed=command == "ios")
    elif command == "apks":
        result = check_android_splits(Path(artifact), Path(inspection), manifest)
    else:
        result = check_android(Path(artifact), Path(inspection), manifest, bundle=command == "aab")
    print(f"{command} {profile} {revision}: {result}")


if __name__ == "__main__":
    try:
        main()
    except (KeyError, OSError, ValueError, subprocess.CalledProcessError, zipfile.BadZipFile) as error:
        sys.exit(f"Report renderer verification failed: {error}")
