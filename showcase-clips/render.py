"""Run beside receipt.html.txt with Playwright Chromium and FFmpeg installed."""
import os
import subprocess
from pathlib import Path

from playwright.sync_api import sync_playwright

fps = 30
duration = 10
html = Path(__file__).with_name("receipt.html.txt").read_text(encoding="utf-8")
with sync_playwright() as playwright:
    browser = playwright.chromium.launch(executable_path=os.getenv("CHROMIUM_PATH"))
    page = browser.new_page(viewport={"width": 1280, "height": 720})
    page.set_content(html)
    page.evaluate("document.fonts.ready")
    assert page.locator("h1").evaluate("h => h.offsetHeight < 90"), "Title wrapped"
    with subprocess.Popen([
        "ffmpeg", "-loglevel", "error", "-n", "-f", "image2pipe",
        "-framerate", str(fps), "-c:v", "mjpeg", "-i", "-",
        "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "17",
        "-movflags", "+faststart", "receipt.mp4"
    ], stdin=subprocess.PIPE) as encoder:
        for frame in range(duration * fps):
            page.evaluate("t => window.renderAt(t)", frame / fps)
            encoder.stdin.write(page.screenshot(type="jpeg", quality=94))
    browser.close()
    if encoder.returncode:
        raise SystemExit(encoder.returncode)
