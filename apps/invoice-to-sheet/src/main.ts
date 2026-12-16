import './styles.css';
import { appConfig } from './config';
import { recordsToCsv } from './export/csv';
import { DISCLAIMER, PRIVACY_NOTICE } from './legal';
import { verifyLicense } from './license/verify';
import { clearStoredLicense, loadProState, readStoredLicense, storeLicense } from './license/store';
import { parseDocument } from './parse';
import type { LicensePayload } from './license/verify';
import type { ParsedDocument } from './types';

const MAX_FILE_MB = 20;
const MAX_BATCH = 20;

interface Failure {
  fileName: string;
  message: string;
}

const state: {
  docs: ParsedDocument[];
  failures: Failure[];
  pro: boolean;
  payload?: LicensePayload;
  busy: boolean;
} = { docs: [], failures: [], pro: false, busy: false };

function mustGet<T extends HTMLElement>(id: string): T {
  const node = document.getElementById(id);
  if (!node) throw new Error(`缺少页面元素 #${id}`);
  return node as T;
}

function el<K extends keyof HTMLElementTagNameMap>(
  tag: K,
  className?: string,
  text?: string,
): HTMLElementTagNameMap[K] {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined) node.textContent = text;
  return node;
}

const fileInput = mustGet<HTMLInputElement>('file-input');
const dropzone = mustGet<HTMLElement>('dropzone');
const sampleBtn = mustGet<HTMLButtonElement>('sample-btn');
const toolbar = mustGet<HTMLElement>('toolbar');
const summary = mustGet<HTMLElement>('summary');
const statusEl = mustGet<HTMLElement>('status');
const results = mustGet<HTMLElement>('results');
const proBadge = mustGet<HTMLElement>('pro-badge');
const licenseBtn = mustGet<HTMLButtonElement>('license-btn');
const exportCsvBtn = mustGet<HTMLButtonElement>('export-csv');
const exportXlsxBtn = mustGet<HTMLButtonElement>('export-xlsx');
const clearBtn = mustGet<HTMLButtonElement>('clear-btn');
const clearLicenseBtn = mustGet<HTMLButtonElement>('clear-license');
const buyLink = mustGet<HTMLAnchorElement>('buy-link');
const dialog = mustGet<HTMLDialogElement>('license-dialog');
const licenseInput = mustGet<HTMLTextAreaElement>('license-input');
const licenseStatus = mustGet<HTMLElement>('license-status');
const licenseBuy = mustGet<HTMLElement>('license-buy');
const licenseSubmit = mustGet<HTMLButtonElement>('license-submit');
const legalBody = mustGet<HTMLElement>('legal-body');

function setStatus(message: string, kind: 'info' | 'error' = 'info'): void {
  statusEl.textContent = message;
  statusEl.classList.toggle('is-error', kind === 'error');
}

function money(value: number): string {
  return new Intl.NumberFormat('zh-CN', {
    style: 'currency',
    currency: 'CNY',
    minimumFractionDigits: 2,
  }).format(value);
}

function stamp(): string {
  const now = new Date();
  const pad = (n: number) => String(n).padStart(2, '0');
  return `${now.getFullYear()}${pad(now.getMonth() + 1)}${pad(now.getDate())}-${pad(now.getHours())}${pad(now.getMinutes())}`;
}

function download(blob: Blob, fileName: string): void {
  const url = URL.createObjectURL(blob);
  const anchor = el('a');
  anchor.href = url;
  anchor.download = fileName;
  document.body.append(anchor);
  anchor.click();
  anchor.remove();
  window.setTimeout(() => URL.revokeObjectURL(url), 1000);
}

function kindLabel(doc: ParsedDocument): string {
  if (doc.kind === 'invoice') return '发票';
  if (doc.kind === 'receipt') return '收据';
  return '未识别';
}

function renderPro(): void {
  proBadge.textContent = state.pro
    ? state.payload?.exp
      ? `Pro · 至 ${state.payload.exp}`
      : 'Pro · 永久'
    : '免费版';
  proBadge.classList.toggle('badge-pro', state.pro);
  licenseBtn.textContent = state.pro ? 'License 信息' : '激活 Pro';
  clearLicenseBtn.hidden = !readStoredLicense();
}

