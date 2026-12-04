# 🛡️ 100K Users Scale & Architectural Guardrails
### OnyxFit / GymMobile — Performance & Scalability Rules

> [!IMPORTANT]
> **MANDATORY INSTRUCTION FOR ALL DEVELOPERS & AI AGENTS:**
> Before writing or modifying any code in the `mobile/gym_mobile` project, you **MUST** verify your implementation against these 6 non-negotiable rules. 
> This app is engineered to scale smoothly to **100,000+ (1 Lakh) active users** without server crashes, unexpected cloud bills, battery drain, or UI lag on budget Android smartphones.

---

## 1. Zero Cloud Traffic for Free Users (Local-First Engine)
- **Constraint**: Free users (non-gym members) **MUST NOT** trigger any HTTP/API calls to the FastAPI backend.
- **Why**: 1 Lakh users querying a server 10 times a day = 1,000,000 daily requests. This would crash a startup server and generate massive cloud hosting bills.
- **Rule**:
  - All step tracking, water logging, workout plans, exercise guides, and BMI calculations **MUST run 100% on-device** using **Hive** local storage.
  - Network requests (`api_client.dart`) are **STRICTLY PROHIBITED** unless the user explicitly taps "Connect to Gym" and enters a Gym Code / scans a Gym QR pass.
  - If network is offline, the app must remain 100% functional for all free features.

---

## 2. Zero Battery Drain (Hardware Sensor, No Polling)
- **Constraint**: Never run continuous polling loops, background GPS location tracking, or persistent wake-locks for step counting.
- **Why**: Background CPU loops drain phone batteries in 2-3 hours and cause device overheating, leading to immediate app uninstalls and 1-star reviews.
- **Rule**:
  - Always hook into the Android/iOS built-in hardware step-counter chip (`Sensor.TYPE_STEP_COUNTER` via the `pedometer` plugin).
  - Use **event-driven passive stream listeners** (`stepCountStream.listen(...)`). The OS notifies the app only when hardware registers a step; the app does not poll the hardware.
  - Pause or reduce listeners appropriately when the app enters background if continuous background counting is not requested by the user.

---

## 3. Granular Widget Rebuilding (60 FPS on Budget Android Phones)
- **Constraint**: Never call `setState()` at the parent/page level when high-frequency metrics (live steps, elapsed workout timer, rest countdown) update.
- **Why**: A huge portion of users use budget Android phones (3GB-4GB RAM). Rebuilding an entire screen every second drops frames to 15-20 FPS and causes visible stutter.
- **Rule**:
  - Isolate high-frequency updating widgets into micro-components using `ValueListenableBuilder` or targeted `Consumer` widgets.
  - Only the exact `Text` widget showing the timer or step count should rebuild; the surrounding cards, icons, and layout must remain static.
  - Always use `const` constructors wherever possible to allow the Flutter compiler to skip widget reconstruction.

---

## 4. Zero Memory Leaks & Mandatory Lifecycle Disposal
- **Constraint**: No unmanaged streams, open controllers, or running timers left in memory.
- **Why**: Memory leaks compound rapidly during long workout sessions, resulting in Android Out-Of-Memory (OOM) fatal crashes.
- **Rule**:
  - Every `Timer` (rest stopwatch, workout timer) must be cancelled in `dispose()`.
  - Every `StreamSubscription` (pedometer stream, sensor stream) must be cancelled in `dispose()`.
  - Every `TextEditingController`, `AnimationController`, and `ScrollController` must be disposed cleanly.
  - Never retain strong references to `BuildContext` across asynchronous gaps.

---

## 5. Daily Data Aggregation (Local Storage Bloat Protection)
- **Constraint**: Never store high-frequency raw step pulses or second-by-second timestamps in the local database.
- **Why**: Storing raw sensor events creates millions of rows, bloating local phone storage to hundreds of megabytes and corrupting database files.
- **Rule**:
  - Store data in a **Daily Aggregated Rollup** format:
    ```json
    {
      "date": "2026-11-04",
      "steps": 7420,
      "distance_km": 4.8,
      "calories_kcal": 320,
      "water_ml": 2500
    }
    ```
  - Use the ISO date string (`YYYY-MM-DD`) as the primary key in Hive box for instantaneous $O(1)$ read and write performance.
  - Even after 3 years of daily usage, the user's data will consume less than 1 Megabyte of storage.

---

## 6. Request Throttling & Offline Caching for Gym Mode
- **Constraint**: When a paying gym member uses cloud features, prevent API flooding.
- **Why**: Gym basements often have unstable or fluctuating cellular networks (4G/5G dropping to 2G/E).
- **Rule**:
  - Apply client-side **Debouncing (300ms - 500ms)** and **Throttling** on all API actions.
  - **Cache First, Sync Later**: When a member loads their daily workout prescribed by a coach, immediately cache it in local Hive. If they enter a dead-zone gym floor, their workout plan still opens instantly in 0.01 seconds.
  - Implement exponential backoff for retrying failed network requests instead of infinite immediate retries.

---

## 📋 Implementation Verification Checklist
Before submitting any code change in `mobile/gym_mobile`, verify:

- [ ] Does this feature run without hitting the cloud backend for free users?
- [ ] Are all StreamSubscriptions, Timers, and Controllers closed in `dispose()`?
- [ ] Is dynamic state isolated to prevent full-screen re-renders?
- [ ] Are daily metrics aggregated into single daily records?
- [ ] Are all UI assets and colors strictly aligned with `DESIGN.md` (Obsidian Aurum)?
- [ ] Does this run smoothly on a low-end Android device without battery drain?
