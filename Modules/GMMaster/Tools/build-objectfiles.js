// Génère ObjectFiles.generated.lua : tous les fichiers .m2 et .wmo du client
// 9.2.7, pour les onglets M2 et WMO de la fenêtre Displays. En jeu, la liste
// est fusionnée avec le catalogue du serveur (C_Epsilon.GODI_*), qui ne
// connaît que les fichiers ayant un display d'objet.
//
// Sources :
//   .m2  : la table ModelFileData du client (un fichier par modèle)
//          https://wago.tools/db2/ModelFileData/csv?build=9.2.7.45745 → ModelFileData.csv
//   .wmo : aucune table ne les liste ; on garde les WMO « racine » de la
//          listfile (pas les groupes _000 ni les _lod1) dont le FileDataID
//          ne dépasse pas le plus grand de ModelFileData (fichiers plus
//          récents que le client écartés).
//   noms : https://github.com/wowdev/wow-listfile/releases/latest/download/community-listfile.csv
//          → listfile.csv (« FileDataID;chemin »)
// Format produit : une ligne par dossier (ObjectDirsRaw), puis une ligne par
// fichier « FileDataID<TAB>n° de dossier<TAB>nom » (ObjectFilesRaw).
// Usage (depuis la racine de l'addon) :
//   node Modules/GMMaster/Tools/build-objectfiles.js <dossier de ModelFileData.csv> <listfile.csv>
const fs = require('fs'), path = require('path');
const [dir, listfile] = process.argv.slice(2);
if (!dir || !listfile) throw Error('Pass the folder holding ModelFileData.csv and the listfile path');
const BUILD = '9.2.7.45745';

const models = new Set();
{
    const lines = fs.readFileSync(path.join(dir, 'ModelFileData.csv'), 'utf8').trim().split(/\r?\n/);
    const col = lines.shift().split(',').indexOf('FileDataID');
    if (col < 0) throw Error('ModelFileData: colonne FileDataID absente');
    for (const line of lines) { const id = Number(line.split(',')[col]); if (id) models.add(id); }
}
let maxId = 0;
for (const id of models) if (id > maxId) maxId = id;

const files = [];   // [id, dossier, nom]
let m2 = 0, wmo = 0;
for (const line of fs.readFileSync(listfile, 'utf8').split(/\r?\n/)) {
    const sep = line.indexOf(';');
    if (sep < 0) continue;
    const id = Number(line.slice(0, sep));
    const p = line.slice(sep + 1).trim().toLowerCase();
    if (p.endsWith('.m2')) {
        if (!models.has(id)) continue;
        m2++;
    } else if (p.endsWith('.wmo')) {
        if (id > maxId || /_\d{3}\.wmo$/.test(p) || /_lod\d\.wmo$/.test(p)) continue;
        wmo++;
    } else continue;
    if (p.includes(']==]') || /[\t\n]/.test(p)) continue;
    const cut = p.lastIndexOf('/') + 1;
    files.push([id, p.slice(0, cut), p.slice(cut)]);
}

files.sort((a, b) => (a[1] + a[2]).localeCompare(b[1] + b[2]));
const dirs = [], dirIndex = new Map();
const out = files.map(([id, d, name]) => {
    if (!dirIndex.has(d)) { dirs.push(d); dirIndex.set(d, dirs.length); }
    return id + '\t' + dirIndex.get(d) + '\t' + name;
});

const lua = [
    '-- Fichiers .m2 et .wmo du client ' + BUILD + ' (' + m2 + ' M2, ' + wmo + ' WMO).',
    '-- Généré par Tools/build-objectfiles.js — ne pas modifier à la main.',
    'GMMaster = GMMaster or {}',
    'GMMaster.ObjectDirsRaw = [==[',
    dirs.join('\n'),
    ']==]',
    'GMMaster.ObjectFilesRaw = [==[',
    out.join('\n'),
    ']==]',
    '',
].join('\n');
fs.writeFileSync(path.join(__dirname, '..', 'ObjectFiles.generated.lua'), lua);
console.log(`${m2} M2, ${wmo} WMO, ${dirs.length} dossiers, ${models.size - m2} modèles sans nom connu, ${(lua.length / 1048576).toFixed(1)} Mo`);