function renderCard(doc: ParsedDocument): HTMLElement {
  const card = el('article', 'card');
  const head = el('div', 'card-head');
  head.append(el('h3', 'card-title', doc.fileName));

  const typeChip = el('span', 'chip', doc.invoiceType ?? kindLabel(doc));
  head.append(typeChip);

  const confidence = Math.round(doc.confidence * 100);
  head.append(
    el('span', `chip ${confidence >= 80 ? 'chip-ok' : 'chip-low'}`, `字段置信度 ${confidence}%`),
  );
  card.append(head);

  const rows: [string, string | undefined][] = [
    ['票据类型', doc.invoiceType ?? kindLabel(doc)],
    ['票据号码', doc.number],
    ['开票日期', doc.date],
    ['购买方/付款方', doc.buyerName],
    ['购买方税号', doc.buyerTaxId],
    ['销售方/收款方', doc.sellerName],
    ['销售方税号', doc.sellerTaxId],
    ['金额(不含税)', doc.amountExclTax === undefined ? undefined : money(doc.amountExclTax)],
    ['税额', doc.taxAmount === undefined ? undefined : money(doc.taxAmount)],
    ['价税合计', doc.totalAmount === undefined ? undefined : money(doc.totalAmount)],
    ['大写金额', doc.totalInWords],
    ['收款人', doc.payee],
    ['页数', String(doc.pageCount)],
  ];

  const dl = el('dl', 'fields');
  for (const [label, value] of rows) {
    if (!value) continue;
    const row = el('div');
    row.append(el('dt', undefined, label), el('dd', undefined, value));
    dl.append(row);
  }
  if (dl.childElementCount > 0) card.append(dl);

  if (doc.items.length > 0) {
    const wrap = el('div', 'items-wrap');
    const table = el('table', 'items');
    const thead = el('thead');
    const headRow = el('tr');
    for (const header of ['项目名称', '规格型号', '单位', '数量', '单价', '金额', '税率', '税额']) {
      headRow.append(el('th', header === '数量' || header === '单价' || header === '金额' || header === '税额' ? 'num' : undefined, header));
    }
    thead.append(headRow);
    const tbody = el('tbody');
    for (const item of doc.items) {
      const row = el('tr');
      row.append(
        el('td', undefined, item.name),
        el('td', undefined, item.spec ?? ''),
        el('td', undefined, item.unit ?? ''),
        el('td', 'num', item.quantity === undefined ? '' : String(item.quantity)),
        el('td', 'num', item.unitPrice === undefined ? '' : item.unitPrice.toFixed(2)),
        el('td', 'num', item.amount === undefined ? '' : item.amount.toFixed(2)),
        el('td', 'num', item.taxRate ?? ''),
        el('td', 'num', item.taxAmount === undefined ? '' : item.taxAmount.toFixed(2)),
      );
      tbody.append(row);
    }
    table.append(thead, tbody);
    wrap.append(table);
    card.append(wrap);
  }

  if (doc.warnings.length > 0) {
    const list = el('ul', 'warnings');
    for (const warning of doc.warnings) list.append(el('li', undefined, warning));
    card.append(list);
  }

  card.append(el('p', 'card-note', '以上结果仅在本页内存中，未上传、未保存；请与原始票据核对后使用。'));
  return card;
}

function renderFailure(failure: Failure): HTMLElement {
  const card = el('article', 'card card-error');
  const head = el('div', 'card-head');
  head.append(el('h3', 'card-title', failure.fileName), el('span', 'chip', '解析失败'));
  card.append(head);
  const list = el('ul', 'warnings');
  list.append(el('li', undefined, failure.message));
  card.append(list);
  return card;
}

function render(): void {
  results.replaceChildren();
  for (const doc of state.docs) results.append(renderCard(doc));
  for (const failure of state.failures) results.append(renderFailure(failure));

  const hasAnything = state.docs.length > 0 || state.failures.length > 0;
  toolbar.hidden = !hasAnything;
  const parts = [`已解析 ${state.docs.length} 个文件`];
  if (state.failures.length > 0) parts.push(`${state.failures.length} 个失败`);
  if (!state.pro && state.docs.length >= 1) parts.push('免费版：单文件 + CSV');
  summary.textContent = parts.join(' · ');

  const exportable = state.docs.length > 0;
  exportCsvBtn.disabled = !exportable;
  exportXlsxBtn.disabled = !exportable;
  clearBtn.disabled = !hasAnything;
}

