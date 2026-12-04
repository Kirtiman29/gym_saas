import asyncio
import shutil
from pathlib import Path
from playwright.async_api import async_playwright

OUT_DIR = Path("C:/gym-saas/screenshots")
OUT_DIR.mkdir(parents=True, exist_ok=True)
ARTIFACT_DIR = Path("C:/Users/KIRTIMAN/.gemini/antigravity/brain/f14c65ae-423f-4a8f-9397-9847d5c0ed06")

async def main():
    async with async_playwright() as p:
        browser = await p.chromium.launch(channel="msedge", headless=True)
        context = await browser.new_context(viewport={"width": 1440, "height": 920})
        page = await context.new_page()

        # Sign in
        await page.goto("http://localhost:5173/sign-in")
        await page.wait_for_selector('input[type="email"]')
        await page.fill('input[type="email"]', 'owner@gmail.com')
        await page.fill('input[type="password"]', 'Password123!')
        await page.click('button:has-text("Enter your workspace")')
        await page.wait_for_url("http://localhost:5173/", timeout=15000)

        # Go to Members page
        await page.goto("http://localhost:5173/members")
        await page.wait_for_selector('table.data-table')
        await asyncio.sleep(1.0)

        # Click Aman Verma
        await page.click('text="Aman Verma"')
        await page.wait_for_selector('text=/Fee Payments/', timeout=10000)
        await asyncio.sleep(1.5)

        # Screenshot: 13_member_profile_payments_history.png
        p13 = OUT_DIR / "13_member_profile_payments_history.png"
        await page.screenshot(path=str(p13))
        print("Saved 13_member_profile_payments_history.png")

        await browser.close()

    src = OUT_DIR / "13_member_profile_payments_history.png"
    dst = ARTIFACT_DIR / "13_member_profile_payments_history.png"
    if src.exists():
        shutil.copy2(src, dst)
        print("Copied 13_member_profile_payments_history.png to artifact directory")

if __name__ == "__main__":
    asyncio.run(main())
