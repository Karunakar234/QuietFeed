"""Non-build validation of CarPlay opt-in signing and scene configuration."""
import plistlib
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def plist(path):
    with (ROOT / path).open("rb") as file:
        return plistlib.load(file)


class CarPlayConfigurationTests(unittest.TestCase):
    def test_scene_manifest_declares_system_scene_and_delegate(self):
        manifest = plist("QuietFeed/Info.plist")["UIApplicationSceneManifest"]
        self.assertIs(manifest["UIApplicationSupportsMultipleScenes"], True)
        scenes = manifest["UISceneConfigurations"]["CPTemplateApplicationSceneSessionRoleApplication"]
        self.assertEqual(len(scenes), 1)
        self.assertEqual(scenes[0]["UISceneClassName"], "CPTemplateApplicationScene")
        self.assertEqual(scenes[0]["UISceneDelegateClassName"],
                         "$(PRODUCT_MODULE_NAME).QuietFeedCarPlaySceneDelegate")

    def test_default_signing_does_not_request_unapproved_carplay(self):
        default = plist("QuietFeed/QuietFeed.entitlements")
        self.assertFalse(any(k.startswith("com.apple.developer.carplay-") for k in default))
        project = (ROOT / "QuietFeed.xcodeproj/project.xcproj").read_text()
        self.assertIn('"CODE_SIGN_ENTITLEMENTS": "QuietFeed/QuietFeed.entitlements"', project)
        self.assertNotIn("QuietFeedCarPlayAudio.entitlements", project)

    def test_approved_audio_file_preserves_existing_entitlements(self):
        default = plist("QuietFeed/QuietFeed.entitlements")
        approved = plist("Configuration/QuietFeedCarPlayAudio.entitlements")
        self.assertIs(approved.pop("com.apple.developer.carplay-audio"), True)
        self.assertEqual(approved, default)

    def test_video_profile_is_separate_and_preserves_app_group(self):
        default = plist("QuietFeed/QuietFeed.entitlements")
        video = plist("Configuration/QuietFeedCarPlayVideo.entitlements")
        self.assertIs(video.pop("com.apple.developer.carplay-video"), True)
        self.assertEqual(video, default)
        project = (ROOT / "QuietFeed.xcodeproj/project.xcproj").read_text()
        self.assertNotIn("QuietFeedCarPlayVideo.entitlements", project)
        self.assertNotIn("QUIETFEED_CARPLAY_MODE", project)

    def test_video_mode_requires_explicit_build_setting(self):
        info = plist("QuietFeed/Info.plist")
        self.assertEqual(info["QuietFeedCarPlayMode"], "$(QUIETFEED_CARPLAY_MODE)")

    def test_voice_actions_are_background_audio_actions_not_foreground_routes(self):
        source = (ROOT / "QuietFeed/App/AppIntents.swift").read_text()
        for name, action in (
            ("PlayImportedCarPlayAudioIntent", "playImportedAudio(named: query)"),
            ("ControlImportedCarPlayAudioIntent", "controlImportedAudio(command)"),
        ):
            match = re.search(r"struct " + name + r": AudioPlaybackIntent \{(.*?)\n\}", source, re.S)
            self.assertIsNotNone(match)
            body = match.group(1)
            self.assertIn("supportedModes: IntentModes { .background }", body)
            self.assertIn("QuietFeedCarPlayServices.shared." + action, body)
            self.assertNotIn("IntentRouter", body)
        provider = source.split("struct QuietFeedShortcuts: AppShortcutsProvider", 1)[1]
        self.assertLessEqual(provider.count("AppShortcut("), 10)
        self.assertNotIn("PlayImportedCarPlayAudioIntent", provider)
        self.assertNotIn("ControlImportedCarPlayAudioIntent", provider)

    def test_background_audio_and_existing_url_scheme_remain_configured(self):
        info = plist("QuietFeed/Info.plist")
        self.assertIn("audio", info["UIBackgroundModes"])
        self.assertTrue(any("quietfeed" in entry["CFBundleURLSchemes"] for entry in info["CFBundleURLTypes"]))


if __name__ == "__main__":
    unittest.main()
