// Bear Agent: a product demo rebuilt with the UI kit (s.ui).
// Every label, button and setting below is copied from the app's SwiftUI views.
// Notes, tags and numbers are made-up example data.

const RED = '#d9463b';
const TINT = 'rgba(217,70,59,0.10)';
const TRACK = '#f0ece6';
const ROW = '#f5f2ee';
const PX = 1110, PY = 96, PW = 640, PH = 900;

// ---------- frame helpers ----------

function stage(s, cam) {
  const u = s.ui;
  u.backdrop();
  u.floaters();
  s.camera(cam || []);
  return u;
}

// Headline and a short line under it, in the left column.
function side(s, u, title, sub, o = {}) {
  const y = o.y ?? 400;
  const at = o.at ?? 0.15;
  const out = o.out;
  u.headline(title, 150, y, { size: o.size ?? 82, at, align: 'left', out });
  if (sub) u.para(sub, 152, y + 64, o.maxW ?? 820, { size: 30, color: u.colors.muted, alpha: s.p(at + 0.6, 0.5) * (out == null ? 1 : 1 - s.p(out, 0.45)) });
}

// The panel window: logo, tab capsule, settings and close, then the tab's content.
function app(s, u, tab, fn, o = {}) {
  const X = o.x ?? PX, Y = o.y ?? PY, W = o.w ?? PW, H = o.h ?? PH;
  u.panel(X, Y, W, H, { at: o.at ?? 0.2, r: 34, lift: 1.3, from: o.from, rise: o.rise, sfx: o.sfx }, () => {
    u.card(X + 22, Y + 24, 48, 48, { r: 24, fill: RED, shadow: false, border: false });
    u.icon('paw-print', X + 46, Y + 48, 24, '#ffffff', 2.4);
    const tabs = [['Agent', 'sparkles'], ['Capture', 'square-pen'], ['Notes', 'file-search'], ['Organize', 'layout-grid']];
    const widths = tabs.map(([l]) => (l === tab ? 54 + u.measure(l, 22, 600) + 16 : 50));
    let x = X + 86;
    u.card(x, Y + 20, widths.reduce((a, b) => a + b, 0) + 8, 56, { r: 28, fill: TRACK, shadow: false, border: false });
    x += 4;
    tabs.forEach(([l, ic], i) => {
      const w = widths[i];
      if (l === tab) {
        u.card(x, Y + 24, w, 48, { r: 24, fill: RED, shadow: false, border: false });
        u.icon(ic, x + 26, Y + 48, 20, '#ffffff', 2.2);
        u.text(l, x + 46, Y + 49, { size: 22, weight: 600, color: '#ffffff' });
      } else {
        u.icon(ic, x + w / 2, Y + 48, 20, u.colors.soft, 2);
      }
      x += w;
    });
    u.icon('settings', X + W - 88, Y + 48, 22, u.colors.muted, 2);
    u.icon('x', X + W - 44, Y + 48, 22, u.colors.muted, 2);
    s.ctx.fillStyle = u.colors.line;
    s.ctx.fillRect(X, Y + 94, W, 1.5);
    fn(X, Y + 96, W, H - 96);
  });
}

// The message box at the bottom of the Agent tab.
function composer(s, u, X, Y, W, H, o = {}) {
  const cx = X + 24, cw = W - 48, cy = Y + H - 92;
  u.card(cx, cy, cw, 68, { r: 24, fill: '#ffffff', border: o.focus ? RED : u.colors.line, shadow: false });
  u.icon('plus', cx + 32, cy + 34, 22, u.colors.soft, 2.2);
  const value = o.value ?? '';
  if (value) u.text(value, cx + 62, cy + 35, { size: 21 });
  else u.text(o.placeholder ?? 'Ask, capture, drop files, or / for commands…', cx + 62, cy + 35, { size: 21, color: u.colors.faint });
  u.card(cx + cw - 56, cy + 11, 46, 46, { r: 23, fill: value ? RED : '#cfcac3', shadow: false, border: false });
  u.icon('arrow-up', cx + cw - 33, cy + 34, 22, '#ffffff', 2.6);
  return cy;
}

// A right-aligned user message.
function bubble(s, u, text, right, y, at, o = {}) {
  const w = Math.min(u.measure(text, 21, 400) + 40, o.maxW ?? 520);
  u.panel(right - w, y, w, 56, { at, r: 20, shadow: false, lift: 0, from: 1, rise: 14, fill: 'rgba(217,70,59,0.14)', border: false }, () => {
    u.text(text, right - w + 20, y + 29, { size: 21 });
  });
}

// One tool-call card: icon, what it did, a short summary, then a spinner or a check.
function toolRow(s, u, x, y, w, t, at, o = {}) {
  const done = at + (o.work ?? 0.6);
  u.panel(x, y, w, 52, { at, r: 14, shadow: false, lift: 0, from: 1, rise: 10, fill: ROW, border: false }, () => {
    u.icon(t.icon, x + 28, y + 26, 19, t.write ? RED : u.colors.muted, 2.2);
    u.text(s.t < done && t.doing ? t.doing : t.label, x + 50, y + 27, { size: 20, weight: 600 });
    const lw = u.measure(s.t < done && t.doing ? t.doing : t.label, 20, 600);
    if (t.sum) u.text(t.sum, x + 62 + lw, y + 27, { size: 20, color: u.colors.muted, maxW: w - lw - 120 });
    if (s.t < done) u.spinner(x + w - 30, y + 26, 9);
    else u.icon('check', x + w - 30, y + 26, 18, '#2f9e44', 2.8);
  });
}

// A clickable note chip, like the "Open in Bear" chips under a tool card.
function noteChip(s, u, label, x, y, at, o = {}) {
  const w = u.measure(label, 19, 500) + 62;
  u.panel(x, y, w, 40, { at, r: 20, shadow: false, lift: 0, from: 0.9, fill: o.hot ? TINT : '#ffffff', border: o.hot ? RED : u.colors.line }, () => {
    u.icon('square-arrow-out-up-right', x + 22, y + 20, 16, RED, 2.2);
    u.text(label, x + 40, y + 21, { size: 19, weight: 500 });
  });
  return w;
}

