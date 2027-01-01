#!/usr/bin/env bash
set -euo pipefail

echo "Creating custom SmartThings capabilities for Season Virtual Thermostat..."

cat << 'JSON' > /tmp/cap_regime.json
{
  "name": "Season Regime",
  "attributes": {
    "seasonRegime": {
      "schema": {
        "type": "object",
        "properties": { "value": { "type": "string", "enum": ["Heating", "Cooling", "None"] } },
        "additionalProperties": false,
        "required": ["value"]
      },
      "setter": "setSeasonRegime",
      "enumCommands": [
        { "command": "setHeating", "value": "Heating" },
        { "command": "setCooling", "value": "Cooling" },
        { "command": "clearSeason", "value": "None" }
      ]
    }
  },
  "commands": {
    "setSeasonRegime": {
      "name": "setSeasonRegime",
      "arguments": [{ "name": "value", "optional": false, "schema": { "type": "string", "enum": ["Heating", "Cooling", "None"] } }]
    },
    "setHeating": { "name": "setHeating", "arguments": [] },
    "setCooling": { "name": "setCooling", "arguments": [] },
    "clearSeason": { "name": "clearSeason", "arguments": [] }
  }
}
JSON

cat << 'JSON' > /tmp/cap_action.json
{
  "name": "Season Trigger",
  "attributes": {
    "lastTrigger": {
      "schema": {
        "type": "object",
        "properties": { "value": { "type": "string" } },
        "additionalProperties": false,
        "required": ["value"]
      }
    }
  },
  "commands": {
    "resumeSeason": { "name": "resumeSeason", "arguments": [] },
    "pulseTrigger": { "name": "pulseTrigger", "arguments": [] }
  }
}
JSON

cat << 'JSON' > /tmp/cap_temp_in.json
{
  "name": "External Temperature Input",
  "attributes": {
    "rawTemperature": {
      "schema": {
        "type": "object",
        "properties": { "value": { "type": "number", "minimum": -50, "maximum": 150 } },
        "additionalProperties": false,
        "required": ["value"]
      },
      "setter": "setTemperature"
    }
  },
  "commands": {
    "setTemperature": {
      "name": "setTemperature",
      "arguments": [{ "name": "temperature", "optional": false, "schema": { "type": "number", "minimum": -50, "maximum": 150 } }]
    }
  }
}
JSON

REGIME_ID=$(smartthings capabilities:create -i /tmp/cap_regime.json -j | python3 -c "import sys,json; print(json.load(sys.stdin)['id'])")
ACTION_ID=$(smartthings capabilities:create -i /tmp/cap_action.json -j | python3 -c "import sys,json; print(json.load(sys.stdin)['id'])")
TEMPIN_ID=$(smartthings capabilities:create -i /tmp/cap_temp_in.json -j | python3 -c "import sys,json; print(json.load(sys.stdin)['id'])")

cat << JSON > /tmp/pres_regime.json
{
  "id": "$REGIME_ID",
  "version": 1,
  "dashboard": { "states": [{ "label": "Season: {{seasonRegime.value}}" }], "actions": [] },
  "detailView": [{
    "label": "Active Season Memory",
    "displayType": "list",
    "list": {
      "command": { "name": "setSeasonRegime", "alternatives": [{ "key": "Heating", "value": "Heating" }, { "key": "Cooling", "value": "Cooling" }, { "key": "None", "value": "None" }] },
      "state": { "value": "seasonRegime.value", "alternatives": [{ "key": "Heating", "value": "Heating" }, { "key": "Cooling", "value": "Cooling" }, { "key": "None", "value": "None" }] }
    }
  }],
  "automation": {
    "conditions": [{ "label": "Season Memory", "displayType": "list", "list": { "value": "seasonRegime.value", "alternatives": [{ "key": "Heating", "value": "Heating" }, { "key": "Cooling", "value": "Cooling" }, { "key": "None", "value": "None" }] } }],
    "actions": [{ "label": "Set Season Memory & Activate", "displayType": "list", "list": { "command": "setSeasonRegime", "alternatives": [{ "key": "Heating", "value": "Heating" }, { "key": "Cooling", "value": "Cooling" }, { "key": "None", "value": "None" }] } }]
  }
}
JSON

cat << JSON > /tmp/pres_action.json
{
  "id": "$ACTION_ID",
  "version": 1,
  "detailView": [
    { "label": "Resume Remembered Season", "displayType": "pushButton", "pushButton": { "command": "resumeSeason" } },
    { "label": "Pulse Room Routine Trigger", "displayType": "pushButton", "pushButton": { "command": "pulseTrigger" } }
  ],
  "automation": {
    "conditions": [],
    "actions": [
      { "label": "Resume Remembered Season", "displayType": "pushButton", "pushButton": { "command": "resumeSeason" } },
      { "label": "Pulse Room Routine Trigger", "displayType": "pushButton", "pushButton": { "command": "pulseTrigger" } }
    ]
  }
}
JSON

cat << JSON > /tmp/pres_temp_in.json
{
  "id": "$TEMPIN_ID",
  "version": 1,
  "detailView": [{ "label": "Feed Room Temperature", "displayType": "numberField", "numberField": { "command": "setTemperature", "value": "rawTemperature.value", "range": [-50, 150] } }],
  "automation": {
    "conditions": [],
    "actions": [{ "label": "Set Current Room Temperature", "displayType": "numberField", "numberField": { "command": "setTemperature", "range": [-50, 150] } }]
  }
}
JSON

smartthings capabilities:presentation:create "$REGIME_ID" 1 -i /tmp/pres_regime.json
smartthings capabilities:presentation:create "$ACTION_ID" 1 -i /tmp/pres_action.json
smartthings capabilities:presentation:create "$TEMPIN_ID" 1 -i /tmp/pres_temp_in.json

sed -i -E "s/[a-z0-9]+\.seasonRegime/$REGIME_ID/g" profiles/season-thermostat.yml src/init.lua
sed -i -E "s/[a-z0-9]+\.seasonTrigger/$ACTION_ID/g" profiles/season-thermostat.yml src/init.lua
sed -i -E "s/[a-z0-9]+\.externalTemperatureInput/$TEMPIN_ID/g" profiles/season-thermostat.yml src/init.lua
rm -f /tmp/cap_*.json /tmp/pres_*.json

echo "Done! Now run: smartthings edge:drivers:package . --assign --install"
