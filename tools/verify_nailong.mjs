import fs from 'node:fs';
import path from 'node:path';
const failures = [];
const verified = [];
const root = process.cwd();
function check(ok, label) { if (!ok) failures.push(label); }
function png(relative) {
  const file = path.join(root, relative);
  check(fs.existsSync(file), `missing:${relative}`);
  if (!fs.existsSync(file)) return;
  const data = fs.readFileSync(file);
  check(data.subarray(0, 8).equals(Buffer.from([137,80,78,71,13,10,26,10])), `png:${relative}`);
  check(data.readUInt32BE(16) === 1280 && data.readUInt32BE(20) === 720, `size:${relative}`);
  verified.push(relative);
}
const main = '_shots/nailong_release';
for (const id of ['point','kick','bridge','snake','laugh_up','belly_laugh','gesture','lie_flat','think','shy_wave','thumbs_up']) png(`${main}/p1_${id}.png`);
for (const id of ['cien','pingjing','bengzhu','sikao','emo','shenge','fennu','youyu','gaoxing']) png(`${main}/form_${id}.png`);
for (const id of ['nai_wa','nai_dan','xiao_nai_wa','nai_dou','nai_shu','nai_fen','nai_gou','nai_shi','nai_ji','nai_mao','dou_nai','nai_tu','nai_yu','nai_cha','nai_ping','xigema_nai']) {
  png(`${main}/family_${id}.png`);
  png(`_shots/nailong_family_detail/family_${id}.png`);
}
for (const name of ['entrance','phase2_transition','milk_police','wheel_spinning','stand_kick','phase3_transition','beg']) png(`${main}/${name}.png`);
png('_shots/nailong_action_detail/p1_point_impact.png');
png('_shots/nailong_accept_checked/zodiac_pet.png');
png('_shots/nailong_reject_checked/player_wheel.png');
png('_shots/nailong_reject_checked/player_wheel_second_spin.png');
png('_shots/nailong_birthday/birthday.png');
png('_shots/nailong_ui/birthday_settings.png');
const modes = {};
for (const [mode, directory] of Object.entries({nailong:main,nailong_accept:'_shots/nailong_accept_checked',nailong_reject:'_shots/nailong_reject_checked',birthday:'_shots/nailong_birthday'})) {
  const result = JSON.parse(fs.readFileSync(`${directory}/results.json`, 'utf8'));
  check(result.complete === true && result.mode === mode, `complete:${mode}`);
  modes[mode] = {elapsed:result.elapsed, evidence:result.evidence.length, png_count:fs.readdirSync(directory).filter(f => f.endsWith('.png')).length};
  check(fs.readdirSync(directory).every(f => !f.endsWith('.png.import')), `import_cleanup:${mode}`);
}
function text(file) {
  const data = fs.readFileSync(file);
  return data[0] === 255 && data[1] === 254 ? data.subarray(2).toString('utf16le') : data.toString('utf8');
}
const logs = ['nailong_acceptance_import','nailong_acceptance_smoke','nailong_tests_complete','nailong_release','nailong_accept_checked','nailong_reject_checked','nailong_birthday_final2','nailong_regression_window_enemy3','nailong_regression_window_maodie','nailong_regression_window_textbook_math'];
for (const name of logs) check(!/SCRIPT ERROR|Parse Error|Compile Error|\[Nailong\] FAIL/.test(text(`_shots/${name}.log`)), `script_errors:${name}`);
check(text('_shots/nailong_tests_complete.log').includes('checks=333 failures=0'), 'unit_tests');
for (const name of ['nailong_release','nailong_accept_checked','nailong_reject_checked']) check(text(`_shots/${name}.log`).includes('PASS reward_alive_30s'), `reward_30s:${name}`);
const result = {passed:failures.length === 0, verified_screenshots:verified.length, modes, logs_checked:logs.length, failures, screenshots:verified};
fs.writeFileSync('_shots/nailong_verification.json', JSON.stringify(result, null, 2));
console.log(JSON.stringify({...result, screenshots:undefined}, null, 2));
process.exitCode = failures.length ? 1 : 0;
