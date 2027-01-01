local capabilities = require "st.capabilities"
local Driver = require "st.driver"
local log = require "log"

local REGIME_ID = "yellowdrum27443.currentSeason"
local ACTION_ID = "yellowdrum27443.seasonAction"
local TEMPIN_ID = "yellowdrum27443.externalTemperatureInput"
local DASH_ID = "yellowdrum27443.thermostatDashboard"
local ACTIVE_ID = "yellowdrum27443.houseStatus"

local cap_regime = capabilities[REGIME_ID]
local cap_action = capabilities[ACTION_ID]
local cap_tempin = capabilities[TEMPIN_ID]
local cap_dash = capabilities[DASH_ID]
local cap_active = capabilities[ACTIVE_ID]

local function emit_direct(device, event)
  local comp = device.profile and device.profile.components and device.profile.components.directControl
  if comp then
    device:emit_component_event(comp, event)
  end
end

local function sync_profile(device)
  local prefs = device.preferences or {}
  local target = (prefs.showDirectControl == true) and "season-thermostat-v34-direct" or "season-thermostat-v34"
  if device:get_field("active_profile") ~= target then
    device:set_field("active_profile", target, { persist = true })
    device:try_update_metadata({ profile = target })
  end
end

local function update_dashboard(device)
  local temp = device:get_field("temp") or 70.0
  local mode = device:get_field("mode") or "off"
  local regime = device:get_field("regime") or "None"
  local active_act = "Off"
  if mode == "heat" or (mode == "auto" and regime == "Heating") then
    active_act = "Heating"
  elseif mode == "cool" or (mode == "auto" and regime == "Cooling") then
    active_act = "Cooling"
  end
  local prefs = device.preferences or {}
  local use_mode = (prefs.useModeOnTile == true)
  local status = use_mode and (mode:sub(1, 1):upper() .. mode:sub(2)) or active_act
  device:emit_event(cap_active.houseStatus(active_act))
  device:emit_event(cap_dash.summary(string.format("%.0f°F • %s", temp, status)))
end

local function set_action_status(device, status_text)
  device:set_field("action_status", status_text, { persist = true })
  device:emit_event(cap_action.status(status_text))
  if status_text ~= "Ready" then
    device.thread:call_with_delay(3, function()
      device:set_field("action_status", "Ready", { persist = true })
      device:emit_event(cap_action.status("Ready"))
    end)
  end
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
      device:emit_event(cap_regime.currentSeason("Cooling"))
    elseif temp <= auto_heat and regime ~= "Heating" then
      regime = "Heating"
      device:set_field("regime", regime, { persist = true })
      device:emit_event(cap_regime.currentSeason("Heating"))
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
    emit_direct(device, capabilities.thermostatOperatingState.thermostatOperatingState(next_op))
  end
  update_dashboard(device)
end

local function apply_mode(device, mode, status_label)
  device:set_field("mode", mode, { persist = true })
  device:emit_event(capabilities.thermostatMode.thermostatMode(mode))

  if mode ~= "off" then
    device:set_field("prev_mode", mode, { persist = true })
  end

  if mode == "heat" then
    device:set_field("regime", "Heating", { persist = true })
    device:emit_event(cap_regime.currentSeason("Heating"))
  elseif mode == "cool" then
    device:set_field("regime", "Cooling", { persist = true })
    device:emit_event(cap_regime.currentSeason("Cooling"))
  end

  if status_label then
    set_action_status(device, status_label)
  end
  evaluate_hvac(device)
end

local function handle_set_regime(driver, device, cmd)
  local val = (cmd.args and cmd.args.value) or cmd.command
  if val == "setHeating" then val = "Heating" end
  if val == "setCooling" then val = "Cooling" end
  if val == "clearSeason" then val = "None" end

  device:set_field("regime", val, { persist = true })
  device:emit_event(cap_regime.currentSeason(val))

  local cur_mode = device:get_field("mode") or "off"
  if val == "Heating" then
    local target = (cur_mode == "auto") and "auto" or "heat"
    apply_mode(device, target, "Ready")
  elseif val == "Cooling" then
    local target = (cur_mode == "auto") and "auto" or "cool"
    apply_mode(device, target, "Ready")
  else
    apply_mode(device, "off", "Ready")
  end
end

