import asyncio
from pathlib import Path
from playwright.async_api import async_playwright

OUT_DIR = Path("C:/gym-saas/screenshots")
OUT_DIR.mkdir(parents=True, exist_ok=True)

async def main():
    async with async_playwright() as p:
        browser = await p.chromium.launch(channel="msedge", headless=True)
        context = await browser.new_context(viewport={"width": 1440, "height": 920})
        page = await context.new_page()

        # 1. Sign In
        print("Navigating to signin...")
        await page.goto("http://localhost:5173/sign-in")
        await page.wait_for_selector('input[type="email"]')
        await page.fill('input[type="email"]', 'owner@gmail.com')
        await page.fill('input[type="password"]', 'Password123!')
        await page.click('button:has-text("Enter your workspace")')
        await page.wait_for_selector('a[href="/members"]', timeout=15000)
        print("Logged in successfully!")

        # 2. Go to Members Directory
        await page.goto("http://localhost:5173/members")
        await page.wait_for_selector("table.data-table")
        await asyncio.sleep(1)

        # 3. Open Vikram Malhotra (who has no active plan)
        await page.click('text="Vikram Malhotra"')
        await page.wait_for_selector('text="No membership plan currently assigned"')
        await asyncio.sleep(1)

        # Click Assign Membership Plan
        await page.click('button:has-text("Assign Membership Plan")')
        await page.wait_for_selector('text="Select Membership Plan"')
        await asyncio.sleep(1)

        # Screenshot 4: Assign Plan Dialog
        await page.screenshot(path=str(OUT_DIR / "07_assign_membership_dialog.png"))
        print("Saved 07_assign_membership_dialog.png")

        await browser.close()
        print("Assign screenshot captured successfully!")

if __name__ == "__main__":
    asyncio.run(main())
