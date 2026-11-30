import os
import plistlib
import re
import subprocess
from zipfile import ZipFile


ARCHIVE = "docs/Slay-the-Spire-2-Trainer-Mac.zip"
INFO_PLIST = "Slay the Spire 2 Trainer.app/Contents/Info.plist"
VERSION = r"(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)"


def main():
    repo = os.environ["GITHUB_REPOSITORY"]
    commit = os.environ["GITHUB_SHA"]
    with ZipFile(ARCHIVE) as archive:
        invalid_entry = archive.testzip()
        if invalid_entry is not None:
            raise SystemExit(f"Corrupt ZIP entry: {invalid_entry}")
        info = plistlib.loads(archive.read(INFO_PLIST))
    version = info.get("CFBundleShortVersionString") if isinstance(info, dict) else None
    if not isinstance(version, str) or not re.fullmatch(VERSION, version):
        raise SystemExit(f"Expected an X.Y.Z version in the ZIP's Info.plist, got {version!r}.")
    tag = f"v{version}"

    published_tags = subprocess.check_output([
        "gh", "api", "--paginate", f"repos/{repo}/releases",
        "--jq", ".[] | select(.draft == false) | .tag_name",
    ], text=True).splitlines()
    published_versions = [
        tuple(map(int, name[1:].split(".")))
        for name in published_tags if re.fullmatch(rf"v{VERSION}", name)
    ]
    if published_versions and tuple(map(int, version.split("."))) <= max(published_versions):
        print(f"{tag} is already published or older than a published version.")
        return

    ref = f"refs/tags/{tag}"
    remote_tags = subprocess.check_output(
        ["git", "ls-remote", "--tags", "origin", ref, f"{ref}^{{}}"], text=True,
    ).splitlines()
    refs = {name: sha for sha, name in map(str.split, remote_tags)}
    if refs.get(f"{ref}^{{}}", refs.get(ref, commit)) != commit:
        raise SystemExit(f"Existing tag {tag} points to a different commit.")

    subprocess.run([
        "gh", "release", "create", tag, ARCHIVE, "--repo", repo, "--target", commit,
        "--title", f"Trainer {tag}", "--generate-notes", "--latest",
    ], check=True)


if __name__ == "__main__":
    main()
