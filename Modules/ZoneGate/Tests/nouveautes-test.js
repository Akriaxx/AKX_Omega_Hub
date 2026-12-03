// Charge tout le module dans l'ordre du .toc et vérifie ce qui vient de l'overlay LCM.
const fs=require('fs'),cp=require('child_process'),path=require('path');
let mock=fs.readFileSync(path.join(__dirname,'Studio_test.lua'),'utf8');
mock=mock.slice(mock.indexOf('unpack='),mock.indexOf('ZoneGate={'));
const tests=fs.readFileSync(path.join(__dirname,'nouveautes.lua'),'utf8');
const result=cp.spawnSync(process.execPath,[process.argv[2],'-'],{input:'local ok,err=pcall(function()\n'+mock+tests+'\nend)\nif not ok then print(err);os.exit(1) end',encoding:'utf8'});
process.stdout.write(result.stdout||'');process.stderr.write(result.stderr||'');process.exit(result.status||0);
