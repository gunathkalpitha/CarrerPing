import copy
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

SPEC = importlib.util.spec_from_file_location("publisher", Path(__file__).parents[1] / "publish_firebase_config.py")
p = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(p)
BYTES = b"deterministic APK fixture; inspector is injected"
DIGEST = hashlib.sha256(BYTES).hexdigest()
PUBSPEC = "name: jobseeker_alert\nversion: 1.1.2+4\n"


def release(build=4, version="1.1.2"):
    return p.metadata(version, build, "v" + version, DIGEST, "Bug fixes.")


def template(build=3):
    return {"parameters": {
        "latest_build_number": {"defaultValue": {"value": str(build)}, "valueType": "NUMBER"},
        "minimum_build_number": {"defaultValue": {"value": "1"}, "valueType": "NUMBER", "description": "Preserve me"},
        "unrelated": {"defaultValue": {"value": "keep"}, "conditionalValues": {"country": {"value": "other"}}},
    }, "conditions": [{"name": "country", "expression": "device.country in ['lk']"}],
        "parameterGroups": {"other": {"description": "keep group", "parameters": {
            "other_key": {"defaultValue": {"value": "untouched"}}}}},
        "version": {"versionNumber": "23", "description": "keep metadata"}}


class FakeApi:
    def __init__(self, value=None):
        self.template = value or template()
        self.revision = 1
        self.writes = self.validations = self.gets = 0
        self.on_validate = self.on_put = None
        self.get_error = self.put_error = None
        self.corrupt_post = False

    def get(self):
        self.gets += 1
        if self.get_error:
            raise self.get_error
        result = copy.deepcopy(self.template)
        if self.corrupt_post and self.writes:
            result["parameters"]["force_update"]["defaultValue"]["value"] = "true"
        return result, f'"etag-{self.revision}"'

    def put(self, value, etag, validate=False):
        if validate:
            self.validations += 1
            if self.on_validate:
                self.on_validate(self)
        else:
            if self.on_put:
                self.on_put(self)
            if self.put_error:
                raise self.put_error
        if etag != f'"etag-{self.revision}"':
            raise p.ApiError(412)
        if not validate:
            self.writes += 1
            self.template = copy.deepcopy(value)
            self.revision += 1
        return value, etag + "-0" if validate else f'"etag-{self.revision}"'


class ReleaseHttp:
    def __init__(self):
        self.repo = {"private": False, "id": int(p.REPOSITORY_ID), "owner": {"id": int(p.OWNER_ID)}}
        self.release = {"tag_name": "v1.1.2", "draft": False, "prerelease": False,
            "published_at": "2026-12-08T00:00:00Z", "body": "## Fixes\n<script>bad()</script>[Bug fix](https://example.com)",
            "html_url": f"https://github.com/{p.REPOSITORY}/releases/tag/v1.1.2",
            "assets": [{"name": name, "state": "uploaded", "browser_download_url":
                f"https://github.com/{p.REPOSITORY}/releases/download/v1.1.2/{name}"}
                for name in (p.APK_NAME, p.APK_NAME + ".sha256")]}
        self.checksum = DIGEST + "  CarrerPing.apk\n"
        self.apk = BYTES
        self.error = None

    def public_json(self, url):
        if self.error:
            raise self.error
        return self.release if "/releases/tags/" in url else self.repo

    def download(self, url, path, limit):
        path.write_bytes(self.checksum.encode() if url.endswith(".sha256") else self.apk)


