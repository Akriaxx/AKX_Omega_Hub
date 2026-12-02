// Génère SpellNamesFR.generated.lua : le nom français de chaque sort du
// client 9.2.7, quand il diffère du nom anglais, pour chercher les sorts
// en français (banque d'auras, onglets Auras et Cast).
//
// Tables CSV à télécharger sur wago.tools (build 9.2.7.45745) :
//   https://wago.tools/db2/SpellName/csv?build=9.2.7.45745            → SpellName.csv
//   https://wago.tools/db2/SpellName/csv?build=9.2.7.45745&locale=frFR → SpellName_frFR.csv
// Usage (depuis la racine de l'addon) :
//   node Modules/GMMaster/Tools/build-spellnames.js <dossier des CSV>
const fs = require('fs'), path = require('path');
const dir = process.argv[2]; if (!dir) throw Error('Pass the folder holding the CSV files');
const BUILD = '9.2.7.45745';

// CSV avec champs entre guillemets (les noms peuvent contenir des virgules).
function parseLine(line) {
    const out = []; let cur = '', quoted = false;
    for (let i = 0; i < line.length; i++) {
        const c = line[i];
        if (quoted) {
            if (c === '"' && line[i + 1] === '"') { cur += '"'; i++; }
            else if (c === '"') quoted = false;
            else cur += c;
        } else if (c === '"') quoted = true;
        else if (c === ',') { out.push(cur); cur = ''; }
        else cur += c;
    }
    out.push(cur);
    return out;
}
function read(name) {
    const lines = fs.readFileSync(path.join(dir, name + '.csv'), 'utf8').trim().split(/\r?\n/);
    const head = parseLine(lines.shift());
    const id = head.indexOf('ID'), nm = head.indexOf('Name_lang');
    if (id < 0 || nm < 0) throw Error(name + ' : colonnes ID / Name_lang absentes');
    const map = new Map();
    for (const line of lines) {
        const r = parseLine(line);
        const n = (r[nm] || '').replace(/[\t\r\n]/g, ' ').replace(/\]==\]/g, '] ==]').trim();
        if (n) map.set(Number(r[id]), n);
    }
    return map;
}

const en = read('SpellName'), fr = read('SpellName_frFR');
const out = [];
for (const id of [...fr.keys()].sort((a, b) => a - b)) {
    const name = fr.get(id);
    if (id && name !== en.get(id)) out.push(id + '\t' + name);
}

// Chaîne entourée de sauts de ligne : chaque fiche se cherche par « \n<id>\t ».
const lua = [
    '-- Noms français des sorts du client ' + BUILD + ' (seulement s\'ils diffèrent de l\'anglais) :',
    '-- « sort<TAB>nom ». Généré par Tools/build-spellnames.js — ne pas modifier à la main.',
    'GMMaster = GMMaster or {}',
    'GMMaster.SpellNamesFRRaw = [==[',
    '',
    out.join('\n'),
    ']==]',
    '',
].join('\n');
fs.writeFileSync(path.join(__dirname, '..', 'SpellNamesFR.generated.lua'), lua);
console.log(`${out.length} noms français sur ${fr.size}, ${(Buffer.byteLength(lua) / 1048576).toFixed(1)} Mo`);
