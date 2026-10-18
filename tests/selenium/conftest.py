# Selenium Grid 4 fixtures: remote Chrome/Firefox sessions on the hub, browser-visible and host-visible base URLs
import json
import os
import urllib.request

import pytest
from selenium import webdriver

GRID_URL = os.environ.get("GRID_URL", "http://localhost:4444")
WEB_BASE = os.environ.get("WEB_BASE_URL", "http://backend:8080")
API_BASE = os.environ.get("API_BASE_URL", "http://localhost:8080")


def api_post(path, body):
    request = urllib.request.Request(
        f"{API_BASE}{path}", data=json.dumps(body).encode("utf-8"), headers={"Content-Type": "application/json"}, method="POST"
    )
    with urllib.request.urlopen(request, timeout=10) as response:
        return response.status, json.loads(response.read() or b"{}")


def browser_options(name):
    options = webdriver.FirefoxOptions() if name == "firefox" else webdriver.ChromeOptions()
    options.add_argument("-headless" if name == "firefox" else "--headless=new")
    if name == "chrome":
        options.add_argument("--window-size=1280,900")
    return options


@pytest.fixture(params=["chrome", "firefox"])
def driver(request):
    session = webdriver.Remote(command_executor=GRID_URL, options=browser_options(request.param))
    session.set_page_load_timeout(15)
    yield session
    session.quit()
