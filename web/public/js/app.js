import {
  DEFAULT_SPRING_A,
  DEFAULT_SPRING_B,
  clampParams,
  derivePhysical,
  fromPhysical,
} from './core/spring.js';
import { analyzeSpring, sampleCurve, recommendedHorizon } from './core/solver.js';
import { SpringSimulation } from './core/simulation.js';
import { MOTION_PRESETS } from './core/presets.js';
import { exportCode, EXPORT_FORMATS } from './core/exporter.js';
import { renderHighlightedCode } from './core/highlighter.js';
import { VernierAudioEngine } from './core/audio.js';
import { LibraryStore } from './core/library.js';
import { encodeCurveToQuery, decodeCurveFromQuery, VALID_IDIOMS } from './core/url-state.js';
import { createSparklineSVG } from './ui/theme.js';
import { TrackView } from './ui/track.js';
import { UIStageView } from './ui/ui-stage.js';
import { ScopesView } from './ui/scopes.js';
import { ReverseEngineerView } from './ui/reverse-view.js';
import { LibraryView } from './ui/library-view.js';

function inferIdiomFromName(name) {
  const s = String(name || '').toLowerCase();
  if (s.includes('sheet')) return 'sheet';
  if (s.includes('island')) return 'island';
  if (s.includes('drawer')) return 'drawer';
  if (s.includes('switch') || s.includes('toggle')) return 'switch';
  if (s.includes('popover') || s.includes('tooltip')) return 'popover';
  if (s.includes('pill') || s.includes('segment')) return 'pill';
  return null;
}

const SPEEDS = [1.0, 0.25, 0.1];
const MAX_UNDO = 60;

class VernierApp {
  constructor() {
    this.mode = 'bench';
    this.paramMode = 'perceptual';
    this.idiom = 'card';
    this.exportFormat = 'swiftUI';
    this.compareEnabled = true;
    this.speedIndex = 0;

    this.activeName = 'Detent Snap';
    this.activePresetId = MOTION_PRESETS[0].id;
    this.compareName = 'Apple Smooth';
    this.comparePresetId = MOTION_PRESETS[1].id;

    this.undoStack = [];
    this.redoStack = [];
    this.lastUndoSnapshot = null;
    this.toastTimer = null;
    this.toastUndoFn = null;
    this.toastHovered = false;
    this.toastTimeoutMs = 2400;
    this.renameTargetId = null;

    this.rafId = null;
    this.lastFrameTime = 0;

    this.reduceMotionMQ = window.matchMedia('(prefers-reduced-motion: reduce)');
    this.narrowSidebarMQ = window.matchMedia('(max-width: 1120px)');
    this.audio = new VernierAudioEngine();
    this.audio.setReduceMotion(this.reduceMotionMQ.matches);

    this.store = new LibraryStore();

    this.simulation = new SpringSimulation({
      paramsA: DEFAULT_SPRING_A,
      paramsB: DEFAULT_SPRING_B,
      reduceMotion: this.reduceMotionMQ.matches,
      onCrossing: ({ stiffness, velocity, target }) => {
        this.audio.playTick({ stiffness, velocity, accent: target > 0.5 });
      },
      onSettle: () => {
        this.audio.playSettle();
        this._syncLiveStatus();
      },
    });

    this._hydrateFromURL();
    this._setupViews();
    this._setupDialogs();
    this._setupThemeToggle();
    this._setupKeyboard();
    this._setupResize();

    this._syncSidebarExpandedAria();
    this.renderPresets();
    this.syncControlsFromParams();
    this.renderAll();

    if (!this.reduceMotionMQ.matches) {
      this.simulation.fireFromOrigin(1.0);
      this._ensureLoop();
    } else {
      this.simulation.scrubTo(this.simulation.horizon);
      this.renderCanvases();
    }

    if (this.store.recoveredFromCorrupt && this.store.lastError) {
      this.showToast(this.store.lastError);
    }
  }

  _hydrateFromURL() {
    const decoded = decodeCurveFromQuery(window.location.search);
    if (!decoded) return;
    if (decoded.params) {
      this.simulation.setParamsA(decoded.params);
      this.activePresetId = null;
      this.activeName = decoded.name || 'Shared Curve';
    } else if (decoded.name) {
      this.activeName = decoded.name;
    }
    if (decoded.idiom) this.idiom = decoded.idiom;
    if (decoded.abEnabled !== null) this.compareEnabled = decoded.abEnabled;
  }

