import asyncio
from pathlib import Path
from playwright.async_api import async_playwright

OUT_DIR = Path("C:/gym-saas/screenshots")

async def main():
    async with async_playwright() as p:
        browser = await p.chromium.launch(channel="msedge", headless=True)
        context = await browser.new_context(viewport={"width": 1440, "height": 920})
        page = await context.new_page()

        await page.goto("http://localhost:5173/sign-in")
        await page.wait_for_selector('input[type="email"]')
        await page.fill('input[type="email"]', 'owner@gmail.com')
        await page.fill('input[type="password"]', 'Password123!')
        await page.click('button:has-text("Enter your workspace")')
        await page.wait_for_selector('a[href="/members"]', timeout=15000)

        await page.goto("http://localhost:5173/members")
        await page.wait_for_selector("table.data-table")
        await asyncio.sleep(1)

        # Click the row for Vikram Malhotra
        rows = await page.query_selector_all("tr.member-row")
        print(f"Found {len(rows)} rows")
        # Row 2 is Vikram Malhotra
        await rows[2].click()
        await asyncio.sleep(1)

        await page.screenshot(path=str(OUT_DIR / "debug_vikram_modal.png"))
        print("Captured debug_vikram_modal.png")

        # Click Assign Membership Plan
        assign_btn = await page.wait_for_selector('button:has-text("Assign Membership Plan")', timeout=5000)
        await assign_btn.click()
        await asyncio.sleep(1)

        await page.screenshot(path=str(OUT_DIR / "07_assign_membership_dialog.png"))
        print("Captured 07_assign_membership_dialog.png")

        await browser.close()

if __name__ == "__main__":
    asyncio.run(main())
