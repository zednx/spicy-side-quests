import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { test } from "node:test";
import type { Config } from "../src/config.ts";
import { parseAssignments, toLua } from "../src/lua.ts";
import { mdItems, parseMarkdown, renderMarkdown, trackField } from "../src/markdown.ts";
import { merge } from "../src/merge.ts";
import { readGame, readState, syncOnce, type State } from "../src/sync.ts";
import { parseGame } from "../src/engine.ts";
import { cleanTrack, now, terminalSafe, type Item } from "../src/types.ts";
import { execFileSync } from "node:child_process";

let n = 0;
const newId = () => `new${++n}`;
const item = (over: Partial<Item>): Item => ({ id: "a", text: "x", tags: [], category: "General", done: false, created: 100, updated: 100, ...over });

// --- Lua -------------------------------------------------------------------
test("parses a WoW SavedVariables file", () => {
  const src = `
SpicySideQuestsDB = {
["items"] = {
["abc123"] = {
["text"] = "Farm \\"Arcanite\\"\\nnow",
["done"] = true,
["x"] = 52.1,
["tags"] = {
"farming", -- [1]
"alchemy", -- [2]
},
},
},
["order"] = {
"abc123", -- [1]
},
["settings"] = { ["collapsed"] = {}, },
}
Other = nil
`;
  const v = parseAssignments(src) as any;
  assert.equal(v.SpicySideQuestsDB.items.abc123.text, 'Farm "Arcanite"\nnow');
  assert.equal(v.SpicySideQuestsDB.items.abc123.done, true);
  assert.deepEqual(v.SpicySideQuestsDB.items.abc123.tags, ["farming", "alchemy"]);
  assert.deepEqual(v.SpicySideQuestsDB.order, ["abc123"]);
  assert.equal(v.Other, null);
});

test("Lua round trip", () => {
  const data = { a: "q\"uo\\te|", list: [1, 2.5, true], nested: { "odd key": "ü" } };
  const back = parseAssignments(`X = ${toLua(data)}`).X;
  assert.deepEqual(JSON.parse(JSON.stringify(back)), data);
});

// --- Markdown --------------------------------------------------------------
const SAMPLE = `---
tags: [wow]
---

# WoW Todo

Some notes stay put.

- [ ] Loose item ^loose1

## Professions
- [ ] Farm Arcanite #farming [zone:: Winterspring] [xy:: 63.2, 45.1] ^a1b2c3
- [x] Learn Alchemy
  - [ ] indented sub-task is ignored

\`\`\`
- [ ] in a code block is ignored
\`\`\`

## Dungeons
- [-] Cancelled counts as done ^d1
`;

test("parses categories, tags, zones and ids", () => {
  const items = mdItems(parseMarkdown(SAMPLE));
  assert.equal(items.length, 4);
  assert.deepEqual(items[0], { id: "loose1", text: "Loose item", tags: [], category: "General", done: false, zone: undefined, x: undefined, y: undefined });
  assert.equal(items[1].category, "Professions");
  assert.deepEqual(items[1].tags, ["farming"]);
  assert.equal(items[1].zone, "Winterspring");
  assert.equal(items[1].x, 63.2);
  assert.equal(items[2].id, undefined);
  assert.equal(items[2].done, true);
  assert.equal(items[3].done, true);
});

test("render keeps unchanged lines and non-todo content byte for byte", () => {
  const doc = parseMarkdown(SAMPLE);
  const md = mdItems(doc);
  const res = merge({ base: {}, md, mdTime: 500, game: {}, newId });
  const out = renderMarkdown(doc, res.items);
  // only change: Learn Alchemy gets an id
  assert.equal(out, SAMPLE.replace("- [x] Learn Alchemy", `- [x] Learn Alchemy ^${md[2].id}`));
  // second pass is a no-op
  const doc2 = parseMarkdown(out);
  const res2 = merge({ base: Object.fromEntries(res.items.map((i) => [i.id, i])), md: mdItems(doc2), mdTime: 600, game: {}, newId });
  assert.equal(renderMarkdown(doc2, res2.items), out);
  assert.equal(res2.log.length, 0);
});

