const fs = require('node:fs');
const vm = require('node:vm');
const assert = require('node:assert/strict');

const html = fs.readFileSync('app/src/main/assets/index.html', 'utf8');
const atlas = fs.readFileSync('app/src/main/assets/sprites.svg', 'utf8');
assert.match(atlas, /width="512" height="320"/);
for (const sprite of ['fern','flowers','mushroom','log','lantern','crate','sign','campfire']) assert.match(atlas, new RegExp('id="' + sprite + '"'));
assert.match(atlas, /Adventurer scarf, leather tunic and brass clasp/);
assert.match(atlas, /Small backpack and shoulder strap/);

const scriptStart = html.indexOf('<script>');
const scriptEnd = html.indexOf('</script>', scriptStart);
assert.ok(scriptStart >= 0 && scriptEnd > scriptStart, 'game script must exist');
const script = html.slice(scriptStart + 8, scriptEnd);
assert.match(script, /function drawBiomeProps\(\)/);
assert.match(script, /function drawAmbient\(\)/);
assert.match(script, /Fireflies gather in the wetlands/);
assert.match(script, /Warm local light from the hero and the abandoned camp/);
assert.match(script, /function drawMini\(\)/);
assert.match(script, /Current camera frame/);

assert.match(script, /drawSprite\(col,4,x,y,w,hh\)/);
assert.match(script, /drawSprite\(5,4,cx-34,cy\+10,38,38\)/);


const noop = () => {};
const context2d = new Proxy({}, {
  get(target, key) {
    if (key === 'createRadialGradient' || key === 'createLinearGradient') {
      return () => ({ addColorStop: noop });
    }
    if (key === 'createPattern') return () => ({});
    if (!(key in target)) target[key] = noop;
    return target[key];
  },
  set(target, key, value) { target[key] = value; return true; }
});
function element(id) {
  return {
    id, style: {}, classList: { add: noop, remove: noop },
    textContent: '', innerHTML: '', width: 252, height: 180,
    complete: false, naturalWidth: 0,
    getContext: () => context2d,
    getBoundingClientRect: () => ({ left: 0, top: 0, width: 150, height: 150 }),
    setPointerCapture: noop, addEventListener: noop
  };
}
const elements = new Map();
const document = {
  hidden: false,
  getElementById(id) {
    if (!elements.has(id)) elements.set(id, element(id));
    return elements.get(id);
  }
};
const storageData = new Map([['catKingdomIntroSeen', '1']]);
const localStorage = {
  getItem(key) { return storageData.has(key) ? storageData.get(key) : null; },
  setItem(key, value) { storageData.set(key, String(value)); }
};
const frames = [];
const sandbox = {
  document, localStorage, innerWidth: 1280, innerHeight: 720, devicePixelRatio: 1,
  Image: class { constructor() { this.complete = false; this.naturalWidth = 0; } },
  requestAnimationFrame(fn) { frames.push(fn); },
  setInterval: noop, clearTimeout: noop, setTimeout: () => 1,
  addEventListener: noop, console, Math: Object.create(Math), Date
};
sandbox.window = sandbox;
sandbox.globalThis = sandbox;
vm.createContext(sandbox);
vm.runInContext(script, sandbox, { timeout: 5000 });

