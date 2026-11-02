// Builds the offline country / state / city assets in `assets/geo/` from the
// Countries States Cities Database (dr5hn/countries-states-cities-database),
// released under the Open Database License (ODbL) 1.0. This is the same dataset
// the web app uses (through the `country-state-city` npm package), so the ISO
// codes the two clients store match.
//
//   node tool/generate_geo_data.mjs              # fetch the pinned commit
//   node tool/generate_geo_data.mjs <commit-sha> # fetch another commit
//
// It downloads `json/countries+states+cities.json` (about 50 MB, not kept) and
// the licence files for that commit, then writes:
//   assets/geo/countries.json                  [{isoCode, name, flag, phoneCode, currency}]
//   assets/geo/regions/<ISO>.json              {"states": [[code, name]], "cities": [[name, stateCode]]}
//   assets/geo/licenses/ODbL-1.0.txt           the licence text (verbatim)
//   assets/geo/licenses/SOURCES.txt            the database's third-party credits (verbatim)
//   assets/geo/licenses/Unicode-3.0.txt        the CLDR country-name notice (verbatim)
//   assets/geo/licenses/NOTICE.txt             attribution, what was changed, how to redo it
//   assets/geo/licenses/generate_geo_data.mjs  a copy of THIS script
//
// Cities and states are split per country so the app only loads the country it
// needs, and both lists are pre-sorted (locale-aware) so the app never sorts.
//
// LICENCE: the output is an adapted (derivative) database, so ODbL 1.0 applies
// to it: keep attribution and the notices above, and offer recipients the
// alterations (this script is bundled for that, see ODbL 4.6). If you change
// what is kept or dropped, update CHANGES in NOTICE below.

import { copyFileSync, mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { join, resolve } from 'node:path';

// The commit the data is taken from. Bump deliberately, then re-run the tests.
const PINNED_COMMIT = '3e646fdf5230ff92d63a40ce2b5395045038adb5';
const REPO = 'dr5hn/countries-states-cities-database';

const commit = process.argv[2] || PINNED_COMMIT;
const raw = `https://raw.githubusercontent.com/${REPO}/${commit}`;

async function download(path, { json = false } = {}) {
  const url = `${raw}/${path.split('/').map(encodeURIComponent).join('/')}`;
  const response = await fetch(url);
  if (!response.ok) {
    throw new Error(`${response.status} ${response.statusText}: ${url}`);
  }
  return json ? response.json() : response.text();
}

const byName = (a, b) => a.localeCompare(b);

console.log(`Fetching ${REPO}@${commit} ...`);
const [licence, sources, unicode, countries] = await Promise.all([
  download('LICENSE'),
  download('.github/licenses/SOURCES.txt'),
  download('.github/licenses/Unicode-3.0.txt'),
  download('json/countries+states+cities.json', { json: true }),
]);

const outDir = resolve('assets', 'geo');
const regionsDir = join(outDir, 'regions');
const licensesDir = join(outDir, 'licenses');
rmSync(outDir, { recursive: true, force: true });
mkdirSync(regionsDir, { recursive: true });
mkdirSync(licensesDir, { recursive: true });

// ── Data ────────────────────────────────────────────────────────────────────

const countryOut = countries
  .map((c) => ({
    isoCode: c.iso2,
    name: c.name,
    flag: c.emoji || '',
    phoneCode: c.phonecode || '',
    currency: c.currency || '',
  }))
  .sort((a, b) => byName(a.name, b.name));
writeFileSync(join(outDir, 'countries.json'), JSON.stringify(countryOut));

// Every country gets a file, empty when the dataset has nothing for it, so a
// missing file in the app is always a real failure and never "no cities".
let files = 0;
let cityCount = 0;
for (const c of countries) {
  const states = (c.states ?? [])
    .map((s) => [String(s.iso2 ?? ''), (s.name ?? '').trim()])
    .filter(([code, name]) => code && name)
    .sort((a, b) => byName(a[1], b[1]));

  // A city is (name, state); the same pair can repeat in the source. Cities
  // that sit directly under the country have no state ('').
  const cities = new Map();
  const add = (name, stateCode) => {
    const clean = (name ?? '').trim();
    if (clean) cities.set(`${clean}\u0000${stateCode}`, [clean, stateCode]);
  };
  for (const s of c.states ?? []) {
    for (const city of s.cities ?? []) add(city.name, String(s.iso2 ?? ''));
  }
  for (const city of c.cities ?? []) add(city.name, '');

  const out = {
    states,
    cities: [...cities.values()].sort((a, b) => byName(a[0], b[0])),
  };
  cityCount += out.cities.length;
  writeFileSync(join(regionsDir, `${c.iso2}.json`), JSON.stringify(out));
  files++;
}

// ── Licence material ────────────────────────────────────────────────────────

writeFileSync(join(licensesDir, 'ODbL-1.0.txt'), licence);
writeFileSync(join(licensesDir, 'SOURCES.txt'), sources);
writeFileSync(join(licensesDir, 'Unicode-3.0.txt'), unicode);
copyFileSync(
  fileURLToPath(import.meta.url),
  join(licensesDir, 'generate_geo_data.mjs'),
);

const notice = `COUNTRY, STATE AND CITY DATA

Data by Countries States Cities Database
https://github.com/${REPO} | ODbL v1.0

This app bundles an adapted copy of that database (the files in this folder:
countries.json and regions/<ISO>.json), taken from commit
${commit}
and licensed under the Open Database License (ODbL) 1.0. The licence text is in
ODbL-1.0.txt. The database contains records derived from other sources
(GeoNames, OpenStreetMap contributors, Wikidata, Unicode CLDR and official
registers); their credits and licences are in SOURCES.txt and Unicode-3.0.txt and
apply to this copy as well. Keep these notices with every copy of the data.

CHANGES made to the original database
  - Only these fields are kept: for each country its ISO 3166-1 alpha-2 code,
    name, flag emoji, phone code and currency; for each state its code and name;
    for each city its name and the code of its state. Everything else (other
    names and translations, coordinates, populations, time zones, identifiers and
    so on) is dropped.
  - The data is split into one file per country, de-duplicated (a city appears
    once per name and state) and sorted by name.
  - Names are trimmed of surrounding spaces and entries without a name or a state
    code are dropped.

ALTERATIONS: the script that makes these changes is included in this folder as
generate_geo_data.mjs. Run it with Node 18 or later to rebuild every file from
the original database:  node generate_geo_data.mjs
It fetches the commit named above from GitHub, so no other copy of the original
data is needed.

This adapted database remains available under ODbL 1.0 to anyone who receives it
with the app. That applies to the data only; the rest of the app is not covered
by this licence.
`;
writeFileSync(join(licensesDir, 'NOTICE.txt'), notice);

console.log(
  `${countryOut.length} countries, ${files} region files, ${cityCount} cities`,
);
