# Guest Web Player contract on Selenium Grid 4 (Part II 6.2.3): QR load, guest write block, cart staging and live score sync
import time
import uuid

from selenium.webdriver.common.by import By
from selenium.webdriver.support import expected_conditions as EC
from selenium.webdriver.support.ui import WebDriverWait

from conftest import WEB_BASE, api_post

TEST_IDS = [
    "guest-video-player",
    "live-score-banner",
    "pinned-merch-card",
    "add-to-guest-cart-btn",
    "guest-cart-count",
    "chat-message-list",
    "chat-input-field",
    "chat-send-btn",
    "progressive-auth-modal",
]


def by_test_id(test_id):
    return (By.CSS_SELECTOR, f'[data-testid="{test_id}"]')


def open_live_page(driver):
    driver.get(f"{WEB_BASE}/web/matches/match-m1/live")
    WebDriverWait(driver, 3).until(lambda d: d.find_element(*by_test_id("live-score-banner")).text.strip() not in ("", "0 - 0"))


def test_qr_resolution_and_zero_friction_load(driver):
    started = time.monotonic()
    driver.get(f"{WEB_BASE}/q/m1-live")
    wait = WebDriverWait(driver, 3)
    wait.until(EC.url_contains("/web/matches/match-m1/live"))
    assert wait.until(EC.visibility_of_element_located(by_test_id("guest-video-player")))
    assert wait.until(EC.visibility_of_element_located(by_test_id("live-score-banner")))
    assert time.monotonic() - started < 3
    assert not driver.find_element(*by_test_id("progressive-auth-modal")).is_displayed()
    for test_id in TEST_IDS:
        assert driver.find_elements(*by_test_id(test_id)), test_id


def test_guest_write_block_opens_progressive_modal(driver):
    open_live_page(driver)
    message = f"hello from guest {uuid.uuid4().hex[:6]}"
    driver.find_element(*by_test_id("chat-input-field")).send_keys(message)
    driver.find_element(*by_test_id("chat-send-btn")).click()
    modal = WebDriverWait(driver, 3).until(EC.visibility_of_element_located(by_test_id("progressive-auth-modal")))
    assert modal.is_displayed()
    assert message not in driver.find_element(*by_test_id("chat-message-list")).text


def test_guest_cart_staging_and_real_time_score_sync(driver):
    open_live_page(driver)
    count = driver.find_element(*by_test_id("guest-cart-count"))
    assert count.text == "0"
    driver.find_element(*by_test_id("add-to-guest-cart-btn")).click()
    WebDriverWait(driver, 3).until(lambda d: count.text == "1")

    banner = driver.find_element(*by_test_id("live-score-banner"))
    before = banner.text
    driver.execute_script(
        """
        window.__scoreChangedAt = null;
        const banner = document.querySelector('[data-testid="live-score-banner"]');
        new MutationObserver(() => { if (!window.__scoreChangedAt) window.__scoreChangedAt = Date.now(); })
          .observe(banner, { childList: true, characterData: true, subtree: true });
        """
    )
    posted_at = time.time() * 1000
    status, _ = api_post(
        "/audit/v1/events",
        {"event_id": f"sel-{uuid.uuid4().hex}", "match_id": "match-m1", "type": "score", "payload": {"team_id": "club-alpha-1", "event_type": "goal"}},
    )
    assert status == 201
    WebDriverWait(driver, 2, poll_frequency=0.05).until(lambda d: banner.text != before)
    changed_at = driver.execute_script("return window.__scoreChangedAt;")
    assert changed_at is not None and changed_at - posted_at < 500
