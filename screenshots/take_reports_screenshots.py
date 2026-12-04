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
        print("Logged in successfully!", flush=True)

        # 2. Go to Reports & Analytics page
        print("Navigating to /reports...", flush=True)
        await page.goto("http://localhost:5173/reports")
        await page.wait_for_selector('text="Reports & Analytics"')
        await asyncio.sleep(2.0)

        # Screenshot 1: 28_reports_financial_revenue.png
        p1 = OUT_DIR / "28_reports_financial_revenue.png"
        await page.screenshot(path=str(p1))
        print("Saved 28_reports_financial_revenue.png", flush=True)

        # 3. Switch to Memberships & Growth tab
        print("Switching to Memberships & Growth tab...", flush=True)
        await page.click('button:has-text("Memberships & Growth")')
        await asyncio.sleep(1.5)

        # Screenshot 2: 29_reports_memberships_growth.png
        p2 = OUT_DIR / "29_reports_memberships_growth.png"
        await page.screenshot(path=str(p2))
        print("Saved 29_reports_memberships_growth.png", flush=True)

        # 4. Switch to Attendance & Peak Hours tab
        print("Switching to Attendance & Peak Hours tab...", flush=True)
        await page.click('button:has-text("Attendance & Peak Hours")')
        await asyncio.sleep(1.5)

        # Screenshot 3: 30_reports_attendance_peak_hours.png
        p3 = OUT_DIR / "30_reports_attendance_peak_hours.png"
        await page.screenshot(path=str(p3))
        print("Saved 30_reports_attendance_peak_hours.png", flush=True)

        # 5. Switch to Outstanding Dues tab
        print("Switching to Outstanding Dues tab...", flush=True)
        await page.click('button:has-text("Outstanding Dues")')
        await asyncio.sleep(1.5)

        # Screenshot 4: 31_reports_outstanding_dues.png
        p4 = OUT_DIR / "31_reports_outstanding_dues.png"
        await page.screenshot(path=str(p4))
        print("Saved 31_reports_outstanding_dues.png", flush=True)

        await browser.close()

        # Copy to artifact dir
        for p_file in [p1, p2, p3, p4]:
            if p_file.exists():
                shutil.copy2(p_file, ARTIFACT_DIR / p_file.name)
                print(f"Copied {p_file.name} to artifact directory", flush=True)

if __name__ == "__main__":
    asyncio.run(main())