  _setupViews() {
    this.workspaceGrid = document.getElementById('workspace-grid');
    this.toastBar = document.getElementById('toast-bar');
    this.toastMessage = document.getElementById('toast-message');
    this.toastUndoBtn = document.getElementById('toast-undo');

    // Pause toast auto-dismiss while hovering or focusing inside the toast (WCAG 2.2.1 / UX)
    this.toastBar.addEventListener('pointerenter', () => {
      this.toastHovered = true;
      clearTimeout(this.toastTimer);
    });
    this.toastBar.addEventListener('pointerleave', () => {
      this.toastHovered = false;
      if (!this.toastBar.hidden) {
        this._scheduleToastDismiss(this.toastUndoFn ? 3500 : 1800);
      }
    });
    this.toastBar.addEventListener('focusin', () => {
      this.toastHovered = true;
      clearTimeout(this.toastTimer);
    });
    this.toastBar.addEventListener('focusout', () => {
      this.toastHovered = false;
      if (!this.toastBar.hidden) {
        this._scheduleToastDismiss(this.toastUndoFn ? 3500 : 1800);
      }
    });

    this.toastUndoBtn.addEventListener('click', () => {
      if (this.toastUndoFn) {
        const fn = this.toastUndoFn;
        this.toastUndoFn = null;
        fn();
        this._hideToast();
      }
    });

    const stageCallbacks = {
      onTrigger: () => this.fireToggle(),
      onDragStart: (x) => {
        this.audio.unlock();
        this.simulation.beginDrag(x);
        this._syncLiveStatus();
        this.renderCanvases();
      },
      onDragMove: (x, dt) => {
        this.simulation.updateDrag(x, dt);
        this.renderCanvases();
      },
      onDragEnd: (x) => {
        this.simulation.endDragFling(x);
        this._ensureLoop();
        this._syncLiveStatus();
      },
    };

    this.uiStageEl = document.getElementById('ui-stage');
    this.trackWrapEl = document.getElementById('track-canvas-wrap');
    this.uiStageView = new UIStageView(this.uiStageEl, stageCallbacks);
    this.trackView = new TrackView(document.getElementById('track-canvas'), stageCallbacks);

    this.scopesView = new ScopesView(
      document.getElementById('displacement-canvas'),
      document.getElementById('phase-canvas'),
      {
        onScrub: (t) => {
          this.simulation.scrubTo(t);
          this._stopLoop();
          this._syncLiveStatus();
          this.renderCanvases();
        },
      }
    );

    this.reverseView = new ReverseEngineerView({
      onLoadA: (result) => {
        this._pushUndo();
        this.simulation.setParamsA(result.fittedParams);
        this.activeName = result.clipName;
        this.activePresetId = null;
        const inferred = inferIdiomFromName(result.clipName);
        if (inferred) this.idiom = inferred;
        this.switchMode('bench');
        this.syncControlsFromParams();
        this.renderPresets();
        this.renderReadoutsAndCode();
        this.fireFromOrigin();
        this.showToast(`Loaded “${result.clipName}” into Bench A`);
      },
      onLoadB: (result) => {
        this.simulation.setParamsB(result.fittedParams);
        this.compareName = result.clipName;
        this.comparePresetId = null;
        this.compareEnabled = true;
        this.switchMode('bench');
        this.syncControlsFromParams();
        this.renderPresets();
        this.renderReadoutsAndCode();
        this.fireFromOrigin();
        this.showToast(`Comparing against “${result.clipName}”`);
      },
      onSave: (result) => {
        const saved = this.store.save({
          name: result.clipName,
          params: result.fittedParams,
          notes: `Extracted from ${result.axisUsed} (${Math.round(result.fps)} fps)`,
          sourceType: 'extractedVideo',
          fitR2: result.r2,
          clipFilename: result.clipName,
        });
        if (saved) {
          this.libraryView.render();
          if (this.store.lastError) {
            this.showToast(this.store.lastError);
          } else {
            this.showToast(`Saved “${saved.name}” to Library`);
          }
        }
      },
      onCopy: (code, msg) => this.copyText(code, msg),
      onToast: (msg) => this.showToast(msg),
    });

    this.libraryView = new LibraryView(this.store, {
      onLoadA: (curve) => {
        this._pushUndo();
        this.simulation.setParamsA(curve.params);
        this.activeName = curve.name;
        this.activePresetId = curve.id;
        this.switchMode('bench');
        this.syncControlsFromParams();
        this.renderPresets();
        this.renderReadoutsAndCode();
        this.fireFromOrigin();
        this.showToast(`Loaded “${curve.name}”`);
      },
      onLoadB: (curve) => {
        this.simulation.setParamsB(curve.params);
        this.compareName = curve.name;
        this.comparePresetId = curve.id;
        this.compareEnabled = true;
        this.switchMode('bench');
        this.syncControlsFromParams();
        this.renderPresets();
        this.renderReadoutsAndCode();
        this.fireFromOrigin();
        this.showToast(`Comparing vs “${curve.name}”`);
      },
      onShare: (curve) => this.copyShareURL(curve.params, curve.name),
      onRename: (curve) => this._openRenameDialog(curve),
      onDuplicate: (curve) => {
        const copy = this.store.duplicate(curve.id);
        if (copy) {
          this.libraryView.render();
          this.showToast(this.store.lastError || `Duplicated as “${copy.name}”`);
        }
      },
      onDelete: (curve) => {
        const removed = this.store.delete(curve.id);
        if (removed) {
          this.libraryView.render();
          this.showToast(`Deleted “${removed.name}”`, {
            undo: () => {
              this.store.restore(removed);
              this.libraryView.render();
              this.showToast(`Restored “${removed.name}”`);
            },
          });
        }
      },
      onToast: (msg) => this.showToast(msg),
    });

    // Mode tabs with roving keyboard support (stopPropagation prevents bubbling into Bench frame stepping!)
    const modeTabs = Array.from(document.querySelectorAll('[data-mode]'));
    modeTabs.forEach((tab, idx) => {
      tab.addEventListener('click', () => this.switchMode(tab.dataset.mode));
      tab.addEventListener('keydown', (e) => {
        if (e.key === 'ArrowRight' || e.key === 'ArrowLeft') {
          e.preventDefault();
          e.stopPropagation();
          const dir = e.key === 'ArrowRight' ? 1 : -1;
          const next = modeTabs[(idx + dir + modeTabs.length) % modeTabs.length];
          next.focus();
          this.switchMode(next.dataset.mode);
        }
      });
    });

    // Export format tabs with roving keyboard support
    const expTabs = Array.from(document.querySelectorAll('[data-format]'));
    expTabs.forEach((tab, idx) => {
      tab.addEventListener('click', () => this.setExportFormat(tab.dataset.format));
      tab.addEventListener('keydown', (e) => {
        if (e.key === 'ArrowRight' || e.key === 'ArrowLeft') {
          e.preventDefault();
          e.stopPropagation();
          const dir = e.key === 'ArrowRight' ? 1 : -1;
          const next = expTabs[(idx + dir + expTabs.length) % expTabs.length];
          next.focus();
          this.setExportFormat(next.dataset.format);
        }
      });
    });

    // Topbar & Bench controls
    document.getElementById('btn-toggle-sidebar').addEventListener('click', () => this.toggleSidebar());
    document.getElementById('btn-toggle-inspector').addEventListener('click', () => this.toggleInspector());
    document.getElementById('btn-toggle-ab').addEventListener('click', () => this.toggleCompare());
    document.getElementById('btn-toggle-audio').addEventListener('click', () => this.toggleAudio());
    document.getElementById('btn-speed').addEventListener('click', () => this.cycleSpeed());
    document.getElementById('btn-share').addEventListener('click', () => {
      this.copyShareURL(this.simulation.paramsA, this.activeName);
    });
    document.getElementById('btn-copy-primary').addEventListener('click', () => this.copyActiveCode());
    document.getElementById('btn-copy-code').addEventListener('click', () => this.copyActiveCode());
    document.getElementById('btn-trigger').addEventListener('click', () => this.fireToggle());
    document.getElementById('btn-sidebar-drop').addEventListener('click', () => this.switchMode('reverse'));
    document.getElementById('btn-reset').addEventListener('click', () => this.resetParameters());
    document.getElementById('btn-save-curve').addEventListener('click', () => this._openSaveDialog());

    const sideDrop = document.getElementById('btn-sidebar-drop');
    sideDrop.addEventListener('dragover', (e) => e.preventDefault());
    sideDrop.addEventListener('drop', (e) => {
      e.preventDefault();
      const file = e.dataTransfer?.files?.[0];
      if (file) {
        this.switchMode('reverse');
        this.reverseView.analyzeFile(file);
      }
    });

    document.getElementById('btn-param-perceptual').addEventListener('click', () => this.setParamMode('perceptual'));
    document.getElementById('btn-param-physical').addEventListener('click', () => this.setParamMode('physical'));

    document.querySelectorAll('[data-idiom]').forEach((btn) => {
      btn.addEventListener('click', () => this.setIdiom(btn.dataset.idiom));
    });

    // Perceptual sliders
    this._bindSlider('slider-duration', () => {
      this._applyParamsA({ ...this.simulation.paramsA, duration: Number(this._val('slider-duration')) });
    });
    this._bindSlider('slider-bounce', () => {
      this._applyParamsA({ ...this.simulation.paramsA, bounce: Number(this._val('slider-bounce')) });
    });
    this._bindSlider('slider-velocity', () => {
      this._applyParamsA({ ...this.simulation.paramsA, initialVelocity: Number(this._val('slider-velocity')) });
    });
    this._bindSlider('slider-mass', () => {
      this._applyParamsA({ ...this.simulation.paramsA, mass: Number(this._val('slider-mass')) });
    });

    // Physical sliders derive unmodified fields from true model state (never DOM-clamped neighbor sliders!)
    this._bindSlider('slider-stiffness', () => {
      const cur = derivePhysical(this.simulation.paramsA);
      const next = fromPhysical({
        mass: cur.mass,
        stiffness: Number(this._val('slider-stiffness')),
        damping: cur.damping,
        initialVelocity: cur.initialVelocity,
      });
      this._applyParamsA(next);
    });
    this._bindSlider('slider-damping', () => {
      const cur = derivePhysical(this.simulation.paramsA);
      const next = fromPhysical({
        mass: cur.mass,
        stiffness: cur.stiffness,
        damping: Number(this._val('slider-damping')),
        initialVelocity: cur.initialVelocity,
      });
      this._applyParamsA(next);
    });
    this._bindSlider('slider-phys-mass', () => {
      const cur = derivePhysical(this.simulation.paramsA);
      const next = fromPhysical({
        mass: Number(this._val('slider-phys-mass')),
        stiffness: cur.stiffness,
        damping: cur.damping,
        initialVelocity: cur.initialVelocity,
      });
      this._applyParamsA(next);
    });
    this._bindSlider('slider-phys-velocity', () => {
      this._applyParamsA({ ...this.simulation.paramsA, initialVelocity: Number(this._val('slider-phys-velocity')) });
    });
  }