class PublishingTests(unittest.TestCase):
    def test_valid_metadata_and_tag(self):
        self.assertEqual(p.read_version(PUBSPEC, "v1.1.2"), ("1.1.2", 4))

    def test_tag_mismatch(self):
        with self.assertRaisesRegex(p.Rejected, "tag_version_mismatch"):
            p.read_version(PUBSPEC, "v1.1.3")

    def test_invalid_builds(self):
        for value in ("0", "-1", "1.5", "true", "2147483648", "1e3", ""):
            with self.subTest(value=value), self.assertRaises(p.Rejected):
                p.build_number(value)

    def test_prerelease_version_rejected(self):
        with self.assertRaises(p.Rejected):
            p.read_version("version: 1.2.0-rc.1+5", "v1.2.0-rc.1")

    def validate(self, http, identity=None, built=BYTES):
        with tempfile.TemporaryDirectory() as folder:
            apk = Path(folder) / "trusted.apk"
            apk.write_bytes(built)
            return p.validate_release(http, PUBSPEC, "v1.1.2", apk,
                inspector=lambda _: identity or (p.PACKAGE, 4, "1.1.2"))

    def test_valid_public_release_and_trusted_build(self):
        result = self.validate(ReleaseHttp())
        self.assertEqual(result["sha256"], DIGEST)
        self.assertIn("Bug fix", result["notes"])
        self.assertNotIn("bad()", result["notes"])
        self.assertNotIn("https:", result["notes"])

    def test_missing_assets(self):
        http = ReleaseHttp()
        http.release["assets"].pop()
        with self.assertRaisesRegex(p.Rejected, "missing_release_asset"):
            self.validate(http)

    def test_apk_identity_mismatch(self):
        for identity in (("wrong.package", 4, "1.1.2"), (p.PACKAGE, 5, "1.1.2"), (p.PACKAGE, 4, "2.0.0")):
            with self.subTest(identity=identity), self.assertRaisesRegex(p.Rejected, "apk_identity_mismatch"):
                self.validate(ReleaseHttp(), identity=identity)

    def test_invalid_and_mismatched_sha(self):
        for checksum in ("invalid", "a" * 64 + "  CarrerPing.apk", DIGEST + " other.apk"):
            http = ReleaseHttp()
            http.checksum = checksum
            with self.subTest(checksum=checksum), self.assertRaises(p.Rejected):
                self.validate(http)

    def test_published_apk_must_equal_trusted_workflow_artifact(self):
        with self.assertRaisesRegex(p.Rejected, "apk_checksum_mismatch"):
            self.validate(ReleaseHttp(), built=b"different trusted build")

    def test_unavailable_release(self):
        http = ReleaseHttp()
        http.error = p.ApiError(404)
        with self.assertRaises(p.ApiError):
            self.validate(http)

    def test_draft_prerelease_private_wrong_repository_rejected(self):
        for field in ("draft", "prerelease"):
            http = ReleaseHttp()
            http.release[field] = True
            with self.assertRaises(p.Rejected):
                self.validate(http)
        for field, value in (("private", True), ("id", 1)):
            http = ReleaseHttp()
            http.repo[field] = value
            with self.assertRaises(p.Rejected):
                self.validate(http)

    def test_preserves_unrelated_minimum_groups_conditions_and_descriptions(self):
        before = template()
        candidate, changed = p.propose(before, release())
        self.assertTrue(changed)
        self.assertEqual(before, template())
        for key in ("conditions", "parameterGroups", "version"):
            self.assertEqual(candidate[key], before[key])
        for key in ("minimum_build_number", "unrelated"):
            self.assertEqual(candidate["parameters"][key], before["parameters"][key])

    def test_optional_boolean_and_numeric_types(self):
        result, _ = p.propose(template(), release())
        values = result["parameters"]
        self.assertEqual(values["force_update"], {"defaultValue": {"value": "false"}, "valueType": "BOOLEAN"})
        self.assertEqual(values["update_enabled"]["defaultValue"]["value"], "true")
        self.assertEqual(values["latest_build_number"]["valueType"], "NUMBER")

    def test_grouped_update_parameters_preserve_group_location(self):
        before = template()
        param = before["parameters"].pop("latest_build_number")
        before["parameterGroups"]["other"]["parameters"]["latest_build_number"] = param
        candidate, _ = p.propose(before, release())
        self.assertNotIn("latest_build_number", candidate["parameters"])
        self.assertEqual(candidate["parameterGroups"]["other"]["parameters"]["latest_build_number"]["defaultValue"]["value"], "4")

    def test_conditional_and_managed_update_values_fail_closed(self):
        for key in p.TYPES:
            before, _ = p.propose(template(), release())
            before["parameters"][key]["conditionalValues"] = {"country": {"value": "true"}}
            with self.subTest(key=key), self.assertRaisesRegex(p.Rejected, "conditional_update_parameter"):
                p.propose(before, release())
        before = template()
        before["parameters"]["minimum_build_number"]["defaultValue"] = {"personalizationValue": {}}
        with self.assertRaises(p.Rejected):
            p.propose(before, release())

    def test_minimum_missing_invalid_or_greater_than_latest_rejected(self):
        for value in (None, "0", "5"):
            before = template()
            if value is None:
                del before["parameters"]["minimum_build_number"]
            else:
                before["parameters"]["minimum_build_number"]["defaultValue"]["value"] = value
            with self.assertRaises(p.Rejected):
                p.propose(before, release())

    def test_stale_release_rejected(self):
        with self.assertRaisesRegex(p.Rejected, "stale_release"):
            p.propose(template(5), release())

    def test_identical_release_is_idempotent(self):
        existing, _ = p.propose(template(), release())
        api = FakeApi(existing)
        self.assertEqual(p.publish(api, release()), "already_published")
        self.assertEqual((api.writes, api.validations), (0, 0))

    def test_conflicting_same_build_and_emergency_disable_rejected(self):
        for key, value in (("apk_sha256", "a" * 64), ("release_notes", "edited"), ("update_enabled", "false")):
            existing, _ = p.propose(template(), release())
            existing["parameters"][key]["defaultValue"]["value"] = value
            with self.subTest(key=key), self.assertRaisesRegex(p.Rejected, "conflicting_existing_build"):
                p.publish(FakeApi(existing), release())

    def test_etag_conflict_refetches_and_preserves_concurrent_edit(self):
        api = FakeApi()
        def edit(server):
            server.on_validate = None
            server.template["parameters"]["unrelated"]["description"] = "concurrent edit"
            server.revision += 1
        api.on_validate = edit
        self.assertEqual(p.publish(api, release(), sleep=lambda _: None), "published")
        self.assertEqual(api.template["parameters"]["unrelated"]["description"], "concurrent edit")
        self.assertEqual(api.writes, 1)

    def test_concurrent_newer_release_wins_and_older_cannot_overwrite(self):
        api = FakeApi()
        def newer(server):
            server.on_validate = None
            server.template, _ = p.propose(server.template, release(5, "1.1.3"))
            server.revision += 1
        api.on_validate = newer
        with self.assertRaisesRegex(p.Rejected, "stale_release"):
            p.publish(api, release(), sleep=lambda _: None)
        self.assertEqual(api.writes, 0)
        self.assertEqual(api.template["parameters"]["latest_build_number"]["defaultValue"]["value"], "5")

    def test_authentication_and_api_failures_do_not_write(self):
        for status in (401, 403, 500):
            api = FakeApi()
            api.get_error = p.ApiError(status)
            with self.assertRaises(p.ApiError):
                p.publish(api, release(), sleep=lambda _: None)
            self.assertEqual(api.writes, 0)
        with self.assertRaisesRegex(p.Rejected, "authentication_missing"):
            p.RemoteConfig(None, None)

    def test_ambiguous_committed_put_recovers_by_get_without_duplicate_write(self):
        api = FakeApi()
        def committed(server):
            server.on_put = None
            server.template, _ = p.propose(server.template, release())
            server.revision += 1
            raise p.ApiError(0)
        api.on_put = committed
        self.assertEqual(p.publish(api, release(), sleep=lambda _: None), "already_published")
        self.assertEqual(api.writes, 0)

    def test_post_publish_verification(self):
        api = FakeApi()
        self.assertEqual(p.publish(api, release()), "published")
        self.assertEqual(api.gets, 2)
        api = FakeApi()
        api.corrupt_post = True
        with self.assertRaisesRegex(p.Rejected, "post_publish_verification_failed"):
            p.publish(api, release())

    def test_retries_are_bounded(self):
        api = FakeApi()
        api.put_error = p.ApiError(412)
        with self.assertRaises(p.ApiError):
            p.publish(api, release(), sleep=lambda _: None)
        self.assertEqual(api.validations, 3)

    def test_wildcard_or_missing_etags_are_never_used(self):
        for etag in (None, "", "*", " * ", "bad\r\nheader"):
            with self.subTest(etag=etag), self.assertRaisesRegex(p.Rejected, "etag_missing"):
                p.RemoteConfig(None, "short-lived-token").put(template(), etag)

    def test_parameter_type_mismatch_is_rejected(self):
        before = template()
        before["parameters"]["latest_build_number"]["valueType"] = "BOOLEAN"
        with self.assertRaisesRegex(p.Rejected, "unexpected_parameter_type"):
            p.propose(before, release())

    def test_dry_run_is_entirely_offline_and_writes_no_template(self):
        with tempfile.TemporaryDirectory() as folder:
            data, config = Path(folder) / "release.json", Path(folder) / "template.json"
            data.write_text(json.dumps(release()))
            config.write_text(json.dumps(template()))
            original = config.read_bytes()
            with patch.dict(os.environ, {"GITHUB_STEP_SUMMARY": ""}), patch.object(p, "Http", side_effect=AssertionError("Network forbidden")), patch("sys.argv", [
                "publisher", "dry-run", "--metadata", str(data), "--template", str(config)]):
                self.assertEqual(p.main(), 0)
            self.assertEqual(config.read_bytes(), original)

    def test_unauthorized_context_never_authenticates_or_fetches(self):
        for event in ("workflow_dispatch", "pull_request", "push"):
            with patch.dict(os.environ, {"GITHUB_EVENT_NAME": event, "GITHUB_REF": "refs/heads/main"}, clear=True):
                with self.assertRaises(p.Rejected):
                    p.authorized_context()


if __name__ == "__main__":
    unittest.main()