// The whiteboard photo used in the media scenes, drawn around (0, 0).
function whiteboard(s, u, w = 420) {
  const h = w * 0.68;
  u.card(-w / 2, -h / 2, w, h, { r: 14, fill: '#8a8178', shadow: true, border: false, lift: 0.8, overlap: true });
  u.card(-w / 2 + 14, -h / 2 + 14, w - 28, h - 28, { r: 8, fill: '#fbfbf8', shadow: false, border: false, overlap: true });
  const k = w / 420;
  u.text('Q1 roadmap', -w / 2 + 40 * k, -h / 2 + 62 * k, { size: 34 * k, font: 'headline', italic: true, color: '#1f4fbf', check: false });
  u.text('✓ onboarding', -w / 2 + 44 * k, -h / 2 + 122 * k, { size: 26 * k, font: 'headline', italic: true, color: '#2b2b2b', check: false });
  u.text('→ search v2', -w / 2 + 44 * k, -h / 2 + 168 * k, { size: 26 * k, font: 'headline', italic: true, color: '#2b2b2b', check: false });
  u.text('? pricing', -w / 2 + 44 * k, -h / 2 + 214 * k, { size: 26 * k, font: 'headline', italic: true, color: '#c0392b', check: false });
}

// Welcome screen of the Agent tab: greeting and the quick-action cards.
const ACTIONS = [
  ['sun', 'Plan my day', 'Daily note + top tasks', '#e8590c'],
  ['list-checks', 'Review todos', 'Everything still open', '#2f9e44'],
  ['calendar-clock', 'Weekly review', 'Themes, decisions & loops', '#1c7ed6'],
  ['inbox', 'Organize inbox', 'Tag untagged notes', '#7048e8'],
  ['users', 'Meeting notes', 'Raw notes → structured', '#0c8599'],
  ['globe', 'Research a topic', 'Web research → a note', RED],
  ['image', 'Photo → note', 'Transcribed & attached', '#d6336c'],
  ['scan', 'Screenshot → note', 'Capture part of the screen', '#4263eb'],
];
function welcome(s, u, X, Y, W, H, o = {}) {
  u.text('Good morning', X + 28, Y + 56, { size: 34, weight: 700 });
  u.text('Ask anything, paste raw text, or start with an action.', X + 28, Y + 98, { size: 19, color: u.colors.muted });
  const n = o.count ?? 6;
  const cw = (W - 56 - 14) / 2;
  const ch = o.ch ?? 112;
  for (let i = 0; i < n; i++) {
    const [ic, t, sub, col] = ACTIONS[i];
    const cx = X + 28 + (i % 2) * (cw + 14);
    const cy = Y + 132 + Math.floor(i / 2) * (ch + 12);
    const hot = o.hot ? o.hot(i) : 0;
    u.card(cx, cy, cw, ch, { r: 16, fill: hot > 0.5 ? TINT : ROW, shadow: false, border: hot > 0.5 ? RED : false, borderWidth: 2 });
    u.card(cx + 16, cy + 14, 36, 36, { r: 10, fill: col + '22', shadow: false, border: false });
    u.icon(ic, cx + 34, cy + 32, 19, col, 2.2);
    u.text(t, cx + 16, cy + 70, { size: 20, weight: 600 });
    u.text(sub, cx + 16, cy + 96, { size: 16.5, color: u.colors.muted });
  }
}

