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
        print("Navigating to signin...")
        await page.goto("http://localhost:5173/sign-in")
        await page.wait_for_selector('input[type="email"]')
        await page.fill('input[type="email"]', 'owner@gmail.com')
        await page.fill('input[type="password"]', 'Password123!')
        await page.click('button:has-text("Enter your workspace")')
        await page.wait_for_url("http://localhost:5173/", timeout=15000)
        print("Logged in successfully!")

        # 2. Go to Payments page
        print("Navigating to payments...")
        await page.goto("http://localhost:5173/payments")
        await page.wait_for_selector('text="FINANCIAL MANAGEMENT"')
        await asyncio.sleep(1.5)

        # Screenshot 1: 09_payments_dashboard.png
        p1 = OUT_DIR / "09_payments_dashboard.png"
        await page.screenshot(path=str(p1))
        print("Saved 09_payments_dashboard.png")

        # 3. Switch to Outstanding Dues Tracker tab
        print("Switching to Dues Tracker tab...")
        await page.click('button:has-text("Outstanding Dues Tracker")')
        await page.wait_for_selector('text="Pending Balance Dues"')
        await asyncio.sleep(1.5)

        # Screenshot 2: 10_dues_tracker.png
        p2 = OUT_DIR / "10_dues_tracker.png"
        await page.screenshot(path=str(p2))
        print("Saved 10_dues_tracker.png")

        # 4. Open Record Payment Modal
        print("Opening Record Payment modal...")
        await page.click('button:has-text("Record payment")')
        await page.wait_for_selector('text="Record Fee Payment"')
        await asyncio.sleep(1.0)

        # Screenshot 3: 11_record_payment_modal.png
        p3 = OUT_DIR / "11_record_payment_modal.png"
        await page.screenshot(path=str(p3))
        print("Saved 11_record_payment_modal.png")

        # 5. Fill and submit payment
        print("Filling payment details...")
        try:
            await page.select_option('#payment-member', label='Aman Verma (MEM-0001)')
        except Exception:
            await page.select_option('#payment-member', index=0)
        await asyncio.sleep(1.0)

        # Try selecting linked membership if options populated
        try:
            await page.wait_for_selector('#payment-membership option:nth-child(2)', timeout=3000)
            await page.select_option('#payment-membership', index=1)
        except Exception:
            pass
        await asyncio.sleep(0.5)

        # Fill amount if empty
        amount_val = await page.input_value('input[placeholder="Enter amount collected"]')
        if not amount_val:
            await page.fill('input[placeholder="Enter amount collected"]', '1500.00')
            await page.fill('input[placeholder="Total agreed cost"]', '1500.00')

        # Payment mode: UPI
        await page.select_option('#payment-method', value='upi')
        # Transaction reference
        await page.fill('input[placeholder="e.g. UPI Ref / UTR No"]', 'UPI-987654321001')
        # Notes
        await page.fill('#payment-notes', 'Full fee cleared via GPay QR')
        await asyncio.sleep(0.5)

        # Click submit
        print("Submitting payment...")
        await page.click('button:has-text("Record Payment & Generate Receipt")')
        
        # Wait for receipt modal
        await page.wait_for_selector('text="Official Receipt"', timeout=15000)
        await page.wait_for_selector('text="FEE RECEIPT"', timeout=15000)
        await asyncio.sleep(1.5)

        # Screenshot 4: 12_official_fee_receipt.png
        p4 = OUT_DIR / "12_official_fee_receipt.png"
        await page.screenshot(path=str(p4))
        print("Saved 12_official_fee_receipt.png")

        # Close receipt modal
        await page.click('button:has-text("Close")')
        await asyncio.sleep(1.0)

        await browser.close()

    # Copy files to artifact dir
    for fname in ["09_payments_dashboard.png", "10_dues_tracker.png", "11_record_payment_modal.png", "12_official_fee_receipt.png"]:
        src = OUT_DIR / fname
        dst = ARTIFACT_DIR / fname
        if src.exists():
            shutil.copy2(src, dst)
            print(f"Copied {fname} to artifact directory")

if __name__ == "__main__":
    asyncio.run(main())
