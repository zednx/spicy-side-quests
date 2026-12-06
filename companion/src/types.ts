export interface Item {
  id: string;
  text: string;
  tags: string[];
  category: string;
  done: boolean;
  deleted?: boolean;
  zone?: string;
  mapID?: number;
  x?: number;
  y?: number;
  /** A goal the game tracks: "gold 500", "item 12590 150", "rep 72 7", "currency 1901 2000",
   *  "skill 197 300" or "craft 17637 2" (see cleanTrack). */
  track?: string;
  created: number; // unix seconds
  updated: number; // unix seconds
}

export const DEFAULT_CATEGORY = "General";

export const now = (): number => Math.floor(Date.now() / 1000);

/** Same rule as Obsidian block IDs (and the addon): letters, digits and dashes. */
export const isValidId = (id: unknown): id is string => typeof id === "string" && /^[A-Za-z0-9-]{1,64}$/.test(id);

/** Own-property lookup, so ids like "constructor" never hit Object.prototype. */
export function own<T>(obj: Record<string, T>, key: string): T | undefined {
  return Object.prototype.hasOwnProperty.call(obj, key) ? obj[key] : undefined;
}

/** A plain dictionary with no prototype. */
export const dict = <T>(): Record<string, T> => Object.create(null);

/** Single-line text: control characters and line separators become spaces. */
export const oneLine = (s: string): string => s.replace(/[\x00-\x1f\x7f\u2028\u2029]/g, " ").replace(/ {2,}/g, " ").trim();

/** Text that is safe to print to a terminal (no escape sequences). */
export const terminalSafe = (s: string): string => s.replace(/[\x00-\x1f\x7f-\x9f]/g, "?");

/** True when two items have the same user-visible content. */
export function sameContent(a: Item, b: Item): boolean {
  return (
    a.text === b.text &&
    a.done === b.done &&
    !!a.deleted === !!b.deleted &&
    a.category.toLowerCase() === b.category.toLowerCase() &&
    a.tags.join(" ").toLowerCase() === b.tags.join(" ").toLowerCase() &&
    (a.zone ?? "") === (b.zone ?? "") &&
    round(a.x) === round(b.x) &&
    round(a.y) === round(b.y) &&
    (a.track ?? "") === (b.track ?? "")
  );
}

/**
 * A tracked goal in its canonical form, or undefined: "gold <amount>" or
 * "item <itemID> <count>". The same rule as the addon (Core.lua) and the PowerShell edition.
 */
export function cleanTrack(v: unknown): string | undefined {
  if (typeof v !== "string") return undefined;
  const pos = (s: string) => Number(s) > 0;
  const g = /^gold (\d{1,7})$/.exec(v);
  if (g && pos(g[1])) return `gold ${Number(g[1])}`;
  const i = /^item (\d{1,9}) (\d{1,7})$/.exec(v);
  if (i && pos(i[1]) && pos(i[2])) return `item ${Number(i[1])} ${Number(i[2])}`;
  const r = /^rep (\d{1,6}) ([1-8])$/.exec(v);
  if (r && pos(r[1])) return `rep ${Number(r[1])} ${r[2]}`;
  const c = /^currency (\d{1,7}) (\d{1,9})$/.exec(v);
  if (c && pos(c[1]) && pos(c[2])) return `currency ${Number(c[1])} ${Number(c[2])}`;
  const k = /^skill (\d{1,6}) (\d{1,4})$/.exec(v);
  if (k && pos(k[1]) && pos(k[2])) return `skill ${Number(k[1])} ${Number(k[2])}`;
  const f = /^craft (\d{1,9}) (\d{1,4})$/.exec(v);
  if (f && pos(f[1]) && pos(f[2])) return `craft ${Number(f[1])} ${Number(f[2])}`;
  return undefined;
}

/** Reputation standings, 1 (Hated) to 8 (Exalted), as the game numbers them. */
export const STANDINGS = ["Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted"];

const round = (v?: number) => (v === undefined ? undefined : Math.round(v * 10) / 10);
