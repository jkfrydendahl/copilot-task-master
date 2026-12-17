import { readFile } from 'node:fs/promises';
import { getDocumentProxy } from 'unpdf';

const pdf = await getDocumentProxy(new Uint8Array(await readFile(process.argv[2])), { verbosity: 0 });
try {
  const page = await pdf.getPage(1);
  const content = await page.getTextContent();
  const annotations = await page.getAnnotations();
  console.log(JSON.stringify({
    pages: pdf.numPages,
    text: content.items.map((item) => item.str ?? '').join(' ').replace(/\s+/g, ' ').trim(),
    links: annotations.filter((item) => item.subtype === 'Link' && item.url).map((item) => item.url),
  }));
} finally {
  await pdf.loadingTask.destroy();
}
