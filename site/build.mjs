// Builds the website: node site/build.mjs
//   ../index.html   from page.html, with the docs taken from ../README.md
//   ../story.html   from STORY.md
//   CONTENT.md      every word on the page, to read
//   norton.js       his drawing code and his data, taken from ../norton.html
// Change the page in page.html, the docs in README.md, the cat in norton.html. Then run this again.
import { readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
const here = f => fileURLToPath(new URL(f, import.meta.url)), read = f => readFileSync(here(f), 'utf8').replace(/\r\n/g, '\n');
const stop = m => { console.error('STOP: ' + m); process.exit(1) };
const between = (s, a, b) => { const i = s.indexOf(a), j = s.indexOf(b, i + a.length); if (i < 0 || j < 0) stop(`can't find "${(i < 0 ? a : b).slice(0, 60)}"`); return s.slice(i, j) };

// ---------------------------------------------------------------- the cat
const page = read('../norton.html'), data = JSON.parse(between(page, '<script type="application/json" id="norton-data">', '</script>').replace(/^.*\n/, '')), rule = '// ' + '-'.repeat(64) + ' ';
const drawings = Object.entries(data.pose).reduce((n, [, p]) => n + p.frames, 0), facts = { movements: Object.keys(data.pose).length, drawings, wide: data.grid.w };
data.built = { head: data.built.head };
const code = [between(page, rule + 'the rig', rule + 'checks.'), between(page, rule + 'presets', rule + 'DialKit'), between(page, 'function route(', '\nconst at = ')].join('\n')
  .replace("JSON.parse(document.getElementById('norton-data').textContent)", () => JSON.stringify(data));
if (code.includes('norton-data\').text')) stop('the data did not go in');
writeFileSync(here('norton.js'), `// Made by build.mjs from norton.html. Don't edit it here.\n'use strict';\n${code}\n`);

// ---------------------------------------------------------------- icons: his own from norton.html, a few more, and GitHub's own mark (Octicons, MIT)
const ICON = { ...data.icon, windows: ['#####.#####', '#####.#####', '#####.#####', '#####.#####', '#####.#####', '...........', '#####.#####', '#####.#####', '#####.#####', '#####.#####', '#####.#####'], down: ['....###....', '....###....', '....###....', '....###....', '.#########.', '..#######..', '...#####...', '....###....', '.....#.....', '...........', '###########'], up: ['.....#.....', '....###....', '...#####...', '..#######..', '.#########.', '....###....', '....###....', '....###....', '....###....'], book: ['####...####', '#...#.#...#', '#....#....#', '#.##.#.##.#', '#....#....#', '#.##.#.##.#', '#....#....#', '####.#.####', '....###....'], words: ['###########', '#.........#', '#.######..#', '#.........#', '#.####....#', '#.........#', '###..######', '..#.#......', '..##.......'],
  screens: ['########...', '#......#...', '#......####', '#......#..#', '########..#', '...##.#...#', '..####.####', '........##.', '.......####'], size: ['####.......', '##.........', '#.#........', '#..#.......', '....#......', '.....#.....', '......#....', '.......#..#', '........#.#', '.........##', '.......####'], brush: ['.........##', '........###', '.......###.', '......###..', '.....###...', '..####.....', '.#####.....', '.#####.....', '#####......', '###........'], lock: ['...#####...', '..##...##..', '..#.....#..', '..#.....#..', '###########', '###########', '#####.#####', '#####.#####', '###########', '###########'] };
const OCTICON = 'M8 0C3.58 0 0 3.58 0 8c0 3.54 2.29 6.53 5.47 7.59.4.07.55-.17.55-.38 0-.19-.01-.82-.01-1.49-2.01.37-2.53-.49-2.69-.94-.09-.23-.48-.94-.82-1.13-.28-.15-.68-.52-.01-.53.63-.01 1.08.58 1.23.82.72 1.21 1.87.87 2.33.66.07-.52.28-.87.51-1.07-1.78-.2-3.64-.89-3.64-3.95 0-.87.31-1.59.82-2.15-.08-.2-.36-1.02.08-2.12 0 0 .67-.21 2.2.82.64-.18 1.32-.27 2-.27s1.36.09 2 .27c1.53-1.04 2.2-.82 2.2-.82.44 1.1.16 1.92.08 2.12.51.56.82 1.27.82 2.15 0 3.07-1.87 3.75-3.65 3.95.29.25.54.73.54 1.48 0 1.07-.01 1.93-.01 2.2 0 .21.15.46.55.38A8.01 8.01 0 0 0 16 8c0-4.42-3.58-8-8-8z';
const icon = (id, px, fill = 'currentColor', more = '') => { if (id === 'github') return `<svg${more} width="${11 * px}" height="${11 * px}" viewBox="0 0 16 16"><path fill="${fill}" d="${OCTICON}"/></svg>`; const r = ICON[id]; if (!r) stop(`no icon called "${id}"`); const w = r[0].length; return `<svg${more} width="${w * px}" height="${r.length * px}" viewBox="0 0 ${w} ${r.length}" shape-rendering="crispEdges"><path fill="${fill}" d="${r.map((s, y) => [...s.matchAll(/#+/g)].map(m => `M${m.index} ${y}h${m[0].length}v1h-${m[0].length}z`).join('')).join('')}"/></svg>` };
for (const id of ['windows', 'github', 'claude', 'call', 'mic', 'open', 'fish', 'paw', 'screens', 'size', 'brush', 'lock']) writeFileSync(here(`../docs/i-${id}.svg`), icon(id, 2, '#D97757', ' xmlns="http://www.w3.org/2000/svg"') + '\n');      // the same ones for the guide on GitHub, in a colour that reads on white and on black

// ---------------------------------------------------------------- the docs: README.md, topic by topic
const GET = 'Press the green **Code** button on this page, choose **Download ZIP**, and unpack it.', guide = read('../README.md'); if (!guide.includes(GET)) stop('README.md says something else about downloading now');
const readme = guide.replace(GET, 'Press **Download Norton** at the top of this page and unpack the ZIP.');
const REPO = 'https://github.com/varulverma/norton-claude-cat', SKIP = ['Why Norton exists'];      // that one is a section of the page already
const GROUPS = { 'Start here': ['Get him running', 'What you see, with or without Claude', 'Start a call', 'During a call', 'How he fits with Claude'], 'Living with him': ['Everything he does', 'Costumes', 'The icon and menu by the clock', 'More than one screen', 'Codex, Antigravity and other AI apps'], 'Change him': ['Make him yours', 'Things to try first'], 'Good to know': ["When something isn't right", 'Privacy', 'How it works', 'What has been checked, and what hasn\'t', 'Licence and credits'] };
const slug = h => h.toLowerCase().replace(/[^\w\- ]/g, '').replace(/ /g, '-');
const topics = readme.split(/^## /m).slice(1).map(t => ({ title: t.slice(0, t.indexOf('\n')).trim(), body: t.slice(t.indexOf('\n')) })).filter(t => !SKIP.includes(t.title)), known = new Set(topics.map(t => slug(t.title)));
for (const s of [...SKIP, ...Object.values(GROUPS).flat()]) if (!readme.includes('## ' + s + '\n')) stop(`README.md has no "${s}" any more`);
for (const t of topics) if (!Object.values(GROUPS).flat().includes(t.title)) stop(`"${t.title}" is in README.md but in no group here`);
const size = f => { const b = readFileSync(here('../' + f)); return f.endsWith('.gif') ? [b.readUInt16LE(6), b.readUInt16LE(8)] : [b.readUInt32BE(16), b.readUInt32BE(20)] };
const line = s => s.replace(/<img src="([^"]+)"( width="(\d+)")?/g, (_, f, __, w) => { const [W, H] = size(f); w = +w || Math.min(W, 720); return `<img loading="lazy" decoding="async" src="${f}" width="${w}" height="${Math.round(H * w / W)}"` })
  .replace(/`([^`]+)`/g, (_, c) => `<code>${c.replace(/</g, '&lt;')}</code>`).replace(/\*\*([^*]+)\*\*/g, '<b>$1</b>').replace(/(^|[\s(])\*([^*]+)\*/g, '$1<i>$2</i>')
  .replace(/\[([^\]]+)\]\(([^)]+)\)/g, (_, t, u) => u[0] === '#' ? known.has(u.slice(1)) ? `<a href="#doc-${u.slice(1)}">${t}</a>` : t : `<a href="${u.startsWith('http') ? u : `${REPO}/blob/main/${u}`}">${t}</a>`);
function html(md) { const out = [], L = md.split('\n'); let i = 0;
  while (i < L.length) { const s = L[i];
    if (!s.trim() || s.trim() === '---') { i++; continue }
    if (s.startsWith('```')) { const c = []; while (!L[++i].startsWith('```')) c.push(L[i]); i++; out.push(`<pre tabindex="0"><code>${c.join('\n').replace(/&/g, '&amp;').replace(/</g, '&lt;')}</code></pre>`); continue }
    if (s.startsWith('|')) { const rows = []; while (i < L.length && L[i].startsWith('|')) rows.push(L[i++].trim().slice(1, -1).split('|').map(c => c.trim())); const [head, , ...body] = rows;
      out.push(`<div class="table"><table>${head.some(Boolean) ? `<thead><tr>${head.map(c => c ? `<th scope="col">${line(c)}</th>` : '<td></td>').join('')}</tr></thead>` : ''}<tbody>${body.map(r => `<tr>${r.map(c => `<td>${line(c)}</td>`).join('')}</tr>`).join('')}</tbody></table></div>`); continue }
    const kind = s.startsWith('- ') ? 'ul' : /^\d+\. /.test(s) ? 'ol' : '';
    if (kind) { const items = []; while (i < L.length && (/^(- |\d+\. )/.test(L[i]) || (L[i].trim() && items.length && !/^([|<#]|```)/.test(L[i])))) { /^(- |\d+\. )/.test(L[i]) ? items.push(L[i].replace(/^(- |\d+\. )/, '')) : items[items.length - 1] += ' ' + L[i]; i++ } out.push(`<${kind}>${items.map(x => `<li>${line(x)}</li>`).join('')}</${kind}>`); continue }
    if (s.startsWith('<')) { out.push(line(s)); i++; continue }
    const p = [L[i++]]; while (i < L.length && L[i].trim() && !/^([|<]|```|- |\d+\. )/.test(L[i])) p.push(L[i++]); out.push(`<p>${line(p.join(' '))}</p>`) }
  return out.join('\n') }
const MARKS = { 'Start here': 'down', 'Living with him': 'paw', 'Change him': 'brush', 'Good to know': 'lock' }, tag = g => `<i data-icon="${MARKS[g]}" data-px="2" aria-hidden="true"></i>${g}`;
const grouped = Object.entries(GROUPS).map(([g, names]) => [g, names.map(n => topics.find(t => t.title === n))]);
const docs = grouped.map(([g, ts], n) => `<h3>${tag(g)}</h3>\n` + ts.map((t, i) => `<details id="doc-${slug(t.title)}"${n + i ? '' : ' open'}><summary><h4>${t.title}</h4></summary><div class="doc">${html(t.body)}</div></details>`).join('\n')).join('\n');
const list = grouped.map(([g, ts]) => `<p class="group">${tag(g)}</p><ul>${ts.map(t => `<li><a href="#doc-${slug(t.title)}">${t.title}</a></li>`).join('')}</ul>`).join('');

// ---------------------------------------------------------------- the page
const fill = { docs, list, ...facts }; let out = read('page.html').replace(/\{\{(\w+)\}\}/g, (_, k) => k in fill ? fill[k] : stop(`page.html asks for {{${k}}}`)).replace(/<i data-icon="([\w-]+)"( data-px="(\d)")? aria-hidden="true"><\/i>/g, (_, id, __, px) => `<i class="ic" aria-hidden="true">${icon(id, +px || 3)}</i>`);
if (/[\u2013\u2014]/.test(out.replace(/<!--[\s\S]*?-->/g, ''))) stop('a long dash got into the page');
writeFileSync(here('../index.html'), out);

// ---------------------------------------------------------------- the story: ../story.html from STORY.md
const put = s => s.replace(/\{\{(\w+)\}\}/g, (_, k) => fill[k]), [first, ...parts] = put(read('STORY.md')).split(/^## /m), about = 'It started with one phrase and became my cat. How I made Norton, what I changed my mind about, and why he is a side quest.';
const story = parts.map(t => `<h2>${t.slice(0, t.indexOf('\n')).trim()}</h2>\n<div class="doc">${html(t.slice(t.indexOf('\n')))}</div>`).join('\n').replace(/href="#doc-/g, 'href="index.html#doc-');
const head = out.slice(0, out.indexOf('</head>')).replace(/<title>.*?<\/title>/, '<title>How I made Norton</title>').replace(/(name="description" content=")[^"]*/, `$1${about}`).replace(/(og:title" content=")[^"]*/, '$1How I made Norton').replace(/(og:description" content=")[^"]*/, `$1${about}`).replace(/norton\.varulverma\.com\/">/g, 'norton.varulverma.com/story">').replace(/<script type="application[\s\S]*?<\/script>\n?/, '').replace('</script>', '; if (document.documentElement.dataset.letters) document.head.insertAdjacentHTML("beforeend", \'<link rel="stylesheet" href="https://api.fontshare.com/v2/css?f[]=clash-display@1&display=swap">\')</script>');
writeFileSync(here('../story.html'), `${head}</head>
<body>
<a class="skip" href="#story">Skip to the story</a>
${between(out, '<header id="crown">', '</header>').replace('href="#top" aria-label="Norton, back to the top"', 'href="index.html" aria-label="Norton, to his page"').replace(/<canvas.*?<\/canvas>/, '<img class="px" src="site/mark.png" width="102" height="138" alt="">').replace(/<button id="aa".*?<\/button>/, '').replace('href="#docs"', 'href="index.html#docs"')}</header>
<main id="story" class="win story"><h1>How I made Norton</h1><div class="doc">${html(first)}</div>
${story}
<p class="acts"><a class="b main" href="index.html"><span>Meet him</span></a> <a class="b" href="index.html#docs">Read the docs</a></p></main>
</body>
</html>
`);

// ---------------------------------------------------------------- every word on the page in one file, to read and correct
const plainText = s => s.replace(/<(script|style|svg)[\s\S]*?<\/\1>/g, '').replace(/\{\{(docs|list)\}\}/g, '').replace(/<section[^>]*data-say="([^"|]*)\|([^"]*)"[^>]*>/g, '\n\n---\n\n*Norton says when you tap him here:* $1. $2\n').replace(/<h([123])[^>]*>/g, (_, n) => '\n\n' + '#'.repeat(+n) + ' ').replace(/<br>/g, ' ').replace(/<li[^>]*>/g, '\n- ').replace(/<(p|dt|div|label|fieldset|legend|article)[^>]*>/g, '\n').replace(/<\/(a|button)>/g, '  ').replace(/<\/b>/g, ': ').replace(/<[^>]+>/g, '').replace(/&#x\w+;/g, '').replace(/&quot;/g, '"').replace(/&amp;/g, '&').replace(/[ \t]+/g, ' ').replace(/\n /g, '\n').replace(/: \n/g, ': ').replace(/\n{3,}/g, '\n\n').trim();
const source = put(read('page.html').replace(/\{\{(docs|list)\}\}/g, ''));
writeFileSync(here('CONTENT.md'), `# Every word on Norton's website\n\nMade by build.mjs, so changes here are lost at the next build. To change a text, edit page.html. The docs come from ../README.md, and the story from STORY.md.\n\n**Title:** ${source.match(/<title>(.*?)</)[1]}\n\n**In search results:** ${source.match(/name="description" content="([^"]*)/)[1]}\n\n${plainText(source.slice(source.indexOf('<header')))}\n`);
 console.log(`index.html ${Math.round(out.length / 1024)} KB, ${topics.length} topics, ${facts.movements} movements, ${facts.drawings} drawings`);
