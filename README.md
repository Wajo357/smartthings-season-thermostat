# SmartThings Season Virtual Thermostat (Edge Driver)

A 100% local SmartThings Edge Virtual Thermostat that **remembers your season and mode when turned Off**—so your SmartThings Routines always know whether to resume **Heating**, **Cooling**, or **Auto** when you come home.

## What Problem Does This Solve?

When everyone leaves the house and you turn a normal virtual thermostat **Off**, it forgets whether your home was in **Heating**, **Cooling**, or **Auto** mode. When you return home during mild spring or fall weather, your routines don't know whether to turn on the heat or the AC.

**Season Virtual Thermostat** fixes this in one device:
* **Remembers your season & mode while `Off`:** Turning it `Off` stops heating/cooling while saving your previous mode (`Auto`, `Heat`, or `Cool`) and **Current Season** (`Heating` or `Cooling`).
* **Smart one-tap button (`Resume / Sync Mode`):** When `Off`, it restores your exact previous mode (`Auto`, `Heat`, or `Cool`) and season (`Resumed`). When already active, it re-broadcasts all current states (`Synced`) so routines or cloud devices can re-sync, then resets to `Ready` after 3 seconds.
* **Simple Routine trigger (`House Status`):** Combines `Heat` / `Cool` and `Auto + Current Season` into a single status (`Heating`, `Cooling`, or `Off`) so your AC and heater routines only ever need **one condition**.
* **Clean, Uncluttered Device Screen:** Shows only your whole-house controls by default, with a Settings toggle (**Show Direct Heater / AC Setpoints**) if you also want Heating/Cooling Setpoints and Operating State visible.
* **Room Tile Summary:** Shows both the current room temperature and **House Status** right on the SmartThings Room tile (e.g., `71°F • Heating`).

---

## Quick Install

1. Open the [SmartThings Channel Invite](https://bestow-regional.api.smartthings.com/invite/WnlLK5ZN3B2K) and enroll your SmartThings Hub.
2. Click **Available Drivers** and install **Season Virtual Thermostat**.
3. Open the SmartThings app, tap **+ (Add Device) → Scan nearby**, and your **Season Virtual Thermostat** will appear.

---

## What Each Control Means (Plain-English Guide)

| Control on Device | What It Does | When You Use It |
| :--- | :--- | :--- |
| **Thermostat Mode** (`Off`, `Heat`, `Cool`, `Auto`) | Turns the virtual thermostat on/off or picks your mode. | Set to `Off` in your **Away** routine, or change manually anytime. |
| **House Status** (`Heating`, `Cooling`, `Off`) | **The main status for your Routines.** Automatically shows `Heating` (if Mode is `Heat` or `Auto + Heating`), `Cooling` (if Mode is `Cool` or `Auto + Cooling`), or `Off`. | Use **`If House Status is Cooling`** (or `Heating` / `Off`) in your AC and heater routines. |
| **Current Season** (`Heating`, `Cooling`, `None`) | Behind-the-scenes memory of what season it is, even while Thermostat Mode is `Off`. | Set automatically when you pick `Heat` or `Cool`, or by `Auto` mode thresholds. |
| **Resume / Sync Mode** (Button — `Ready` / `Synced` / `Resumed`) | Restores your previous mode (`Auto`, `Heat`, or `Cool`) when `Off`, or re-broadcasts current states when already active (auto-resets to `Ready` after 3 seconds). | Run **`Resume / Sync Mode`** in your **Home Arrival** routine (or tap manually to re-sync). |
| **Direct Heater / AC Setpoints** *(Hidden by default)* | Heating/Cooling Setpoints and `Operating State` (`Idle`, `Heating`, `Cooling`) around your Deadband. | Optional—enable **Show Direct Heater / AC Setpoints** in Settings if controlling a smart-plug heater/AC that lacks its own thermostat. |

---

## Recommended Routines Setup

1. **Sync Room Temperature (Required):**
   * **If:** `[Your Room Temp Sensor]` temperature changes
   * **Then:** `Season Virtual Thermostat` → **Set Current Room Temperature**
2. **Everyone Leaves (`Away`):**
   * **If:** Location Mode changes to `Away`
   * **Then:** `Season Virtual Thermostat` → **Thermostat Mode: Off**
3. **Someone Arrives (`Home`):**
   * **If:** Location Mode changes to `Home`
   * **Then:** `Season Virtual Thermostat` → **Resume / Sync Mode**
4. **Control Your Heaters & Air Conditioners:**
   * **If:** `Location Mode` is `Home` AND **House Status** is `Cooling` → Turn on your Air Conditioners
   * **If:** `Location Mode` is `Home` AND **House Status** is `Heating` → Turn on your Heaters / Thermostats
   * **If:** **House Status** is `Off` → Turn off your Air Conditioners / set Thermostats to `Eco`

---

## Settings Overview

* **Temperature Offset:** Adjust incoming sensor readings (`-15°` to `+15°`).
* **Hysteresis / Deadband:** Buffer (`1.0°` default) before `Operating State` cycles on/off.
* **Auto Mode - Switch to Cooling Above / Heating Below:** Temperatures (`78°` / `66°` defaults) where `Auto` mode automatically flips **Current Season**.
* **Show Thermostat Mode on Room Tile:** `Off` (default) shows `Temp • House Status`; `On` shows `Temp • Thermostat Mode`.
* **Show Direct Heater / AC Setpoints:** `Off` (default) hides the setpoints/operating state section; `On` reveals it for direct smart-plug control.
* **Create Another Season Thermostat:** Toggle on to create an extra independent thermostat for another floor or zone.

---

## Self-Hosting (Optional)

```bash
git clone https://github.com/Wajo357/smartthings-season-thermostat.git
cd smartthings-season-thermostat
./setup_capabilities.sh
smartthings edge:drivers:package . --assign --install
```

## License

MIT License — see [LICENSE](LICENSE) for details.
