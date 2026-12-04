import asyncio
import os
import shutil
import sys
from pathlib import Path
from playwright.async_api import async_playwright

OUT_DIR = Path("C:/gym-saas/screenshots")
OUT_DIR.mkdir(parents=True, exist_ok=True)
ARTIFACT_DIR = Path("C:/Users/KIRTIMAN/.gemini/antigravity/brain/f14c65ae-423f-4a8f-9397-9847d5c0ed06")

async def main():
    async with async_playwright() as p:
        browser = await p.chromium.launch(channel="msedge", headless=True)

        # ----------------------------------------------------
        # 1. Desktop Context: Topbar Quick Gym Switcher Dropdown
        # ----------------------------------------------------
        context_desktop = await browser.new_context(viewport={"width": 1440, "height": 920})
        page = await context_desktop.new_page()

        print("Navigating to signin (Desktop)...", flush=True)
        await page.goto("http://localhost:5173/sign-in")
        await page.wait_for_selector('input[type="email"]')
        await page.fill('input[type="email"]', 'owner@gmail.com')
        await page.fill('input[type="password"]', 'Password123!')
        await page.click('button:has-text("Enter your workspace")')
        await page.wait_for_url("http://localhost:5173/", timeout=15000)
        print("Logged in successfully!", flush=True)

        await asyncio.sleep(2.0)

        # Open the Quick Gym Switcher in topbar
        print("Opening Topbar Quick Gym Switcher...", flush=True)
        switcher_btn = page.locator('button.club-switcher')
        if await switcher_btn.count() > 0:
            await switcher_btn.click()
            await page.wait_for_selector('.club-switcher-dropdown')
            await asyncio.sleep(0.5)

            p1 = OUT_DIR / "32_quick_gym_switcher_dropdown.png"
            await page.screenshot(path=str(p1))
            print("Saved 32_quick_gym_switcher_dropdown.png", flush=True)

        # ----------------------------------------------------
        # 2. Mobile Context (390 x 844 iPhone Viewport)
        # ----------------------------------------------------
        context_mobile = await browser.new_context(
            viewport={"width": 390, "height": 844},
            user_agent="Mozilla/5.0 (iPhone; CPU iPhone OS 16_6 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.6 Mobile/15E148 Safari/604.1",
        )
        page_mobile = await context_mobile.new_page()

        print("Navigating to signin (Mobile)...", flush=True)
        await page_mobile.goto("http://localhost:5173/sign-in")
        await page_mobile.wait_for_selector('input[type="email"]')
        await page_mobile.fill('input[type="email"]', 'owner@gmail.com')
        await page_mobile.fill('input[type="password"]', 'Password123!')
        await page_mobile.click('button:has-text("Enter your workspace")')
        await page_mobile.wait_for_url("http://localhost:5173/", timeout=15000)
        await asyncio.sleep(2.0)

        # Screenshot 2: Mobile Overview Dashboard
        p3 = OUT_DIR / "34_mobile_overview_dashboard.png"
        await page_mobile.screenshot(path=str(p3))
        print("Saved 34_mobile_overview_dashboard.png", flush=True)

        # Open Mobile Navigation Drawer
        print("Opening Mobile Navigation Drawer...", flush=True)
        menu_btn = page_mobile.locator('button.menu-button')
        if await menu_btn.count() > 0:
            await menu_btn.click()
            await page_mobile.wait_for_selector('dialog.mobile-nav')
            await asyncio.sleep(0.6)

            p2 = OUT_DIR / "33_mobile_responsive_drawer_nav.png"
            await page_mobile.screenshot(path=str(p2))
            print("Saved 33_mobile_responsive_drawer_nav.png", flush=True)

        # ----------------------------------------------------
        # 3. Tablet Context (768 x 1024 iPad Viewport)
        # ----------------------------------------------------
        context_tablet = await browser.new_context(viewport={"width": 768, "height": 1024})
        page_tablet = await context_tablet.new_page()

        print("Navigating to /members (Tablet)...", flush=True)
        await page_tablet.goto("http://localhost:5173/sign-in")
        await page_tablet.wait_for_selector('input[type="email"]')
        await page_tablet.fill('input[type="email"]', 'owner@gmail.com')
        await page_tablet.fill('input[type="password"]', 'Password123!')
        await page_tablet.click('button:has-text("Enter your workspace")')
        await page_tablet.wait_for_url("http://localhost:5173/", timeout=15000)

        await page_tablet.goto("http://localhost:5173/members")
        await page_tablet.wait_for_selector('text="Every member, every story."')
        await asyncio.sleep(2.0)

        p4 = OUT_DIR / "35_tablet_responsive_members.png"
        await page_tablet.screenshot(path=str(p4))
        print("Saved 35_tablet_responsive_members.png", flush=True)

        # Screenshot 5: Empty states check (search non-existent member)
        p5 = OUT_DIR / "36_zero_state_empty_audit.png"
        search_input = page_tablet.locator('input[placeholder*="Find by name"]')
        if await search_input.count() > 0:
            await search_input.fill('NonExistentAthlete999')
            await page_tablet.keyboard.press('Enter')
            await asyncio.sleep(1.5)

            await page_tablet.screenshot(path=str(p5))
            print("Saved 36_zero_state_empty_audit.png", flush=True)

        await browser.close()

        # Copy to artifact dir
        for p_file in [p1, p2, p3, p4, p5]:
            if p_file.exists():
                shutil.copy2(p_file, ARTIFACT_DIR / p_file.name)
                print(f"Copied {p_file.name} to artifact directory", flush=True)

if __name__ == "__main__":
    asyncio.run(main())
