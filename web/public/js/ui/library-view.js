import { sampleCurve, recommendedHorizon } from '../core/solver.js';
import { createSparklineSVG } from './theme.js';

export class LibraryView {
  constructor(store, { onLoadA, onLoadB, onShare, onRename, onDuplicate, onDelete, onToast }) {
    this.store = store;
    this.onLoadA = onLoadA;
    this.onLoadB = onLoadB;
    this.onShare = onShare;
    this.onRename = onRename;
    this.onDuplicate = onDuplicate;
    this.onDelete = onDelete;
    this.onToast = onToast;

    this.filter = 'all';
    this.query = '';

    this.grid = document.getElementById('library-grid');
    this.emptyBox = document.getElementById('library-empty');
    this.emptyText = document.getElementById('library-empty-text');
    this.emptyBtn = document.getElementById('btn-library-empty-action');
    this.countSub = document.getElementById('library-count-sub');
    this.searchInput = document.getElementById('library-search');
    this.clearBtn = document.getElementById('btn-clear-search');
    this.importInput = document.getElementById('library-import-input');

    this._bindEvents();
  }

  _bindEvents() {
    document.querySelectorAll('[data-filter]').forEach((btn) => {
      btn.addEventListener('click', () => {
        this.filter = btn.dataset.filter;
        document.querySelectorAll('[data-filter]').forEach((b) => {
          const active = b.dataset.filter === this.filter;
          b.classList.toggle('active', active);
          b.setAttribute('aria-pressed', String(active));
        });
        this.render();
      });
    });

    this.searchInput.addEventListener('input', () => {
      this.query = this.searchInput.value;
      this.clearBtn.hidden = !this.query;
      this.render();
    });

    this.clearBtn.addEventListener('click', () => {
      this.query = '';
      this.searchInput.value = '';
      this.clearBtn.hidden = true;
      this.searchInput.focus();
      this.render();
    });

    this.emptyBtn.addEventListener('click', () => {
      this.query = '';
      this.searchInput.value = '';
      this.clearBtn.hidden = true;
      this.filter = 'all';
      document.querySelectorAll('[data-filter]').forEach((b) => {
        const active = b.dataset.filter === 'all';
        b.classList.toggle('active', active);
        b.setAttribute('aria-pressed', String(active));
      });
      this.render();
    });

    document.getElementById('btn-lib-export').addEventListener('click', () => {
      const json = this.store.exportJSON();
      const blob = new Blob([json], { type: 'application/json' });
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = 'vernier-curves.json';
      document.body.appendChild(a);
      a.click();
      a.remove();
      URL.revokeObjectURL(url);
      this.onToast?.(`Exported ${this.store.savedCurves.length} saved curves`);
    });

    document.getElementById('btn-lib-import').addEventListener('click', () => {
      this.importInput.click();
    });

    this.importInput.addEventListener('change', async () => {
      const file = this.importInput.files?.[0];
      if (!file) return;
      try {
        const text = await file.text();
        const added = this.store.importJSON(text);
        this.render();
        this.onToast?.(`Imported ${added} curve${added === 1 ? '' : 's'}`);
      } catch (err) {
        this.onToast?.(`Import failed: ${err.message}`);
      } finally {
        this.importInput.value = '';
      }
    });
  }