async function handleFiles(fileList: File[]): Promise<void> {
  if (state.busy) return;
  const pdfs = fileList.filter((file) => file.type === 'application/pdf' || /\.pdf$/i.test(file.name));
  if (pdfs.length === 0) {
    setStatus('请选择 PDF 文件（.pdf）', 'error');
    return;
  }

  const limit = state.pro ? MAX_BATCH : 1;
  const queue = pdfs.slice(0, limit);
  if (pdfs.length > limit) {
    setStatus(
      state.pro
        ? `一次最多处理 ${MAX_BATCH} 个文件，已取前 ${limit} 个`
        : '免费版一次只处理 1 个文件；Pro 支持批量与 Excel 导出',
    );
  } else {
    setStatus('');
  }

  state.busy = true;
  dropzone.setAttribute('aria-busy', 'true');
  try {
    // pdf.js 体积较大，首次解析时才加载，保证首屏轻量。
    const { extractText } = await import('./pdf/extract');
    for (let index = 0; index < queue.length; index += 1) {
      const file = queue[index];
      if (!file) continue;
      if (file.size > MAX_FILE_MB * 1024 * 1024) {
        state.failures.push({ fileName: file.name, message: `文件超过 ${MAX_FILE_MB}MB，未处理` });
        render();
        continue;
      }
      setStatus(`正在解析 ${index + 1}/${queue.length}：${file.name}`);
      try {
        const buffer = await file.arrayBuffer();
        const extracted = await extractText(buffer, (done, total) => {
          setStatus(`正在解析 ${file.name} · 第 ${done}/${total} 页`);
        });
        state.docs.push(parseDocument(file.name, extracted));
        render();
      } catch (error) {
        state.failures.push({
          fileName: file.name,
          message: error instanceof Error ? `解析失败：${error.message}` : '解析失败',
        });
        render();
      }
    }
  } finally {
    state.busy = false;
    dropzone.removeAttribute('aria-busy');
  }

  setStatus(
    state.docs.length > 0
      ? '解析完成。结果仅在当前页面内存中，请核对后导出。'
      : '没有成功解析的文件。',
    state.docs.length > 0 ? 'info' : 'error',
  );
}

async function loadSample(): Promise<void> {
  try {
    const response = await fetch(`${import.meta.env.BASE_URL}samples/sample-invoice.pdf`);
    if (!response.ok) throw new Error(`HTTP ${response.status}`);
    const blob = await response.blob();
    await handleFiles([new File([blob], '示例-电子发票（普通发票）.pdf', { type: 'application/pdf' })]);
  } catch (error) {
    setStatus(`示例文件加载失败：${error instanceof Error ? error.message : '未知错误'}`, 'error');
  }
}

function openLicenseDialog(message?: string): void {
  const stored = readStoredLicense();
  if (stored && !licenseInput.value) licenseInput.value = stored;
  licenseStatus.textContent = message ?? '';
  licenseStatus.className = 'dialog-status';
  if (appConfig.proUrl) {
    licenseBuy.hidden = false;
    const link = el('a');
    link.href = appConfig.proUrl;
    link.target = '_blank';
    link.rel = 'noopener';
    link.textContent = '爱发电商品页';
    licenseBuy.replaceChildren(
      el('span', undefined, '还没有 License？前往 '),
      link,
      document.createTextNode(' 购买（人工发放，非自动扣款）。'),
    );
  } else {
    licenseBuy.hidden = true;
  }
  if (!appConfig.licensePublicKey) {
    licenseStatus.textContent = '本构建未配置 License 公钥（VITE_LICENSE_PUBKEY），Pro 校验不可用。';
    licenseStatus.className = 'dialog-status is-error';
  }
  dialog.showModal();
  licenseInput.focus();
}

async function activate(): Promise<void> {
  const code = licenseInput.value.trim();
  if (!code) {
    licenseStatus.textContent = '请先粘贴 License 码';
    licenseStatus.className = 'dialog-status is-error';
    return;
  }
  licenseSubmit.disabled = true;
  try {
    const result = await verifyLicense(code, appConfig.licensePublicKey);
    if (!result.ok || !result.payload) {
      licenseStatus.textContent = result.reason ?? '校验失败';
      licenseStatus.className = 'dialog-status is-error';
      return;
    }
    storeLicense(code);
    state.pro = true;
    state.payload = result.payload;
    renderPro();
    render();
    licenseStatus.textContent = `已激活：${result.payload.lic}${result.payload.exp ? ` · 有效期至 ${result.payload.exp}` : ' · 永久'}`;
    licenseStatus.className = 'dialog-status is-ok';
    window.setTimeout(() => dialog.close(), 900);
  } finally {
    licenseSubmit.disabled = false;
  }
}

