"""Keyless release publishing. Standard library only; tests and dry-run are offline."""
from __future__ import annotations

import argparse
import copy
import gzip
import hashlib
from html.parser import HTMLParser
import json
import os
from pathlib import Path
import re
import socket
import subprocess
import tempfile
import time
import unicodedata
import urllib.error
import urllib.parse
import urllib.request

REPOSITORY = "gunathkalpitha/CarrerPing"
REPOSITORY_ID = "1487030465"
OWNER_ID = "190949794"
PROJECT = "carrerping"
PACKAGE = "lk.personal.jobseeker_alert"
APK_NAME = "CarrerPing.apk"
MAX_APK = 200 * 1024 * 1024
MAX_BUILD = 2147483647
VERSION = re.compile(r"(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)")
SHA = re.compile(r"[a-fA-F0-9]{64}")
TYPES = {"latest_version": "STRING", "latest_build_number": "NUMBER",
         "minimum_build_number": "NUMBER", "apk_download_url": "STRING",
         "apk_sha256": "STRING", "release_notes": "STRING",
         "update_enabled": "BOOLEAN", "force_update": "BOOLEAN"}
CDN_HOSTS = {"github.com", "release-assets.githubusercontent.com",
             "objects.githubusercontent.com", "github-releases.githubusercontent.com"}


class Rejected(Exception):
    """Only a fixed safe code, never a remote response, URL, or exception string."""


class ApiError(Rejected):
    def __init__(self, status: int):
        self.status = status
        super().__init__(f"api_http_{status}" if status else "network_failure")


def require(condition, code):
    if not condition:
        raise Rejected(code)


def build_number(value):
    require(isinstance(value, str) and re.fullmatch(r"[0-9]+", value), "invalid_build")
    result = int(value)
    require(0 < result <= MAX_BUILD, "invalid_build")
    return result


def read_version(text, tag):
    matches = re.findall(r"^version:\s*([^\s#]+)\s*(?:#.*)?$", text, re.M)
    require(len(matches) == 1 and matches[0].count("+") == 1, "invalid_pubspec_version")
    version, build = matches[0].split("+")
    require(VERSION.fullmatch(version), "invalid_stable_version")
    require(tag == "v" + version, "tag_version_mismatch")
    return version, build_number(build)