test("render adds new items to their section and creates new sections", () => {
  const doc = parseMarkdown("# T\n\n## Professions\n- [ ] One ^p1\n\nNotes\n");
  const items = [
    item({ id: "p1", text: "One", category: "Professions" }),
    item({ id: "p2", text: "Two", category: "professions", tags: ["herb"] }),
    item({ id: "r1", text: "Raid", category: "Raids", done: true, zone: "Molten Core" }),
  ];
  assert.equal(
    renderMarkdown(doc, items),
    "# T\n\n## Professions\n- [ ] One ^p1\n- [ ] Two #herb ^p2\n\nNotes\n\n## Raids\n- [x] Raid [zone:: Molten Core] ^r1\n",
  );
});

test("a [for:: ] field in a heading stays part of the category (the addon reads it)", () => {
  const src = "## Sleeping Bag Quest [for:: Spicy One]\n- [ ] Step one ^s1\n\n## Sleeping Bag Quest [for:: Spicy Two]\n- [ ] Step one ^s2\n";
  const doc = parseMarkdown(src);
  const md = mdItems(doc);
  assert.deepEqual(md.map((i) => i.category), ["Sleeping Bag Quest [for:: Spicy One]", "Sleeping Bag Quest [for:: Spicy Two]"]);
  assert.equal(md[0].text, "Step one");
  const items = [
    item({ id: "s1", text: "Step one", category: "Sleeping Bag Quest [for:: Spicy One]", done: true }),
    item({ id: "s2", text: "Step one", category: "Sleeping Bag Quest [for:: Spicy Two]" }),
    item({ id: "s3", text: "Step two", category: "Sleeping Bag Quest [for:: Spicy Three, Spicy Four]" }),
  ];
  assert.equal(
    renderMarkdown(doc, items),
    "## Sleeping Bag Quest [for:: Spicy One]\n- [x] Step one ^s1\n\n## Sleeping Bag Quest [for:: Spicy Two]\n- [ ] Step one ^s2\n\n## Sleeping Bag Quest [for:: Spicy Three, Spicy Four]\n- [ ] Step two ^s3\n",
  );
});

test("a [for:: ] field on a task stays in its text, both ways", () => {
  const src = "## Errands\n- [ ] Get the bag #bags [zone:: Durotar] [for:: Spicy One] ^t1\n";
  const doc = parseMarkdown(src);
  const md = mdItems(doc);
  assert.equal(md[0].text, "Get the bag [for:: Spicy One]");
  assert.equal(md[0].zone, "Durotar");
  assert.deepEqual(md[0].tags, ["bags"]);
  const out = renderMarkdown(doc, [item({ id: "t1", text: "Get the bag [for:: Spicy Two]", tags: ["bags"], zone: "Durotar", category: "Errands" })]);
  assert.equal(out, "## Errands\n- [ ] Get the bag [for:: Spicy Two] #bags [zone:: Durotar] ^t1\n");
});

