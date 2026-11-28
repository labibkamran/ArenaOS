# Appium 2 (UiAutomator2) session against the installed ArenaOS APK on the connected Android device
import json
import os
import urllib.request

import pytest
from appium import webdriver
from appium.options.android import UiAutomator2Options

APPIUM_URL = os.environ.get("APPIUM_URL", "http://localhost:4723")
APP_PACKAGE = "com.example.nascon_commitcrew"
API_BASE = os.environ.get("API_BASE_URL", "http://localhost:8080")


def api_post(path, body):
    request = urllib.request.Request(
        f"{API_BASE}{path}", data=json.dumps(body).encode("utf-8"), headers={"Content-Type": "application/json"}, method="POST"
    )
    with urllib.request.urlopen(request, timeout=10) as response:
        return response.status, json.loads(response.read() or b"{}")


@pytest.fixture(scope="session")
def mobile():
    options = UiAutomator2Options()
    options.app_package = APP_PACKAGE
    options.app_activity = ".MainActivity"
    options.no_reset = True
    options.new_command_timeout = 120
    options.system_port = int(os.environ.get("APPIUM_SYSTEM_PORT", "8210"))
    if os.environ.get("ANDROID_UDID"):
        options.udid = os.environ["ANDROID_UDID"]
    session = webdriver.Remote(APPIUM_URL, options=options)
    yield session
    session.quit()
