#!/usr/bin/env bash
# Fetches the OpenStreetMap and Basel-Stadt data that streets.py and rhine.py read.
#   bash fetch_osm.sh <osm dir>
set -euo pipefail
cd "$1"
area="47.518,7.530,47.602,7.655"
agent="map-build-script/1.0"
ask() { curl -sf -m 170 -A "$agent" -o "$1.json" --data-urlencode "data=[out:json][timeout:120][bbox:$2];$3" https://overpass-api.de/api/interpreter; sleep 3; }

# q: every street a car or bike could use, a: every address, w: the middle line of the Rhine
ask q "$area" 'way["highway"~"^((motorway|trunk|primary|secondary|tertiary)(_link)?|unclassified|residential|living_street|pedestrian|service|track|cycleway|path|footway|busway|steps)$"];out body;>;out skel qt;'
ask a "$area" 'nwr["addr:housenumber"];out tags center qt;'
ask w "47.50,7.50,47.62,7.70" 'way["waterway"="river"]["name"~"Rh"];out geom;'
# The core zone with restricted motor traffic, Amt fuer Mobilitaet Basel-Stadt, CC BY 4.0
curl -sf -A "$agent" -o zone.geojson https://data.bs.ch/api/explore/v2.1/catalog/datasets/100253/exports/geojson
