/* Everything on the table is drawn here: wooden tiles, pieces and buildings.
   Each function draws around the centre of a tile's top face, light from the upper left. */
const Art = (() => {
'use strict';
const HW = 46, HH = 27, TH = 15; // half width, half height, thickness of a tile
const INK = '#351640', BIRCH = '#e9bf83', BIRCH_D = '#c58f4e', BIRCH_L = '#f6dcb0';
let c;
const use = ctx => { c = ctx; };
const shade = (h, k) => { const n = parseInt(h.slice(1), 16), f = v => Math.max(0, Math.min(255, Math.round(k < 0 ? v * (1 + k) : v + (255 - v) * k))); return '#' + [n >> 16, n >> 8 & 255, n & 255].map(v => f(v).toString(16).padStart(2, '0')).join(''); };
const grey = h => { const n = parseInt(h.slice(1), 16), r = n >> 16, g = n >> 8 & 255, b = n & 255, l = .3 * r + .55 * g + .15 * b, f = v => Math.round((v * .35 + l * .65) * .8 + 42).toString(16).padStart(2, '0'); return '#' + f(r) + f(g) + f(b); };
const P = (f, ...p) => { c.fillStyle = f; c.beginPath(); for (let i = 0; i < p.length; i += 2) c.lineTo(p[i], p[i + 1]); c.closePath(); c.fill(); };
const L = (s, w, ...p) => { c.strokeStyle = s; c.lineWidth = w; c.lineCap = c.lineJoin = 'round'; c.beginPath(); for (let i = 0; i < p.length; i += 2) c.lineTo(p[i], p[i + 1]); c.stroke(); };
const O = (f, x, y, r, r2) => { c.fillStyle = f; c.beginPath(); c.ellipse(x, y, r, r2 == null ? r : r2, 0, 0, 7); c.fill(); };
const shadow = (x, y, r) => O('rgba(53,22,64,.26)', x + 3, y + 1, r, r * .45);

// land paint per tribe homeland: field, forest floor, leaf, leaf light
const BIO = [['#f3d27a', '#e5b95b', '#6f9a35', '#8db847'], ['#eef3f4', '#d5e3e8', '#2f7d74', '#5aa79a'], ['#a9cf57', '#8dbb45', '#2f8f4a', '#52b05f'], ['#e2a06f', '#cf8656', '#c4472d', '#e86f3a']];

const diamond = (f, k, y = 0) => P(f, 0, y - HH * k, HW * k, y, 0, y + HH * k, -HW * k, y);
function block(top, dy = 0) {
  const k = .965, w = HW * k, h = HH * k, y = dy;
  P(BIRCH_D, -w, y, 0, y + h, 0, y + h + TH - dy, -w, y + TH - dy);
  P(BIRCH, w, y, 0, y + h, 0, y + h + TH - dy, w, y + TH - dy);
  const m = (TH - dy) * .5;
  L('#a87238', 1.2, -w, y + m, 0, y + h + m); L('#cf9c5b', 1.2, w, y + m, 0, y + h + m);
  diamond(top, k, y);
  L(shade(top, .35), 1.4, -w + 1, y, 0, y - h + .7, w - 1, y);
}
function back() { // a face-down tile
  block('#74407f');
  c.strokeStyle = '#8f5a9b'; c.lineWidth = 2.4; c.beginPath(); c.moveTo(0, -15); c.lineTo(25, 0); c.lineTo(0, 15); c.lineTo(-25, 0); c.closePath(); c.stroke();
  diamond('#8f5a9b', .2);
}
function tree(x, y, bio, s = 1) {
  c.save(); c.translate(x, y); c.scale(s, s);
  shadow(0, 0, 8); const [, , a, b] = BIO[bio];
  P('#8a5a2e', -2, -7, 2, -7, 2, 1, -2, 1);
  if (bio === 1) { P(a, 0, -31, 9.5, -5, 0, -2, -9.5, -5); P(b, 0, -31, 0, -2, -9.5, -5); P('#fff', 0, -31, 3.6, -21, 0, -19, -3.6, -21); }
  else if (bio === 0) { O(a, 0, -14, 6, 12); O(b, -2, -16, 3.2, 9); L(a, 4, 5, -9, 9, -11, 9, -16); }
  else { O(a, 0, -16, 9.5, 10.5); O(b, -2.5, -18.5, 6, 6.5); }
  c.restore();
}
function mountain(bio, ore) {
  shadow(4, 5, 32);
  const g = ['#c98a4a', '#8fa3b5', '#8d8f86', '#a5563c'][bio];
  P(shade(g, -.3), 6, -44, 36, 3, 8, 16); P(g, 6, -44, 8, 16, -32, 5);
  P('#fff', 6, -44, 7, -24, -1, -27, -8, -23); P('#d9e2ea', 6, -44, 17, -26, 11, -28, 7, -24);
  P(shade(g, .22), -18, -18, -9, 13, -36, 4); P(shade(g, -.18), -18, -18, -3, 8, -9, 13);
  if (ore) for (const [x, y] of [[-2, 2], [13, 0], [5, -9]]) { P('#ffd23f', x, y - 6, x + 5, y - 1, x, y + 4, x - 5, y - 1); P('#fff0b0', x, y - 6, x, y - 1, x - 5, y - 1); }
}
const RES = {
  fruit() { for (const [x, y] of [[-13, 0], [3, 5], [10, -6]]) { shadow(x, y + 3, 7); O('#d42a45', x, y - 3, 7); O('#f37b86', x - 2, y - 5.5, 2.3); L('#2c6b2f', 2.2, x, y - 9, x + 3, y - 13); } },
  crop() { for (let i = 0; i < 5; i++) { const x = -20 + i * 10, y = (i % 2) * 7 - 1; L('#b67a13', 2, x, y + 5, x, y - 11); O('#ffd84a', x, y - 11, 3, 6); O('#e9a51e', x - 3.5, y - 5, 2.5, 4); O('#e9a51e', x + 3.5, y - 5, 2.5, 4); } },
  game() { c.save(); c.translate(-2, 9); shadow(0, 0, 14); const f = '#a8602b'; for (const x of [-9, -5, 6, 10]) L(shade(f, -.25), 3, x, -8, x, 0); O(f, 0, -11, 13, 6.5); P(f, 6, -14, 12, -25, 17, -23, 13, -9); O(f, 16, -25, 5.5, 3.6); L('#f3dcb4', 2, 14, -28, 11, -36, 7, -38); L('#f3dcb4', 2, 16, -28, 18, -36, 22, -38); O('#f3dcb4', -12, -13, 2.5); c.restore(); },
  fish() { for (const [x, y, s] of [[-8, 3, 1], [12, 13, .75]]) { c.save(); c.translate(x, y); c.scale(s, s); P('#e8602c', -9, 0, -19, -7, -19, 7); O('#f0812f', 0, 0, 12, 6.5); O('#ffb35c', 0, -2, 8, 2.5); O(INK, 6, -1, 1.5); c.restore(); } },
  pearl() { O('#d98aa8', 0, 9, 14, 7); O('#f7c4d5', 0, 7, 12, 5.5); O('#fff', 0, 4, 6); O('#dfe7f5', 1.5, 5.5, 3); },
  ore() { mountain(3, 1); },
};
function gable(x, y, w, h, wall, roof) { // a house: two walls and a pitched roof
  shadow(x + 2, y + w * .3, w * 1.1);
  const d = w * .5;
  P(shade(wall, -.16), x - w, y - d * .2, x, y + d * .8, x, y + d * .8 - h, x - w, y - d * .2 - h);
  P(wall, x + w, y - d * .2, x, y + d * .8, x, y + d * .8 - h, x + w, y - d * .2 - h);
  const t = y - h;
  P(shade(wall, -.16), x - w, t - d * .2, x, t + d * .8, x - w * .5, t - w * .62);
  P(roof, x - w * .5, t - w * .62, x + w * .5, t - w * 1.12, x + w * 1.12, t - d * .1, x + w * .06, t + d * .95);
  L(shade(roof, .3), 1.5, x - w * .5, t - w * .62, x + w * .5, t - w * 1.12);
  P(INK, x + w * .3, y + d * .5, x + w * .62, y + d * .2, x + w * .62, y + d * .2 - h * .6, x + w * .3, y + d * .5 - h * .6);
}
function city(col, lvl, walls, cap) {
  const W = '#fff3dc';
  const spots = [[0, 2, 13, 12], [-21, 0, 9, 9], [21, 1, 9, 10], [0, -13, 10, 17], [-13, 11, 8, 8], [15, 11, 8, 9]].slice(0, Math.min(6, lvl + 1)).sort((a, b) => a[1] - b[1]);
  if (walls) wall(-1);
  for (const [x, y, w, h] of spots) gable(x, y, w, h + Math.min(6, lvl), W, col);
  if (cap) { const y = lvl > 2 ? -50 : -26 - Math.min(6, lvl); L(INK, 2.2, 0, y + 14, 0, y - 12); P(col, 0, y - 12, 15, y - 8, 0, y - 3); L('#fff', 1.2, 0, y - 12, 15, y - 8, 0, y - 3); }
  if (walls) wall(1);
}
function wall(side) {
  const k = .8, w = HW * k, h = HH * k, H = 11, f = '#b9b0bd';
  if (side < 0) { P(shade(f, -.25), -w, 0, 0, -h, 0, -h - H, -w, -H); P(shade(f, -.35), w, 0, 0, -h, 0, -h - H, w, -H); return; }
  P(shade(f, -.12), -w, 0, 0, h, 0, h - H, -w, -H); P(f, w, 0, 0, h, 0, h - H, w, -H);
  for (let i = 0; i < 5; i++) { const t = i / 5, u = t + .1; for (const q of [-1, 1]) P(q < 0 ? shade(f, -.12) : f, q * w * (1 - t), h * t - H, q * w * (1 - u), h * u - H, q * w * (1 - u), h * u - H - 5, q * w * (1 - t), h * t - H - 5); }
}
function village() {
  for (const [x, y, s] of [[-12, 0, 1], [13, 2, 1], [0, 12, 1.15]]) { shadow(x, y, 12 * s); P('#c9954f', x - 11 * s, y, x, y + 5 * s, x, y - 20 * s); P('#ecc383', x + 11 * s, y, x, y + 5 * s, x, y - 20 * s); P(INK, x + 2, y + 4 * s, x + 7 * s, y + 2 * s, x + 4 * s, y - 7 * s); }
}
function ruin() {
  for (const [x, y, h] of [[-15, 0, 22], [0, -8, 13], [15, 0, 27], [2, 11, 10]]) { shadow(x, y, 8); P('#a99ab0', x - 5, y, x + 1, y + 3, x + 1, y - h, x - 5, y - h - 3); P('#d9cfe0', x + 6, y, x + 1, y + 3, x + 1, y - h, x + 6, y - h - 4); O('#52a07a', x - 2, y - 2, 3, 2); }
}
const B = {
  farm() { for (let i = 0; i < 5; i++) { const t = i / 5 - .4; L(i % 2 ? '#e9a51e' : '#ffd84a', 6, -34 * .8 + t * 30, t * 24 + 3 - 6 + 4, t * 30 + 5, t * 24 + 17 - 8); } gable(15, -9, 8, 8, '#d42a45', '#fff3dc'); },
  mine() { P(BIRCH_D, -14, 12, -14, -6, -9, -8, -9, 13); P(INK, -9, 13, -9, -6, 6, -4, 6, 16); P(BIRCH, 6, 16, 6, -5, 11, -6, 11, 14); P(BIRCH_L, -16, -5, -14, -10, 13, -6, 13, -1); O('#ffd23f', 17, 12, 4.5); O('#ffd23f', 23, 9, 3.5); },
  hut() { gable(0, 5, 13, 9, '#c58f4e', '#8a4f25'); for (const [x, y] of [[-20, 9], [-15, 12], [-17.5, 6]]) { O('#8a5a2e', x, y, 4); O(BIRCH_L, x, y, 2.3); } },
  port() { L('#8a5a2e', 9, -20, 0, 8, 15); L(BIRCH, 5.5, -20, -2, 8, 13); for (const [x, y] of [[-20, -2], [-6, 5], [8, 13]]) L('#6b4220', 4, x, y, x, y - 9); gable(9, -8, 9, 9, '#fff3dc', '#e8602c'); },
  mill() { shadow(0, 6, 15); P('#e4d3b8', -11, 6, 0, 11, 0, -24, -6, -26); P('#fff3dc', 11, 6, 0, 11, 0, -24, 6, -26); P('#d42a45', -8, -25, 0, -21, 8, -25, 0, -37); for (let i = 0; i < 4; i++) { const a = .5 + i * Math.PI / 2, x = Math.cos(a), y = Math.sin(a); P('#fff', 2, -23, 2 + x * 20 - y * 4, -23 + y * 20 + x * 4, 2 + x * 20 + y * 3, -23 + y * 20 - x * 3); L(INK, 1.5, 2, -23, 2 + x * 20, -23 + y * 20); } O(INK, 2, -23, 3); },
  sawmill() { gable(-4, 0, 14, 11, BIRCH, '#8a4f25'); O('#dfe3ea', 18, 8, 9); O('#8c93a3', 18, 8, 3); for (let i = 0; i < 3; i++) L('#a8703a', 5, -22 + i * 5, 14 + i * 2, -8 + i * 5, 19 + i * 2); },
  forge() { gable(-3, 2, 14, 11, '#8d8296', '#4a3a55'); P('#6b5a75', 11, -4, 19, -6, 19, -34, 11, -32); O('#ff9a2e', 15, -34, 5); O('#ffd23f', 15, -36, 3); },
  library() { step('#efe6f5'); for (let i = 0; i < 4; i++) { P('#fff', -20 + i * 11, -2 + i * 1, -14 + i * 11, 0 + i, -14 + i * 11, -26 + i, -20 + i * 11, -28 + i); } P('#2c4fd0', -27, -26, 2, -46, 28, -21, 26, -16, -27, -21); O('#ffd23f', 2, -32, 5); },
  temple() { for (let i = 0; i < 4; i++) { const w = 34 - i * 8, y = 6 - i * 11; P('#c98a2b', -w, y - 5, 0, y + w * .5 - 5, 0, y + w * .5 - 16, -w, y - 16); P('#ffc93c', w, y - 5, 0, y + w * .5 - 5, 0, y + w * .5 - 16, w, y - 16); P('#ffe38a', -w, y - 16, 0, y - 16 - w * .5, w, y - 16, 0, y - 16 + w * .5); } O('#e8602c', 0, -46, 8); O('#ffd23f', 0, -46, 5); },
  bastion() { step('#b9b0bd'); for (const [x, y, h] of [[-18, 0, 26], [18, 0, 26], [0, 6, 42]]) { P('#978c9e', x - 10, y, x, y + 5, x, y + 5 - h, x - 10, y - h); P('#cfc6d4', x + 10, y, x, y + 5, x, y + 5 - h, x + 10, y - h); for (const q of [-10, -4, 4]) P('#e4dde8', x + q, y - h + 3, x + q + 6, y - h + 3, x + q + 6, y - h - 5, x + q, y - h - 5); } L(INK, 2, 0, -36, 0, -56); P('#d42a45', 0, -56, 16, -51, 0, -46); },
  lighthouse() { step('#b9b0bd'); P('#e4d3d8', -12, 2, 0, 7, 0, -46, -7, -48); P('#fff', 12, 2, 0, 7, 0, -46, 7, -48); for (const y of [-6, -28]) { P('#a81d35', -10.5, y - 2, 0, y + 3, 0, y - 8, -9, y - 12); P('#d42a45', 10.5, y - 2, 0, y + 3, 0, y - 8, 9, y - 12); } P('#ffd23f', -6, -48, 6, -48, 6, -58, -6, -58); P(INK, -9, -58, 9, -58, 0, -67); },
};
function step(f) { shadow(2, 6, 34); P(shade(f, -.2), -34, 0, 0, 18, 0, 13, -34, -5); P(shade(f, -.05), 34, 0, 0, 18, 0, 13, 34, -5); P(shade(f, .3), -34, -5, 0, -23, 34, -5, 0, 13); }

/* ---- meeples ---- */
function meeple(k = 1) { // the classic silhouette, feet at 0,0
  c.beginPath(); c.moveTo(-11 * k, 0); c.lineTo(-3 * k, 0); c.quadraticCurveTo(0, -7 * k, 3 * k, 0); c.lineTo(11 * k, 0);
  c.quadraticCurveTo(11 * k, -8 * k, 6.5 * k, -14 * k); c.quadraticCurveTo(15 * k, -15 * k, 15 * k, -20 * k); c.quadraticCurveTo(14 * k, -24 * k, 5 * k, -24 * k);
  c.arc(0, -29 * k, 6.8 * k, .9, Math.PI - .9, true);
  c.quadraticCurveTo(-14 * k, -24 * k, -15 * k, -20 * k); c.quadraticCurveTo(-15 * k, -15 * k, -6.5 * k, -14 * k); c.quadraticCurveTo(-11 * k, -8 * k, -11 * k, 0); c.closePath();
}
function horse() { c.beginPath(); c.moveTo(-16, 0); c.lineTo(-9, 0); c.quadraticCurveTo(-7, -8, 0, -8); c.quadraticCurveTo(6, -8, 7, 0); c.lineTo(14, 0); c.lineTo(13, -15); c.lineTo(22, -17); c.quadraticCurveTo(25, -22, 20, -25); c.lineTo(13, -33); c.lineTo(10, -28); c.quadraticCurveTo(5, -24, 3, -20); c.lineTo(-11, -20); c.quadraticCurveTo(-20, -19, -21, -8); c.lineTo(-16, -11); c.closePath(); }
function piece(shape, col, ox = 0, oy = 0) { // a slab of painted wood: side, face, and a white rim so it reads on any land
  c.save(); c.translate(ox, oy);
  c.lineJoin = 'round'; c.strokeStyle = '#fff'; c.lineWidth = 5; c.save(); c.translate(1.5, 0); shape(); c.stroke(); c.restore();
  c.save(); c.translate(3.5, 1); shape(); c.fillStyle = shade(col, -.38); c.fill(); c.restore();
  shape(); c.fillStyle = col; c.fill(); c.lineWidth = 1.3; c.strokeStyle = shade(col, .35); c.stroke();
  c.restore();
}
const steel = '#e6eaf2';
const sword = (x, y, l) => { L(INK, 6, x, y, x + l * .35, y - l); L(steel, 3.4, x, y, x + l * .35, y - l); L('#ffce3d', 4, x - 3, y - 4, x + 6, y - 2); };
const shield = (x, y, r, col) => { O('#fff', x, y, r + 2.5, r * 1.15 + 2.5); O(shade(col, -.35), x, y, r, r * 1.15); O('#ffce3d', x, y, r * .38); };
const U = {
  warrior(k) { piece(() => meeple(), k); L(INK, 5.5, 14, -8, 19, -32); L('#a8703a', 3, 14, -8, 19, -32); P(INK, 14, -33, 28, -36, 27, -23, 17, -25); P(steel, 16, -32, 26, -34, 25, -25, 18, -27); },
  archer(k) { piece(() => meeple(), k); for (const [w, s] of [[6, INK], [3, '#c98a3a']]) { c.strokeStyle = s; c.lineWidth = w; c.beginPath(); c.arc(9, -18, 15, -1.25, 1.25); c.stroke(); } L('#fff', 1.5, 13.7, -32, 13.7, -4); L(INK, 2, 4, -18, 28, -18); P(steel, 26, -22, 33, -18, 26, -14); },
  defender(k) { piece(() => meeple(), k); shield(5, -13, 11.5, k); },
  rider(k) { piece(() => meeple(.78), k, -3, -17); piece(horse, '#b9783a'); O(INK, 17, -23, 1.5); L(k, 5, -9, -20, 1, -20); },
  swordsman(k) { piece(() => meeple(), k); P(INK, -9, -29, 9, -29, 7, -39, 0, -44, -7, -39); P(steel, -7, -30, 7, -30, 5.5, -37, 0, -41, -5.5, -37); sword(15, -14, 28); shield(-11, -13, 7.5, k); },
  catapult(k) { shadow(0, 2, 20); L(INK, 9, -18, -4, 18, -4); L(k, 6, -18, -4, 18, -4); L(INK, 7, -8, -5, 2, -20); L(BIRCH, 4, -8, -5, 2, -20); L(INK, 8, 14, -8, -14, -34); L(BIRCH, 4.5, 14, -8, -14, -34); O(INK, -15, -36, 8); O('#a99ab0', -15, -37, 6); for (const x of [-13, 13]) { O('#fff', x, -2, 9); O(INK, x, -2, 7.5); O(k, x, -2, 5); O(INK, x, -2, 1.6); } },
  knight(k) { piece(() => meeple(.78), k, -3, -17); piece(horse, k); P(steel, 11, -29, 22, -23, 20, -18, 13, -21); P(INK, -9, -40, 3, -40, 1, -48, -7, -48); P(steel, -8, -41, 2, -41, 0, -46, -6, -46); L('#ffce3d', 3, -3, -48, -8, -54); L(INK, 5.5, -2, -20, 31, -36); L('#fff', 3, -2, -20, 31, -36); },
  colossus(k) { piece(() => meeple(1.7), k); O('#fff', -4, -51, 2.5); O('#fff', 4, -51, 2.5); P(INK, -13, -56, 13, -56, 16, -70, 6, -63, 0, -72, -6, -63, -16, -70); P('#ffce3d', -11, -58, 11, -58, 13, -65, 6, -61, 0, -68, -6, -61, -13, -65); },
};
function boat(lvl, k, uk) {
  const w = [20, 25, 29][lvl];
  O('rgba(255,255,255,.55)', 0, 5, w + 8, 7);
  c.save(); c.translate(-3, -5); c.scale(.62, .62); U[uk](k); c.restore();
  L(INK, 4, 6, 0, 6, -40 - lvl * 5); P('#fff', 8, -39 - lvl * 5, 8, -10, 27 + lvl * 3, -14); P(k, 8, -30 - lvl * 5, 8, -20, 20 + lvl * 2, -20);
  P('#fff', -w - 3, -9, w + 5, -9, w - 5, 9, -w + 6, 9); P(BIRCH_D, -w, -7, w + 2, -7, w - 6, 7, -w + 7, 7); P(k, -w, -7, w + 2, -7, w - 1, -2, -w + 3, -2);
  if (lvl === 2) for (const x of [-15, -3, 9]) O(INK, x, 2, 2.6);
}
function unit(u, col, wet, lvl, spent) { const k = spent ? grey(col) : col; if (wet) boat(lvl, k, u); else { shadow(1, 1, u === 'colossus' ? 25 : 16); U[u](k); } }

const REW = {
  workshop() { gable(0, 6, 17, 14, '#fff3dc', '#12784a'); O('#ffce3d', 22, 14, 7); O('#d9920c', 22, 14, 3.5); },
  explorer() { P('#fff3dc', -26, -18, -8, -24, 10, -18, 27, -24, 27, 12, 10, 18, -8, 12, -26, 18); L('#12784a', 3, -18, 6, -8, -4, 2, 2, 14, -12); O('#d42a45', 15, -13, 5); },
  walls() { wall(-1); gable(0, 0, 11, 14, '#fff3dc', '#d42a45'); wall(1); },
  gold() { for (const [x, y] of [[-14, 8], [12, 9], [-2, 13], [-3, -4]]) { O('#b87807', x, y + 4, 12, 7); O('#ffce3d', x, y, 12, 7); O('#e9a51e', x, y, 7, 4); } },
  growth() { for (const [x, k] of [[-18, '#f0761b'], [18, '#2c4fd0'], [0, '#d42a45']]) piece(() => meeple(.85), k, x, x ? 8 : 15); },
  borders() { diamond('#a9cf57', .9); L('#d42a45', 5, 0, -24, 41, 0, 0, 24, -41, 0, 0, -24); gable(0, 2, 9, 9, '#fff3dc', '#d42a45'); },
  garden() { diamond('#a9cf57', .8); tree(-14, 4, 2); tree(14, 4, 3); O('#3fa7c9', 0, 11, 11, 5); },
  colossus() { c.save(); c.translate(0, 26); c.scale(.8, .8); U.colossus('#d42a45'); c.restore(); },
};
function works(k) {
  if (k.startsWith('w:')) { c.translate(0, 14); c.scale(.8, .8); B[k.slice(2)](); }
  else if (k === 'road') { diamond('#a9cf57', .85); L('#fff3dc', 9, -24, 12, 0, 0, 24, -12); }
  else if (k === 'clear') { tree(0, 14, 2, 1.3); L('#d42a45', 6, -20, 18, 20, -20); }
  else if (RES[k]) { c.scale(1.25, 1.25); RES[k](); }
  else { c.translate(0, 6); B[k](); }
}
// small pictures for buttons, cached as data URLs
const cache = {};
function icon(key, fn, s = 1.5, oy = 22) {
  if (cache[key]) return cache[key];
  const cv = document.createElement('canvas'); cv.width = cv.height = 144; const was = c; c = cv.getContext('2d');
  c.translate(72, 72 + oy); c.scale(s, s); fn(); c = was; return cache[key] = cv.toDataURL();
}
const unitIcon = (k, col) => icon('u' + k + col, () => U[k](col), k === 'colossus' ? 1.55 : k === 'knight' || k === 'rider' ? 2 : 2.5, k === 'colossus' ? 56 : k === 'knight' || k === 'rider' ? 48 : 48);
const workIcon = k => icon('w' + k, () => works(k), 1.5, k.startsWith('w:') ? 26 : 8);
const rewIcon = k => icon('r' + k, () => REW[k](), 1.6, 8);
const cityIcon = (col, lvl, walls, cap) => icon('c' + [col, lvl, walls, cap], () => city(col, lvl, walls, cap), 1.45, 26);
const tileIcon = (t, seen) => icon('t' + [t.t, t.bio, t.r, t.b, t.village, t.ruin, seen], () => { ground(t); content(t); }, 1.35, 14);

const WET = { shore: '#48b3cf', deep: '#1f7fae' };
function ground(t) {
  if (WET[t.t]) { block(WET[t.t], 5); const w = shade(WET[t.t], .3); if ((t.x * 7 + t.y * 13) % 3) { L(w, 2, -18, 3, -11, 0, -4, 3); L(w, 2, 6, 14, 12, 11, 18, 14); } else L(w, 2, 2, -3, 9, -6, 16, -3); }
  else { const b = BIO[t.bio]; block(t.t === 'forest' ? b[1] : b[0]); }
}
function content(t, ore = 1) {
  if (t.village) return village();
  if (t.t === 'mountain') mountain(t.bio, ore && t.r === 'ore');
  if (t.b) { if (t.t === 'forest') { tree(-22, -4, t.bio); tree(22, -5, t.bio); } B[t.b](); return; }
  if (t.ruin) { if (t.t === 'mountain') return; return ruin(); }
  if (t.t === 'forest') { const g = t.r === 'game'; const a = (t.x * 5 + t.y * 3) % 4; tree(-20, 0, t.bio, .95); tree(1 + a, -10, t.bio, 1.1); tree(22, 1, t.bio, .9); if (!g) { tree(-4, 12, t.bio, 1.05); tree(11, 9 + a, t.bio, .8); } }
  if (t.r && RES[t.r] && t.r !== 'ore') RES[t.r]();
}
return { HW, HH, TH, INK, use, P, L, O, block, back, ground, content, city, unit, shade, diamond, unitIcon, workIcon, rewIcon, cityIcon, tileIcon };
})();