function wireEvents(): void {
  dropzone.addEventListener('click', () => fileInput.click());
  dropzone.addEventListener('keydown', (event) => {
    if (event.key === 'Enter' || event.key === ' ') {
      event.preventDefault();
      fileInput.click();
    }
  });
  sampleBtn.addEventListener('click', (event) => {
    event.stopPropagation();
    void loadSample();
  });
  fileInput.addEventListener('change', () => {
    const files = Array.from(fileInput.files ?? []);
    fileInput.value = '';
    void handleFiles(files);
  });

  for (const type of ['dragenter', 'dragover'] as const) {
    dropzone.addEventListener(type, (event) => {
      event.preventDefault();
      dropzone.classList.add('is-over');
    });
  }
  for (const type of ['dragleave', 'drop'] as const) {
    dropzone.addEventListener(type, (event) => {
      event.preventDefault();
      dropzone.classList.remove('is-over');
    });
  }
  dropzone.addEventListener('drop', (event) => {
    const files = Array.from(event.dataTransfer?.files ?? []);
    if (files.length > 0) void handleFiles(files);
  });

  exportCsvBtn.addEventListener('click', () => {
    if (state.docs.length === 0) return;
    const csv = recordsToCsv(state.docs);
    download(new Blob([csv], { type: 'text/csv;charset=utf-8' }), `发票转表_${stamp()}.csv`);
    setStatus(`已导出 ${state.docs.length} 条记录（CSV）`);
  });

  exportXlsxBtn.addEventListener('click', () => {
    if (state.docs.length === 0) return;
    if (!state.pro) {
      openLicenseDialog('导出 Excel 是 Pro 功能：粘贴 License 码即可离线激活。');
      return;
    }
    void import('./export/xlsx')
      .then(({ recordsToXlsx }) => {
        download(recordsToXlsx(state.docs), `发票转表_${stamp()}.xlsx`);
        setStatus(`已导出 ${state.docs.length} 条记录（Excel，含明细表）`);
      })
      .catch((error: unknown) => {
        setStatus(`导出失败：${error instanceof Error ? error.message : '未知错误'}`, 'error');
      });
  });

  clearBtn.addEventListener('click', () => {
    state.docs = [];
    state.failures = [];
    results.replaceChildren();
    render();
    setStatus('已清空当前结果（原始文件从未被保存）');
  });

  licenseBtn.addEventListener('click', () => {
    openLicenseDialog(
      state.pro
        ? `当前 License：${state.payload?.lic ?? '-'}${state.payload?.exp ? ` · 至 ${state.payload.exp}` : ' · 永久'}`
        : undefined,
    );
  });
  licenseSubmit.addEventListener('click', () => void activate());
  licenseInput.addEventListener('keydown', (event) => {
    if ((event.metaKey || event.ctrlKey) && event.key === 'Enter') void activate();
  });
  dialog.querySelector('[data-close-dialog]')?.addEventListener('click', () => dialog.close());

  clearLicenseBtn.addEventListener('click', () => {
    clearStoredLicense();
    state.pro = false;
    state.payload = undefined;
    licenseInput.value = '';
    renderPro();
    render();
    setStatus('已清除本机保存的 License 码');
  });
}

function renderLegal(): void {
  for (const [title, body] of [
    ['隐私声明', PRIVACY_NOTICE],
    ['免责声明', DISCLAIMER],
  ] as const) {
    legalBody.append(el('h3', undefined, title));
    for (const paragraph of body.split('\n\n')) {
      legalBody.append(el('p', undefined, paragraph));
    }
  }
}

async function init(): Promise<void> {
  renderLegal();
  wireEvents();
  if (appConfig.proUrl) {
    buyLink.hidden = false;
    buyLink.href = appConfig.proUrl;
  }
  const proState = await loadProState(appConfig.licensePublicKey);
  state.pro = proState.active;
  state.payload = proState.payload;
  renderPro();
  render();
  if (proState.reason) {
    setStatus(`本机保存的 License 已失效：${proState.reason}`, 'error');
  }
}

void init();