test("a heading the game ties to a character is retitled in place", () => {
  const src = "# Notes\n\n### Sleeping Bag Quest\n- [ ] Step one ^s1\n- [ ] Step two ^s2\n\n## Later\n- [ ] Other ^o1\n";
  const doc = parseMarkdown(src);
  const cat = "Sleeping Bag Quest [for:: Spicy One]";
  const items = [
    item({ id: "s1", text: "Step one", category: cat }),
    item({ id: "s2", text: "Step two", category: cat }),
    item({ id: "o1", text: "Other", category: "Later" }),
  ];
  assert.equal(
    renderMarkdown(doc, items),
    "# Notes\n\n### Sleeping Bag Quest [for:: Spicy One]\n- [ ] Step one ^s1\n- [ ] Step two ^s2\n\n## Later\n- [ ] Other ^o1\n",
  );
  // and back to everyone
  const back = parseMarkdown(renderMarkdown(doc, items));
  assert.equal(
    renderMarkdown(back, items.map((i) => (i.id === "o1" ? i : { ...i, category: "Sleeping Bag Quest" }))),
    "# Notes\n\n### Sleeping Bag Quest\n- [ ] Step one ^s1\n- [ ] Step two ^s2\n\n## Later\n- [ ] Other ^o1\n",
  );
  // a heading that still has side quests isn't taken over
  const split = renderMarkdown(doc, [items[0], item({ id: "s2", text: "Step two", category: "Sleeping Bag Quest" }), items[2]]);
  assert.match(split, /### Sleeping Bag Quest\n- \[ \] Step two \^s2/);
  assert.match(split, /## Sleeping Bag Quest \[for:: Spicy One\]\n- \[ \] Step one \^s1/);
});

test("CRLF files stay CRLF", () => {
  const doc = parseMarkdown("## A\r\n- [ ] One ^a1\r\n");
  const out = renderMarkdown(doc, [item({ id: "a1", text: "One", category: "A", done: true })]);
  assert.equal(out, "## A\r\n- [x] One ^a1\r\n");
});

// --- Merge -----------------------------------------------------------------
const md = (over: object) => ({ id: "a", text: "x", tags: [], category: "General", done: false, ...over });

test("game completion flows to markdown", () => {
  const base = { a: item({}) };
  const res = merge({ base, md: [md({})], mdTime: 100, game: { a: item({ done: true, updated: 200 }) }, newId });
  assert.equal(res.items[0].done, true);
  assert.match(res.log[0], /game → markdown: completed/);
});

test("markdown edit flows to game with a newer timestamp", () => {
  const base = { a: item({}) };
  const res = merge({ base, md: [md({ text: "y" })], mdTime: 300, game: { a: item({}) }, newId });
  assert.equal(res.items[0].text, "y");
  assert.equal(res.items[0].updated, 300);
});

test("conflict: newest change wins", () => {
  const base = { a: item({}) };
  const game = { a: item({ done: true, updated: 400 }) };
  assert.equal(merge({ base, md: [md({ text: "md" })], mdTime: 300, game, newId }).items[0].done, true);
  assert.equal(merge({ base, md: [md({ text: "md" })], mdTime: 500, game, newId }).items[0].text, "md");
});

test("deleting a line in markdown deletes in game, and vice versa", () => {
  const base = { a: item({}), b: item({ id: "b" }) };
  const res = merge({ base, md: [md({ id: "b" })], mdTime: 300, game: { a: item({}), b: item({ id: "b", deleted: true, updated: 200 }) }, newId, tombstoneDays: 1e9 });
  const a = res.items.find((i) => i.id === "a")!;
  const b = res.items.find((i) => i.id === "b")!;
  assert.equal(a.deleted, true);
  assert.equal(b.deleted, true);
});

test("first sync with identical items on both sides changes nothing", () => {
  const res = merge({ base: {}, md: [md({})], mdTime: 999, game: { a: item({}) }, newId });
  assert.equal(res.items[0].updated, 100);
});

// --- End to end ------------------------------------------------------------
test("full sync against a fake WoW folder", async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "wts-"));
  const wow = path.join(dir, "_forever_");
  const addon = path.join(wow, "Interface", "AddOns", "SpicySideQuests");
  const svDir = path.join(wow, "WTF", "Account", "ME", "SavedVariables");
  fs.mkdirSync(addon, { recursive: true });
  fs.mkdirSync(svDir, { recursive: true });
  fs.writeFileSync(path.join(addon, "SpicySideQuests.toc"), "");
  const t = now();
  fs.writeFileSync(
    path.join(svDir, "SpicySideQuests.lua"),
    `SpicySideQuestsDB = { ["items"] = { ["g1"] = { ["id"] = "g1", ["text"] = "From game", ["category"] = "Quests", ["tags"] = { "q" }, ["done"] = false, ["created"] = ${t}, ["updated"] = ${t} } }, ["order"] = { "g1" }, ["categories"] = { "General", "Quests" } }`,
  );
  const todo = path.join(dir, "vault", "Todo.md");
  const cfg: Config = { todoFile: todo, wowPath: wow, account: "auto", pollSeconds: 2 };
  const logs: string[] = [];
  const opts = { log: (m: string) => logs.push(m), warn: (m: string) => logs.push("WARN " + m) };

  let state: State | undefined = await syncOnce(cfg, readState(path.join(dir, "none.json")), opts);
  assert.ok(state);
  const written = fs.readFileSync(todo, "utf8");
  assert.match(written, /## Quests\n- \[ \] From game #q \^g1/);

  // add a todo in markdown -> appears in Inbox.lua
  fs.writeFileSync(todo, written.replace("## Quests", "## Quests\n- [ ] Added in Obsidian #md"));
  state = (await syncOnce(cfg, state, opts))!;
  const inbox = parseAssignments(fs.readFileSync(path.join(addon, "Inbox.lua"), "utf8")).SpicySideQuests_Inbox as any;
  const texts = inbox.items.map((i: any) => i.text);
  assert.deepEqual(texts.sort(), ["Added in Obsidian", "From game"]);
  assert.match(fs.readFileSync(todo, "utf8"), /Added in Obsidian #md \^\w+/);

  // emptying the file is refused
  fs.writeFileSync(todo, "# nothing\n");
  assert.equal(await syncOnce(cfg, state!, opts), undefined);
  assert.ok(logs.some((l) => l.startsWith("WARN")));
  fs.rmSync(dir, { recursive: true, force: true });
});

test("readGame tolerates a missing file", () => {
  assert.deepEqual(Object.keys(readGame(undefined).items), []);
});

// --- Security regressions ----------------------------------------------------
test("security: ids that look like Object.prototype members are ordinary ids", () => {
  const md = mdItems(parseMarkdown("- [ ] hello ^constructor\n- [ ] two ^toString\n"));
  const res = merge({ base: {}, md, mdTime: 1, game: {}, newId });
  assert.deepEqual(res.items.map((i) => i.id), ["constructor", "toString"]);
  assert.ok(res.log.every((l) => l.includes("added")), res.log.join("; "));
});

test("security: Lua keys like __proto__ never change an object's prototype", () => {
  const v = parseAssignments('X = { ["__proto__"] = { polluted = true }, a = 1 }').X as Record<string, unknown>;
  assert.equal((v as { polluted?: boolean }).polluted, undefined);
  assert.deepEqual(Object.keys(v).sort(), ["__proto__", "a"]);
  assert.equal(({} as { polluted?: boolean }).polluted, undefined);
});

test("security: deeply nested Lua is rejected cleanly", () => {
  assert.throws(() => parseAssignments("X = " + "{".repeat(5000) + "}".repeat(5000)), /nested too deeply/);
});

test("security: game data cannot inject lines into the markdown file", () => {
  const out = renderMarkdown(parseMarkdown("## A\n"), [
    item({ id: "g1", text: "evil\n- [x] injected ^zzz\n---", tags: ["t\nx", "ok"], category: "A", zone: "Z]\n## Pwned" }),
    item({ id: "g2", text: "two", category: "B\n## Pwned" }),
  ]);
  assert.equal(out, "## A\n- [ ] evil - [x] injected ^zzz --- #tx #ok [zone:: Z ## Pwned] ^g1\n\n## B ## Pwned\n- [ ] two ^g2\n");
});

test("security: pathological lines don't freeze the parser", () => {
  const start = performance.now();
  parseMarkdown(["## a" + " ".repeat(200000) + "x", "- [ ] [zone::" + " ".repeat(200000), "- [ ] x" + " ".repeat(999) + "y"].join("\n"));
  assert.ok(performance.now() - start < 2000, `took ${performance.now() - start}ms`);
});

test("security: terminal escape sequences are stripped from log output", () => {
  assert.equal(terminalSafe("ok \x1b]52;c;ZXZpbA==\x07 \x1b[2J \x9b31m done"), "ok ?]52;c;ZXZpbA==? ?[2J ?31m done");
});

test("security: hostile text survives the Inbox.lua round trip through real Lua unchanged", (t) => {
  let lua = "";
  for (const bin of ["lua5.1", "lua"]) {
    try { execFileSync(bin, ["-v"], { stdio: "ignore" }); lua = bin; break; } catch {}
  }
  if (!lua) return t.skip("no Lua interpreter installed");
  const nasty = 'a"b\\c]]d\n--e\r\x00\x1b[31m\'g\u2028 end" os.exit(1) --';
  const src = "X = " + toLua({ s: nasty, n: [1 / 0, NaN] }) + "\nio.write(X.s, '|', X.n[1], '|', X.n[2])";
  const out = execFileSync(lua, ["-"], { input: src }).toString("latin1");
  assert.equal(Buffer.from(out, "latin1").toString("utf8"), nasty + "|0|0");
});

test("security: readGame skips invalid ids and normalises text", () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "wts-sec-"));
  const f = path.join(dir, "sv.lua");
  fs.writeFileSync(f, 'SpicySideQuestsDB = { items = { a = { id = "../../x", text = "bad" }, b = { id = "ok1", text = "line1\\nline2", category = "C\\n## D" } } }');
  const g = readGame(f).items;
  assert.deepEqual(Object.keys(g), ["ok1"]);
  assert.equal(g.ok1.text, "line1 line2");
  assert.equal(g.ok1.category, "C ## D");
  fs.rmSync(dir, { recursive: true, force: true });
});