local function handle_resume_season(driver, device, cmd)
  local cur_mode = device:get_field("mode") or "off"
  local prev = device:get_field("prev_mode")
  local regime = device:get_field("regime") or "None"
  if cur_mode ~= "off" then
    device:emit_event(capabilities.thermostatMode.thermostatMode(cur_mode))
    device:emit_event(cap_regime.currentSeason(regime))
    set_action_status(device, "Synced")
    evaluate_hvac(device)
  elseif prev == "auto" then
    apply_mode(device, "auto", "Resumed")
  elseif regime == "Heating" or prev == "heat" then
    apply_mode(device, "heat", "Resumed")
  elseif regime == "Cooling" or prev == "cool" then
    apply_mode(device, "cool", "Resumed")
  else
    set_action_status(device, "Ready")
  end
end

local function handle_set_temp(driver, device, cmd)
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
    profile = "season-thermostat-v34",
    manufacturer = "CustomEdge",
    model = "SeasonThermostatV1",
    vendor_provided_label = "Season Virtual Thermostat",
  })
end

local function device_init(driver, device)
  log.info("Initializing Season Virtual Thermostat: " .. tostring(device.label))
  sync_profile(device)
  device:emit_event(capabilities.thermostatMode.supportedThermostatModes({ "off", "heat", "cool", "auto" }))

  local mode = device:get_field("mode") or "off"
  local regime = device:get_field("regime") or "None"
  local op = device:get_field("op_state") or "idle"
  local heat_sp = device:get_field("heat_sp") or 68.0
  local cool_sp = device:get_field("cool_sp") or 75.0
  local temp = device:get_field("temp") or 70.0
  local raw = device:get_field("raw_temp") or temp
  local act_status = device:get_field("action_status") or "Ready"

  device:emit_event(capabilities.thermostatMode.thermostatMode(mode))
  device:emit_event(cap_regime.currentSeason(regime))
  emit_direct(device, capabilities.thermostatOperatingState.thermostatOperatingState(op))
  emit_direct(device, capabilities.thermostatHeatingSetpoint.heatingSetpoint({ value = heat_sp, unit = "F" }))
  emit_direct(device, capabilities.thermostatCoolingSetpoint.coolingSetpoint({ value = cool_sp, unit = "F" }))
  device:emit_event(capabilities.temperatureMeasurement.temperature({ value = temp, unit = "F" }))
  device:emit_event(cap_tempin.rawTemperature(raw))
  set_action_status(device, act_status)
  evaluate_hvac(device)
end

local function info_changed(driver, device, event, args)
  sync_profile(device)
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
  discovery = function(driver, opts, cons)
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
      [capabilities.thermostatMode.commands.setThermostatMode.NAME] = function(driver, dev, cmd)
        apply_mode(dev, cmd.args.mode, "Ready")
      end,
      [capabilities.thermostatMode.commands.off.NAME] = function(driver, dev) apply_mode(dev, "off", "Ready") end,
      [capabilities.thermostatMode.commands.heat.NAME] = function(driver, dev) apply_mode(dev, "heat", "Ready") end,
      [capabilities.thermostatMode.commands.cool.NAME] = function(driver, dev) apply_mode(dev, "cool", "Ready") end,
      [capabilities.thermostatMode.commands.auto.NAME] = function(driver, dev) apply_mode(dev, "auto", "Ready") end,
    },
    [capabilities.thermostatHeatingSetpoint.ID] = {
      [capabilities.thermostatHeatingSetpoint.commands.setHeatingSetpoint.NAME] = function(driver, dev, cmd)
        dev:set_field("heat_sp", cmd.args.setpoint, { persist = true })
        emit_direct(dev, capabilities.thermostatHeatingSetpoint.heatingSetpoint({ value = cmd.args.setpoint, unit = "F" }))
        evaluate_hvac(dev)
      end,
    },
    [capabilities.thermostatCoolingSetpoint.ID] = {
      [capabilities.thermostatCoolingSetpoint.commands.setCoolingSetpoint.NAME] = function(driver, dev, cmd)
        dev:set_field("cool_sp", cmd.args.setpoint, { persist = true })
        emit_direct(dev, capabilities.thermostatCoolingSetpoint.coolingSetpoint({ value = cmd.args.setpoint, unit = "F" }))
        evaluate_hvac(dev)
      end,
    },
    [REGIME_ID] = {
      setCurrentSeason = handle_set_regime,
      setHeating = handle_set_regime,
      setCooling = handle_set_regime,
      clearSeason = handle_set_regime,
    },
    [ACTION_ID] = {
      resumeSeason = handle_resume_season,
      setSeasonAction = handle_resume_season,
    },
    [TEMPIN_ID] = {
      setTemperature = handle_set_temp,
    },
  },
})

season_driver:run()