export default {
  // ---------------------------------------------------------------- hook
  hook(s) {
    const u = stage(s, [{ at: 0.2, zoom: 1.04, dur: s.dur, ease: 'linear' }]);
    const up = s.p('#ask', 0.8, 'inOut');
    s.image('assets/icon.png', { x: 960, y: s.lerp(330, 250, up), w: s.lerp(250, 180, up), frame: 'none', shadow: false, at: -1 });
    u.headline('Bear Agent', 960, s.lerp(560, 450, up), { size: 128, at: 0 });
    u.text('An AI panel for the Bear notes app on your Mac', 960, s.lerp(640, 530, up), {
      size: 36, align: 'center', color: u.colors.muted, alpha: s.p(1.6, 0.6),
    });
    const chips = [
      { label: 'Writes', icon: 'pen-line', at: '#write', x: 600 },
      { label: 'Finds', icon: 'search', at: '#find', x: 850 },
      { label: 'Organizes', icon: 'folder-tree', at: '#organize', x: 1080 },
    ];
    for (const c of chips) {
      const w = u.measure(c.label, 28, 600) + 96;
      u.pop(c.at, c.x + w / 2, 690, () => {
        u.card(c.x, 655, w, 70, { r: 35, lift: 0.6 });
        u.icon(c.icon, c.x + 40, 690, 26, RED, 2.2);
        u.text(c.label, c.x + 66, 691, { size: 28, weight: 600 });
      }, { sfx: 'pop' });
    }
  },

  // ---------------------------------------------------------------- open
  open(s) {
    const u = stage(s);
    const menubar = s.time('#menubar'), orb = s.time('#orb'), hot = s.time('#hotkey'), links = s.time('#links');
    side(s, u, 'Open it from *anywhere*', null, { y: 250, size: 76 });

    // A slice of the macOS menu bar.
    u.panel(1060, 70, 740, 58, { at: 0.3, r: 16, lift: 0.5 }, () => {
      const icons = ['search', 'wifi', 'battery'];
      icons.forEach((ic, i) => u.icon(ic, 1300 + i * 60, 99, 22, u.colors.text, 2));
      u.text('Mon 9:41', 1700, 100, { size: 22, weight: 500, align: 'right' });
      const press = u.press(menubar + 0.35);
      u.card(1462 - 22, 99 - 22, 44, 44, { r: 10, fill: s.t > menubar ? 'rgba(217,70,59,0.16)' : 'rgba(0,0,0,0)', shadow: false, border: false });
      u.icon('paw-print', 1462, 99, 24 - press * 3, s.t > menubar ? RED : u.colors.text, 2.4);
    });

    // The panel drops in under the paw.
    app(s, u, 'Agent', (X, Y, W, H) => {
      welcome(s, u, X, Y, W, H, { count: 4, ch: 108 });
      composer(s, u, X, Y, W, H);
    }, { x: 1180, y: 160, w: 560, h: 690, at: menubar + 0.45, sfx: 'whoosh' });

    // The floating orb widget.
    u.pop(orb, 1810, 950, () => {
      u.card(1810 - 40, 950 - 40, 80, 80, { r: 40, fill: RED, lift: 1.2, border: false });
      u.icon('paw-print', 1810, 950, 32, '#ffffff', 2.6);
    }, { sfx: 'pop' });

    // The ways to open it, listed on the left as the voice names them.
    const rows = [
      { at: menubar, icon: 'paw-print', title: 'Menu bar paw', sub: 'Click to toggle, right-click for more' },
      { at: orb, icon: 'circle-dot', title: 'Floating button', sub: 'Drag it anywhere on screen' },
      { at: hot, icon: 'command', title: 'Global shortcut', sub: null },
      { at: links, icon: 'link', title: 'bearagent:// links', sub: 'From Shortcuts, Raycast or a Stream Deck' },
    ];
    rows.forEach((r, i) => {
      const y = 360 + i * 140;
      u.panel(150, y, 820, 116, { at: r.at, r: 20, lift: 0.6, rise: 18 }, () => {
        u.card(176, y + 26, 64, 64, { r: 16, fill: TINT, shadow: false, border: false });
        u.icon(r.icon, 208, y + 58, 30, RED, 2.2);
        u.text(r.title, 266, y + (r.sub ? 44 : 58), { size: 30, weight: 600 });
        if (r.sub) u.text(r.sub, 266, y + 82, { size: 22, color: u.colors.muted });
        if (i === 2) {
          ['⌥', '⌘', 'B'].forEach((k, j) => {
            const kx = 560 + j * 92;
            const p = u.press(hot + 0.35 + j * 0.12);
            u.card(kx, y + 24 + p * 4, 76, 68, { r: 14, fill: '#ffffff', lift: 0.8 - p * 0.6 });
            u.text(k, kx + 38, y + 59 + p * 4, { size: 32, weight: 600, align: 'center' });
          });
        }
      });
    });

    u.cursor([
      { at: 0.4, x: 1500, y: 600 },
      { at: menubar - 0.7, x: 1466, y: 104 },
      { at: menubar + 0.35, click: true },
      { at: orb - 0.6, x: 1814, y: 954 },
      { at: orb + 0.25, click: true },
      { at: hot - 0.2, x: 1500, y: 1000, dur: 0.9 },
    ]);
  },

  // ---------------------------------------------------------------- ask
  ask(s) {
    const u = stage(s, [
      { at: s.time('#tools') - 0.6, x: PX + PW / 2, y: 520, zoom: 1.32, dur: 0.9 },
      { at: s.time('#answer') + 2.2, x: 960, y: 540, zoom: 1, dur: 1 },
    ]);
    const type = s.time('#type'), tools = s.time('#tools'), answer = s.time('#answer');
    const q = 'What did I decide about the launch this week?';
    const sent = type + 1.7;
    const askText = ['Ask about *your notes*', 'It searches and reads your Bear library, then answers in the panel.'];
    side(s, u, ...askText, { y: 420, out: tools - 0.9 });
    app(s, u, 'Agent', (X, Y, W, H) => {
      const right = X + W - 28;
      bubble(s, u, q, right, Y + 28, sent);
      const rows = [
        { icon: 'search', label: 'Searched notes', doing: 'Searching…', sum: '“launch @last7days”' },
        { icon: 'file-text', label: 'Read note', doing: 'Reading…', sum: 'Launch planning' },
        { icon: 'file-text', label: 'Read note', doing: 'Reading…', sum: 'Standup — Dec 3' },
      ];
      rows.forEach((t, i) => toolRow(s, u, X + 28, Y + 104 + i * 62, W - 56, t, tools + i * 0.75));
      const lines = [
        ['You made three decisions this week:', false],
        ['Launch moves to January 14.', true],
        ['The beta stays invite only.', true],
        ['Design owns the press kit.', true],
        ['From Launch planning and Standup — Dec 3.', false],
      ];
      lines.forEach(([t, dot], i) => {
        const at = answer + i * 0.55;
        const y = Y + 330 + i * 46;
        if (dot) {
          s.ctx.save();
          s.ctx.globalAlpha *= s.p(at, 0.2);
          s.ctx.fillStyle = RED;
          s.ctx.beginPath(); s.ctx.arc(X + 40, y, 5, 0, Math.PI * 2); s.ctx.fill();
          s.ctx.restore();
        }
        u.text(u.stream(t, at, 9), X + (dot ? 58 : 28), y, { size: 22, color: i === 4 ? u.colors.muted : u.colors.text, weight: i === 0 ? 600 : 400 });
      });
      composer(s, u, X, Y, W, H, { value: s.t < sent ? u.typed(q, type + 0.1, 30, { gain: 0.25 }) : '', focus: s.t > type && s.t < sent });
    });
    u.cursor([
      { at: 0.3, x: 1500, y: 980 },
      { at: sent - 0.75, x: PX + PW - 58, y: PY + PH - 58 },
      { at: sent - 0.05, click: true },
    ], { out: sent + 0.6 });
  },

  // ---------------------------------------------------------------- approve
  approve(s) {
    const save = s.time('#save'), card = s.time('#card'), click = s.time('#click'), done = s.time('#done');
    const ok = click + 0.3;
    const u = stage(s, [
      { at: card - 0.7, x: PX + PW / 2, y: 590, zoom: 1.3, dur: 0.9 },
      { at: done - 0.4, x: 960, y: 540, zoom: 1, dur: 0.9 },
    ]);
    side(s, u, 'It asks *before it writes*', 'Every change shows a preview first.', { y: 420, out: card - 1 });
    const sent = save + 1.2;
    // Bear opening the new note, drawn as a small Bear window on the left.
    const openAt = done + 1.6;
    u.panel(150, 560, 820, 380, { at: openAt, r: 20, lift: 1, sfx: 'whoosh' }, () => {
      ['#ff5f57', '#febc2e', '#28c840'].forEach((c, i) => {
        s.ctx.fillStyle = c; s.ctx.beginPath(); s.ctx.arc(186 + i * 28, 594, 8, 0, Math.PI * 2); s.ctx.fill();
      });
      u.text('Bear', 560, 595, { size: 20, color: u.colors.muted, align: 'center' });
      u.text('Launch decisions', 196, 660, { size: 40, weight: 700 });
      ['Launch moves to January 14', 'Beta stays invite only', 'Design owns the press kit'].forEach((t, i) => {
        u.checkbox(210, 724 + i * 52, 0);
        u.text(t, 240, 725 + i * 52, { size: 25 });
      });
      u.text('#launch', 196, 890, { size: 24, color: RED, weight: 500 });
    });
    app(s, u, 'Agent', (X, Y, W, H) => {
      const right = X + W - 28;
      bubble(s, u, 'What did I decide about the launch this week?', right, Y + 24, 0);
      u.text('You made three decisions this week: launch on', X + 28, Y + 112, { size: 21 });
      u.text('January 14, invite-only beta, design owns the kit.', X + 28, Y + 144, { size: 21 });
      bubble(s, u, 'Save that as a note tagged #launch', right, Y + 186, sent);
      // The approval card: preview while pending, then a short "Allowed" row.
      const shrink = s.p(ok, 0.35);
      const ch = s.lerp(392, 68, shrink);
      const cy = Y + 262;
      u.panel(X + 28, cy, W - 56, ch, { at: card, r: 16, shadow: false, lift: 0, rise: 16, fill: s.lerp(0.1, 0.04, shrink) > 0.07 ? TINT : '#fbf7f5', border: 'rgba(217,70,59,0.45)', borderWidth: 1.5, sfx: 'blip' }, () => {
        u.icon('square-pen', X + 56, cy + 34, 20, RED, 2.2);
        u.text('Create a note?', X + 80, cy + 35, { size: 22, weight: 600 });
        if (s.t > ok) u.pill('Allowed', X + W - 52, cy + 34, 'green', { align: 'right', dot: true, size: 24 });
        s.ctx.save();
        s.ctx.globalAlpha *= 1 - shrink;
        u.text('Launch decisions · #launch', X + 50, cy + 74, { size: 19, color: u.colors.muted });
        u.card(X + 50, cy + 98, W - 100, 196, { r: 10, fill: 'rgba(0,0,0,0.035)', shadow: false, border: false });
        u.text('Launch decisions', X + 70, cy + 132, { size: 25, weight: 700 });
        ['Launch moves to January 14', 'Beta stays invite only', 'Design owns the press kit'].forEach((t, i) => {
          u.icon('circle', X + 82, cy + 178 + i * 38, 16, u.colors.muted, 2);
          u.text(t, X + 102, cy + 179 + i * 38, { size: 20 });
        });
        u.button('Decline', X + 50, cy + 316, 120, 50, { variant: 'secondary' });
        u.button('Always allow', X + W - 344, cy + 316, 160, 50, { variant: 'secondary' });
        u.button('Approve', X + W - 172, cy + 316, 122, 50, { press: u.press(click) });
        s.ctx.restore();
      });
      const ty = cy + 86;
      toolRow(s, u, X + 28, ty, W - 56, { icon: 'square-pen', label: 'Created note', doing: 'Creating note…', sum: 'Launch decisions · #launch', write: true }, ok + 0.2, { work: 0.5 });
      noteChip(s, u, 'Launch decisions', X + 28, ty + 64, done, { hot: s.t > done + 1.3 });
      composer(s, u, X, Y, W, H);
    });
    u.cursor([
      { at: card + 0.2, x: PX + 380, y: 900 },
      { at: click - 0.7, x: PX + PW - 100, y: PY + 96 + 262 + 342 },
      { at: click, click: true },
      { at: done + 0.5, x: PX + 140, y: PY + 96 + 262 + 86 + 84 },
      { at: done + 1.3, click: true },
    ], { out: done + 2.4 });
  },

  // ---------------------------------------------------------------- commands
  commands(s) {
    const quick = s.time('#quick'), slash = s.time('#slash');
    const u = stage(s, [
      { at: slash - 0.4, x: PX + PW / 2, y: 640, zoom: 1.25, dur: 0.9 },
    ]);
    side(s, u, 'Start with *one click*', 'Quick actions and slash commands run common jobs.', { y: 420, out: slash - 0.7 });
    const plan = s.time('planning'), weekly = s.time('weekly');
    app(s, u, 'Agent', (X, Y, W, H) => {
      welcome(s, u, X, Y, W, H, {
        count: 8, ch: 104,
        hot: (i) => (i === 0 ? (s.between(plan - 0.1, weekly - 0.1) ? 1 : 0) : i === 2 ? (s.between(weekly - 0.1, slash) ? 1 : 0) : 0),
      });
      const cy = composer(s, u, X, Y, W, H, { value: s.t > slash + 0.4 ? '/' : '', focus: s.t > slash });
      // The slash menu, as the app lists it.
      const cmds = [
        ['calendar', '/daily', "Add to today's daily note"],
        ['users', '/meeting', 'Turn raw notes into a meeting note'],
        ['square-pen', '/note', 'Create a polished note from text'],
        ['globe', '/research', 'Research a topic and write a note'],
        ['message-circle-question', '/ask', 'Answer from my notes only'],
        ['search', '/find', 'Find notes about something'],
        ['list-checks', '/todos', 'Review open tasks'],
      ];
      const lit = { '/meeting': s.time('meeting'), '/research': s.time('research'), '/todos': s.time('dos') };
      u.over(() => {
        const mh = cmds.length * 50 + 16;
        u.panel(X + 24, cy - mh - 10, W - 48, mh, { at: slash + 0.5, r: 16, lift: 1, from: 0.97 }, () => {
          cmds.forEach(([ic, name, hint], i) => {
            const ry = cy - mh - 2 + i * 50;
            const on = lit[name] && s.t > lit[name] - 0.1;
            u.card(X + 32, ry, W - 64, 46, { r: 10, fill: on ? TINT : 'rgba(0,0,0,0)', shadow: false, border: false });
            u.icon(ic, X + 56, ry + 23, 18, RED, 2.2);
            u.text(name, X + 80, ry + 24, { size: 20, weight: 700, font: 'mono' });
            u.text(hint, X + 80 + u.measure(name, 20, 700) + 18, ry + 24, { size: 18, color: u.colors.muted });
          });
        });
      });
    });
    u.cursor([
      { at: 0.4, x: 1500, y: 1000 },
      { at: plan - 0.7, x: PX + 170, y: PY + 96 + 132 + 70 },
      { at: weekly - 0.6, x: PX + 170, y: PY + 96 + 132 + 116 + 70 },
    ], { out: slash });
  },

  // ---------------------------------------------------------------- media
  media(s) {
    const drop = s.time('#drop'), paste = s.time('#paste'), shot = s.time('#shot'), read = s.time('#read'), note = s.time('#note');
    const u = stage(s);
    side(s, u, 'Drop in *photos and files*', null, { y: 250, size: 76 });
    const landed = drop + 1.5;
    const sent = read - 0.3;
    app(s, u, 'Agent', (X, Y, W, H) => {
      const right = X + W - 28;
      // After sending: the message with its thumbnails, the answer and the tool cards.
      u.panel(right - 330, Y + 24, 330, 106, { at: sent, r: 16, shadow: false, lift: 0, fill: 'rgba(217,70,59,0.14)', border: false, from: 1, rise: 12 }, () => {
        ['image', 'image', 'scan'].forEach((ic, i) => {
          u.card(right - 314 + i * 104, Y + 37, 90, 80, { r: 10, fill: '#ffffff', shadow: false, border: false });
          u.icon(ic, right - 269 + i * 104, Y + 77, 30, RED, 2);
        });
      });
      const answer = 'The whiteboard shows your Q1 roadmap: onboarding is done, search v2 is next, pricing is still open.';
      u.para(u.stream(answer, read + 0.4, 10), X + 28, Y + 160, W - 56, { size: 21 });
      toolRow(s, u, X + 28, Y + 276, W - 56, { icon: 'square-pen', label: 'Created note', doing: 'Creating note…', sum: 'Q1 roadmap · #product', write: true }, note);
      toolRow(s, u, X + 28, Y + 338, W - 56, { icon: 'paperclip', label: 'Attached file', doing: 'Attaching file…', sum: 'whiteboard.jpg', write: true }, note + 0.8);
      noteChip(s, u, 'Q1 roadmap', X + 28, Y + 402, note + 1.6);
      // The tray of uploads above the message box, before sending.
      const cy = Y + H - 92;
      const items = [
        { at: landed, icon: 'image', label: 'whiteboard.jpg' },
        { at: paste + 0.2, icon: 'image', label: 'Pasted image' },
        { at: shot + 0.2, icon: 'scan', label: 'Screenshot' },
      ];
      items.forEach((it, i) => {
        u.panel(X + 28 + i * 140, cy - 118, 124, 104, { at: it.at, out: sent, r: 12, lift: 0.4, from: 0.85, sfx: 'pop' }, () => {
          u.icon(it.icon, X + 90 + i * 140, cy - 80, 30, RED, 2);
          u.text(it.label, X + 90 + i * 140, cy - 38, { size: 15.5, align: 'center', color: u.colors.muted });
        });
      });
      composer(s, u, X, Y, W, H, { placeholder: s.t > landed && s.t < sent ? 'What should I do with these files?' : undefined });
      // Drop highlight, worded like the app's.
      const hov = s.between(drop + 0.7, landed) ? 1 : 0;
      s.ctx.save();
      s.ctx.globalAlpha *= hov;
      s.ctx.strokeStyle = RED; s.ctx.lineWidth = 3; s.ctx.setLineDash([12, 9]);
      s.ctx.beginPath(); s.ctx.roundRect(X + 10, Y + 10, W - 20, H - 20, 24); s.ctx.stroke();
      s.ctx.fillStyle = 'rgba(217,70,59,0.07)'; s.ctx.fill();
      s.ctx.restore();
      u.text('Drop to send to the agent', X + W / 2, Y + H / 2 - 120, { size: 26, weight: 600, color: RED, align: 'center', alpha: hov, check: false });
    });
    // The photo, dragged from the desktop into the panel.
    const mv = s.p(drop + 0.1, 1.2, 'inOut');
    const gone = s.p(landed - 0.1, 0.3);
    s.group({ x: s.lerp(500, PX + 300, mv), y: s.lerp(640, 640, mv), scale: s.lerp(1, 0.55, mv) * (1 - gone), at: 0.2 }, () => whiteboard(s, u, 460));
    // Paste and screenshot hints on the left.
    [[paste, 'clipboard', '⌘V pastes an image'], [shot, 'scan', 'Take a screenshot from the + menu']].forEach(([at, ic, t], i) => {
      u.panel(150, 820 + i * 96, 760, 80, { at, r: 18, lift: 0.5, rise: 14 }, () => {
        u.icon(ic, 196, 860 + i * 96, 28, RED, 2.2);
        u.text(t, 236, 861 + i * 96, { size: 26, weight: 500 });
      });
    });
    u.cursor([
      { at: 0.5, x: 520, y: 680 },
      { at: drop + 0.1, x: PX + 300, y: 660, dur: 1.2 },
      { at: landed + 0.3, x: 1500, y: 1010, dur: 0.8 },
    ], { out: paste });
  },

  // ---------------------------------------------------------------- capture
  capture(s) {
    const tpl = s.time('#template'), tags = s.time('#tags'), save = s.time('#save');
    const u = stage(s);
    side(s, u, 'Capture *without AI*', 'Fast Markdown notes, straight into Bear.', { y: 420 });
    const picked = tpl + 1.1;
    const daily = s.time('daily'), already = s.time('already');
    app(s, u, 'Capture', (X, Y, W, H) => {
      // Target picker.
      const seg = ['New note', 'Daily note', 'Existing note'];
      const sel = s.t > already - 0.1 ? 2 : s.t > daily - 0.1 ? 1 : 0;
      const sw = (W - 56) / 3;
      u.card(X + 28, Y + 24, W - 56, 50, { r: 12, fill: TRACK, shadow: false, border: false });
      u.card(X + 32 + sel * sw, Y + 28, sw - 8, 42, { r: 9, fill: '#ffffff', shadow: true, lift: 0.3, border: false });
      seg.forEach((t, i) => u.text(t, X + 28 + sw * i + sw / 2, Y + 50, { size: 20, weight: i === sel ? 600 : 500, align: 'center' }));
      // Title and template menu.
      const title = s.t < picked ? '' : 'Idea: ' + u.typed('offline mode', picked + 0.3, 16, { gain: 0.25 });
      u.text(title || 'Title', X + 30, Y + 122, { size: 34, weight: 700, color: title ? u.colors.text : u.colors.faint });
      u.icon('layers', X + W - 170, Y + 122, 20, u.colors.text, 2);
      u.text('Template', X + W - 148, Y + 123, { size: 20, weight: 500 });
      // Editor with the Idea template's text.
      u.card(X + 28, Y + 160, W - 56, 300, { r: 14, fill: ROW, shadow: false, border: u.colors.line });
      const body = [['💡 TIP  The one-liner', 600, '#2f9e44'], ['## Why it matters', 700], ['## How it could work', 700], ['## Next steps', 700], ['- [ ] ', 400]];
      body.forEach(([t, w, c], i) => {
        u.text(t, X + 52, Y + 198 + i * 50, { size: 20, weight: w, color: c ?? u.colors.text, alpha: s.p(picked + i * 0.08, 0.3) });
      });
      // Attachment buttons.
      [['paperclip', 'Add files'], ['scan', 'Screenshot'], ['clipboard', 'Paste']].forEach(([ic, t], i) => {
        const bx = X + 28 + i * 168;
        u.card(bx, Y + 478, 156, 44, { r: 22, fill: '#ffffff', shadow: false, border: u.colors.line });
        u.icon(ic, bx + 26, Y + 500, 17, u.colors.text, 2);
        u.text(t, bx + 46, Y + 501, { size: 18, weight: 500 });
      });
      // Tags with suggestions.
      const tagText = s.t < picked ? '' : 'ideas' + u.typed(', product', tags + 0.2, 14, { gain: 0.25 });
      u.card(X + 28, Y + 540, W - 56, 52, { r: 12, fill: ROW, shadow: false, border: s.between(tags, save) ? RED : u.colors.line });
      u.icon('hash', X + 54, Y + 566, 18, u.colors.muted, 2);
      u.text(tagText || 'tags, comma separated', X + 76, Y + 567, { size: 20, color: tagText ? u.colors.text : u.colors.faint });
      ['#work', '#journal', '#reading'].forEach((t, i) => {
        u.card(X + 28 + i * 118, Y + 606, 106, 38, { r: 19, fill: ROW, shadow: false, border: u.colors.line });
        u.text(t, X + 81 + i * 118, Y + 625, { size: 17, align: 'center' });
      });
      // Actions.
      u.button('AI polish & save', X + W - 452, Y + 680, 220, 56, { variant: 'secondary', icon: 'sparkles' });
      u.button('Save to Bear', X + W - 218, Y + 680, 190, 56, { press: u.press(save + 0.3) });
      // Template menu, open while choosing.
      u.over(() => {
        const opts = ['Blank', 'Meeting', 'Idea', 'Journal', 'Todo', 'Book', 'Research', 'Project'];
        u.panel(X + W - 250, Y + 146, 220, opts.length * 40 + 14, { at: tpl + 0.3, out: picked, r: 12, lift: 1.1, from: 0.96 }, () => {
          opts.forEach((o, i) => {
            const hot = i === 2 && s.t > tpl + 0.7;
            u.card(X + W - 244, Y + 153 + i * 40, 208, 36, { r: 7, fill: hot ? RED : 'rgba(0,0,0,0)', shadow: false, border: false });
            u.text(o, X + W - 226, Y + 172 + i * 40, { size: 19, color: hot ? '#ffffff' : u.colors.text });
          });
        });
      });
    });
    u.toast('Saved to Bear', { at: save + 0.7, icon: 'circle-check', tone: 'green', size: 26 });
    u.cursor([
      { at: 0.4, x: 1500, y: 1000 },
      { at: tpl - 0.6, x: PX + PW - 110, y: PY + 96 + 124 },
      { at: tpl + 0.2, click: true },
      { at: tpl + 0.6, x: PX + PW - 150, y: PY + 96 + 153 + 80 + 20, dur: 0.4 },
      { at: picked - 0.05, click: true },
      { at: tags - 0.6, x: PX + 300, y: PY + 96 + 566 },
      { at: tags, click: true },
      { at: save - 0.5, x: PX + PW - 120, y: PY + 96 + 708 },
      { at: save + 0.3, click: true },
    ]);
  },

  // ---------------------------------------------------------------- notes
  notes(s) {
    const notes = s.time('#notes'), preview = s.time('#preview'), ai = s.time('#ai');
    const u = stage(s, [
      { at: ai - 0.6, x: PX + PW / 2, y: 780, zoom: 1.3, dur: 0.9 },
    ]);
    side(s, u, 'Find *any note*', "Search with Bear's syntax, then act on a note.", { y: 420, out: ai - 0.9 });
    const opened = preview + 0.6;
    const tag = s.time('tag');
    app(s, u, 'Notes', (X, Y, W, H) => {
      // List view.
      u.panel(X, Y, W, H, { at: 0, out: opened, fill: 'rgba(0,0,0,0)', border: false, shadow: false, lift: 0, r: 0 }, () => {
        const q = u.typed('@todo', notes + 0.2, 12, { gain: 0.25 }) + (s.t > tag ? u.typed(' #work', tag, 12, { gain: 0.25 }) : '');
        u.card(X + 28, Y + 24, W - 56, 56, { r: 14, fill: '#ffffff', shadow: false, border: s.t > notes ? RED : u.colors.line });
        u.icon('search', X + 56, Y + 52, 20, u.colors.muted, 2);
        u.text(q || 'Search — try @todo #work "exact phrase"', X + 80, Y + 53, { size: 21, color: q ? u.colors.text : u.colors.faint, font: q ? 'mono' : undefined });
        const chips = ['All', 'Today', '7 days', 'Todos', 'Pinned', 'Untagged'];
        let cx = X + 28;
        chips.forEach((c) => {
          const w = u.measure(c, 18, 500) + 32;
          const on = c === 'All';
          u.card(cx, Y + 96, w, 38, { r: 19, fill: on ? RED : ROW, shadow: false, border: on ? false : u.colors.line });
          u.text(c, cx + w / 2, Y + 115, { size: 18, weight: 500, align: 'center', color: on ? '#ffffff' : u.colors.text });
          cx += w + 8;
        });
        const rows = [
          ['Launch planning', '#work', '2/5', '2d'],
          ['Q1 roadmap', '#product', '1/3', '3h'],
          ['Standup — Dec 3', '#work/meetings', '4/6', '4d'],
          ['Hiring plan', '#work', '0/4', '1w'],
        ];
        rows.forEach(([t, tg, td, when], i) => {
          const ry = Y + 156 + i * 92;
          const hot = i === 1 && s.t > preview - 0.2;
          u.panel(X + 24, ry, W - 48, 80, { at: notes + 0.6 + i * 0.1, r: 14, shadow: false, lift: 0, fill: hot ? TINT : ROW, border: false, from: 1, rise: 10 }, () => {
            u.icon('list-checks', X + 54, ry + 28, 18, RED, 2);
            u.text(t, X + 78, ry + 29, { size: 22, weight: 600 });
            u.text(when, X + W - 52, ry + 29, { size: 17, color: u.colors.faint, align: 'right' });
            u.text(tg, X + 78, ry + 59, { size: 17, color: RED, weight: 500 });
            u.text('✓ ' + td, X + 90 + u.measure(tg, 17, 500), ry + 59, { size: 17, color: u.colors.muted });
          });
        });
      });
      // Detail view.
      u.panel(X, Y, W, H, { at: opened, fill: 'rgba(0,0,0,0)', border: false, shadow: false, lift: 0, r: 0, from: 1, rise: 0 }, () => {
        u.icon('chevron-left', X + 40, Y + 40, 22, u.colors.text, 2.4);
        u.text('Q1 roadmap', X + 66, Y + 41, { size: 22, weight: 600 });
        u.icon('square-arrow-out-up-right', X + W - 120, Y + 40, 20, u.colors.muted, 2);
        u.icon('paperclip', X + W - 80, Y + 40, 20, u.colors.muted, 2);
        u.icon('message-square', X + W - 40, Y + 40, 20, u.colors.muted, 2);
        u.text('#product', X + 30, Y + 96, { size: 18, color: RED, weight: 500 });
        u.text('Edited 3h ago', X + W - 30, Y + 96, { size: 17, color: u.colors.faint, align: 'right' });
        u.text('Q1 roadmap', X + 30, Y + 146, { size: 34, weight: 700 });
        s.group({ x: X + 30 + 160, y: Y + 286, scale: 0.72, at: opened }, () => whiteboard(s, u, 440));
        [['Onboarding shipped', 'check'], ['Search v2 is next', 'circle'], ['Decide pricing', 'circle']].forEach(([t, ic], i) => {
          u.icon(ic === 'check' ? 'circle-check' : 'circle', X + 44, Y + 440 + i * 42, 18, ic === 'check' ? RED : u.colors.muted, 2);
          u.text(t, X + 66, Y + 441 + i * 42, { size: 21 });
        });
        // AI action chips.
        u.card(X + 18, Y + H - 108, W - 36, 84, { r: 18, fill: '#ffffff', shadow: true, lift: 0.4, border: u.colors.line });
        let cx = X + 34;
        [['text', 'Summarize'], ['text-cursor-input', 'Add TL;DR to the top'], ['list-checks', 'Extract action items']].forEach(([ic, t], i) => {
          const w = u.measure(t, 17, 500) + 50;
          const on = (i === 0 && s.between(s.time('summary') - 0.1, s.time('action#2') - 0.1)) || (i === 2 && s.t > s.time('action#2') - 0.1);
          u.card(cx, Y + H - 86, w, 40, { r: 20, fill: on ? RED : ROW, shadow: false, border: on ? false : u.colors.line });
          u.icon(ic, cx + 20, Y + H - 66, 15, on ? '#ffffff' : u.colors.text, 2);
          u.text(t, cx + 36, Y + H - 65, { size: 17, weight: 500, color: on ? '#ffffff' : u.colors.text });
          cx += w + 8;
        });
      });
    });
    u.cursor([
      { at: 0.4, x: 1500, y: 1000 },
      { at: preview - 0.7, x: PX + 260, y: PY + 96 + 156 + 92 + 30 },
      { at: preview, click: true },
      { at: ai + 0.3, x: PX + 100, y: PY + PH - 70 },
      { at: s.time('action#2') - 0.5, x: PX + 520, y: PY + PH - 70 },
    ]);
  },

  // ---------------------------------------------------------------- organize
  organize(s) {
    const stats = s.time('#stats'), tags = s.time('#tags'), flows = s.time('#flows');
    const u = stage(s);
    side(s, u, 'Keep it *tidy*', 'Tags, stats and cleanup jobs in one place.', { y: 420 });
    const renameAt = tags + 0.9;
    app(s, u, 'Organize', (X, Y, W, H) => {
      const st = [['file-text', 'Notes', 128, '#1c7ed6'], ['hash', 'Tags', 14, RED], ['list-checks', 'With todos', 9, '#2f9e44'], ['tag', 'Untagged', 6, '#7048e8']];
      const sw = (W - 56 - 24) / 4;
      st.forEach(([ic, label, n, col], i) => {
        const sx = X + 28 + i * (sw + 8);
        u.card(sx, Y + 22, sw, 108, { r: 14, fill: ROW, shadow: false, border: u.colors.line });
        u.icon(ic, sx + 24, Y + 46, 17, col, 2.2);
        u.text(String(u.count(n, stats + 0.2 + i * 0.1, 0.8)), sx + 16, Y + 84, { size: 32, weight: 700 });
        u.text(label, sx + 16, Y + 114, { size: 16, color: u.colors.muted });
      });
      u.eyebrow('AI workflows', X + 30, Y + 162);
      const wf = [['inbox', 'Tag the inbox', '#7048e8'], ['hash', 'Clean up tags', RED], ['copy', 'Find duplicates', '#e8590c'], ['list', 'Build an index', '#1c7ed6']];
      const ww = (W - 56 - 12) / 2;
      wf.forEach(([ic, t, col], i) => {
        const wx = X + 28 + (i % 2) * (ww + 12), wy = Y + 184 + Math.floor(i / 2) * 84;
        const hot = i === 2 && s.t > flows + 0.2;
        const p = i === 2 ? u.press(flows + 0.6) : 0;
        u.card(wx, wy + p * 2, ww, 72, { r: 14, fill: hot ? TINT : ROW, shadow: false, border: hot ? RED : u.colors.line, borderWidth: 1.5 });
        u.card(wx + 14, wy + 18 + p * 2, 36, 36, { r: 9, fill: col + '22', shadow: false, border: false });
        u.icon(ic, wx + 32, wy + 36 + p * 2, 18, col, 2.2);
        u.text(t, wx + 62, wy + 37 + p * 2, { size: 20, weight: 600 });
      });
      u.eyebrow('Tags', X + 30, Y + 376);
      const tg = [['work', 42, 0], ['meetings', 18, 1], ['product', 23, 0], ['ideas', 11, 0], ['journal', 30, 0], ['daily', 27, 1]];
      tg.forEach(([t, n, depth], i) => {
        const ty = Y + 396 + i * 50;
        const hover = t === 'ideas' && s.between(tags - 0.2, flows - 0.6);
        u.card(X + 28, ty, W - 56, 44, { r: 9, fill: hover ? ROW : 'rgba(0,0,0,0)', shadow: false, border: false });
        u.icon(depth ? 'corner-down-right' : 'hash', X + 52 + depth * 24, ty + 22, 16, depth ? u.colors.faint : RED, 2.2);
        u.text(t, X + 74 + depth * 24, ty + 23, { size: 20, weight: depth ? 400 : 500 });
        if (hover) {
          u.icon('sparkles', X + W - 176, ty + 22, 17, u.colors.muted, 2);
          u.icon('pencil', X + W - 140, ty + 22, 17, u.colors.muted, 2);
          u.icon('trash-2', X + W - 104, ty + 22, 17, '#e03131', 2);
        }
        u.card(X + W - 82, ty + 9, 50, 26, { r: 13, fill: ROW, shadow: false, border: false });
        u.text(String(n), X + W - 57, ty + 23, { size: 16, align: 'center', color: u.colors.muted });
      });
    });
    // The rename sheet.
    u.modal(760, 360, 520, 300, { at: renameAt, out: flows - 0.5 }, (x, y, w) => {
      u.text('Rename #ideas', x + 36, y + 56, { size: 28, weight: 700 });
      u.input(x + 36, y + 96, w - 72, 56, { value: u.typed('product/ideas', renameAt + 0.4, 18, { gain: 0.25 }), focus: 1, caret: true });
      u.text('Applies to 11 note(s) and nested tags.', x + 36, y + 186, { size: 18, color: u.colors.muted });
      u.button('Cancel', x + w - 290, y + 224, 120, 50, { variant: 'secondary' });
      u.button('Rename', x + w - 156, y + 224, 120, 50, { press: u.press(flows - 0.8) });
    });
    u.cursor([
      { at: 0.4, x: 1500, y: 1000 },
      { at: tags - 0.6, x: PX + PW - 140, y: PY + 96 + 396 + 3 * 50 + 22 },
      { at: tags + 0.6, click: true },
      { at: flows - 1.4, x: 1124 - 80, y: 360 + 248 },
      { at: flows - 0.8, click: true },
      { at: flows, x: PX + 28 + 150, y: PY + 96 + 184 + 84 + 36 },
      { at: flows + 0.6, click: true },
    ]);
  },

  // ---------------------------------------------------------------- safety
  safety(s) {
    const ro = s.time('#readonly'), auto = s.time('#auto'), scope = s.time('#scope'), local = s.time('#local');
    const u = stage(s);
    side(s, u, 'Safe *by default*', null, { y: 250, size: 76 });
    const sel = s.t > scope - 0.6 ? 1 : s.t > auto - 0.1 ? 3 : s.t > ro - 0.1 ? 0 : 1;
    app(s, u, 'Agent', (X, Y, W, H) => {
      u.eyebrow('Agent · Approvals', X + 30, Y + 40);
      const pol = [
        ['Read-only', 'The agent can search and read, never change notes.'],
        ['Ask before changes', 'Every create, edit or tag change shows an approval card.'],
        ['Auto-approve edits', 'Creates and edits run straight away; deletes still ask.'],
        ['Full auto', 'Everything runs without asking. Use with care.'],
      ];
      pol.forEach(([t, d], i) => {
        const py = Y + 64 + i * 96;
        u.card(X + 28, py, W - 56, 84, { r: 14, fill: i === sel ? TINT : ROW, shadow: false, border: i === sel ? RED : false, borderWidth: 1.5 });
        u.radio(X + 60, py + 30, i === sel ? 1 : 0);
        u.text(t, X + 88, py + 31, { size: 22, weight: 600 });
        u.text(d, X + 88, py + 61, { size: 16.5, color: u.colors.muted });
      });
      u.eyebrow('Privacy scope', X + 30, Y + 476);
      u.text('Only tags', X + 30, Y + 524, { size: 21 });
      u.card(X + W - 300, Y + 500, 270, 48, { r: 10, fill: '#ffffff', shadow: false, border: u.colors.line });
      u.text('all notes', X + W - 284, Y + 525, { size: 19, color: u.colors.faint });
      u.text('Exclude tags', X + 30, Y + 590, { size: 21 });
      const ex = u.typed('private', scope + 0.5, 12, { gain: 0.25 });
      u.card(X + W - 300, Y + 566, 270, 48, { r: 10, fill: '#ffffff', shadow: false, border: s.t > scope ? RED : u.colors.line });
      u.text(ex || 'e.g. private, journal', X + W - 284, Y + 591, { size: 19, color: ex ? u.colors.text : u.colors.faint });
      u.para("Enforced by Bear's MCP server: the agent can't see or touch notes outside this scope.", X + 30, Y + 640, W - 60, { size: 17, color: u.colors.muted });
    }, { at: 0.2 });
    // Settings shows under the gear; mark it.
    // What it runs on.
    [['terminal', 'bearcli', "Bear's official command line tool and MCP server"], ['sparkles', 'Claude Code', 'Uses the login you already have']].forEach(([ic, t, d], i) => {
      u.panel(150, 380 + i * 150, 820, 126, { at: local + i * 0.5, r: 20, lift: 0.6, rise: 16 }, () => {
        u.card(176, 410 + i * 150, 66, 66, { r: 16, fill: TINT, shadow: false, border: false });
        u.icon(ic, 209, 443 + i * 150, 30, RED, 2.2);
        u.text(t, 268, 426 + i * 150, { size: 30, weight: 600, font: i === 0 ? 'mono' : undefined });
        u.text(d, 268, 466 + i * 150, { size: 22, color: u.colors.muted });
      });
    });
    u.cursor([
      { at: 0.4, x: 1500, y: 1000 },
      { at: ro - 0.6, x: PX + 70, y: PY + 96 + 64 + 30 },
      { at: ro, click: true },
      { at: auto - 0.6, x: PX + 70, y: PY + 96 + 64 + 3 * 96 + 30 },
      { at: auto, click: true },
      { at: scope - 0.6, x: PX + 70, y: PY + 96 + 64 + 96 + 30 },
      { at: scope - 0.3, click: true },
      { at: scope + 0.2, x: PX + PW - 160, y: PY + 96 + 590 },
      { at: scope + 0.4, click: true },
    ], { out: local });
  },

  // ---------------------------------------------------------------- outro
  outro(s) {
    const install = s.time('#install'), repo = s.time('#repo');
    const u = stage(s);
    s.terminal([
      { cmd: 'git clone https://github.com/buwaneka-halpage/bear-agent', at: install + 0.2 },
      { cmd: 'cd bear-agent', at: install + 1.5 },
      { cmd: './scripts/setup-claude.sh', at: install + 2.1 },
      { out: '✓ MCP server "bear" registered', at: install + 2.9, color: 'green' },
      { cmd: './scripts/build-app.sh --open', at: install + 3.2 },
      { out: '✓ Installed ~/Applications/Bear Agent.app', at: install + 4.2, color: 'green' },
    ], { x: 620, y: 520, w: 1000, size: 22, cps: 48, title: 'Terminal', at: install });
    s.image('assets/icon.png', { x: 1530, y: 330, w: 170, frame: 'none', shadow: false, at: repo });
    u.headline('Bear Agent', 1530, 500, { size: 92, at: repo + 0.2 });
    u.text('github.com/buwaneka-halpage/bear-agent', 1530, 580, { size: 24, align: 'center', font: 'mono', color: RED, alpha: s.p(repo + 0.6, 0.5) });
    u.text('Open source · MIT', 1530, 630, { size: 24, align: 'center', color: u.colors.muted, alpha: s.p(repo + 0.8, 0.5) });
    u.text('macOS 26 · Bear 2.8+ · Claude Code', 1530, 680, { size: 24, align: 'center', color: u.colors.muted, alpha: s.p(repo + 1, 0.5) });
    const chips = [['pen-line', 'Writes', 'writes'], ['search', 'Finds', 'finds'], ['folder-tree', 'Organizes', 'organizes'], ['hand', 'Asks first', 'asks']];
    let cx = 1460 - 365;
    chips.forEach(([ic, t, at]) => {
      const w = u.measure(t, 24, 600) + 78;
      const x0 = cx;
      u.pop(at, x0 + w / 2, 790, () => {
        u.card(x0, 762, w, 56, { r: 28, lift: 0.5 });
        u.icon(ic, x0 + 32, 790, 22, RED, 2.2);
        u.text(t, x0 + 54, 791, { size: 24, weight: 600 });
      }, { sfx: 'pop' });
      cx += w + 12;
    });
  },
};
