export const PASSPORT_SPEC = {
  photoWidthMm: 35,
  photoHeightMm: 45,
  gapXMm: 3.5,
  gapYMm: 4,
  pageMarginMm: 10,
  columns: 5,
  rows: 5,
  maxPerPage: 25,
} as const;

/** Splits a total photo count into per-page counts (max 25 per A4 sheet). */
export function paginatePhotos(totalCount: number): number[] {
  const safeCount = Math.max(1, Math.floor(totalCount));
  const pages: number[] = [];
  let remaining = safeCount;

  while (remaining > 0) {
    const onThisPage = Math.min(remaining, PASSPORT_SPEC.maxPerPage);
    pages.push(onThisPage);
    remaining -= onThisPage;
  }

  return pages;
}

/**
 * Generates A4 print-ready HTML with exact 35x45 mm cells and cut guidelines.
 * Even a single photo gets full cut borders and corner crop marks.
 */
export function buildPrintHtml(imageDataUri: string, totalCount: number): string {
  const pages = paginatePhotos(totalCount);

  const pagesHtml = pages
    .map((countOnPage, pageIndex) => {
      const cells = Array.from({ length: countOnPage }, () => {
        return `
          <div class="cell">
            <img src="${imageDataUri}" alt="Passport Photo" />
            <span class="mark tl"></span>
            <span class="mark tr"></span>
            <span class="mark bl"></span>
            <span class="mark br"></span>
          </div>
        `;
      }).join('');

      const isLast = pageIndex === pages.length - 1;
      return `<div class="page${isLast ? '' : ' page-break'}"><div class="grid">${cells}</div></div>`;
    })
    .join('');

  return `<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8" />
  <style>
    @page {
      size: A4 portrait;
      margin: ${PASSPORT_SPEC.pageMarginMm}mm;
    }
    * {
      box-sizing: border-box;
      margin: 0;
      padding: 0;
    }
    html, body {
      width: 100%;
      background: #ffffff;
      -webkit-print-color-adjust: exact;
      print-color-adjust: exact;
    }
    .page {
      width: 100%;
    }
    .page-break {
      page-break-after: always;
      break-after: page;
    }
    .grid {
      display: flex;
      flex-wrap: wrap;
      gap: ${PASSPORT_SPEC.gapYMm}mm ${PASSPORT_SPEC.gapXMm}mm;
      align-items: flex-start;
      justify-content: flex-start;
    }
    .cell {
      position: relative;
      width: ${PASSPORT_SPEC.photoWidthMm}mm;
      height: ${PASSPORT_SPEC.photoHeightMm}mm;
      outline: 0.25mm dashed #888888;
      background: #ffffff;
      overflow: visible;
    }
    .cell img {
      display: block;
      width: ${PASSPORT_SPEC.photoWidthMm}mm;
      height: ${PASSPORT_SPEC.photoHeightMm}mm;
      object-fit: cover;
    }
    .mark {
      position: absolute;
      width: 2.2mm;
      height: 2.2mm;
      pointer-events: none;
    }
    .tl { top: -1.2mm; left: -1.2mm; border-top: 0.3mm solid #222222; border-left: 0.3mm solid #222222; }
    .tr { top: -1.2mm; right: -1.2mm; border-top: 0.3mm solid #222222; border-right: 0.3mm solid #222222; }
    .bl { bottom: -1.2mm; left: -1.2mm; border-bottom: 0.3mm solid #222222; border-left: 0.3mm solid #222222; }
    .br { bottom: -1.2mm; right: -1.2mm; border-bottom: 0.3mm solid #222222; border-right: 0.3mm solid #222222; }
  </style>
</head>
<body>
  ${pagesHtml}
</body>
</html>`;
}
