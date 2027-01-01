local capabilities = require "st.capabilities"
local Driver = require "st.driver"
local log = require "log"

local REGIME_ID = "yellowdrum27443.seasonRegime"
local ACTION_ID = "yellowdrum27443.seasonTrigger"
local TEMPIN_ID = "yellowdrum27443.externalTemperatureInput"

local cap_regime = capabilities[REGIME_ID]
local cap_action = capabilities[ACTION_ID]
local cap_tempin = capabilities[TEMPIN_ID]

local function fire_pulse(device, reason)
  device:emit_event(capabilities.button.button.pushed({ state_change = true }))
  device:emit_event(cap_action.lastTrigger(reason .. " @ " .. os.date("%H:%M:%S")))
end

local function evaluate_hvac(device)
  local mode = device:get_field("mode") or "off"
  local regime = device:get_field("regime") or "None"
  local temp = device:get_field("temp") or 70.0
  local heat_sp = device:get_field("heat_sp") or 68.0
  local cool_sp = device:get_field("cool_sp") or 75.0
  local op = device:get_field("op_state") or "idle"

  local prefs = device.preferences or {}
  local db = tonumber(prefs.deadband) or 1.0
  local auto_cool = tonumber(prefs.autoCoolThreshold) or 78.0
  local auto_heat = tonumber(prefs.autoHeatThreshold) or 66.0

  if mode == "auto" then
    if temp >= auto_cool and regime ~= "Cooling" then
      regime = "Cooling"
      device:set_field("regime", regime, { persist = true })
      device:emit_event(cap_regime.seasonRegime("Cooling"))
      fire_pulse(device, "Auto->Cooling")
    elseif temp <= auto_heat and regime ~= "Heating" then
      regime = "Heating"
      device:set_field("regime", regime, { persist = true })
      device:emit_event(cap_regime.seasonRegime("Heating"))
      fire_pulse(device, "Auto->Heating")
    end
  end

  local next_op
  if mode == "heat" or (mode == "auto" and regime == "Heating") then
    if temp <= (heat_sp - db) then
      next_op = "heating"
    elseif temp >= (heat_sp + db) then
      next_op = "idle"
    else
      next_op = (op == "heating") and "heating" or "idle"
    end
  elseif mode == "cool" or (mode == "auto" and regime == "Cooling") then
    if temp >= (cool_sp + db) then
      next_op = "cooling"
    elseif temp <= (cool_sp - db) then
      next_op = "idle"
    else
      next_op = (op == "cooling") and "cooling" or "idle"
    end
  else
    next_op = "idle"
  end

  if next_op ~= op then
    device:set_field("op_state", next_op, { persist = true })
    device:emit_event(capabilities.thermostatOperatingState.thermostatOperatingState(next_op))
  end
end

local function apply_mode(device, mode, pulse_reason)
  device:set_field("mode", mode, { persist = true })
  device:emit_event(capabilities.thermostatMode.thermostatMode(mode))

  if mode == "heat" then
    device:set_field("regime", "Heating", { persist = true })
    device:emit_event(cap_regime.seasonRegime("Heating"))
  elseif mode == "cool" then
    device:set_field("regime", "Cooling", { persist = true })
    device:emit_event(cap_regime.seasonRegime("Cooling"))
  end

  if pulse_reason then
    fire_pulse(device, pulse_reason)
  end
  evaluate_hvac(device)
end

local function handle_set_regime(_, device, cmd)
  local val = (cmd.args and cmd.args.value) or cmd.command
  if val == "setHeating" then val = "Heating" end
  if val == "setCooling" then val = "Cooling" end
  if val == "clearSeason" then val = "None" end

  device:set_field("regime", val, { persist = true })
  device:emit_event(cap_regime.seasonRegime(val))

  if val == "Heating" then
    apply_mode(device, "heat", "Season->Heating")
  elseif val == "Cooling" then
    apply_mode(device, "cool", "Season->Cooling")
  else
    apply_mode(device, "off", "Season->Cleared")
  end
end

local function handle_resume_season(_, device, _)
  local regime = device:get_field("regime") or "None"
  if regime == "Heating" then
    apply_mode(device, "heat", "Resume->Heating")
  elseif regime == "Cooling" then
    apply_mode(device, "cool", "Resume->Cooling")
  else
    fire_pulse(device, "Resume->NoSeason")
  end
end

local function handle_pulse(_, device, _)
  fire_pulse(device, "ManualPulse")
end

local function handle_set_temp(_, device, cmd)
  local raw = tonumber(cmd.args.temperature)
  if not raw then return end
  local offset = tonumber((device.preferences or {}).tempOffset) or 0.0
  local adj = raw + offset
  device:set_field("raw_temp", raw, { persist = true })
  device:set_field("temp", adj, { persist = true })
  device:emit_event(cap_tempin.rawTemperature(raw))
  device:emit_event(capabilities.temperatureMeasurement.temperature({ value = adj, unit = "F" }))
  evaluate_hvac(device)
end

