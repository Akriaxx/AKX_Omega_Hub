// Génère, pour le client 9.2.7, Emotes.ID -> AnimationData.ID et Emotes.ID -> nom interne.
// Source : https://wago.tools/db2/Emotes/csv?build=9.2.7.45745
// Usage : node Modules/GMMaster/Tools/build-emoteanimations.js <Emotes.csv>
const fs = require('fs');
const path = require('path');

/** Découpe une ligne CSV en tenant compte des champs entre guillemets ("A, B"). */
function parseLine(line) {
    const fields = [];
    let field = '';
    let quoted = false;
    for (let i = 0; i < line.length; i++) {
        const c = line[i];
        if (quoted) {
            if (c === '"' && line[i + 1] === '"') { field += '"'; i++; }
            else if (c === '"') quoted = false;
            else field += c;
        } else if (c === '"') quoted = true;
        else if (c === ',') { fields.push(field); field = ''; }
        else field += c;
    }
    fields.push(field);
    return fields;
}

const luaString = (s) => '"' + s.replace(/\\/g, '\\\\').replace(/"/g, '\\"') + '"';

const source = process.argv[2];
if (!source) throw Error('Pass the Emotes.csv path');
const lines = fs.readFileSync(source, 'utf8').trim().split(/\r?\n/);
const columns = parseLine(lines.shift());
const idCol = columns.indexOf('ID');
const animCol = columns.indexOf('AnimID');
const nameCol = columns.indexOf('EmoteSlashCommand');
if (idCol < 0 || animCol < 0 || nameCol < 0) throw Error('Emotes.csv needs ID, AnimID and EmoteSlashCommand columns');
const anims = [];
const names = [];
for (const line of lines) {
    const row = parseLine(line);
    const id = Number(row[idCol]);
    if (!Number.isInteger(id) || id <= 0) continue;
    const anim = Number(row[animCol]);
    if (Number.isInteger(anim) && anim >= 0) anims.push(`    [${id}] = ${anim},`);
    const name = (row[nameCol] || '').trim();
    if (name) names.push(`    [${id}] = ${luaString(name)},`);
}
const output = [
    '-- Emotes.ID -> AnimID et Emotes.ID -> EmoteSlashCommand, client 9.2.7.45745.',
    '-- Régénérer avec Tools/build-emoteanimations.js après une mise à jour du client.',
    'GMMaster = GMMaster or {}',
    'GMMaster.EmoteAnimations = {',
    ...anims,
    '}',
    'GMMaster.EmoteNames = {',
    ...names,
    '}',
    '',
].join('\n');
fs.writeFileSync(path.join(__dirname, '..', 'EmoteAnimations.generated.lua'), output);
console.log(`Generated ${anims.length} emote animations, ${names.length} emote names`);