  _bindSlider(id, onInput) {
    const el = document.getElementById(id);
    const captureUndo = () => {
      if (!this.lastUndoSnapshot) {
        this.lastUndoSnapshot = {
          params: { ...this.simulation.paramsA },
          name: this.activeName,
          presetId: this.activePresetId,
          idiom: this.idiom,
        };
      }
    };
    const rangeKeys = new Set([
      'ArrowLeft', 'ArrowRight', 'ArrowUp', 'ArrowDown', 'Home', 'End', 'PageUp', 'PageDown',
    ]);
    el.addEventListener('pointerdown', captureUndo);
    el.addEventListener('keydown', (e) => {
      if (rangeKeys.has(e.key)) captureUndo();
    });
    el.addEventListener('input', () => {
      captureUndo();
      this.activePresetId = null;
      onInput();
    });
    el.addEventListener('change', () => {
      if (this.lastUndoSnapshot) {
        this._pushUndoSnapshot(this.lastUndoSnapshot);
        this.lastUndoSnapshot = null;
      }
      this.renderPresets();
      this.fireFromOrigin();
    });
    el.addEventListener('blur', () => {
      this.lastUndoSnapshot = null;
    });
  }

  _val(id) {
    return document.getElementById(id).value;
  }

  _applyParamsA(nextParams) {
    this.simulation.setParamsA(clampParams(nextParams));
    this.syncControlsFromParams();
    this.renderReadoutsAndCode();
    this.renderCanvases();
  }

