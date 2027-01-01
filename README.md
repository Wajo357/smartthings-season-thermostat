# SmartThings Season Virtual Thermostat (Edge Driver)

A 100% local SmartThings Edge Virtual Thermostat driver designed for homes using SmartThings Routines to coordinate space heaters, window/mini-split air conditioners, or multi-zone HVAC systems across changing seasons and occupancy modes.

## Why This Driver Exists

Standard virtual thermostats forget whether your home was in **Heating** or **Cooling** mode once you turn them **Off** (for example, when everyone leaves the house). When you return home during mild shoulder weather, a basic thermostat cannot tell whether the house should resume heating or cooling—forcing users to maintain dozens of helper virtual switches and variables.

**Season Virtual Thermostat** solves this inside a single local Edge device:

* **Persistent Season Memory (`Heating` / `Cooling` / `None`):** Setting the thermostat to `Heat` or `Cool` locks in your active season. Turning the thermostat `Off` when everyone leaves halts active heating/cooling (`idle`) while **preserving your remembered season**.
* **One-Command Season Resume + Routine Pulse:** When someone returns home, running **Resume Remembered Season** immediately restores `Heat` or `Cool` based on your remembered season and fires a `button.pushed` event so time-of-day room routines trigger cleanly.
* **Two-Tier Auto Mode vs. Setpoints:**
  * **Auto Cool Above (`78°F` default) & Auto Heat Below (`66°F` default):** Wider crossover boundaries that flip your **Season Memory** only when indoor temperatures swing past seasonal extremes.
  * **Heating & Cooling Setpoints (`68°F` / `75°F` defaults) + Hysteresis Deadband (`1.0°F` default):** Tight comfort bands that cycle your physical heaters and air conditioners on and off without short-cycling.
* **Built-In Temperature Calibration:** Apply a `-15°F` to `+15°F` temperature offset directly in Device Settings.
* **Multi-Device Support:** Toggle **Create Another Season Thermostat** in Device Settings to spawn additional independent zone thermostats.

## Quick Install (Shared Channel)

1. Open the [SmartThings Channel Invite](https://https://smartthings.com/invite/WnlLK5ZN3B2K) and enroll your SmartThings Hub.
2. Install **Season Virtual Thermostat** from the available drivers list.
3. In the SmartThings mobile app, tap **+ (Add Device) → Scan nearby** to create your first **Season Virtual Thermostat**.

## Example SmartThings Routines

1. **Feed Room Temperature:**
   * **If:** `[Living Room Temp Sensor]` temperature changes
   * **Then:** `Season Virtual Thermostat` → **Set Current Room Temperature**
2. **Everyone Leaves (`Location Mode = Away`):**
   * **If:** Location Mode changes to `Away`
   * **Then:** `Season Virtual Thermostat` → **Thermostat Mode: Off** *(Season Memory stays preserved)*
3. **Someone Arrives (`Location Mode = Home`):**
   * **If:** Location Mode changes to `Home`
   * **Then:** `Season Virtual Thermostat` → **Resume Remembered Season**
4. **Time-Window Room AC / Heater Trigger:**
   * **If:** Time is `6:30 PM – 11:00 PM` AND `Season Memory` is `Cooling` AND `Button` is `Pushed`
   * **Then:** Turn On Upstairs Air Conditioners
5. **Drive Physical Heating / Cooling Devices:**
   * **If:** `Thermostat Operating State` is `Heating` → Turn On Heaters *(and `Idle` → Turn Off Heaters)*
   * **If:** `Thermostat Operating State` is `Cooling` → Turn On Air Conditioners *(and `Idle` → Turn Off Air Conditioners)*

## Self-Hosting Installation

If you want to customize or deploy this driver under your own SmartThings namespace:

```bash
git clone https://github.com/Wajo357/smartthings-season-thermostat.git
cd smartthings-season-thermostat
./setup_capabilities.sh
smartthings edge:drivers:package . --assign --install
```

## License

MIT License — see [LICENSE](LICENSE) for details.
