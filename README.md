# SmartThings Season Virtual Thermostat (Edge Driver)

A 100% local SmartThings Edge Virtual Thermostat driver designed for homes using SmartThings Routines to coordinate space heaters, window/mini-split air conditioners, or multi-zone HVAC systems across changing seasons and occupancy modes.

## Why This Driver Exists

Standard virtual thermostats forget whether your home was in **Heating** or **Cooling** mode—or whether you were in **Auto** mode—once you turn them **Off** (for example, when everyone leaves the house). In addition, SmartThings Routines cannot easily combine `(Mode == Cool) OR (Mode == Auto AND Season == Cooling)` into a single condition.

**Season Virtual Thermostat** solves both inside a single local Edge device:

* **Combined Room Tile Display (`71°F • Heating` / `Cooling` / `Off`):** Displays both the current room temperature and **House Status** directly on the SmartThings Room tile (with a setting toggle to display **Thermostat Mode** instead).
* **House Status (`Heating` / `Cooling` / `Off`):** Single-attribute effective HVAC status (`Heat` or `Auto + Heating` → `Heating`; `Cool` or `Auto + Cooling` → `Cooling`; `Off` → `Off`) so every schedule and arrival routine only needs one simple condition.
* **Persistent Current Season & Previous Mode Memory:** Setting the thermostat to `Heat`, `Cool`, or `Auto` locks in your **Current Season** (`Heating` / `Cooling` / `None`) and remembers your active mode (`Auto`, `Heat`, or `Cool`). Turning the thermostat `Off` when everyone leaves halts active HVAC while preserving both.
* **One-Command Season Resume (`Resume Previous Season`):** Available both inside the device screen and directly inside SmartThings Routines so arriving home restores `Auto`, `Heat`, or `Cool` along with your remembered **Current Season**.
* **Two-Tier Auto Mode vs. Setpoints:**
  * **Auto Cool Above (`78°F` default) & Auto Heat Below (`66°F` default):** Wider crossover boundaries that flip your **Current Season** only when indoor temperatures swing past seasonal extremes.
  * **Heating & Cooling Setpoints (`68°F` / `75°F` defaults) + Hysteresis Deadband (`1.0°F` default):** Tight comfort bands that cycle smart-plug heaters or coolers via `Thermostat Operating State`.
* **Built-In Temperature Calibration:** Apply a `-15°F` to `+15°F` temperature offset directly in Device Settings.
* **Multi-Device Support:** Toggle **Create Another Season Thermostat** in Device Settings to spawn additional independent zone thermostats.

## Quick Install (Shared Channel)

1. Open the [SmartThings Channel Invite](https://https://smartthings.com/invite/WnlLK5ZN3B2K) and enroll your SmartThings Hub.
2. Install **Season Virtual Thermostat** from the available drivers list.
3. In the SmartThings mobile app, tap **+ (Add Device) → Scan nearby** to create your first **Season Virtual Thermostat**.

## Example SmartThings Routines

1. **Feed Room Temperature (Rules API or Routine):**
   * **If:** `[Living Room Temp Sensor]` temperature changes
   * **Then:** `Season Virtual Thermostat` → **Set Current Room Temperature**
2. **Everyone Leaves (`Location Mode = Away`):**
   * **If:** Location Mode changes to `Away`
   * **Then:** `Season Virtual Thermostat` → **Thermostat Mode: Off** *(Remembers `Auto` / `Heat` / `Cool` and **Current Season**)*
3. **Someone Arrives (`Location Mode = Home`):**
   * **If:** Location Mode changes to `Home`
   * **Then:** `Season Virtual Thermostat` → **Season Action: Resume Previous Season**
4. **Coordinate Per-Room ACs or Zone Thermostats:**
   * **If:** `Location Mode` is `Home` AND **House Status** is `Cooling`
   * **Then:** Turn On Room Air Conditioner *(works automatically for both `Cool` and `Auto + Cooling`)*
5. **Auto-Mode Alerts:**
   * **If:** `Thermostat Mode` is `Auto` AND **Current Season** changes to `Heating` *(or `Cooling`)*
   * **Then:** Send notification to members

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
