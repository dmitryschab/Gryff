// The two Gryff map styles, as MapLibre style objects on the OpenMapTiles schema.
// Zoom numbers in this file are the zooms of our 256 px tiles; MapLibre counts one less.

const themes = {
  light: {
    land: '#F4F5F7', water: '#C9D8FF', park: '#DCEFD8', building: '#ECEEF2',
    rail: '#CDD2DB', border: '#B4BBC9',
    casing: { major: '#D5DAE4', mid: '#DDE1E9', minor: '#E3E6ED' },
    street: { major: '#FFFFFF', mid: '#FFFFFF', minor: '#FFFFFF', path: '#FFFFFF' },
    tunnel: '#E7EAF0',
    label: '#596072', labelQuiet: '#6E7688', halo: '#FFFFFF', placeHalo: '#F4F5F7',
    waterLabel: '#4A67C9',
  },
  dark: {
    land: '#0A0D14', water: '#10265F', park: '#0F2219', building: '#131824',
    rail: '#232936', border: '#4A5468',
    casing: { major: '#0A0D14', mid: '#0A0D14', minor: '#0A0D14' },
    street: { major: '#3D475E', mid: '#343D51', minor: '#2A3142', path: '#1E2432' },
    tunnel: '#1A202D',
    label: '#A3ACC0', labelQuiet: '#8C96AB', halo: '#0A0D14', placeHalo: '#0A0D14',
    waterLabel: '#7F9BEA',
  },
};

const src = 'omt';
/** Interpolates over our tile zooms: z(12, 1, 16, 8). */
const z = (...stops) => ['interpolate', ['exponential', 1.5], ['zoom'],
  ...stops.map((v, i) => (i % 2 ? v : v - 1))];
const isClass = (...c) => ['in', ['get', 'class'], ['literal', c]];
const ground = ['!=', ['get', 'brunnel'], 'tunnel'];
const notRamp = ['!=', ['get', 'ramp'], 1];
const name = ['get', 'name'];
const notTunnel = ['!', ['in', 'tunnel', name]];

// Street groups from quiet to important; widths in logical pixels at zoom 12..16.
const streets = [
  { id: 'service', from: 15, f: ['all', isClass('service'), ['!', ['has', 'service']]],
    tone: 'minor', w: [15, 1.4, 16, 3.4] },
  { id: 'minor', from: 13, f: isClass('minor'), tone: 'minor', w: [13, 0.7, 14, 2, 15, 4.4, 16, 8] },
  { id: 'ramp', from: 13, f: ['all', isClass('motorway', 'trunk', 'primary', 'secondary', 'tertiary'), ['==', ['get', 'ramp'], 1]],
    tone: 'mid', w: [13, 1.2, 14, 2.4, 15, 4.4, 16, 7.5] },
  { id: 'tertiary', from: 12, f: ['all', isClass('tertiary'), notRamp],
    tone: 'mid', w: [12, 0.9, 13, 1.8, 14, 3.6, 15, 6.6, 16, 11] },
  { id: 'secondary', from: 12, f: ['all', isClass('secondary'), notRamp],
    tone: 'major', w: [12, 1.7, 13, 2.9, 14, 5, 15, 8.6, 16, 14] },
  { id: 'primary', from: 12, f: ['all', isClass('primary', 'trunk'), notRamp],
    tone: 'major', w: [12, 2.2, 13, 3.5, 14, 5.8, 15, 9.8, 16, 16] },
  { id: 'motorway', from: 12, f: ['all', isClass('motorway'), notRamp],
    tone: 'major', w: [12, 2.4, 13, 3.6, 14, 5.6, 15, 9, 16, 14] },
];