local function create_child(driver, index)
  driver:try_create_device({
    type = "LAN",
    device_network_id = string.format("season-thermostat-%d-%d", os.time(), index),
    label = index == 1 and "Season Virtual Thermostat" or ("Season Virtual Thermostat " .. index),
    profile = "season-thermostat",
    manufacturer = "CustomEdge",
    model = "SeasonThermostatV1",
    vendor_provided_label = "Season Virtual Thermostat",
  })
end

local function device_init(_, device)
  log.info("Initializing Season Virtual Thermostat: " .. tostring(device.label))
  device:emit_event(capabilities.thermostatMode.supportedThermostatModes({ "off", "heat", "cool", "auto" }))
  device:emit_event(capabilities.button.supportedButtonValues({ "pushed" }))
  device:emit_event(capabilities.button.numberOfButtons(1))

  local mode = device:get_field("mode") or "off"
  local regime = device:get_field("regime") or "None"
  local op = device:get_field("op_state") or "idle"
  local heat_sp = device:get_field("heat_sp") or 68.0
  local cool_sp = device:get_field("cool_sp") or 75.0
  local temp = device:get_field("temp") or 70.0
  local raw = device:get_field("raw_temp") or temp

  device:emit_event(capabilities.thermostatMode.thermostatMode(mode))
  device:emit_event(cap_regime.seasonRegime(regime))
  device:emit_event(capabilities.thermostatOperatingState.thermostatOperatingState(op))
  device:emit_event(capabilities.thermostatHeatingSetpoint.heatingSetpoint({ value = heat_sp, unit = "F" }))
  device:emit_event(capabilities.thermostatCoolingSetpoint.coolingSetpoint({ value = cool_sp, unit = "F" }))
  device:emit_event(capabilities.temperatureMeasurement.temperature({ value = temp, unit = "F" }))
  device:emit_event(cap_tempin.rawTemperature(raw))
end

local function info_changed(driver, device, _, args)
  local raw = device:get_field("raw_temp")
  if raw then
    local offset = tonumber((device.preferences or {}).tempOffset) or 0.0
    local adj = raw + offset
    device:set_field("temp", adj, { persist = true })
    device:emit_event(capabilities.temperatureMeasurement.temperature({ value = adj, unit = "F" }))
  end
  evaluate_hvac(device)

  if device.preferences and device.preferences.createAnother and not (args.old_st_store and args.old_st_store.preferences and args.old_st_store.preferences.createAnother) then
    create_child(driver, #driver:get_devices() + 1)
  end
end

local season_driver = Driver("season-virtual-thermostat", {
  discovery = function(driver, _, _)
    if #driver:get_devices() == 0 then
      create_child(driver, 1)
    end
  end,
  lifecycle_handlers = {
    init = device_init,
    infoChanged = info_changed,
  },
  capability_handlers = {
    [capabilities.thermostatMode.ID] = {
      [capabilities.thermostatMode.commands.setThermostatMode.NAME] = function(_, dev, cmd)
        apply_mode(dev, cmd.args.mode, "Mode->" .. cmd.args.mode)
      end,
      [capabilities.thermostatMode.commands.off.NAME] = function(_, dev) apply_mode(dev, "off", "Mode->off") end,
      [capabilities.thermostatMode.commands.heat.NAME] = function(_, dev) apply_mode(dev, "heat", "Mode->heat") end,
      [capabilities.thermostatMode.commands.cool.NAME] = function(_, dev) apply_mode(dev, "cool", "Mode->cool") end,
      [capabilities.thermostatMode.commands.auto.NAME] = function(_, dev) apply_mode(dev, "auto", "Mode->auto") end,
    },
    [capabilities.thermostatHeatingSetpoint.ID] = {
      [capabilities.thermostatHeatingSetpoint.commands.setHeatingSetpoint.NAME] = function(_, dev, cmd)
        dev:set_field("heat_sp", cmd.args.setpoint, { persist = true })
        dev:emit_event(capabilities.thermostatHeatingSetpoint.heatingSetpoint({ value = cmd.args.setpoint, unit = "F" }))
        evaluate_hvac(dev)
      end,
    },
    [capabilities.thermostatCoolingSetpoint.ID] = {
      [capabilities.thermostatCoolingSetpoint.commands.setCoolingSetpoint.NAME] = function(_, dev, cmd)
        dev:set_field("cool_sp", cmd.args.setpoint, { persist = true })
        dev:emit_event(capabilities.thermostatCoolingSetpoint.coolingSetpoint({ value = cmd.args.setpoint, unit = "F" }))
        evaluate_hvac(dev)
      end,
    },
    [capabilities.momentary.ID] = {
      [capabilities.momentary.commands.push.NAME] = handle_pulse,
    },
    [REGIME_ID] = {
      setSeasonRegime = handle_set_regime,
      setHeating = handle_set_regime,
      setCooling = handle_set_regime,
      clearSeason = handle_set_regime,
    },
    [ACTION_ID] = {
      resumeSeason = handle_resume_season,
      pulseTrigger = handle_pulse,
    },
    [TEMPIN_ID] = {
      setTemperature = handle_set_temp,
    },
  },
})

season_driver:run()