for (let i = 0; i < 8; i++) {
  const next = frames.shift();
  if (next) next(16 * (i + 1));
}
assert.equal(typeof sandbox.saveGame, 'function');
assert.match(script, /if\(daily\.day!==day\)daily=\{day,kills:0,claimed:false,fish:0,fishClaimed:false,cooked:0,cookedClaimed:false\}/);
assert.equal(typeof sandbox.doAttack, 'function');
assert.equal(typeof sandbox.doSkill, 'function');
assert.equal(typeof sandbox.loadGame, 'function');
assert.equal(typeof sandbox.openUI, 'function');
sandbox.saveGame();
sandbox.saveGame();
const saved = JSON.parse(localStorage.getItem('catKingdomSave'));
assert.equal(saved.version, 5);
assert.ok(saved.player && saved.inv && saved.quest);
assert.ok(localStorage.getItem('catKingdomSaveBackup'));
assert.ok(elements.get('staminabar') && elements.get('weaponHud') && elements.get('skillBtn'));
assert.match(elements.get('weaponHud').textContent, /навык готов/);
localStorage.setItem('catKingdomSave', '{broken-json');
sandbox.loadGame();
assert.match(elements.get('toast').textContent, /Восстановлено резервное сохранение/);
sandbox.openUI('guide');
assert.equal(sandbox.isGameModalOpen(), true);
sandbox.closeUI();
assert.equal(sandbox.isGameModalOpen(), false);
assert.equal(typeof sandbox.setOption, 'function');
assert.equal(sandbox.getOptions().sound, true);
sandbox.openUI('settings');
assert.match(elements.get('body').innerHTML, /Звуковые эффекты/);
sandbox.setOption('sound', false);
assert.equal(sandbox.getOptions().sound, false);
assert.equal(JSON.parse(localStorage.getItem('catKingdomOptions')).sound, false);
sandbox.setOption('vibration', false);
assert.equal(sandbox.getOptions().vibration, false);
sandbox.closeUI();
sandbox.Math.random = () => 0.5;
sandbox.fish();
const afterFishing = JSON.parse(localStorage.getItem('catKingdomSave'));
assert.equal(afterFishing.inv.fish, 1);
assert.equal(afterFishing.player.stamina, 90);
sandbox.fish();
assert.match(elements.get('toast').textContent, /Рыба ещё не клюёт/);
assert.equal(JSON.parse(localStorage.getItem('catKingdomSave')).inv.fish, 1);
assert.equal(JSON.parse(localStorage.getItem('catKingdomSave')).daily.fish, 1);
assert.equal(typeof sandbox.claimDailyFishing, 'function');
let stamp = 16 * 8;
for (let catchNo = 0; catchNo < 4; catchNo++) {
  for (let tick = 0; tick < 12; tick++) {
    const next = frames.shift();
    if (next) next(stamp += 16);
  }
  sandbox.fish();
}
const readyDaily = JSON.parse(localStorage.getItem('catKingdomSave'));
assert.equal(readyDaily.daily.fish, 5);
const coinsBeforeFishingReward = readyDaily.player.coins;
sandbox.claimDailyFishing();
const claimedDaily = JSON.parse(localStorage.getItem('catKingdomSave'));
assert.equal(claimedDaily.daily.fishClaimed, true);
assert.equal(claimedDaily.player.coins, coinsBeforeFishingReward + 45);
assert.equal(claimedDaily.inv.herb, 2);
assert.match(elements.get('body').innerHTML, /Рыбацкий заказ/);
assert.equal(typeof sandbox.cookFish, 'function');
sandbox.cookFish();
const cookedMeal = JSON.parse(localStorage.getItem('catKingdomSave'));
assert.equal(cookedMeal.inv.fish, 3);
assert.equal(cookedMeal.inv.berry, 4);
assert.equal(cookedMeal.inv.cookedFish, 1);
sandbox.useItem('cookedFish');
assert.equal(JSON.parse(localStorage.getItem('catKingdomSave')).inv.cookedFish, 0);
sandbox.cookFish();
const secondMeal = JSON.parse(localStorage.getItem('catKingdomSave'));
assert.equal(secondMeal.daily.cooked, 2);
assert.equal(typeof sandbox.claimDailyCooking, 'function');
const cookingCoins = secondMeal.player.coins;
const cookingBerries = secondMeal.inv.berry;
sandbox.claimDailyCooking();
const cookingReward = JSON.parse(localStorage.getItem('catKingdomSave'));
assert.equal(cookingReward.daily.cookedClaimed, true);
assert.equal(cookingReward.player.coins, cookingCoins + 55);
assert.equal(cookingReward.inv.berry, cookingBerries + 3);
assert.match(elements.get('body').innerHTML, /Кулинарный заказ/);
for (let tick = 0; tick < 12; tick++) { const next = frames.shift(); if (next) next(stamp += 16); }
sandbox.Math.random = () => 0.1;
sandbox.fish();
const goldenCatch = JSON.parse(localStorage.getItem('catKingdomSave'));
assert.equal(goldenCatch.inv.goldenFish, 1);
assert.equal(goldenCatch.daily.fish, 6);
assert.equal(typeof sandbox.useItem, 'function');
const goldenBefore = JSON.parse(localStorage.getItem('catKingdomSave'));
const hpBeforeGolden = goldenBefore.player.hp;
const staminaBeforeGolden = goldenBefore.player.stamina;
sandbox.useItem('goldenFish');
const goldenMeal = JSON.parse(localStorage.getItem('catKingdomSave'));
assert.equal(goldenMeal.inv.goldenFish, 0);
assert.equal(goldenMeal.player.hp, Math.min(goldenMeal.player.maxHp, hpBeforeGolden + 70));
assert.equal(goldenMeal.player.stamina, Math.min(100, staminaBeforeGolden + 30));
const tradePrep = JSON.parse(localStorage.getItem('catKingdomSave'));
tradePrep.inv.meat = 2;
tradePrep.inv.fish = 0;
tradePrep.inv.crystal = 0;
tradePrep.inv.hide = 0;
tradePrep.inv.goldenFish = 0;
tradePrep.inv.pearl = 0;
localStorage.setItem('catKingdomSave', JSON.stringify(tradePrep));
sandbox.loadGame();
const tradeCoinsBefore = JSON.parse(localStorage.getItem('catKingdomSave')).player.coins;
sandbox.interact();
const meatSale = JSON.parse(localStorage.getItem('catKingdomSave'));
assert.equal(meatSale.inv.meat, 0);
assert.equal(meatSale.player.coins, tradeCoinsBefore + 12);
const campPrep = JSON.parse(localStorage.getItem('catKingdomSave'));
campPrep.player.x = 590; campPrep.player.y = 1510;
campPrep.player.hp = 50; campPrep.player.stamina = 20; campPrep.player.lastCampDay = 0;
localStorage.setItem('catKingdomSave', JSON.stringify(campPrep));
sandbox.loadGame();
sandbox.interact();
const campRest = JSON.parse(localStorage.getItem('catKingdomSave'));
assert.equal(campRest.player.hp, 95);
assert.equal(campRest.player.stamina, 100);
assert.equal(campRest.player.lastCampDay, campRest.day);
sandbox.interact();
assert.match(elements.get('toast').textContent, /уже отдыхали сегодня/);
assert.equal(JSON.parse(localStorage.getItem('catKingdomSave')).player.hp, 95);

console.log('CAT KINGDOM runtime smoke test passed: boot, frames, save/backup, UI controls, fishing and daily fishing contract.');