  render() {
    const builtIns = this.store.builtInPresets.length;
    const saved = this.store.savedCurves.length;
    this.countSub.textContent = `${builtIns} built-in presets · ${saved} saved locally in your browser.`;

    const q = this.query.trim().toLowerCase();
    const list = this.store.allCurves.filter((c) => {
      if (this.filter !== 'all' && c.sourceType !== this.filter) return false;
      if (!q) return true;
      return (
        c.name.toLowerCase().includes(q) ||
        (c.notes || '').toLowerCase().includes(q)
      );
    });

    if (list.length === 0) {
      this.grid.replaceChildren();
      this.emptyBox.hidden = false;
      if (q) {
        this.emptyText.textContent = `No curves matching “${this.query.trim()}”.`;
        this.emptyBtn.textContent = 'Clear search';
      } else if (this.filter === 'custom') {
        this.emptyText.textContent = 'No saved curves yet. Tune a spring on the Bench and click Save.';
        this.emptyBtn.textContent = 'Show all curves';
      } else if (this.filter === 'extractedVideo') {
        this.emptyText.textContent = 'No extracted video curves yet. Open Reverse to analyze a recording.';
        this.emptyBtn.textContent = 'Show all curves';
      } else {
        this.emptyText.textContent = 'No curves found.';
        this.emptyBtn.textContent = 'Show all curves';
      }
      return;
    }

    this.emptyBox.hidden = true;
    const frag = document.createDocumentFragment();

    for (const curve of list) {
      const card = document.createElement('article');
      card.className = 'lib-card';

      const top = document.createElement('div');
      top.className = 'lib-card-top';

      const info = document.createElement('div');
      const title = document.createElement('h3');
      title.className = 'lib-card-title';
      title.textContent = curve.name;
      const meta = document.createElement('div');
      meta.className = 'lib-card-meta';
      const bncSign = curve.params.bounce >= 0 ? '+' : '';
      meta.textContent = `${curve.params.duration.toFixed(2)}s · ${bncSign}${curve.params.bounce.toFixed(2)} · m ${curve.params.mass.toFixed(1)}`;
      info.append(title, meta);

      const badge = document.createElement('span');
      badge.className = 'lib-badge';
      badge.textContent =
        curve.sourceType === 'builtIn'
          ? 'Preset'
          : curve.sourceType === 'extractedVideo'
            ? curve.fitR2 !== null && Number.isFinite(curve.fitR2)
              ? `Video R² ${curve.fitR2.toFixed(3)}`
              : 'Video'
            : 'Saved';

      const sparkHorizon = recommendedHorizon(curve.params);
      const pts = sampleCurve(curve.params, { horizon: sparkHorizon, steps: 24 }).map((s, i) => ({
        u: i / 24,
        y: s.position,
      }));
      const spark = createSparklineSVG(pts, 'var(--text)');

      const rightWrap = document.createElement('div');
      rightWrap.style.display = 'flex';
      rightWrap.style.flexDirection = 'column';
      rightWrap.style.alignItems = 'flex-end';
      rightWrap.style.gap = '6px';
      rightWrap.append(badge, spark);

      top.append(info, rightWrap);

      const notes = document.createElement('p');
      notes.className = 'lib-card-notes';
      notes.textContent = curve.notes || '';

      const actions = document.createElement('div');
      actions.className = 'lib-card-actions';

      const btnA = makeBtn('Load A', 'text-btn accent-link', () => this.onLoadA(curve));
      const btnB = makeBtn('vs B', 'text-btn', () => this.onLoadB(curve));
      const btnShare = makeBtn('Share', 'text-btn', () => this.onShare(curve));
      const btnDup = makeBtn('Dup', 'text-btn', () => this.onDuplicate(curve));
      btnB.title = 'Compare as Ghost B';
      btnB.setAttribute('aria-label', 'Compare as Ghost B');
      btnDup.title = 'Duplicate curve';
      btnDup.setAttribute('aria-label', 'Duplicate curve');
      actions.append(btnA, btnB, btnShare, btnDup);

      if (curve.sourceType !== 'builtIn') {
        const btnRen = makeBtn('Rename', 'text-btn', () => this.onRename(curve));
        const btnDel = makeBtn('Delete', 'text-btn danger-btn', () => this.onDelete(curve));
        actions.append(btnRen, btnDel);
      }

      card.append(top, notes, actions);
      frag.appendChild(card);
    }

    this.grid.replaceChildren(frag);
  }
}

function makeBtn(label, className, onClick) {
  const b = document.createElement('button');
  b.type = 'button';
  b.className = className;
  b.textContent = label;
  b.addEventListener('click', onClick);
  return b;
}
