"""Publish an existing stable GitHub release ZIP to Requires Level X on CurseForge."""
import argparse
import json
import os
from pathlib import Path
import re
import sys
import urllib.error
import urllib.request
import uuid
import zipfile

API = "https://wow.curseforge.com/api"
PROJECT_ID = 503615
TOC = "!RequiresLevelX/!RequiresLevelX.toc"


def get_metadata(archive, release, version, versions):
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        raise ValueError("Expected a numeric major.minor.patch release tag")
    if release["tagName"] != version or release["isDraft"] or release["isPrerelease"]:
        raise ValueError("Only the requested published stable GitHub release may be uploaded")
    if archive.name != f"RequiresLevelX-{version}.zip":
        raise ValueError("Archive filename does not match release")
    with zipfile.ZipFile(archive) as package:
        toc = package.read(TOC).decode("utf-8-sig").replace("\r\n", "\n")
    match = re.search(r"^## Version:\s*(\S+)\s*$", toc, re.M)
    if not match or match[1] != version:
        raise ValueError("TOC Version does not match the release tag")
    match = re.search(r"^## Interface:\s*([\d, \t]+)$", toc, re.M)
    if not match:
        raise ValueError("Missing or invalid TOC Interface")
    game_ids = []
    for interface in match[1].split(","):
        interface = int(interface.strip())
        major, remainder = divmod(interface, 10000)
        minor, patch = divmod(remainder, 100)
        game_version = f"{major}.{minor}.{patch}"
        ids = {v["id"] for v in versions if v.get("name") == game_version
               and isinstance(v.get("id"), int)}
        if len(ids) != 1:
            raise ValueError(f"CurseForge version {game_version} does not have exactly one matching ID")
        game_ids.extend(ids)
    if not game_ids:
        raise ValueError("No compatible game versions found")
    return {
        "displayName": version,
        "changelog": release.get("body") or f"Requires Level X {version}",
        "changelogType": "markdown",
        "gameVersions": sorted(set(game_ids)),
        "releaseType": "release",
        "isMarkedForManualRelease": False,
    }


class RefuseRedirects(urllib.request.HTTPRedirectHandler):
    """Do not forward the private upload token to redirect targets."""
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def request_json(endpoint, token, body=None, content_type=None):
    headers = {"X-Api-Token": token, "Accept": "application/json"}
    if content_type:
        headers["Content-Type"] = content_type
    request = urllib.request.Request(API + endpoint, data=body, headers=headers)
    opener = urllib.request.build_opener(RefuseRedirects())
    try:
        with opener.open(request, timeout=60) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        # Do not log response content: it may contain private information.
        raise RuntimeError(f"CurseForge {endpoint} returned HTTP {error.code}") from None
    except (urllib.error.URLError, TimeoutError, json.JSONDecodeError):
        raise RuntimeError(f"CurseForge {endpoint} failed or returned invalid JSON") from None


def multipart(archive, metadata):
    boundary = uuid.uuid4().hex
    start = (
        f"--{boundary}\r\n"
        'Content-Disposition: form-data; name="metadata"\r\n\r\n'
        f"{json.dumps(metadata)}\r\n"
        f"--{boundary}\r\n"
        f'Content-Disposition: form-data; name="file"; filename="{archive.name}"\r\n'
        "Content-Type: application/zip\r\n\r\n"
    ).encode()
    return start + archive.read_bytes() + f"\r\n--{boundary}--\r\n".encode(), f"multipart/form-data; boundary={boundary}"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version", required=True)
    parser.add_argument("--archive", required=True, type=Path)
    parser.add_argument("--release-json", required=True, type=Path)
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    token = os.environ.get("CURSEFORGE_API_TOKEN")
    if not token:
        sys.exit("Set the CURSEFORGE_API_TOKEN GitHub Actions secret before running this workflow")
    release = json.loads(args.release_json.read_text(encoding="utf-8"))
    try:
        versions = request_json("/game/versions", token)
        metadata = get_metadata(args.archive, release, args.version, versions)
        print(f"Verified project {PROJECT_ID}, release {args.version}, game version IDs {metadata['gameVersions']}")
        if args.dry_run:
            print("Dry run: verified metadata; no file submitted.")
            return
        body, content_type = multipart(args.archive, metadata)
        result = request_json(f"/projects/{PROJECT_ID}/upload-file", token, body, content_type)
        file_id = result.get("id")
        if not isinstance(file_id, int):
            raise RuntimeError("Upload outcome unclear: no file ID returned; check CurseForge before retrying")
        print(f"CurseForge accepted file {file_id}. It will be published after approval.")
        if summary := os.environ.get("GITHUB_STEP_SUMMARY"):
            with open(summary, "a", encoding="utf-8") as file:
                file.write(f"CurseForge submission accepted: [file {file_id}](https://www.curseforge.com/wow/addons/requires-level-x/files/{file_id}).\n")
    except (ValueError, KeyError, TypeError, RuntimeError, OSError, zipfile.BadZipFile) as error:
        sys.exit(str(error))


if __name__ == "__main__":
    main()
