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

        # 2. Go to Staff & Trainers page
        print("Navigating to /staff...", flush=True)
        await page.goto("http://localhost:5173/staff")
        await page.wait_for_selector('text="Staff & Trainers"')
        await asyncio.sleep(2.0)

        # Screenshot 1: 24_staff_and_trainers_directory.png
        p1 = OUT_DIR / "24_staff_and_trainers_directory.png"
        await page.screenshot(path=str(p1))
        print("Saved 24_staff_and_trainers_directory.png", flush=True)

        # 3. Open Add Staff Modal
        print("Opening Add Staff Modal...", flush=True)
        add_btn = page.locator('button:has-text("Add Staff / Trainer")')
        if await add_btn.count() > 0:
            await add_btn.first.click()
            await page.wait_for_selector('text="Add Staff or Trainer"')
            await asyncio.sleep(0.5)

            # Fill in some details for preview
            await page.fill('input[placeholder="e.g. Vikram Singhania"]', 'Vikram Singhania')
            await page.fill('input[placeholder="e.g. vikram@aurumfitness.com"]', 'vikram.coach@aurumclub.com')
            await page.fill('input[placeholder*="98765"]', '+91 98200 12345')
            await asyncio.sleep(0.5)

            # Screenshot 2: 25_add_staff_modal.png
            p2 = OUT_DIR / "25_add_staff_modal.png"
            await page.screenshot(path=str(p2))
            print("Saved 25_add_staff_modal.png", flush=True)

            # Close modal with Cancel button
            await page.click('button:has-text("Cancel")')
            await asyncio.sleep(0.5)

        # 4. Open Manage Trainees Modal for any trainer in directory
        print("Opening Manage Trainees Modal...", flush=True)
        trainee_btn = page.locator('button:has-text("Trainees")')
        if await trainee_btn.count() > 0:
            await trainee_btn.first.click()
            await page.wait_for_selector('dialog :has-text("Trainees")')
            await asyncio.sleep(1.5)

            # Screenshot 3: 26_manage_trainer_trainees_modal.png
            p3 = OUT_DIR / "26_manage_trainer_trainees_modal.png"
            await page.screenshot(path=str(p3))
            print("Saved 26_manage_trainer_trainees_modal.png", flush=True)

            # Close trainees modal
            close_btn = page.locator('button:has-text("Close")')
            if await close_btn.count() > 0:
                await close_btn.first.click()
                await asyncio.sleep(0.5)

        # 5. Go to Members page and open member details
        print("Navigating to /members...", flush=True)
        await page.goto("http://localhost:5173/members")
        await page.wait_for_selector('table tbody tr')
        await asyncio.sleep(1.5)

        # Click first member row
        member_row = page.locator('tbody tr')
        if await member_row.count() > 0:
            await member_row.first.click()
            await page.wait_for_selector('dialog :has-text("Personal Trainer")')
            await asyncio.sleep(1.5)

            # Screenshot 4: 27_member_profile_trainer_assignment.png
            p4 = OUT_DIR / "27_member_profile_trainer_assignment.png"
            await page.screenshot(path=str(p4))
            print("Saved 27_member_profile_trainer_assignment.png", flush=True)

        # Copy all screenshots to artifact directory
        for p in [p1, p2, p3, p4]:
            if p.exists():
                shutil.copy2(p, ARTIFACT_DIR / p.name)
                print(f"Copied {p.name} to artifact directory", flush=True)

        await browser.close()
        print("Done capturing Part 2 screenshots!", flush=True)

if __name__ == "__main__":
    asyncio.run(main())
