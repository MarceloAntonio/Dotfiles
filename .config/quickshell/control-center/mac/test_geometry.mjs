// node test_geometry.mjs — sem Hyprland nem Quickshell
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
const src = readFileSync(new URL("./Geometry.js", import.meta.url), "utf8").replace(".pragma library", "");
const G = new Function(src + "; return {cut, fragments, hit, light, target, zone, screenAt, borders, borderAt, resized, fills, spread};")();
const area = rs => rs.reduce((a, r) => a + r.w * r.h, 0);
const A = {a: "A", x: 100, y: 100, w: 400, h: 300, bar: true}, B = {a: "B", x: 300, y: 50, w: 400, h: 300, bar: true};

assert.deepEqual(G.cut({x: 0, y: 0, w: 10, h: 10}, {x: 20, y: 0, w: 5, h: 5}), [{x: 0, y: 0, w: 10, h: 10}]);
assert.equal(area(G.cut({x: 0, y: 0, w: 10, h: 10}, {x: 2, y: 2, w: 4, h: 4})), 84);
assert.deepEqual(G.cut({x: 2, y: 2, w: 4, h: 4}, {x: 0, y: 0, w: 10, h: 10}), []);
// B cobre a direita da barrinha de A
let f = G.fragments([A, B], {});
assert.equal(area(f.filter(q => q.win === A).map(q => q.r)), 200 * 40);
assert.equal(G.hit(f, 310, 80), null);           // corpo de B, não a barrinha de A
assert.equal(G.hit(f, 110, 80), A);
assert.equal(G.hit(f, 110, 105), null);          // os 10 px dos cantos não capturam clique
assert.equal(area(G.fragments([A, B], {B: true}).map(q => q.r)), 400 * 40);
assert.equal(G.fragments([{...A, bar: false}], {}).length, 0);
assert.deepEqual([106, 107, 127, 128, 149, 169, 170].map(x => G.light(A, x)), [-1, 0, 0, 1, 2, 2, -1]);
const L = {x: 0, y: 0, w: 1920, h: 1080}, R = {x: 1920, y: 0, w: 1920, h: 1080};
assert.deepEqual(G.target("max", L), {x: 4, y: 70, w: 1912, h: 1006});
assert.equal(G.fills(L, G.target("max", L)), true); assert.equal(G.fills(L, G.target("max", L, 0)), true);
assert.equal(G.fills(L, G.target("left", L)), false); assert.equal(G.fills(L, {x: 4, y: 70, w: 1912, h: 930}), false);
assert.deepEqual(G.target("right", L), {x: 962, y: 70, w: 954, h: 930});
assert.deepEqual(G.target("left", R), {x: 1924, y: 70, w: 954, h: 930});
assert.deepEqual([G.zone(L, 900, 10), G.zone(L, 5, 500), G.zone(L, 1915, 500), G.zone(R, 1925, 500), G.zone(L, 900, 500)], ["max", "left", "right", "left", ""]);
assert.equal(G.screenAt([L, R], 1920, 5), R);
assert.equal(G.screenAt([L, R], -1, 5), null);
const b = G.borders([A, B], {});
assert.equal(G.borderAt(b, 97, 200).edge, "l"); assert.equal(G.borderAt(b, 97, 67).edge, "tl"); assert.equal(G.borderAt(b, 200, 402).edge, "b");
assert.equal(G.borderAt(b, 502, 200), null);     // borda direita de A está sob B
assert.equal(G.borderAt(b, 200, 200), null);
assert.deepEqual(G.resized(A, "l", 50, 9, 72), {x: 150, y: 100, w: 350, h: 300});
assert.deepEqual(G.resized(A, "l", 900, 0, 72), {x: 260, y: 100, w: 240, h: 300});
assert.deepEqual(G.resized(A, "t", 0, -500, 72), {x: 100, y: 72, w: 400, h: 328});
assert.deepEqual(G.resized(A, "br", 10, -20, 72), {x: 100, y: 100, w: 410, h: 280});
const room = {x: 50, y: 200, w: 1800, h: 700}, many = [0, 1, 2, 3, 4].map(i => ({a: "m" + i, x: 100 + i * 60, y: 100 + i * 40, w: 800 + i * 100, h: 600, bar: i % 2 === 0}));
for (let n = 0; n <= 5; n++) {
    const wins = many.slice(0, n), spots = G.spread(wins, room), box = wins.map(w => { const s = spots[w.a]; return {x: s.x, y: s.y, w: w.w * s.s, h: (w.h + (w.bar ? 30 : 0)) * s.s}; });
    assert.equal(Object.keys(spots).length, n);
    box.forEach((b, i) => {
        assert.ok(b.x >= room.x - 1 && b.y >= room.y - 1 && b.x + b.w <= room.x + room.w + 1 && b.y + b.h <= room.y + room.h + 1, "cabe na área");
        box.slice(i + 1).forEach(c => assert.ok(b.x + b.w <= c.x || c.x + c.w <= b.x || b.y + b.h <= c.y || c.y + c.h <= b.y, "não se sobrepõem"));
    });
}
console.log("geometria ok");
