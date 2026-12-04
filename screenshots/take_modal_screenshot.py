import asyncio
import os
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

        # 1. Sign in
        print("Navigating to signin...", flush=True)
        await page.goto("http://localhost:5173/sign-in")
        await page.wait_for_selector('input[type="email"]')
        await page.fill('input[type="email"]', 'owner@gmail.com')
        await page.fill('input[type="password"]', 'Password123!')
        await page.click('button:has-text("Enter your workspace")')
        await page.wait_for_url("http://localhost:5173/", timeout=15000)

        # 2. Go to /staff
        print("Navigating to /staff...", flush=True)
        await page.goto("http://localhost:5173/staff")
        await page.wait_for_selector('text="Staff & Trainers"')
        await asyncio.sleep(1.5)

        # 3. Open Add Staff Modal
        print("Opening Add Staff Modal...", flush=True)
        await page.click('button:has-text("Add Staff / Trainer")')
        await page.wait_for_selector('text="Add Staff or Trainer"')
        await asyncio.sleep(0.5)

        # Fill sample details for preview
        await page.fill('input[placeholder="e.g. Vikram Singhania"]', 'Saurabh')
        await page.fill('input[placeholder="e.g. vikram@aurumfitness.com"]', 'saurabh@gmail.com')
        await page.fill('input[placeholder*="98765"]', '+91 98200 45678')
        await asyncio.sleep(0.5)

        # Screenshot: 25_add_staff_modal.png
        p2 = OUT_DIR / "25_add_staff_modal.png"
        await page.screenshot(path=str(p2))
        print("Saved updated 25_add_staff_modal.png", flush=True)

        shutil.copy2(p2, ARTIFACT_DIR / p2.name)
        print("Copied 25_add_staff_modal.png to artifact directory", flush=True)

        await browser.close()
        print("Done!", flush=True)

if __name__ == "__main__":
    asyncio.run(main())
