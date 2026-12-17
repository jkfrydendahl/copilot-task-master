import { readFile, writeFile } from 'node:fs/promises';
import { buffer } from 'node:stream/consumers';
import { PDFDocument } from 'pdfkit';

const [inputPath, outputPath] = process.argv.slice(2);
if (!inputPath || !outputPath) {
  throw new Error('Usage: node model-recommendation-brief.mjs <brief-input.json> <brief.pdf>');
}

const brief = JSON.parse((await readFile(inputPath, 'utf8')).replace(/^\uFEFF/, ''));
if (!Array.isArray(brief?.profiles) || !brief.profiles.length || !Array.isArray(brief.sharedSources)) {
  throw new Error('The Model recommendation brief requires task profiles and shared sources.');
}

function requireText(value, field) {
  if (typeof value !== 'string' || !value.trim()) {
    throw new Error(`Missing ${field} in Model recommendation brief input.`);
  }
  return value;
}

function citation(source) {
  const text = requireText(source.label, 'source label');
  const link = requireText(source.url, `URL for ${text}`);
  const url = URL.parse(link);
  if (url?.protocol !== 'https:' || url.username || url.password) {
    throw new Error(`Expected a public HTTPS URL for ${text}.`);
  }
  return { text, link };
}

const title = 'Model recommendation brief';
const margin = 36;
const doc = new PDFDocument({ size: 'A4', margin, info: { Title: title } });
const overflow = 'The Model recommendation brief does not fit on one PDF page.';
doc.on('pageAdded', () => { throw new Error(overflow); });
const pageWidth = doc.page.width - 2 * margin;
const pageBottom = doc.page.height - margin;
const columns = [270, 122, pageWidth - 392];
const styles = { ink: '#172033', link: '#1552A1', rule: '#CED5DE' };

doc.font('Helvetica-Bold').fontSize(24).fillColor(styles.ink).text(title, margin, margin);
let y = doc.y + 12;

function setTextStyle({ bold, link }) {
  doc.font(bold ? 'Helvetica-Bold' : 'Helvetica').fontSize(10).fillColor(link ? styles.link : styles.ink);
}

function drawRow(cells, widths = columns) {
  const padding = 7;
  const options = widths.map((width) => ({ width: width - 10, lineBreak: 'whitespace' }));
  const lineHeights = cells.map((cell, index) => cell.map((line) => {
    setTextStyle(line);
    return doc.heightOfString(line.text, options[index]);
  }));
  const height = Math.max(...lineHeights.map((cell) => cell.reduce((sum, line) => sum + line, 0))) + 2 * padding;
  if (y + height > pageBottom) throw new Error(overflow);

  let x = margin;
  cells.forEach((cell, index) => {
    let top = y + padding;
    cell.forEach((line, lineIndex) => {
      setTextStyle(line);
      doc.text(line.text, x, top, { ...options[index], ...(line.link ? { link: line.link, underline: true } : {}) });
      top += lineHeights[index][lineIndex];
    });
    x += widths[index];
  });
  y += height;
}

function drawRule() {
  doc.lineWidth(0.5).strokeColor(styles.rule).moveTo(margin, y).lineTo(margin + pageWidth, y).stroke();
}

drawRow(['Task profile', 'Model', 'Sources'].map((text) => [{ text, bold: true }]));
for (const profile of brief.profiles) {
  const label = requireText(profile.label, 'task profile label');
  const description = requireText(profile.description, `description for ${label}`);
  const model = profile.model === null ? 'No recommendation' : requireText(profile.model, `model for ${label}`);
  const sources = profile.sources.map(citation);
  if (profile.fallback) sources.unshift({ text: 'Launcher fallback' });
  drawRule();
  drawRow([
    [{ text: label, bold: true }, { text: description }],
    [{ text: model, bold: profile.model !== null }],
    sources.length ? sources : [{ text: '-' }],
  ]);
}
if (brief.sharedSources.length) {
  drawRule();
  drawRow([[{ text: 'Shared sources', bold: true }, ...brief.sharedSources.map(citation)]], [pageWidth]);
}

const pdf = buffer(doc);
doc.end();
await writeFile(outputPath, await pdf, { flag: 'wx' });