  _setupDialogs() {
    if (!('closedBy' in HTMLDialogElement.prototype)) {
      const outside = (e, dialog) => {
        const r = dialog.getBoundingClientRect();
        return e.clientX < r.left || e.clientX > r.right || e.clientY < r.top || e.clientY > r.bottom;
      };
      for (const dialog of document.querySelectorAll('dialog[closedby="any"]')) {
        let pressedOutside = false;
        dialog.addEventListener('pointerdown', (e) => {
          pressedOutside = outside(e, dialog);
        });
        dialog.addEventListener('pointerup', (e) => {
          const wasOutside = pressedOutside;
          pressedOutside = false;
          if (wasOutside && outside(e, dialog)) dialog.close();
        });
      }
    }

    if (!('commandForElement' in HTMLButtonElement.prototype)) {
      document.querySelectorAll('[command="show-modal"]').forEach((btn) => {
        btn.addEventListener('click', () => {
          const id = btn.getAttribute('commandfor');
          const dlg = id ? document.getElementById(id) : null;
          if (dlg && typeof dlg.showModal === 'function' && !dlg.open) {
            dlg.showModal();
          }
        });
      });
    }

    document.querySelectorAll('dialog').forEach((dlg) => {
      dlg.addEventListener('close', () => {
        dlg.returnValue = '';
      });
    });

    document.querySelectorAll('[data-close-dialog]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const dlg = document.getElementById(btn.dataset.closeDialog);
        if (dlg) dlg.close();
      });
    });

    document.getElementById('btn-shortcuts').addEventListener('click', () => {
      document.getElementById('dialog-shortcuts').showModal();
    });

    document.getElementById('form-save-curve').addEventListener('submit', (e) => {
      e.preventDefault();
      const nameInput = document.getElementById('save-curve-name');
      const notesInput = document.getElementById('save-curve-notes');
      const name = nameInput.value.trim();
      if (!name) return;
      const saved = this.store.save({
        name,
        params: this.simulation.paramsA,
        notes: notesInput.value.trim(),
        sourceType: 'custom',
      });
      if (saved) {
        this.activeName = saved.name;
        this.activePresetId = saved.id;
        this.renderPresets();
        this.renderReadoutsAndCode();
        this.libraryView.render();
        this.showToast(this.store.lastError || `Saved “${saved.name}” to Library`);
      }
      document.getElementById('dialog-save').close();
    });

    document.getElementById('form-rename-curve').addEventListener('submit', (e) => {
      e.preventDefault();
      const name = document.getElementById('rename-curve-name').value.trim();
      const notes = document.getElementById('rename-curve-notes').value.trim();
      if (!name || !this.renameTargetId) return;
      const updated = this.store.rename(this.renameTargetId, name, notes);
      if (updated) {
        if (this.activePresetId === updated.id) {
          this.activeName = updated.name;
          this.renderReadoutsAndCode();
        }
        this.libraryView.render();
        this.showToast(this.store.lastError || `Renamed to “${updated.name}”`);
      }
      document.getElementById('dialog-rename').close();
    });
  }

  _openSaveDialog() {
    const nameInput = document.getElementById('save-curve-name');
    const notesInput = document.getElementById('save-curve-notes');
    nameInput.value = this.activePresetId ? `${this.activeName} Custom` : this.activeName;
    notesInput.value = '';
    document.getElementById('dialog-save').showModal();
    nameInput.select();
  }

  _openRenameDialog(curve) {
    this.renameTargetId = curve.id;
    document.getElementById('rename-curve-name').value = curve.name;
    document.getElementById('rename-curve-notes').value = curve.notes || '';
    document.getElementById('dialog-rename').showModal();
  }

  _setupThemeToggle() {
    const meta = document.querySelector('meta[name="color-scheme"]');
    const osDarkMQ = window.matchMedia('(prefers-color-scheme: dark)');

    const getStored = () => {
      try {
        const v = localStorage.getItem('vernier.color-scheme');
        return v === 'light' || v === 'dark' ? v : null;
      } catch {
        return null;
      }
    };

    const getEffective = () => {
      const stored = getStored();
      if (stored) return stored;
      return osDarkMQ.matches ? 'dark' : 'light';
    };

    document.getElementById('btn-theme').addEventListener('click', () => {
      const current = getEffective();
      const target = current === 'dark' ? 'light' : 'dark';
      const osScheme = osDarkMQ.matches ? 'dark' : 'light';
      try {
        if (target === osScheme) {
          localStorage.removeItem('vernier.color-scheme');
          meta.content = 'light dark';
        } else {
          localStorage.setItem('vernier.color-scheme', target);
          meta.content = target;
        }
      } catch {
        meta.content = target;
      }
      this.renderCanvases();
      this.reverseView.refreshTheme();
    });

    window.addEventListener('storage', (e) => {
      if (e.key === 'vernier.color-scheme') {
        meta.content = e.newValue === 'light' || e.newValue === 'dark' ? e.newValue : 'light dark';
        this.renderCanvases();
        this.reverseView.refreshTheme();
      }
    });

    osDarkMQ.addEventListener('change', () => {
      this.renderCanvases();
      this.reverseView.refreshTheme();
    });

    this.reduceMotionMQ.addEventListener('change', () => {
      const reduced = this.reduceMotionMQ.matches;
      this.simulation.setReduceMotion(reduced);
      this.audio.setReduceMotion(reduced);
      this._syncLiveStatus();
      this.renderCanvases();
    });
  }

  _setupKeyboard() {
    document.addEventListener('keydown', (e) => {
      if (document.querySelector('dialog[open]')) return;
      const target = e.target;
      const inEditable =
        target instanceof HTMLInputElement ||
        target instanceof HTMLTextAreaElement ||
        target instanceof HTMLSelectElement ||
        target?.isContentEditable;

      const cmd = e.metaKey || e.ctrlKey;
      const key = e.key.toLowerCase();
      const code = e.code;

      // Check Ctrl+Cmd+S BEFORE bare Cmd+S so sidebar toggle is reachable!
      if (e.ctrlKey && e.metaKey && (key === 's' || code === 'KeyS')) {
        e.preventDefault();
        this.toggleSidebar();
        return;
      }
      if (e.altKey && cmd && (code === 'KeyI' || key === 'i')) {
        e.preventDefault();
        this.toggleInspector();
        return;
      }
      if (e.altKey && cmd && (code === 'KeyR' || key === 'r')) {
        e.preventDefault();
        this.resetParameters();
        return;
      }
      if (cmd && key === '1') {
        e.preventDefault();
        this.switchMode('bench');
        return;
      }
      if (cmd && key === '2') {
        e.preventDefault();
        this.switchMode('reverse');
        return;
      }
      if (cmd && key === '3') {
        e.preventDefault();
        this.switchMode('library');
        return;
      }
      if (cmd && e.shiftKey && key === 'c' && !inEditable) {
        e.preventDefault();
        this.copyActiveCode();
        return;
      }
      if (cmd && key === 'e') {
        e.preventDefault();
        this.cycleExportFormat();
        return;
      }
      if (cmd && key === 's' && !e.altKey) {
        e.preventDefault();
        this._openSaveDialog();
        return;
      }
      if (cmd && key === 'z' && !inEditable) {
        e.preventDefault();
        if (e.shiftKey) this.redo();
        else this.undo();
        return;
      }

      if (inEditable || cmd || e.altKey) return;

      if (e.key === '?') {
        e.preventDefault();
        document.getElementById('dialog-shortcuts').showModal();
        return;
      }

      if (this.mode !== 'bench') return;

      if (e.key === ' ') {
        if (target instanceof HTMLButtonElement) return;
        e.preventDefault();
        this.fireToggle();
      } else if (e.key === 'ArrowRight') {
        e.preventDefault();
        this.simulation.stepFrames(e.shiftKey ? 10 : 1);
        this._stopLoop();
        this._syncLiveStatus();
        this.renderCanvases();
      } else if (e.key === 'ArrowLeft') {
        e.preventDefault();
        this.simulation.stepFrames(e.shiftKey ? -10 : -1);
        this._stopLoop();
        this._syncLiveStatus();
        this.renderCanvases();
      } else if (key === 'b') {
        this.toggleCompare();
      } else if (key === 'm') {
        this.toggleAudio();
      } else if (key === 's') {
        this.cycleSpeed();
      } else if (key === 'i') {
        this.cycleIdiom();
      }
    });
  }

  _setupResize() {
    const ro = new ResizeObserver(() => {
      if (this.mode === 'bench') this.renderCanvases();
      else if (this.mode === 'reverse') this.reverseView.refreshTheme();
    });
    ro.observe(document.getElementById('main-content'));
    window.addEventListener('resize', () => {
      this._syncSidebarExpandedAria();
      if (this.mode === 'bench') this.renderCanvases();
      else if (this.mode === 'reverse') this.reverseView.refreshTheme();
    });
    this.narrowSidebarMQ.addEventListener('change', () => this._syncSidebarExpandedAria());
  }

  _syncSidebarExpandedAria() {
    const btn = document.getElementById('btn-toggle-sidebar');
    if (this.narrowSidebarMQ.matches) {
      btn.setAttribute('aria-expanded', String(this.workspaceGrid.classList.contains('mobile-sidebar-open')));
    } else {
      btn.setAttribute('aria-expanded', String(!this.workspaceGrid.classList.contains('sidebar-collapsed')));
    }
  }

  switchMode(mode) {
    this.mode = mode;
    document.querySelectorAll('[data-mode]').forEach((tab) => {
      const active = tab.dataset.mode === mode;
      tab.setAttribute('aria-selected', String(active));
      tab.setAttribute('tabindex', active ? '0' : '-1');
    });

    document.getElementById('panel-bench').hidden = mode !== 'bench';
    document.getElementById('panel-reverse').hidden = mode !== 'reverse';
    document.getElementById('panel-library').hidden = mode !== 'library';

    const isBench = mode === 'bench';
    this.workspaceGrid.classList.toggle('non-bench', !isBench);
    document.getElementById('btn-toggle-sidebar').hidden = !isBench;
    document.getElementById('btn-toggle-inspector').hidden = !isBench;

    const titleMap = {
      bench: 'Vernier — Spring Physics & Motion Instrument',
      reverse: 'Reverse-Engineer — Vernier',
      library: 'Library — Vernier',
    };
    document.title = titleMap[mode] || titleMap.bench;

    if (mode === 'bench') {
      requestAnimationFrame(() => this.renderCanvases());
    } else if (mode === 'reverse') {
      this._stopLoop();
      this.simulation.pause();
      this._syncLiveStatus();
      requestAnimationFrame(() => this.reverseView.refreshTheme());
    } else if (mode === 'library') {
      this._stopLoop();
      this.simulation.pause();
      this._syncLiveStatus();
      this.libraryView.render();
    }
  }

  toggleSidebar() {
    if (this.narrowSidebarMQ.matches) {
      this.workspaceGrid.classList.toggle('mobile-sidebar-open');
    } else {
      this.workspaceGrid.classList.toggle('sidebar-collapsed');
    }
    this._syncSidebarExpandedAria();
    requestAnimationFrame(() => this.renderCanvases());
  }

  toggleInspector() {
    const collapsed = this.workspaceGrid.classList.toggle('inspector-collapsed');
    document.getElementById('btn-toggle-inspector').setAttribute('aria-expanded', String(!collapsed));
    requestAnimationFrame(() => this.renderCanvases());
  }

  toggleCompare() {
    this.compareEnabled = !this.compareEnabled;
    document.getElementById('btn-toggle-ab').setAttribute('aria-pressed', String(this.compareEnabled));
    document.getElementById('compare-subtitle').hidden = !this.compareEnabled;
    this.renderPresets();
    this.renderCanvases();
  }

  toggleAudio() {
    const next = !this.audio.isEnabled;
    this.audio.setEnabled(next);
    document.getElementById('btn-toggle-audio').setAttribute('aria-pressed', String(next));
    if (next) {
      this.audio.playTick({ stiffness: 280, velocity: 3, accent: true });
      this.showToast('Audio clicks enabled');
    } else {
      this.showToast('Audio clicks muted');
    }
  }

  cycleSpeed() {
    this.speedIndex = (this.speedIndex + 1) % SPEEDS.length;
    const spd = SPEEDS[this.speedIndex];
    this.simulation.playbackSpeed = spd;
    document.getElementById('speed-label').textContent = `${spd}×`;
    this.showToast(`Playback speed ${spd}×`);
  }

  setParamMode(mode) {
    this.paramMode = mode;
    const isPercep = mode === 'perceptual';
    document.getElementById('sliders-perceptual').hidden = !isPercep;
    document.getElementById('sliders-physical').hidden = isPercep;

    const btnP = document.getElementById('btn-param-perceptual');
    const btnK = document.getElementById('btn-param-physical');
    btnP.classList.toggle('active', isPercep);
    btnP.setAttribute('aria-pressed', String(isPercep));
    btnK.classList.toggle('active', !isPercep);
    btnK.setAttribute('aria-pressed', String(!isPercep));
    this.syncControlsFromParams();
  }

  setIdiom(idiom) {
    if (!VALID_IDIOMS.includes(idiom)) return;
    this.idiom = idiom;
    document.querySelectorAll('[data-idiom]').forEach((btn) => {
      const active = btn.dataset.idiom === idiom;
      btn.classList.toggle('active', active);
      btn.setAttribute('aria-pressed', String(active));
    });
    this.renderReadoutsAndCode();
    this.renderCanvases();
  }

  cycleIdiom() {
    const idx = VALID_IDIOMS.indexOf(this.idiom);
    this.setIdiom(VALID_IDIOMS[(idx + 1) % VALID_IDIOMS.length]);
  }

  setExportFormat(fmt) {
    this.exportFormat = fmt;
    document.querySelectorAll('[data-format]').forEach((tab) => {
      const active = tab.dataset.format === fmt;
      tab.classList.toggle('active', active);
      tab.setAttribute('aria-selected', String(active));
      tab.setAttribute('tabindex', active ? '0' : '-1');
    });
    const codePanel = document.getElementById('export-code-panel');
    if (codePanel) codePanel.setAttribute('aria-labelledby', `exp-tab-${fmt}`);
    const labelObj = EXPORT_FORMATS.find((f) => f.id === fmt);
    document.getElementById('copy-primary-label').textContent = `Copy ${labelObj?.label || 'Code'}`;
    this.renderReadoutsAndCode();
  }

  cycleExportFormat() {
    const idx = EXPORT_FORMATS.findIndex((f) => f.id === this.exportFormat);
    const next = EXPORT_FORMATS[(idx + 1) % EXPORT_FORMATS.length];
    this.setExportFormat(next.id);
    this.showToast(`Export format: ${next.label}`);
  }

  fireToggle() {
    this.audio.unlock();
    this.simulation.fireToggle();
    this._ensureLoop();
    this._syncLiveStatus();
    this.renderCanvases();
  }

  fireFromOrigin() {
    this.audio.unlock();
    this.simulation.fireFromOrigin(1.0);
    this._ensureLoop();
    this._syncLiveStatus();
    this.renderCanvases();
  }

  resetParameters() {
    this._pushUndo();
    this.simulation.setParamsA(DEFAULT_SPRING_A);
    this.activeName = MOTION_PRESETS[0].name;
    this.activePresetId = MOTION_PRESETS[0].id;
    this.syncControlsFromParams();
    this.renderPresets();
    this.renderReadoutsAndCode();
    this.fireFromOrigin();
    this.showToast('Reset to Detent Snap');
  }

  _pushUndo() {
    this._pushUndoSnapshot({
      params: { ...this.simulation.paramsA },
      name: this.activeName,
      presetId: this.activePresetId,
      idiom: this.idiom,
    });
  }

  _pushUndoSnapshot(snap) {
    this.undoStack.push(snap);
    if (this.undoStack.length > MAX_UNDO) this.undoStack.shift();
    this.redoStack = [];
  }

  undo() {
    if (this.undoStack.length === 0) return;
    this.redoStack.push({
      params: { ...this.simulation.paramsA },
      name: this.activeName,
      presetId: this.activePresetId,
      idiom: this.idiom,
    });
    const prev = this.undoStack.pop();
    this.simulation.setParamsA(prev.params);
    this.activeName = prev.name;
    this.activePresetId = prev.presetId;
    if (prev.idiom && VALID_IDIOMS.includes(prev.idiom)) this.idiom = prev.idiom;
    this.syncControlsFromParams();
    this.renderAll();
    this.showToast('Undid change');
  }

  redo() {
    if (this.redoStack.length === 0) return;
    this.undoStack.push({
      params: { ...this.simulation.paramsA },
      name: this.activeName,
      presetId: this.activePresetId,
      idiom: this.idiom,
    });
    const next = this.redoStack.pop();
    this.simulation.setParamsA(next.params);
    this.activeName = next.name;
    this.activePresetId = next.presetId;
    if (next.idiom && VALID_IDIOMS.includes(next.idiom)) this.idiom = next.idiom;
    this.syncControlsFromParams();
    this.renderAll();
    this.showToast('Redid change');
  }

  _ensureLoop() {
    if (this.rafId !== null) return;
    this.lastFrameTime = performance.now();
    const tick = (now) => {
      const dt = (now - this.lastFrameTime) / 1000;
      this.lastFrameTime = now;
      const keepGoing = this.simulation.advance(dt);
      this.renderCanvases();
      this._syncLiveStatus();
      if (keepGoing) {
        this.rafId = requestAnimationFrame(tick);
      } else {
        this.rafId = null;
      }
    };
    this.rafId = requestAnimationFrame(tick);
  }

  _stopLoop() {
    if (this.rafId !== null) {
      cancelAnimationFrame(this.rafId);
      this.rafId = null;
    }
  }

  _syncLiveStatus() {
    const statusEl = document.getElementById('sim-status');
    const triggerLabel = document.getElementById('trigger-label');
    const phaseMeta = document.getElementById('phase-meta');

    if (this.simulation.reduceMotion) {
      statusEl.textContent = 'Reduce Motion';
    } else if (this.simulation.isDragging) {
      statusEl.textContent = 'Dragging';
    } else if (this.simulation.isRunning) {
      statusEl.textContent = this.simulation.interruptCount > 0 ? 'Interrupted' : 'Running';
    } else {
      statusEl.textContent = 'Ready';
    }

    if (this.simulation.isRunning) {
      triggerLabel.textContent = 'Interrupt';
    } else if (this.simulation.springA.target > 0.5) {
      triggerLabel.textContent = 'Reverse';
    } else {
      triggerLabel.textContent = 'Trigger';
    }

    phaseMeta.textContent =
      this.simulation.interruptCount > 0
        ? `C¹ kink ×${this.simulation.interruptCount}`
        : this.simulation.isRunning
          ? 'Live trail'
          : 'Attractor';
  }

  renderPresets() {
    const container = document.getElementById('preset-list');
    document.getElementById('preset-count').textContent = String(MOTION_PRESETS.length);
    const frag = document.createDocumentFragment();

    for (const preset of MOTION_PRESETS) {
      const li = document.createElement('li');
      const btn = document.createElement('button');
      const isActive = this.activePresetId === preset.id;
      btn.type = 'button';
      btn.className = `preset-item${isActive ? ' active' : ''}`;
      if (isActive) btn.setAttribute('aria-current', 'true');
      btn.dataset.presetId = preset.id;

      const left = document.createElement('div');
      left.style.minWidth = '0';

      const nameRow = document.createElement('div');
      nameRow.className = 'preset-item-name';
      nameRow.textContent = preset.name;
      if (this.comparePresetId === preset.id && this.compareEnabled) {
        const badge = document.createElement('span');
        badge.className = 'ghost-badge';
        badge.textContent = 'B';
        nameRow.appendChild(badge);
      }

      const sub = document.createElement('div');
      sub.className = 'preset-item-sub';
      const bSign = preset.params.bounce >= 0 ? '+' : '';
      sub.textContent = `${preset.params.duration.toFixed(2)}s · ${bSign}${preset.params.bounce.toFixed(2)}`;
      left.append(nameRow, sub);

      const h = recommendedHorizon(preset.params);
      const pts = sampleCurve(preset.params, { horizon: h, steps: 22 }).map((s, i) => ({
        u: i / 22,
        y: s.position,
      }));
      const sparkColor = isActive
        ? 'var(--text)'
        : this.comparePresetId === preset.id && this.compareEnabled
          ? 'var(--accent)'
          : 'var(--text-muted)';
      const spark = createSparklineSVG(pts, sparkColor);

      btn.append(left, spark);
      btn.title = 'Click to load A · Alt+Click to compare as Ghost B';
      btn.addEventListener('click', (e) => {
        if (e.altKey) {
          this.simulation.setParamsB(preset.params);
          this.compareName = preset.name;
          this.comparePresetId = preset.id;
          this.compareEnabled = true;
          this.syncControlsFromParams();
          this.renderPresets();
          this.renderReadoutsAndCode();
          this.fireFromOrigin();
          this.showToast(`Comparing vs ${preset.name}`);
        } else {
          this._pushUndo();
          this.simulation.setParamsA(preset.params);
          this.activeName = preset.name;
          this.activePresetId = preset.id;
          if (preset.defaultIdiom) this.idiom = preset.defaultIdiom;
          this.syncControlsFromParams();
          this.renderPresets();
          this.renderReadoutsAndCode();
          this.fireFromOrigin();
        }
      });

      li.appendChild(btn);
      frag.appendChild(li);
    }

    container.replaceChildren(frag);
  }

  syncControlsFromParams() {
    const p = derivePhysical(this.simulation.paramsA);
    const set = (id, v) => {
      const el = document.getElementById(id);
      if (el) el.value = String(v);
    };

    set('slider-duration', p.duration.toFixed(2));
    set('slider-bounce', p.bounce.toFixed(2));
    set('slider-velocity', p.initialVelocity.toFixed(1));
    set('slider-mass', p.mass.toFixed(2));

    set('slider-stiffness', Math.round(Math.min(1600, p.stiffness)));
    set('slider-damping', Math.min(140, p.damping).toFixed(1));
    set('slider-phys-mass', p.mass.toFixed(2));
    set('slider-phys-velocity', p.initialVelocity.toFixed(1));

    document.getElementById('val-duration').textContent = `${p.duration.toFixed(2)} s`;
    document.getElementById('val-bounce').textContent = `${p.bounce >= 0 ? '+' : ''}${p.bounce.toFixed(2)}`;
    document.getElementById('val-velocity').textContent = `${p.initialVelocity.toFixed(2)} u/s`;
    document.getElementById('val-mass').textContent = `${p.mass.toFixed(2)} kg`;

    document.getElementById('val-stiffness').textContent = `${p.stiffness.toFixed(1)} N/m`;
    document.getElementById('val-damping').textContent = `${p.damping.toFixed(1)} N·s/m`;
    document.getElementById('val-phys-mass').textContent = `${p.mass.toFixed(2)} kg`;
    document.getElementById('val-phys-velocity').textContent = `${p.initialVelocity.toFixed(2)} u/s`;

    document.getElementById('btn-toggle-ab').setAttribute('aria-pressed', String(this.compareEnabled));
    document.getElementById('compare-subtitle').hidden = !this.compareEnabled;

    document.querySelectorAll('[data-idiom]').forEach((btn) => {
      const active = btn.dataset.idiom === this.idiom;
      btn.classList.toggle('active', active);
      btn.setAttribute('aria-pressed', String(active));
    });
  }

  renderReadoutsAndCode() {
    const p = derivePhysical(this.simulation.paramsA);
    const m = analyzeSpring(p);

    document.getElementById('active-curve-name').textContent = this.activeName;
    document.getElementById('compare-subtitle').textContent = `vs ${this.compareName}`;

    document.getElementById('hdr-zeta').textContent = m.dampingRatio.toFixed(3);
    document.getElementById('hdr-regime').textContent = `(${p.regime})`;
    document.getElementById('hdr-omega').textContent = m.naturalFrequency.toFixed(2);
    document.getElementById('hdr-overshoot').textContent = `+${m.peakOvershootPercent.toFixed(2)}%`;

    document.getElementById('si-k').textContent = p.stiffness.toFixed(1);
    document.getElementById('si-c').textContent = p.damping.toFixed(1);
    document.getElementById('si-zeta').textContent = m.dampingRatio.toFixed(3);
    document.getElementById('si-omega').textContent = p.omega.toFixed(2);

    document.getElementById('metric-settling').textContent = `${Math.round(m.settlingTime * 1000)} ms`;
    document.getElementById('metric-overshoot').textContent = `+${m.peakOvershootPercent.toFixed(2)}%`;
    document.getElementById('metric-velocity').textContent = `${m.peakVelocity.toFixed(2)} u/s`;
    document.getElementById('metric-halflife').textContent = `${Math.round(m.halfLifeDecay * 1000)} ms`;
    const cCount = m.zeroCrossingTimes.length;
    document.getElementById('metric-crossings').textContent = `${cCount} ${cCount === 1 ? 'detent' : 'detents'}`;

    document.getElementById('disp-meta').textContent = `0.00–${this.simulation.horizon.toFixed(2)}s`;
    document.getElementById('target-readout').textContent =
      this.idiom === 'pendulum'
        ? `Target ${this.simulation.springA.target > 0.5 ? '+35°' : '−35°'}`
        : `Target ${this.simulation.springA.target.toFixed(2)}`;

    const code = exportCode(this.exportFormat, this.activeName, this.simulation.paramsA);
    renderHighlightedCode(document.getElementById('code-output'), code, this.exportFormat);
  }

  renderCanvases() {
    if (this.mode !== 'bench') return;
    const isPendulum = this.idiom === 'pendulum';
    document.getElementById('target-readout').textContent =
      isPendulum
        ? `Target ${this.simulation.springA.target > 0.5 ? '+35°' : '−35°'}`
        : `Target ${this.simulation.springA.target.toFixed(2)}`;

    if (this.uiStageEl) this.uiStageEl.hidden = isPendulum;
    if (this.trackWrapEl) this.trackWrapEl.classList.toggle('is-pendulum', isPendulum);

    const trackCanvas = document.getElementById('track-canvas');
    if (trackCanvas) {
      const nextLabel = isPendulum
        ? 'Interactive pendulum swinging between −35° and +35°. Click to trigger or drag to fling.'
        : 'Calibrated Vernier scale showing live A and B spring positions relative to 1.00 target.';
      if (trackCanvas.getAttribute('aria-label') !== nextLabel) {
        trackCanvas.setAttribute('aria-label', nextLabel);
      }
    }

    if (!isPendulum) {
      this.uiStageView.render({
        simulation: this.simulation,
        nameA: this.activeName,
        nameB: this.compareName,
        compareEnabled: this.compareEnabled,
        idiom: this.idiom,
      });
    }

    this.trackView.render({
      simulation: this.simulation,
      nameA: this.activeName,
      nameB: this.compareName,
      compareEnabled: this.compareEnabled,
      idiom: this.idiom,
    });
    this.scopesView.render({
      simulation: this.simulation,
      compareEnabled: this.compareEnabled,
    });
  }

  renderAll() {
    this.renderPresets();
    this.renderReadoutsAndCode();
    this._syncLiveStatus();
    this.renderCanvases();
  }

  copyActiveCode() {
    const code = exportCode(this.exportFormat, this.activeName, this.simulation.paramsA);
    const labelObj = EXPORT_FORMATS.find((f) => f.id === this.exportFormat);
    this.copyText(code, `Copied ${labelObj?.label || 'code'} snippet`);
  }

  copyShareURL(params, name) {
    const query = encodeCurveToQuery({
      params,
      idiom: this.idiom,
      abEnabled: this.compareEnabled,
      name,
    });
    const url = `${window.location.origin}${window.location.pathname}${query}`;
    window.history.replaceState(null, '', query);
    this.copyText(url, 'Copied shareable link');
  }

  async copyText(text, successMessage) {
    try {
      await navigator.clipboard.writeText(text);
      this.showToast(successMessage);
    } catch {
      this.showToast('Copy unavailable in this browser context');
    }
  }

  showToast(message, { undo = null } = {}) {
    clearTimeout(this.toastTimer);
    this.toastMessage.textContent = message;
    this.toastUndoFn = undo;
    this.toastUndoBtn.hidden = !undo;
    this.toastBar.hidden = false;
    this.toastTimeoutMs = undo ? 5000 : 2400;
    if (!this.toastHovered) {
      this._scheduleToastDismiss(this.toastTimeoutMs);
    }
  }

  _scheduleToastDismiss(ms) {
    clearTimeout(this.toastTimer);
    this.toastTimer = setTimeout(() => this._hideToast(), ms);
  }

  _hideToast() {
    clearTimeout(this.toastTimer);
    this.toastBar.hidden = true;
    this.toastUndoFn = null;
  }
}

window.addEventListener('DOMContentLoaded', () => {
  window.__vernier = new VernierApp();
});