// --- Setup ---------------------------------------------------------------------
test("setup: interactive setup, stale-path warning and state reset when the file changes", () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "wts-setup-"));
  const wow = path.join(dir, "_forever_");
  const addon = path.join(wow, "Interface", "AddOns", "SpicySideQuests");
  fs.mkdirSync(addon, { recursive: true });
  fs.writeFileSync(path.join(addon, "SpicySideQuests.toc"), "");
  for (const acc of ["ACC1", "ACC2"]) fs.mkdirSync(path.join(wow, "WTF", "Account", acc, "SavedVariables"), { recursive: true });
  const cfgFile = path.join(dir, "cfg", "config.json");
  const entry = path.join(import.meta.dirname, "..", "src", "index.ts");
  const run = (args: string[], input = "") =>
    execFileSync(process.execPath, [entry, ...args, "--config", cfgFile], { input, env: { ...process.env, NO_COLOR: "1" } }).toString();

  // 1. First run: answers typed in. "nope.txt" is rejected, then a new .md file is accepted and created.
  const md1 = path.join(dir, "Todo.md");
  run(["--setup", "--once"], ["nope.txt", md1, "y", wow, "2"].join("\n") + "\n");
  const cfg1 = JSON.parse(fs.readFileSync(cfgFile, "utf8"));
  assert.equal(cfg1.todoFile, md1);
  assert.equal(cfg1.wowPath, wow);
  assert.equal(cfg1.account, "ACC2", "picked account 2 from the list");
  assert.ok(fs.existsSync(md1), "markdown file created by the first sync");
  assert.ok(fs.existsSync(path.join(dir, "cfg", "state.json")));

  // 2. Stale paths are reported (non-interactive runs just warn).
  fs.writeFileSync(cfgFile, JSON.stringify({ ...cfg1, wowPath: path.join(dir, "moved") }));
  const out = run(["--once"]);
  assert.match(out, /The WoW folder doesn't exist/);
  assert.match(out, /Run setup/);

  // 3. Switching to a different markdown file forgets the old sync history; Enter keeps the other answers.
  fs.writeFileSync(cfgFile, JSON.stringify(cfg1));
  const md2 = path.join(dir, "Other.md");
  fs.writeFileSync(md2, "## X\n- [ ] keep me ^keep01\n");
  const out2 = run(["--setup", "--once"], [md2, "", "", ""].join("\n") + "\n");
  assert.match(out2, /Markdown file changed/);
  assert.equal(JSON.parse(fs.readFileSync(cfgFile, "utf8")).wowPath, wow, "Enter kept the WoW folder");
  assert.match(fs.readFileSync(md2, "utf8"), /keep me \^keep01/, "nothing deleted from the new file");
  fs.rmSync(dir, { recursive: true, force: true });
});