export function gryffStyle(theme, origin) {
  const c = themes[theme];
  const layers = [
    { id: 'land', type: 'background', paint: { 'background-color': c.land } },
    { id: 'green', type: 'fill', source: src, 'source-layer': 'landcover',
      filter: isClass('grass', 'wood'),
      paint: { 'fill-color': c.park, 'fill-opacity': ['match', ['get', 'subclass'],
        ['park', 'garden', 'village_green', 'recreation_ground', 'wood', 'forest'], 1, 0.55] } },
    { id: 'cemetery', type: 'fill', source: src, 'source-layer': 'landuse',
      filter: isClass('cemetery', 'pitch', 'zoo', 'playground'),
      paint: { 'fill-color': c.park, 'fill-opacity': 0.75 } },
    { id: 'water', type: 'fill', source: src, 'source-layer': 'water',
      filter: ['!=', ['get', 'brunnel'], 'tunnel'], paint: { 'fill-color': c.water } },
    { id: 'stream', type: 'line', source: src, 'source-layer': 'waterway',
      filter: ['all', ['!=', ['get', 'class'], 'river'], ground],
      paint: { 'line-color': c.water, 'line-width': z(13, 0.8, 16, 3) } },
    { id: 'building', type: 'fill', source: src, 'source-layer': 'building', minzoom: 14,
      paint: { 'fill-color': c.building } },
    { id: 'tunnel', type: 'line', source: src, 'source-layer': 'transportation',
      filter: ['all', isClass('motorway', 'trunk', 'primary', 'secondary', 'tertiary'), ['==', ['get', 'brunnel'], 'tunnel']],
      paint: { 'line-color': c.tunnel, 'line-width': z(12, 1, 14, 2.4, 16, 7), 'line-dasharray': [3, 1.5] } },
    { id: 'path', type: 'line', source: src, 'source-layer': 'transportation', minzoom: 14,
      filter: ['all', isClass('path', 'track'), ground],
      layout: { 'line-cap': 'round', 'line-join': 'round' },
      paint: { 'line-color': c.street.path, 'line-width': z(15, 0.8, 16, 1.6) } },
    { id: 'rail', type: 'line', source: src, 'source-layer': 'transportation',
      filter: ['all', isClass('rail'), ground, ['!', ['has', 'service']]],
      paint: { 'line-color': c.rail, 'line-width': z(12, 0.6, 14, 0.9, 16, 1.6) } },
    { id: 'square', type: 'fill', source: src, 'source-layer': 'transportation', minzoom: 13,
      filter: ['all', ['==', ['geometry-type'], 'Polygon'], isClass('path', 'pedestrian', 'minor', 'service')],
      paint: { 'fill-color': c.street.minor, 'fill-opacity': theme === 'dark' ? 0.55 : 0.9 } },
  ];

  const round = { 'line-cap': 'round', 'line-join': 'round' };
  const add = (s, casing) => layers.push({
    id: `${s.id}-${casing ? 'edge' : 'fill'}`, type: 'line', source: src, 'source-layer': 'transportation',
    minzoom: s.from - 1, filter: ['all', ['==', ['geometry-type'], 'LineString'], s.f, ground],
    layout: round,
    paint: {
      'line-color': casing ? c.casing[s.tone] : c.street[s.tone],
      'line-width': z(...s.w.map((v, i) => (i % 2 && casing ? v + 1.4 : v))),
    },
  });
  streets.forEach((s) => add(s, true));
  // Pedestrian streets carry the old town, so they get a street of their own.
  const walk = { id: 'walkstreet', from: 14, tone: 'minor', w: [14, 1, 15, 2.6, 16, 4.6],
    f: ['==', ['get', 'subclass'], 'pedestrian'] };
  add(walk, true);
  add(walk, false);
  streets.forEach((s) => add(s, false));

  layers.push({ id: 'border', type: 'line', source: src, 'source-layer': 'boundary',
    filter: ['all', ['==', ['get', 'admin_level'], 2], ['!=', ['get', 'maritime'], 1]],
    paint: { 'line-color': c.border, 'line-width': z(12, 0.9, 16, 1.6), 'line-dasharray': [4, 3] } });

  const text = (id, layer, extra) => layers.push({ id, type: 'symbol', source: src,
    ...(layer && { 'source-layer': layer }), ...extra,
    layout: { 'text-field': name, 'text-font': ['Noto Sans Regular'], 'text-padding': 8, ...extra.layout },
    paint: { 'text-color': c.label, 'text-halo-color': c.halo, 'text-halo-width': 1.4, ...extra.paint } });

  // MapLibre places labels from the last layer to the first, so the list goes from quiet to important.
  text('minor-name', 'transportation_name', { minzoom: 14.5, filter: ['all', isClass('minor'), notTunnel],
    layout: { 'symbol-placement': 'line', 'symbol-spacing': 340, 'text-size': 11.5, 'text-letter-spacing': 0.01, 'text-padding': 8 },
    paint: { 'text-color': c.labelQuiet } });
  text('main-name', 'transportation_name', { minzoom: 13,
    filter: ['all', isClass('primary', 'secondary', 'tertiary', 'trunk'), notTunnel],
    layout: { 'symbol-placement': 'line', 'symbol-spacing': 440, 'text-size': z(14, 11.5, 16, 12.5), 'text-letter-spacing': 0.01, 'text-padding': 18 } });
  // One label per stretch between two bridges, see rhine.py.
  text('river-name', undefined, { source: 'rhine', filter: ['<=', ['get', 'from'], ['+', ['zoom'], 1]],
    layout: { 'symbol-placement': 'line-center', 'text-field': 'Rhein', 'text-font': ['Noto Sans Italic'],
      'text-size': z(12, 12, 13, 14, 14, 17, 16, 24), 'text-letter-spacing': 0.22, 'text-max-angle': 40,
      'text-padding': 4 },
    paint: { 'text-color': c.waterLabel, 'text-halo-color': c.water, 'text-halo-width': 1.2 } });
  text('quarter', 'place', { filter: isClass('suburb', 'quarter', 'village', 'town'),
    minzoom: 11.5,
    layout: { 'text-size': z(12, 12, 14, 13.5, 16, 15), 'text-font': ['Noto Sans Bold'], 'text-max-width': 7, 'text-padding': 16,
      'symbol-sort-key': ['coalesce', ['get', 'rank'], 20] },
    paint: { 'text-halo-color': c.placeHalo, 'text-halo-width': 1.8 } });
  text('city', 'place', { filter: isClass('city'), maxzoom: 12.5,
    layout: { 'text-size': z(12, 18, 13, 20), 'text-font': ['Noto Sans Bold'] },
    paint: { 'text-halo-color': c.placeHalo, 'text-halo-width': 2 } });
  return {
    version: 8,
    glyphs: `${origin}/fonts/{fontstack}/{range}.pbf`,
    sources: { [src]: { type: 'vector', tiles: [`${origin}/planet/{z}/{x}/{y}.pbf`], minzoom: 0, maxzoom: 14 },
      rhine: { type: 'geojson', data: `${origin}/rhine.json` } },
    layers,
  };
}

