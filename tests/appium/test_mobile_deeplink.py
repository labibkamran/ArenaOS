# Appium 2 deep-link checks (Part II 6.3): nascon:// intents foreground the app on Match Live / Co-Stream, plus a cross-surface chat sync
import os
import time
import uuid

import pytest
from appium.webdriver.common.appiumby import AppiumBy
from selenium.webdriver.support.ui import WebDriverWait

from conftest import APP_PACKAGE, api_post

FOREGROUND = 4


def open_link(mobile, url):
    started = time.monotonic()
    mobile.execute_script("mobile: deepLink", {"url": url, "package": APP_PACKAGE})
    WebDriverWait(mobile, 2, poll_frequency=0.1).until(lambda d: d.query_app_state(APP_PACKAGE) == FOREGROUND)
    return started


def wait_for_id(mobile, resource_id, timeout=6):
    locator = f'//*[@resource-id="{resource_id}"]'
    return WebDriverWait(mobile, timeout, poll_frequency=0.2).until(
        lambda d: d.find_element(AppiumBy.XPATH, locator) if d.find_elements(AppiumBy.XPATH, locator) else False
    )


def test_entity_link_opens_match_live(mobile):
    started = open_link(mobile, "nascon://entity/match-m1")
    assert time.monotonic() - started < 2
    wait_for_id(mobile, "match-live-screen")
    score = wait_for_id(mobile, "live-score")
    assert " - " in (score.get_attribute("content-desc") or score.text)
    assert not mobile.find_elements(AppiumBy.ACCESSIBILITY_ID, "Sign in")


def test_stream_link_opens_costream(mobile):
    api_post(
        "/audit/v1/costream/session",
        {"session_id": "cs-session-101", "host_player_id": "player-alpha-1", "participants": ["player-alpha-1", "player-alpha-2", "player-beta-1", "player-beta-2"], "layout": "grid_4"},
    )
    started = open_link(mobile, "nascon://stream/cs-session-101")
    assert time.monotonic() - started < 2
    wait_for_id(mobile, "costream-screen")
    wait_for_id(mobile, "costream-grid")


@pytest.mark.skipif(not os.environ.get("GRID_URL"), reason="cross-surface run needs GRID_URL for the Selenium side")
def test_cross_surface_chat_sync(mobile):
    from selenium import webdriver
    from selenium.webdriver.common.by import By

    web_base = os.environ.get("WEB_BASE_URL", "http://backend:8080")
    options = webdriver.ChromeOptions()
    options.add_argument("--headless=new")
    browser = webdriver.Remote(command_executor=os.environ["GRID_URL"], options=options)
    try:
        open_link(mobile, "nascon://stream/cs-session-101")
        wait_for_id(mobile, "costream-screen")
        browser.get(f"{web_base}/web/costream/cs-session-101")
        WebDriverWait(browser, 5).until(lambda d: d.find_element(By.CSS_SELECTOR, '[data-testid="chat-message-list"]'))
        time.sleep(1)
        text = f"cross-surface {uuid.uuid4().hex[:8]}"
        posted = time.monotonic()
        api_post(
            "/audit/v1/moderation/test",
            {"chat_room_id": "chat-cs-session-101", "incoming_messages": [{"message_id": f"xs-{uuid.uuid4().hex}", "sender": "user-host", "text": text}], "check_dlq": False},
        )
        WebDriverWait(browser, 3, poll_frequency=0.1).until(lambda d: text in d.find_element(By.CSS_SELECTOR, '[data-testid="chat-message-list"]').text)
        WebDriverWait(mobile, 3, poll_frequency=0.2).until(lambda d: d.find_elements(AppiumBy.XPATH, f'//*[contains(@text, "{text}") or contains(@content-desc, "{text}")]'))
        assert time.monotonic() - posted < 3.0
    finally:
        browser.quit()
