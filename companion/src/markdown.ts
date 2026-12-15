// Reads and writes the markdown todo file while keeping everything that is not
// a todo (frontmatter, notes, links) exactly as the user wrote it.
//
//   ## Category
//   - [ ] Text #tag [zone:: Winterspring] [xy:: 63.2, 45.1] ^a1b2c3
//   - [ ] Get Runecloth [item:: 14047 x150] ^d4e5f6      (goals: [item:: id xN], [gold:: amount])
import { cleanTrack, DEFAULT_CATEGORY, oneLine, sameContent, STANDINGS, type Item } from "./types.ts";

const TASK = /^([-*+]) \[(.)\] (.*)$/; // top-level tasks only; indented ones are left alone
const HEADING = /^#{2,6}[ \t]+(.*)$/;
const HEADING_CLOSE = /(?:^|[ \t])#+$/; // optional closing "##"
// Lines longer than this are kept as plain text and never parsed (guards against pathological input).
export const MAX_LINE = 1000;
const FENCE = /^\s*(```|~~~)/;
const BLOCK_ID = /\s+\^([A-Za-z0-9-]+)\s*$/;
const ZONE = /\[zone::([^\]]*)\]/i;
const XY = /\[xy::\s*(-?\d+(?:\.\d+)?)\s*[, ]\s*(-?\d+(?:\.\d+)?)\s*\]/i;
const TAG = /(^|\s)#([\p{L}\p{N}_/-]+)/gu;
const GOLD = /\[gold::\s*(\d{1,7})\s*g?\s*\]/i;
const ITEM = /\[item::\s*(\d{1,9})(?:\s*x\s*(\d{1,7}))?\s*\]/i;
const REP = /\[rep::\s*(\d{1,6})\s*>\s*([A-Za-z]+|[1-8])\s*\]/i;
const CURRENCY = /\[currency::\s*(\d{1,7})(?:\s*x\s*(\d{1,9}))?\s*\]/i;
const SKILL = /\[skill::\s*(\d{1,6})\s*>\s*(\d{1,4})\s*\]/i;
const CRAFT = /\[craft::\s*(\d{1,9})(?:\s*x\s*(\d{1,4}))?\s*\]/i;

/** "Revered" or "7" -> 7 (undefined when it's neither). */
function standing(s: string): number | undefined {
  if (/^[1-8]$/.test(s)) return Number(s);
  const i = STANDINGS.findIndex((n) => n.toLowerCase() === s.toLowerCase());
  return i >= 0 ? i + 1 : undefined;
}

export interface MdItem {
  id?: string; // undefined until we assign one
  text: string;
  tags: string[];
  category: string;
  done: boolean;
  zone?: string;
  x?: number;
  y?: number;
  track?: string;
}

type Line =
  | { kind: "text"; raw: string }
  | { kind: "heading"; raw: string; category: string }
  | { kind: "item"; raw: string; item: MdItem };

export interface MdDoc {
  lines: Line[];
  eol: string;
}

export function parseTaskText(body: string): Omit<MdItem, "category" | "done"> {
  let rest = body;
  let id: string | undefined;
  const idm = BLOCK_ID.exec(rest);
  if (idm) {
    id = idm[1];
    rest = rest.slice(0, idm.index);
  }
  let zone: string | undefined, x: number | undefined, y: number | undefined;
  const zm = ZONE.exec(rest);
  if (zm) {
    zone = zm[1].trim() || undefined;
    rest = rest.replace(ZONE, " ");
  }
  const xym = XY.exec(rest);
  if (xym) {
    x = Number(xym[1]);
    y = Number(xym[2]);
    rest = rest.replace(XY, " ");
  }
  let track: string | undefined;
  const gm = GOLD.exec(rest);
  if (gm) {
    track = cleanTrack(`gold ${Number(gm[1])}`);
    rest = rest.replace(GOLD, " ");
  }
  const im = ITEM.exec(rest);
  if (im) {
    track ??= cleanTrack(`item ${Number(im[1])} ${Number(im[2] ?? 1)}`);
    rest = rest.replace(ITEM, " ");
  }
  const rm = REP.exec(rest);
  if (rm) {
    const st = standing(rm[2]);
    if (st) track ??= cleanTrack(`rep ${Number(rm[1])} ${st}`);
    rest = rest.replace(REP, " ");
  }
  const cm = CURRENCY.exec(rest);
  if (cm) {
    track ??= cleanTrack(`currency ${Number(cm[1])} ${Number(cm[2] ?? 1)}`);
    rest = rest.replace(CURRENCY, " ");
  }
  const sm = SKILL.exec(rest);
  if (sm) {
    track ??= cleanTrack(`skill ${Number(sm[1])} ${Number(sm[2])}`);
    rest = rest.replace(SKILL, " ");
  }
  const fm = CRAFT.exec(rest);
  if (fm) {
    track ??= cleanTrack(`craft ${Number(fm[1])} ${Number(fm[2] ?? 1)}`);
    rest = rest.replace(CRAFT, " ");
  }
  const tags: string[] = [];
  rest = rest.replace(TAG, (_m, pre: string, tag: string) => {
    if (!/\p{L}/u.test(tag)) return _m; // "#1" is not a tag in Obsidian
    if (!tags.some((t) => t.toLowerCase() === tag.toLowerCase())) tags.push(tag);
    return pre;
  });
  const text = rest.replace(/\s+/g, " ").trim();
  return { id, text, tags, zone, x, y, ...(track ? { track } : {}) };
}

export function parseMarkdown(src: string): MdDoc {
  const eol = src.includes("\r\n") ? "\r\n" : "\n";
  const raw = src.split(/\r?\n/);
  const lines: Line[] = [];
  let category = DEFAULT_CATEGORY;
  let inFence = false;
  let inFrontmatter = raw[0] === "---";

  raw.forEach((line, idx) => {
    if (inFrontmatter) {
      lines.push({ kind: "text", raw: line });
      if (idx > 0 && line === "---") inFrontmatter = false;
      return;
    }
    if (FENCE.test(line)) inFence = !inFence;
    if (inFence || FENCE.test(line) || line.length > MAX_LINE) {
      lines.push({ kind: "text", raw: line });
      return;
    }
    const h = HEADING.exec(line);
    if (h && h[1].trim()) {
      category = h[1].trimEnd().replace(HEADING_CLOSE, "").trim() || DEFAULT_CATEGORY;
      lines.push({ kind: "heading", raw: line, category });
      return;
    }
    const t = TASK.exec(line);
    if (t) {
      const parsed = parseTaskText(t[3]);
      if (parsed.text !== "") {
        lines.push({ kind: "item", raw: line, item: { ...parsed, category, done: t[2] !== " " } });
        return;
      }
    }
    lines.push({ kind: "text", raw: line });
  });
  return { lines, eol };
}

export function mdItems(doc: MdDoc): MdItem[] {
  return doc.lines.flatMap((l) => (l.kind === "item" ? [l.item] : []));
}

const fmt = (n: number) => (Math.round(n * 10) / 10).toString();

// Values written into the file are reduced to one safe line each, so data from the
// game can never add extra lines, headings or todos to your notes.
const cleanTag = (t: string) => t.replace(/[^\p{L}\p{N}_/-]/gu, "");
const cleanZone = (z: string) => oneLine(z).replace(/[\[\]]/g, "");
export const cleanCategory = (c: string) => oneLine(c).replace(/^#+\s*/, "") || DEFAULT_CATEGORY;

export function renderItem(item: Item): string {
  const parts = [oneLine(item.text) || "(untitled)"];
  for (const t of item.tags.map(cleanTag)) if (/\p{L}/u.test(t)) parts.push("#" + t);
  const zone = item.zone ? cleanZone(item.zone) : "";
  if (zone) parts.push(`[zone:: ${zone}]`);
  if (Number.isFinite(item.x) && Number.isFinite(item.y)) parts.push(`[xy:: ${fmt(item.x!)}, ${fmt(item.y!)}]`);
  const track = trackField(item.track);
  if (track) parts.push(track);
  parts.push("^" + item.id);
  return `- [${item.done ? "x" : " "}] ${parts.join(" ")}`;
}

/** The markdown field for a goal: [gold:: 500], [item:: 12590], [item:: 14047 x150],
 *  [rep:: 72 > Revered], [currency:: 1901 x2000], [skill:: 197 > 300], [craft:: 17637 x2]. */
export function trackField(track: string | undefined): string {
  const t = cleanTrack(track);
  if (!t) return "";
  const [kind, a, b] = t.split(" ");
  const count = (name: string) => (b === "1" ? `[${name}:: ${a}]` : `[${name}:: ${a} x${b}]`);
  if (kind === "gold") return `[gold:: ${a}]`;
  if (kind === "rep") return `[rep:: ${a} > ${STANDINGS[Number(b) - 1]}]`;
  if (kind === "skill") return `[skill:: ${a} > ${b}]`;
  return count(kind);
}

const lc = (s: string) => s.toLowerCase();

/** A heading or task's text without its "[for:: Name]" fields (they tie it to characters in game). */
export const stripFor = (s: string) => s.replace(/\s*\[for::[^\]]*\]/gi, "").replace(/\s+/g, " ").trim();

/**
 * Re-renders the document with the final item list. Unchanged item lines keep
 * their original text; deleted items are removed; new or moved items are added
 * at the end of their category's section (a new section is created if needed).
 */
export function renderMarkdown(doc: MdDoc, items: Item[]): string {
  const live = items.filter((i) => !i.deleted);
  const byId = new Map(live.map((i) => [i.id, i]));

  // Sections: index range of each category in the line list.
  type Section = { category: string; out: string[]; lastItem: number; headed: boolean };
  const sections: Section[] = [{ category: DEFAULT_CATEGORY, out: [], lastItem: -1, headed: false }];
  const placed = new Set<string>();

  for (const line of doc.lines) {
    let sec = sections[sections.length - 1];
    if (line.kind === "heading") {
      sec = { category: line.category, out: [line.raw], lastItem: 0, headed: true };
      sections.push(sec);
      continue;
    }
    if (line.kind === "item") {
      const id = line.item.id;
      const final = id ? byId.get(id) : undefined;
      if (!final || lc(final.category) !== lc(sec.category) || placed.has(final.id)) continue;
      const asMd = toItem(line.item, final);
      const keepRaw = sameContent(asMd, final) && BLOCK_ID.exec(line.raw)?.[1] === final.id;
      sec.out.push(keepRaw ? line.raw : renderItem(final));
      sec.lastItem = sec.out.length - 1;
      placed.add(final.id);
      continue;
    }
    sec.out.push(line.raw);
  }

  // A heading the game renamed only by its "[for:: Name]" field (tying it to characters, or
  // back to everyone) is retitled in place, so the old heading isn't left behind empty.
  const pending = live.filter((i) => !placed.has(i.id));
  const used = new Set(live.map((i) => lc(i.category)));
  for (const item of pending) {
    if (sections.some((s) => s.headed && lc(s.category) === lc(item.category))) continue;
    const old = sections.find(
      (s) => s.headed && !used.has(lc(s.category)) && lc(stripFor(s.category)) === lc(stripFor(item.category)),
    );
    if (!old) continue;
    const level = /^#{2,6}[ \t]+/.exec(old.out[0])?.[0] ?? "## ";
    old.out[0] = level + cleanCategory(item.category);
    old.category = item.category;
  }

  // Place new/moved items.
  for (const item of pending) {
    let sec =
      sections.find((s) => s.headed && lc(s.category) === lc(item.category)) ??
      (lc(item.category) === lc(DEFAULT_CATEGORY) && sections.length === 1 ? sections[0] : undefined);
    if (!sec) {
      const last = sections[sections.length - 1];
      while (last.out.length && last.out[last.out.length - 1].trim() === "") last.out.pop();
      if (last.out.length) last.out.push("");
      sec = { category: item.category, out: [`## ${cleanCategory(item.category)}`], lastItem: 0, headed: true };
      sections.push(sec);
    }
    const at = sec.lastItem >= 0 ? sec.lastItem + 1 : sec.out.length;
    sec.out.splice(at, 0, renderItem(item));
    sec.lastItem = at;
  }

  let out = sections.flatMap((s) => s.out);
  if (out.length && out[out.length - 1] !== "") out.push("");
  return out.join(doc.eol);
}

/** Converts a parsed markdown item into a full Item, borrowing ids/timestamps. */
export function toItem(md: MdItem, base: Partial<Item> & { id: string }): Item {
  return {
    id: base.id,
    text: md.text,
    tags: md.tags,
    category: md.category,
    done: md.done,
    zone: md.zone,
    mapID: md.zone && base.zone === md.zone ? base.mapID : undefined,
    x: md.x,
    y: md.y,
    track: md.track,
    created: base.created ?? 0,
    updated: base.updated ?? 0,
  };
}