// --- Tracked goals -------------------------------------------------------------
test("goals: [gold::] and [item::] fields parse, render and round-trip", () => {
  const src = "## Gold\n- [ ] Save up [gold:: 500] ^g1\n- [ ] Get Felstriker [item:: 12590] ^i1\n- [ ] Get Runecloth #farming [item:: 14047 x150] ^i2\n- [ ] Odd [item:: 0 x5] ^i3\n";
  const items = mdItems(parseMarkdown(src));
  assert.deepEqual(items.map((i) => i.track), ["gold 500", "item 12590 1", "item 14047 150", undefined]);
  assert.equal(items[2].text, "Get Runecloth");
  assert.deepEqual(items[2].tags, ["farming"]);
  // unchanged lines stay byte for byte; a changed goal is re-rendered
  const full = items.map((m, i) => ({ ...item({ id: m.id!, text: m.text, tags: m.tags, category: "Gold" }), track: m.track, id: m.id! }));
  assert.equal(renderMarkdown(parseMarkdown(src), full), src);
  full[2].track = "item 14047 200";
  assert.match(renderMarkdown(parseMarkdown(src), full), /Get Runecloth #farming \[item:: 14047 x200\] \^i2/);
  full[0].track = undefined;
  assert.match(renderMarkdown(parseMarkdown(src), full), /- \[ \] Save up \^g1/);
});

test("goals: reputation, currency, skill and craft fields", () => {
  const src = "## Goals\n- [ ] Stormwind [rep:: 72 > Revered] ^r1\n- [ ] Marks [currency:: 1901 x2000] ^c1\n- [ ] Tailoring [skill:: 197 > 300] ^s1\n- [ ] Flasks [craft:: 17637 x2] ^f1\n- [ ] One flask [craft:: 17637] ^f2\n- [ ] By number [rep:: 72 > 8] ^r2\n- [ ] Bad [rep:: 72 > Bestest] ^r3\n";
  const items = mdItems(parseMarkdown(src));
  assert.deepEqual(items.map((i) => i.track), ["rep 72 7", "currency 1901 2000", "skill 197 300", "craft 17637 2", "craft 17637 1", "rep 72 8", undefined]);
  assert.deepEqual(items.map((i) => i.text), ["Stormwind", "Marks", "Tailoring", "Flasks", "One flask", "By number", "Bad"]);
  assert.equal(trackField("rep 72 6"), "[rep:: 72 > Honored]");
  assert.equal(trackField("currency 1901 1"), "[currency:: 1901]");
  assert.equal(trackField("skill 197 300"), "[skill:: 197 > 300]");
  assert.equal(trackField("craft 17637 2"), "[craft:: 17637 x2]");
  for (const bad of ["rep 72 9", "rep 72 0", "skill 0 300", "craft 1 0", "currency 1 1234567890"]) assert.equal(cleanTrack(bad), undefined, bad);
});

test("goals: only valid goals are read from the game", () => {
  const sv = `SpicySideQuestsDB = { items = {
    a = { id = "a", text = "A", track = "item 12590 2" },
    b = { id = "b", text = "B", track = "item 12590 2\\n## Pwned" },
    c = { id = "c", text = "C", track = "rm -rf" },
    d = { id = "d", text = "D", track = 5 },
    e = { id = "e", text = "E", track = "gold 007" } } }`;
  const g = parseGame(sv).items;
  assert.deepEqual(["a", "b", "c", "d", "e"].map((k) => g[k].track), ["item 12590 2", undefined, undefined, undefined, "gold 7"]);
});

test("goals: a goal changed in markdown flows to the game", () => {
  const base = { a: item({}) };
  const res = merge({ base, md: [{ ...md({}), track: "gold 50" }], mdTime: 300, game: { a: item({}) }, newId });
  assert.equal(res.items[0].track, "gold 50");
  assert.equal(res.items[0].updated, 300);
});
