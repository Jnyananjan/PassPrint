import { buildPrintHtml, paginatePhotos } from './sheetLayout.ts';

function assert(cond: unknown, msg: string) {
  if (!cond) throw new Error(msg);
}

// Single photo still gets a page and full cut guidelines + corner crop marks
assert(JSON.stringify(paginatePhotos(1)) === '[1]', '1 photo = [1]');
assert(JSON.stringify(paginatePhotos(0)) === '[1]', '0 photos clamps to [1]');
assert(JSON.stringify(paginatePhotos(25)) === '[25]', '25 photos = [25]');
assert(JSON.stringify(paginatePhotos(27)) === '[25,2]', '27 photos = [25,2]');

const singleHtml = buildPrintHtml('data:image/jpeg;base64,TEST', 1);
assert(singleHtml.includes('size: A4 portrait;'), 'A4 portrait');
assert(singleHtml.includes('width: 35mm;'), '35mm width');
assert(singleHtml.includes('height: 45mm;'), '45mm height');
assert(singleHtml.includes('outline: 0.25mm dashed #888888;'), 'dashed cut border');
assert(singleHtml.includes('class="mark tl"'), 'corner crop marks');
assert(!singleHtml.includes('class="page page-break"'), 'no page break on single page');

const multiPageHtml = buildPrintHtml('data:image/jpeg;base64,TEST', 27);
assert(multiPageHtml.includes('class="page page-break"'), 'page break on multi-page');

console.log('sheetLayout checks passed');
