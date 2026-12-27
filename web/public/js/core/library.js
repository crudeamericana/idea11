import { clampParams } from './spring.js';
import { MOTION_PRESETS } from './presets.js';

const STORAGE_KEY = 'vernier.library.v1';

function makeID() {
  if (typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function') {
    return crypto.randomUUID();
  }
  return `curve-${Date.now()}-${Math.random().toString(16).slice(2, 10)}`;
}

const PRESET_IDS = new Set(MOTION_PRESETS.map((p) => p.id));
const MAX_IMPORT_BYTES = 2 * 1024 * 1024;
const MAX_IMPORT_COUNT = 1000;

function sanitizeText(value, maxLen) {
  return String(value || '')
    .replace(/[\r\n\u0000-\u001f\u007f]+/g, ' ')
    .replace(/\*\//g, '* /')
    .trim()
    .slice(0, maxLen);
}

function normalizeCurve(raw) {
  if (!raw || typeof raw !== 'object') return null;
  const name = sanitizeText(raw.name, 80);
  if (!name) return null;
  const sourceType =
    raw.sourceType === 'extractedVideo' || raw.sourceType === 'builtIn'
      ? raw.sourceType
      : 'custom';
  const rawId = typeof raw.id === 'string' && raw.id.length > 0 && raw.id.length <= 80 ? raw.id : '';
  return {
    id: rawId && !PRESET_IDS.has(rawId) ? rawId : makeID(),
    name,
    params: clampParams(raw.params || raw),
    notes: sanitizeText(raw.notes, 240),
    createdAt:
      typeof raw.createdAt === 'string' && raw.createdAt.length <= 40
        ? raw.createdAt
        : new Date().toISOString(),
    sourceType,
    fitR2:
      typeof raw.fitR2 === 'number' && Number.isFinite(raw.fitR2)
        ? Math.max(0, Math.min(1, raw.fitR2))
        : null,
    clipFilename: typeof raw.clipFilename === 'string' ? sanitizeText(raw.clipFilename, 120) : null,
  };
}

export class LibraryStore {
  constructor(storage = null) {
    this.storage = storage !== null ? storage : getSafeLocalStorage();
    this.savedCurves = [];
    this.recoveredFromCorrupt = false;
    this.lastError = null;
    this.load();
  }

  get builtInPresets() {
    return MOTION_PRESETS;
  }

  get allCurves() {
    return [...this.savedCurves, ...MOTION_PRESETS];
  }

  load() {
    this.lastError = null;
    if (!this.storage) {
      this.savedCurves = [];
      return;
    }
    try {
      const raw = this.storage.getItem(STORAGE_KEY);
      if (!raw) {
        this.savedCurves = [];
        return;
      }
      const parsed = JSON.parse(raw);
      if (!Array.isArray(parsed)) {
        throw new Error('Library data is not an array.');
      }
      this.savedCurves = parsed.map(normalizeCurve).filter(Boolean);
    } catch {
      // Recover gracefully without throwing
      this.recoveredFromCorrupt = true;
      this.lastError = 'Recovered from unreadable local library data.';
      this.savedCurves = [];
      try {
        this.storage.setItem(STORAGE_KEY, '[]');
      } catch {
        // ignore write failure
      }
    }
  }

  save({ name, params, notes = '', sourceType = 'custom', fitR2 = null, clipFilename = null }) {
    const curve = normalizeCurve({
      id: makeID(),
      name,
      params,
      notes,
      createdAt: new Date().toISOString(),
      sourceType: sourceType === 'builtIn' ? 'custom' : sourceType,
      fitR2,
      clipFilename,
    });
    if (!curve) return null;
    this.savedCurves.unshift(curve);
    this._persist();
    return curve;
  }

  rename(id, name, notes = null) {
    const idx = this.savedCurves.findIndex((c) => c.id === id);
    if (idx < 0) return null;
    const trimmed = sanitizeText(name, 80);
    if (!trimmed) return null;
    this.savedCurves[idx] = {
      ...this.savedCurves[idx],
      name: trimmed,
      notes: notes !== null ? sanitizeText(notes, 240) : this.savedCurves[idx].notes,
    };
    this._persist();
    return this.savedCurves[idx];
  }

  duplicate(id) {
    const src =
      this.savedCurves.find((c) => c.id === id) ||
      MOTION_PRESETS.find((c) => c.id === id);
    if (!src) return null;
    const copy = normalizeCurve({
      ...src,
      id: makeID(),
      name: `${src.name} Copy`.slice(0, 80),
      sourceType: src.sourceType === 'builtIn' ? 'custom' : src.sourceType,
      createdAt: new Date().toISOString(),
    });
    this.savedCurves.unshift(copy);
    this._persist();
    return copy;
  }

  delete(id) {
    const idx = this.savedCurves.findIndex((c) => c.id === id);
    if (idx < 0) return null;
    const [removed] = this.savedCurves.splice(idx, 1);
    this._persist();
    return removed;
  }

  restore(curve) {
    const norm = normalizeCurve(curve);
    if (!norm) return null;
    if (this.savedCurves.some((c) => c.id === norm.id)) {
      norm.id = makeID();
    }
    this.savedCurves.unshift(norm);
    this._persist();
    return norm;
  }

  exportJSON() {
    return JSON.stringify(this.savedCurves, null, 2);
  }

  importJSON(jsonText) {
    const text = String(jsonText);
    if (text.length > MAX_IMPORT_BYTES) {
      throw new Error('JSON file exceeds 2 MB limit.');
    }
    const parsed = JSON.parse(text);
    if (!Array.isArray(parsed)) {
      throw new Error('Expected a JSON array of saved curves.');
    }
    if (parsed.length > MAX_IMPORT_COUNT) {
      throw new Error(`Import is limited to ${MAX_IMPORT_COUNT} curves at once.`);
    }
    let added = 0;
    const existingIds = new Set([...this.savedCurves.map((c) => c.id), ...PRESET_IDS]);
    for (const raw of parsed) {
      const curve = normalizeCurve(raw);
      if (!curve) continue;
      if (curve.sourceType === 'builtIn') {
        curve.sourceType = 'custom';
      }
      if (existingIds.has(curve.id)) {
        curve.id = makeID();
      }
      existingIds.add(curve.id);
      this.savedCurves.unshift(curve);
      added += 1;
    }
    this._persist();
    return added;
  }

  _persist() {
    if (!this.storage) return;
    try {
      this.storage.setItem(STORAGE_KEY, JSON.stringify(this.savedCurves));
      this.lastError = null;
    } catch {
      this.lastError = 'Local storage is full or unavailable.';
    }
  }
}

function getSafeLocalStorage() {
  try {
    if (typeof window !== 'undefined' && window.localStorage) {
      const testKey = '__vernier_test__';
      window.localStorage.setItem(testKey, '1');
      window.localStorage.removeItem(testKey);
      return window.localStorage;
    }
  } catch {
    return null;
  }
  return null;
}