class PlainNotes(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.parts, self.hidden = [], 0

    def handle_starttag(self, tag, attrs):
        if tag in {"script", "style"}:
            self.hidden += 1
        if tag in {"br", "p", "li", "div"}:
            self.parts.append("\n")

    def handle_endtag(self, tag):
        if tag in {"script", "style"} and self.hidden:
            self.hidden -= 1

    def handle_data(self, data):
        if not self.hidden:
            self.parts.append(data)


def sanitize_notes(value):
    require(isinstance(value, str) and len(value) <= 200000, "invalid_release_notes")
    parser = PlainNotes()
    parser.feed(value)
    parser.close()
    text = "".join(parser.parts)
    text = re.sub(r"!?\[([^\]]*)\]\([^)]*\)", r"\1", text)
    text = re.sub(r"(?m)^\s*#{1,6}\s+", "", text).replace("```", "").replace("`", "").replace("**", "")
    text = "".join(c for c in text if c in "\n\t" or unicodedata.category(c)[0] != "C")
    return text.strip()[:4000]


def metadata(version, build, tag, checksum, notes):
    require(isinstance(version, str) and VERSION.fullmatch(version), "invalid_stable_version")
    require(tag == "v" + version, "tag_version_mismatch")
    number = build_number(str(build))
    require(isinstance(checksum, str) and SHA.fullmatch(checksum), "invalid_sha256")
    return {"version": version, "build": number, "tag": tag, "sha256": checksum.lower(),
            "notes": sanitize_notes(notes),
            "apk_url": f"https://github.com/{REPOSITORY}/releases/download/{tag}/{APK_NAME}"}


def expected_values(release):
    checked = metadata(release["version"], release["build"], release["tag"], release["sha256"], release["notes"])
    require(release["apk_url"] == checked["apk_url"], "invalid_apk_url")
    return {"latest_version": checked["version"], "latest_build_number": str(checked["build"]),
            "apk_download_url": checked["apk_url"], "apk_sha256": checked["sha256"],
            "release_notes": checked["notes"], "update_enabled": "true", "force_update": "false"}


def parameter_slots(template):
    require(isinstance(template, dict), "invalid_template")
    slots = {}
    groups = template.get("parameterGroups", {})
    require(isinstance(groups, dict), "invalid_template")
    maps = [template.get("parameters", {})]
    for group in groups.values():
        require(isinstance(group, dict), "invalid_template")
        maps.append(group.get("parameters", {}))
    for mapping in maps:
        require(isinstance(mapping, dict), "invalid_template")
        for key, parameter in mapping.items():
            require(key not in slots and isinstance(parameter, dict), "duplicate_or_invalid_parameter")
            slots[key] = parameter
    return slots


def literal(parameter):
    require(not parameter.get("conditionalValues"), "conditional_update_parameter")
    default = parameter.get("defaultValue", {})
    require(isinstance(default, dict) and set(default) == {"value"} and
            isinstance(default["value"], str), "nonliteral_update_parameter")
    # Managed experiments/rollouts/personalizations must not override deployment policy.
    require(not any(k in parameter for k in ("personalizationValue", "experimentValue", "rolloutValue")),
            "managed_update_parameter")
    return default["value"]


def propose(template, release):
    candidate = copy.deepcopy(template)
    slots = parameter_slots(candidate)
    desired = expected_values(release)
    for key in TYPES:
        if key in slots:
            literal(slots[key])
            require(slots[key].get("valueType", TYPES[key]) == TYPES[key], "unexpected_parameter_type")
    require("minimum_build_number" in slots, "minimum_build_missing")
    minimum = build_number(literal(slots["minimum_build_number"]))
    require(minimum <= release["build"], "inconsistent_minimum_build")
    current = build_number(literal(slots["latest_build_number"])) if "latest_build_number" in slots else 0
    require(current <= release["build"], "stale_release")
    if current == release["build"]:
        require(all(k in slots and literal(slots[k]) == v for k, v in desired.items()), "conflicting_existing_build")
        return candidate, False
    for key, value in desired.items():
        if key not in slots:
            candidate.setdefault("parameters", {})[key] = {}
            slots[key] = candidate["parameters"][key]
        slots[key]["defaultValue"] = {"value": value}
        slots[key]["valueType"] = TYPES[key]
    return candidate, True


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


class Http:
    def __init__(self, sleep=time.sleep):
        self.opener = urllib.request.build_opener(NoRedirect())
        self.sleep = sleep

    def open(self, method, url, headers=None, body=None):
        request = urllib.request.Request(url, data=body, headers=headers or {}, method=method)
        try:
            return self.opener.open(request, timeout=30)
        except urllib.error.HTTPError as error:
            # Never read or print a remote error body/headers.
            error.close()
            raise ApiError(error.code) from None
        except (urllib.error.URLError, TimeoutError, socket.timeout, OSError):
            raise ApiError(0) from None

    def json(self, method, url, headers=None, body=None):
        data = None if body is None else json.dumps(body, ensure_ascii=False).encode()
        merged = {"User-Agent": "CareerPing-release-publisher", "Accept": "application/json", **(headers or {})}
        if data is not None:
            merged["Content-Type"] = "application/json; charset=utf-8"
        with self.open(method, url, merged, data) as response:
            stream = gzip.GzipFile(fileobj=response) if response.headers.get("Content-Encoding") == "gzip" else response
            raw = stream.read(2 * 1024 * 1024 + 1)
            require(len(raw) <= 2 * 1024 * 1024, "json_response_too_large")
            return json.loads(raw), response.headers.get("ETag")

    def public_json(self, url):
        for attempt in range(3):
            try:
                return self.json("GET", url)[0]
            except ApiError as error:
                if error.status not in {0, 429, 500, 502, 503, 504} or attempt == 2:
                    raise
                self.sleep(attempt + 1)

    def download(self, url, destination, limit):
        deadline = time.monotonic() + 180
        for hop in range(6):
            parsed = urllib.parse.urlsplit(url)
            require(parsed.scheme == "https" and parsed.hostname in CDN_HOSTS and
                    parsed.port in (None, 443) and not parsed.username and not parsed.password and not parsed.fragment,
                    "untrusted_release_redirect")
            request = urllib.request.Request(url, headers={"User-Agent": "CareerPing-release-publisher"})
            try:
                response = self.opener.open(request, timeout=30)
            except urllib.error.HTTPError as error:
                location = error.headers.get("Location")
                status = error.code
                error.close()
                require(status in {301, 302, 303, 307, 308} and location and hop < 5, "release_download_failed")
                url = urllib.parse.urljoin(url, location)
                continue
            except (urllib.error.URLError, OSError):
                raise Rejected("release_download_failed") from None
            with response, destination.open("wb") as output:
                require(response.status == 200, "release_download_failed")
                size = 0
                while True:
                    require(time.monotonic() < deadline, "release_download_timeout")
                    chunk = response.read(64 * 1024)
                    if not chunk:
                        break
                    size += len(chunk)
                    require(size <= limit, "release_asset_too_large")
                    output.write(chunk)
                require(size > 0, "empty_release_asset")
            return
        raise Rejected("release_redirect_limit")


def file_sha256(path):
    digest, size = hashlib.sha256(), 0
    with path.open("rb") as stream:
        while chunk := stream.read(64 * 1024):
            size += len(chunk)
            require(size <= MAX_APK, "apk_too_large")
            digest.update(chunk)
    require(size > 0, "empty_apk")
    return digest.hexdigest()


def checksum_asset(text):
    match = re.fullmatch(r"\s*([a-fA-F0-9]{64})(?:[ \t]+\*?CarrerPing\.apk)?\s*", text)
    require(match, "invalid_checksum_asset")
    return match[1].lower()


def inspect_apk(path):
    sdk = os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT")
    require(sdk, "android_sdk_missing")
    tools = [p for p in (Path(sdk) / "build-tools").glob("*/aapt2") if re.fullmatch(r"[0-9.]+", p.parent.name)]
    require(tools, "aapt2_missing")
    tool = max(tools, key=lambda p: tuple(int(n) for n in p.parent.name.split(".")))
    try:
        result = subprocess.run([str(tool), "dump", "badging", str(path)], check=True,
                                capture_output=True, text=True, timeout=60)
    except (OSError, subprocess.SubprocessError):
        raise Rejected("apk_inspection_failed") from None
    match = re.search(r"^package: name='([^']+)' versionCode='([0-9]+)' versionName='([^']+)'", result.stdout, re.M)
    require(match, "invalid_apk_identity")
    return match[1], int(match[2]), match[3]


def validate_release(http, pubspec, tag, built_apk, inspector=inspect_apk):
    version, build = read_version(pubspec, tag)
    api = f"https://api.github.com/repos/{REPOSITORY}"
    repository = http.public_json(api)
    require(repository.get("private") is False and str(repository.get("id")) == REPOSITORY_ID and
            str(repository.get("owner", {}).get("id")) == OWNER_ID, "repository_identity_mismatch")
    release = http.public_json(api + "/releases/tags/" + urllib.parse.quote(tag, safe=""))
    require(release.get("tag_name") == tag and release.get("draft") is False and
            release.get("prerelease") is False and release.get("published_at"), "release_not_public_stable")
    require(release.get("html_url") == f"https://github.com/{REPOSITORY}/releases/tag/{tag}", "release_identity_mismatch")
    assets = release.get("assets", [])
    selected = {}
    for name in (APK_NAME, APK_NAME + ".sha256"):
        matches = [a for a in assets if a.get("name") == name]
        require(len(matches) == 1 and matches[0].get("state") == "uploaded", "missing_release_asset")
        expected = f"https://github.com/{REPOSITORY}/releases/download/{tag}/{name}"
        require(matches[0].get("browser_download_url") == expected, "invalid_release_asset_url")
        selected[name] = matches[0]
    with tempfile.TemporaryDirectory(prefix="careerping-release-") as directory:
        apk, checksum = Path(directory) / APK_NAME, Path(directory) / (APK_NAME + ".sha256")
        http.download(selected[APK_NAME]["browser_download_url"], apk, MAX_APK)
        http.download(selected[APK_NAME + ".sha256"]["browser_download_url"], checksum, 1024)
        expected_hash = checksum_asset(checksum.read_text(encoding="ascii"))
        require(file_sha256(apk) == expected_hash == file_sha256(built_apk), "apk_checksum_mismatch")
        require(inspector(apk) == (PACKAGE, build, version), "apk_identity_mismatch")
    return metadata(version, build, tag, expected_hash, release.get("body") or "")


class RemoteConfig:
    def __init__(self, http, token):
        require(isinstance(token, str) and token and not re.search(r"\s", token), "authentication_missing")
        self.http = http
        self.url = f"https://firebaseremoteconfig.googleapis.com/v1/projects/{PROJECT}/remoteConfig"
        self.headers = {"Authorization": "Bearer " + token, "Accept-Encoding": "gzip"}

    def get(self):
        template, etag = self.http.json("GET", self.url, self.headers)
        require(isinstance(etag, str) and etag.strip() and etag.strip() != "*" and not re.search(r"[\r\n]", etag), "etag_missing")
        return template, etag

    def put(self, template, etag, validate=False):
        require(isinstance(etag, str) and etag.strip() and etag.strip() != "*" and not re.search(r"[\r\n]", etag), "etag_missing")
        return self.http.json("PUT", self.url + ("?validate_only=true" if validate else ""),
                              {**self.headers, "If-Match": etag}, template)


def publish(api, release, sleep=time.sleep):
    expected = expected_values(release)
    for attempt in range(3):
        try:
            current, etag = api.get()
            candidate, changed = propose(current, release)
            if not changed:
                return "already_published"
            minimum = copy.deepcopy(parameter_slots(current)["minimum_build_number"])
            api.put(candidate, etag, validate=True)
            api.put(candidate, etag)
            saved, _ = api.get()
            slots = parameter_slots(saved)
            require(all(k in slots and literal(slots[k]) == v and slots[k].get("valueType", TYPES[k]) == TYPES[k]
                        for k, v in expected.items()) and
                    slots.get("minimum_build_number") == minimum, "post_publish_verification_failed")
            return "published"
        except ApiError as error:
            if error.status not in {0, 409, 412, 429, 500, 502, 503, 504} or attempt == 2:
                raise
            # PUT may have committed despite a transport failure. Always refetch
            # and re-plan; never replay an unconditional or stale write.
            sleep(0.5 * (attempt + 1))
    raise Rejected("publish_retry_limit")


def authorized_context():
    tag = os.environ.get("GITHUB_REF_NAME", "")
    require(os.environ.get("GITHUB_EVENT_NAME") == "push" and
            os.environ.get("GITHUB_REF") == "refs/tags/" + tag and
            os.environ.get("GITHUB_REPOSITORY") == REPOSITORY and
            os.environ.get("RELEASE_REPOSITORY_ID") == REPOSITORY_ID and
            os.environ.get("RELEASE_OWNER_ID") == OWNER_ID and
            os.environ.get("GITHUB_WORKFLOW_REF") == f"{REPOSITORY}/.github/workflows/release.yml@refs/tags/{tag}",
            "unauthorized_workflow_context")
    return tag


def summary(status, release=None):
    if release:
        try:
            expected_values(release)
        except Exception:
            release = None
    lines = ["### Firebase release configuration", "", f"Status: `{status}`"]
    if release:
        lines += [f"Version: `{release['version']}`", f"Build: `{release['build']}`", f"SHA-256: `{release['sha256']}`"]
    path = os.environ.get("GITHUB_STEP_SUMMARY")
    if path:
        with open(path, "a", encoding="utf-8") as output:
            output.write("\n".join(lines) + "\n")
    print("Firebase release publisher:", status)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["validate-release", "publish", "dry-run"])
    parser.add_argument("--pubspec", default="pubspec.yaml")
    parser.add_argument("--metadata", required=True)
    parser.add_argument("--built-apk")
    parser.add_argument("--template", help="Offline template fixture; required by dry-run")
    args = parser.parse_args()
    release = None
    try:
        if args.mode == "dry-run":
            require(args.template, "offline_template_required")
            release = json.loads(Path(args.metadata).read_text(encoding="utf-8"))
            expected_values(release)
            _, changed = propose(json.loads(Path(args.template).read_text(encoding="utf-8")), release)
            summary("dry_run_would_publish" if changed else "dry_run_already_published", release)
            return 0
        tag = authorized_context()
        pubspec = Path(args.pubspec).read_text(encoding="utf-8")
        if args.mode == "validate-release":
            require(args.built_apk, "trusted_build_missing")
            release = validate_release(Http(), pubspec, tag, Path(args.built_apk))
            Path(args.metadata).write_text(json.dumps(release, ensure_ascii=False), encoding="utf-8")
            summary("release_validated", release)
        else:
            release = json.loads(Path(args.metadata).read_text(encoding="utf-8"))
            version, build = read_version(pubspec, tag)
            expected_values(release)
            require((release["version"], release["build"], release["tag"]) == (version, build, tag), "validated_metadata_mismatch")
            api = RemoteConfig(Http(), os.environ.get("FIREBASE_ACCESS_TOKEN"))
            summary(publish(api, release), release)
        return 0
    except Rejected as error:
        summary(str(error), release)
    except Exception:
        summary("unexpected_validation_or_api_failure")
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
