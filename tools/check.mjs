// node tools/check.mjs <variant folder>: pictures into <folder>/.shots, prints every fault found
import puppeteer from 'puppeteer-core';
import { readFileSync, mkdirSync, rmSync } from 'node:fs';
import { resolve, join } from 'node:path';
import { pathToFileURL } from 'node:url';

const folder = resolve(process.argv[2]);
const page_file = join(folder, 'index.html');
const html = readFileSync(page_file, 'utf8');
const shots = join(folder, '.shots');
rmSync(shots, { recursive: true, force: true });
mkdirSync(shots, { recursive: true });
const faults = [];

const banned = [/wacca/i, /mai\s?mai/i, /—/, /seamless/i, /immersive/i, /unleash/i, /linear-gradient|radial-gradient|conic-gradient/i, /backdrop-filter/i, /text-shadow/i, /https?:\/\/(?!github\.com|xrcadeproject\.github\.io|www\.w3\.org)/i, /lorem/i];
for (const rule of banned) if (rule.test(html)) faults.push(`banned: ${rule} -> ${html.match(rule)[0]}`);
for (const link of ['https://github.com/xrcadeproject/xrcade"', 'releases/latest', 'using-xrcade.md', 'creating-cabinets.md', 'wacvr-cabinet', 'maidxr-cabinet', 'issues/new/choose', '/LICENSE'])
  if (!html.includes(link)) faults.push(`missing link: ${link}`);

const launch = () => puppeteer.launch({ executablePath: 'C:/Program Files/Google/Chrome/Application/chrome.exe', headless: true, args: ['--allow-file-access-from-files'] });
await Promise.all([1440, 1024, 768, 390].map(async width => {
  const browser = await launch();
  const page = await browser.newPage();
  page.on('pageerror', e => faults.push(`${width}: script error ${e.message}`));
  page.on('requestfailed', r => faults.push(`${width}: did not load ${r.url()}`));
  const height = width === 390 ? 844 : 900;
  await page.setViewport({ width, height, deviceScaleFactor: 1, hasTouch: width === 390, isMobile: width === 390 });
  await page.goto(pathToFileURL(page_file).href, { waitUntil: 'load' });
  await page.evaluate(() => document.fonts.ready);
  await new Promise(r => setTimeout(r, 600));
  const found = await page.evaluate(() => {
    const out = [];
    const wide = document.documentElement.scrollWidth - innerWidth;
    if (wide > 0) {
      const who = [...document.querySelectorAll('body *')].filter(e => e.getBoundingClientRect().right > innerWidth + 1).slice(0, 4).map(e => e.tagName + '.' + (e.getAttribute('class') || ''));
      out.push(`page is ${wide}px too wide: ${who.join(', ')}`);
    }
    for (const i of document.images) if (i.complete && !i.naturalWidth) out.push(`broken image ${i.src}`);
    for (const i of document.images) if (!i.hasAttribute('alt')) out.push(`no alt ${i.src}`);
    for (const e of document.querySelectorAll('h1,h2,h3,p,a,button,li,dt,dd')) {
      if (e.classList.contains('sr-only')) continue;
      const s = getComputedStyle(e);
      if (e.scrollWidth > e.clientWidth + 2 && s.display !== 'inline' && s.overflowX !== 'visible' && e.textContent.trim()) out.push(`clipped text: ${e.textContent.trim().slice(0, 40)}`);
      if (e.textContent.trim() && parseFloat(s.fontSize) < 13) out.push(`text under 13px: ${e.textContent.trim().slice(0, 40)}`);
    }
    if (document.querySelectorAll('h1').length !== 1) out.push('needs exactly one h1');
    return [...new Set(out)];
  });
  faults.push(...found.map(f => `${width}: ${f}`));
  const total = await page.evaluate(() => document.documentElement.scrollHeight);
  if (width === 1440 || width === 390) {
    const count = Math.min(Math.ceil(total / height), 12);
    for (let i = 0; i < count; i++) {
      await page.evaluate(y => window.scrollTo({ top: y, behavior: 'instant' }), i * height);
      await new Promise(r => setTimeout(r, 450));
      await page.screenshot({ path: join(shots, `${width}-${String(i + 1).padStart(2, '0')}.jpg`), type: 'jpeg', quality: 80 });
    }
  } else await page.screenshot({ path: join(shots, `${width}-01.jpg`), type: 'jpeg', quality: 80 });
  console.log(`${width}: page is ${total}px high`);
  await browser.close();
}));
console.log(faults.length ? 'FAULTS\n' + faults.join('\n') : 'NO FAULTS');
process.exitCode = faults.length ? 1 : 0;
