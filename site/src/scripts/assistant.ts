// The docs assistant, inside the search window. Under the search box, one quiet line offers to
// ask the AI about what was typed (or Shift+Enter does). Its answer appears above the search
// results, which are the pages it reads from anyway, and while it works, a hairline bar at the
// bottom of the window says what it's doing (tools/docs_assistant/server.py). Nothing else on
// the page changes.
//
// The latest question and its answer are kept in localStorage. Following a result loads a new
// page and ends the request, but the server keeps working on it, and opening search there picks
// the answer up again by its job's id from /assistant/result/<id>, which doesn't count as a new
// question. Answers are drawn from plain text with a small Markdown reader that escapes
// everything first, so nothing the model writes can become HTML of its own.

import '../styles/assistant.css';

type Source = { title: string; section: string; url: string; snippet: string };

type Exchange = {
	question: string;
	sources: Source[];
	jobId: string;
	askedAt: number;
	stages: string[];
	words: number;
	ahead: number;
	text: string;
	blocks: number;
	problems: string[] | null;
	codeProblems: string[] | null;
	error: string;
	finished: boolean;
};

type Saved = { latest: Exchange | null; readyAt: number };

const KEY = 'truedocs-assistant-search';
const ASK_ADDRESS = '/assistant/ask';
const RESULT_ADDRESS = '/assistant/result/';
const SEARCH_ADDRESS = '/assistant/search?q=';
// Pagefind matches words one by one, so a question like "how do I spawn a crate every 10
// seconds" finds pages that happen to say "how", "10", and "second". For anything that reads
// like a question, the assistant's own search (by words and meaning, without the model) puts its
// best matches above Pagefind's.
const QUESTION_WORDS = 3;
const MATCHES_DELAY_MS = 300;
const COOLDOWN_MS = 20000;
// The server forgets a job 10 minutes after it's done; past that, the answer is only what's kept.
const KEPT_MS = 30 * 60 * 1000;
const OFF_SITE = 'Ask AI only works on truedocs.studioblack.dev.';

// Where the bar sits in each stage, and how long the stage usually takes on the docs machine.
// Within a stage the bar eases toward its end and never reaches it, so it keeps moving without
// claiming more than has happened.
const STAGE_BAR: Record<string, { from: number; to: number; seconds: number }> = {
	asking: { from: 0, to: 4, seconds: 1 },
	waiting: { from: 4, to: 8, seconds: 40 },
	reading: { from: 8, to: 28, seconds: 8 },
	writing: { from: 28, to: 66, seconds: 14 },
	checking: { from: 66, to: 72, seconds: 1 },
	fixing: { from: 72, to: 96, seconds: 12 },
};
const TYPICAL_WORDS = 250;
// Where the server took out code that didn't pass, in an answer shown without its code.
const CODE_HELD_BACK = '[code held back]';

const STEP_SAID: Record<string, (exchange: Exchange) => string> = {
	asking: () => 'Asking',
	waiting: (exchange) => `Waiting for ${exchange.ahead} other question${exchange.ahead === 1 ? '' : 's'}`,
	reading: () => 'Reading the matching pages',
	writing: (exchange) => `Writing · ${exchange.words} words`,
	checking: () => 'Checking against the API',
	fixing: (exchange) => `Fixing what the check found · ${exchange.words} words`,
};

function load(): Saved {
	try {
		const saved = JSON.parse(localStorage.getItem(KEY) ?? '');
		if (saved && 'latest' in saved) {
			const fresh = saved.latest && Date.now() - saved.latest.askedAt < KEPT_MS;
			return { latest: fresh ? saved.latest : null, readyAt: saved.readyAt ?? 0 };
		}
	} catch {
		// Nothing kept yet, or something unreadable: start fresh.
	}
	return { latest: null, readyAt: 0 };
}

const state = load();

function save() {
	localStorage.setItem(KEY, JSON.stringify(state));
}

// A page going away ends its requests. That isn't a failure: the next page picks the answer up.
let leaving = false;
addEventListener('pagehide', () => {
	leaving = true;
});

// ---- Drawing an answer ----

function escaped(text: string): string {
	return text.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
}

function safeLink(address: string): string | null {
	return /^(\/|https:\/\/)/.test(address) ? address : null;
}

function inline(text: string): string {
	return text
		.replace(/`([^`]+)`/g, '<code>$1</code>')
		.replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>')
		.replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, (whole, label, address) => {
			const link = safeLink(address.replace(/&amp;/g, '&'));
			const away = link?.startsWith('https://') ? ' target="_blank" rel="noopener"' : '';
			return link ? `<a href="${escaped(link)}"${away}>${label}</a>` : whole;
		});
}

function paragraph(block: string): string {
	const lines = block.split('\n');
	if (lines.every((line) => /^\s*([-*]|\d+\.)\s/.test(line))) {
		return `<ul>${lines.map((line) => `<li>${inline(escaped(line.replace(/^\s*([-*]|\d+\.)\s/, '')))}</li>`).join('')}</ul>`;
	}
	if (block.trim() === CODE_HELD_BACK) {
		return "<p class=\"ai-quiet\">Code held back: it didn't pass the check against the API.</p>";
	}
	const heading = block.match(/^#{1,4}\s+(.*)$/);
	return heading ? `<p><strong>${inline(escaped(heading[1]))}</strong></p>` : `<p>${inline(escaped(block)).replace(/\n/g, '<br>')}</p>`;
}

// Luau colored the way the docs' own code is: comments, strings, numbers, keywords, function
// calls, and the API's globals. Each piece is escaped before it's wrapped, and the pieces between
// matches are escaped too, so code can't become HTML.
const LUAU_TOKEN =
	/(--\[(=*)\[[\s\S]*?\]\2\]|--[^\n]*)|("(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'|`(?:\\.|[^`\\])*`|\[(=*)\[[\s\S]*?\]\4\])|(\b0x[\da-fA-F_]+\b|\b\d[\d_]*(?:\.\d+)?(?:[eE][+-]?\d+)?\b)|\b(and|break|continue|do|else|elseif|end|export|false|for|function|if|in|local|nil|not|or|repeat|return|then|true|type|until|while)\b|\b([A-Za-z_]\w*)(?=\s*[({"'])|\b([A-Z]\w*)\b/g;
const TOKEN_CLASS = ['', 'ai-comment', '', 'ai-string', '', 'ai-number', 'ai-keyword', 'ai-call', 'ai-global'];

function highlighted(code: string): string {
	let html = '';
	let at = 0;
	for (const match of code.matchAll(LUAU_TOKEN)) {
		const kind = TOKEN_CLASS.findIndex((_, group) => group > 0 && TOKEN_CLASS[group] && match[group] !== undefined);
		html += escaped(code.slice(at, match.index)) + `<span class="${TOKEN_CLASS[kind]}">${escaped(match[0])}</span>`;
		at = match.index! + match[0].length;
	}
	return html + escaped(code.slice(at));
}

// A block whose first line names its file, like "-- server/main.luau", shows that as a label
// above the code instead of as its first line.
function codeBlock(part: string): string {
	const code = part.replace(/^[^\n]*\n/, '').replace(/\s+$/, '');
	const named = code.match(/^\s*--\s*((?:server|client|shared)\/[\w/]+\.luau)\s*\n/);
	const label = named ? `<div class="ai-file">${escaped(named[1])}</div>` : '';
	const body = named ? code.slice(named[0].length) : code;
	return `<div class="ai-code">${label}<pre><code>${highlighted(body)}</code></pre></div>`;
}

function rendered(text: string): string {
	return text
		.split(/```/)
		.map((part, at) => (at % 2 === 0 ? part.split(/\n{2,}/).filter((block) => block.trim()).map(paragraph).join('') : codeBlock(part)))
		.join('');
}

function whyList(problems: string[]): string {
	return `<details><summary>Why</summary><ul>${problems.map((problem) => `<li>${escaped(problem)}</li>`).join('')}</ul></details>`;
}

// The pages the answer was written from, one link each: first those it links to or names, then
// the rest of what it read, docs pages before code files.
const MOST_SOURCES = 5;

function usedBy(text: string, source: Source): number {
	const page = source.url.split('#')[0];
	if (text.includes(`](${page}`)) return 0;
	if (source.title && text.includes(source.title)) return 1;
	return source.url.startsWith('https://') ? 3 : 2;
}

function sourcesHtml(sources: Source[], text = ''): string {
	const pages = new Map<string, Source>();
	for (const source of [...sources].sort((a, b) => usedBy(text, a) - usedBy(text, b))) {
		const page = source.url.split('#')[0];
		if (safeLink(source.url) && !pages.has(page)) pages.set(page, source);
	}
	const links = [...pages.values()].slice(0, MOST_SOURCES).map((source) => {
		const away = source.url.startsWith('https://') ? ' target="_blank" rel="noopener"' : '';
		const name = source.title.split('/').pop() ?? source.title;
		return `<a href="${escaped(source.url)}"${away}>${escaped(name)}</a>`;
	});
	return links.length ? `<p class="ai-sources"><span>Sources</span>${links.join('')}</p>` : '';
}

function answerHtml(exchange: Exchange): string {
	if (exchange.error) {
		return `<p class="ai-quiet">${escaped(exchange.error)}</p>`;
	}
	if (exchange.problems) {
		return `<p class="ai-quiet">No answer passed the check against the API. The results below cover it.</p>${whyList(exchange.problems)}${sourcesHtml(exchange.sources)}`;
	}
	if (!exchange.text) {
		return '';
	}
	const code = exchange.blocks ? ' · code type-checked' : '';
	const withheld = exchange.codeProblems ? ` · ${whyList(exchange.codeProblems)}` : '';
	return `${rendered(exchange.text)}${sourcesHtml(exchange.sources, exchange.text)}<p class="ai-foot">AI answer · checked against the API${code}${withheld}</p>`;
}

// ---- What it's doing ----

const stageStarted = new WeakMap<Exchange, number>();
const barReached = new WeakMap<Exchange, number>();

function barPercent(exchange: Exchange): number {
	const stage = exchange.stages[exchange.stages.length - 1] ?? 'asking';
	const bar = STAGE_BAR[stage] ?? STAGE_BAR.asking;
	const seconds = (Date.now() - (stageStarted.get(exchange) ?? Date.now())) / 1000;
	const byTime = 1 - Math.exp(-seconds / bar.seconds);
	const byWords = stage === 'writing' || stage === 'fixing' ? Math.min(exchange.words / TYPICAL_WORDS, 1) : 0;
	const percent = bar.from + (bar.to - bar.from) * 0.95 * Math.max(byTime, byWords);
	const reached = Math.max(barReached.get(exchange) ?? 0, percent);
	barReached.set(exchange, reached);
	return reached;
}

function stepSaid(exchange: Exchange): string {
	const stage = exchange.stages[exchange.stages.length - 1] ?? 'asking';
	return (STEP_SAID[stage] ?? (() => stage))(exchange);
}

// ---- Events from the server ----

function enterStage(exchange: Exchange, stage: string) {
	if (exchange.stages[exchange.stages.length - 1] !== stage || stage === 'fixing') {
		exchange.stages.push(stage);
		stageStarted.set(exchange, Date.now());
	}
}

function apply(exchange: Exchange, event: any) {
	if (event.type === 'job') {
		exchange.jobId = event.id;
	} else if (event.type === 'sources') {
		exchange.sources = event.sources;
	} else if (event.type === 'waiting') {
		exchange.ahead = event.ahead;
		enterStage(exchange, 'waiting');
	} else if (event.type === 'progress') {
		const fresh = exchange.stages[exchange.stages.length - 1] !== event.stage;
		exchange.words = typeof event.words === 'number' ? event.words : fresh ? 0 : exchange.words;
		if (fresh) enterStage(exchange, event.stage);
	} else if (event.type === 'answer') {
		exchange.text = event.text;
		exchange.blocks = event.blocks;
		exchange.codeProblems = event.codeWithheld ? event.problems : null;
	} else if (event.type === 'withheld') {
		exchange.problems = event.problems;
	} else if (event.type === 'error') {
		exchange.error = event.message;
	} else if (event.type === 'done') {
		exchange.finished = true;
	}
}

// ---- The parts in the search window ----

const SPARKLE =
	'<svg aria-hidden="true" viewBox="0 0 24 24" width="13" height="13" fill="currentColor"><path d="M12 2l1.9 5.6L19.5 9.5l-5.6 1.9L12 17l-1.9-5.6L4.5 9.5l5.6-1.9zM19 14l.9 2.6 2.6.9-2.6.9L19 21l-.9-2.6-2.6-.9 2.6-.9z"/></svg>';

const offer = document.createElement('button');
offer.type = 'button';
offer.className = 'ai-offer';
offer.hidden = true;

const answer = document.createElement('div');
answer.className = 'ai-answer';
answer.setAttribute('aria-live', 'polite');
answer.hidden = true;

const status = document.createElement('div');
status.className = 'ai-status';
status.hidden = true;
status.innerHTML = '<span class="ai-line"><span data-bar></span></span><span class="ai-step" data-step></span>';
const bar = status.querySelector<HTMLElement>('[data-bar]')!;
const step = status.querySelector<HTMLElement>('[data-step]')!;

function searchInput(): HTMLInputElement | null {
	return document.querySelector<HTMLInputElement>('site-search input[type="search"], site-search .pagefind-ui__search-input');
}

function typed(): string {
	return searchInput()?.value.trim() ?? '';
}

function working(): boolean {
	return Boolean(state.latest && !state.latest.finished && !state.latest.error);
}

// ---- Best matches ----

const matches = document.createElement('div');
matches.className = 'ai-matches';
matches.hidden = true;
let matchesTimer = 0;
let matchesFor = '';

function matchHtml(source: Source): string {
	const away = source.url.startsWith('https://') ? ' target="_blank" rel="noopener"' : '';
	const section = source.section ? `<span class="ai-match-section"> › ${escaped(source.section)}</span>` : '';
	const snippet = source.snippet ? `<span class="ai-match-snippet">${escaped(source.snippet)}</span>` : '';
	return `<li><a href="${escaped(source.url)}"${away}><span class="ai-match-title">${escaped(source.title)}</span>${section}</a>${snippet}</li>`;
}

async function findMatches() {
	const text = typed();
	if (text.split(/\s+/).length < QUESTION_WORDS) {
		matches.hidden = true;
		matchesFor = '';
		return;
	}
	if (text === matchesFor) return;
	matchesFor = text;
	try {
		const response = await fetch(SEARCH_ADDRESS + encodeURIComponent(text));
		const found: Source[] = response.ok ? (await response.json()).results : [];
		if (text !== typed()) return;
		const links = found.filter((source) => safeLink(source.url));
		matches.innerHTML = `<p class="ai-matches-head">Best matches</p><ul>${links.map(matchHtml).join('')}</ul>`;
		matches.hidden = !links.length;
	} catch {
		matches.hidden = true;
	}
}

function drawOffer() {
	const text = typed();
	const left = Math.ceil((state.readyAt - Date.now()) / 1000);
	const shown = state.latest?.question === text && (working() || state.latest?.finished);
	offer.hidden = !text || Boolean(shown);
	offer.disabled = working() || left > 0;
	const quoted = text.length > 60 ? `${text.slice(0, 60)}…` : text;
	const after = left > 0 && !working() ? `<span class="ai-key">in ${left} s</span>` : '<kbd>⇧</kbd><kbd>↵</kbd>';
	offer.innerHTML = `${SPARKLE}<span>Ask AI about “${escaped(quoted)}”</span>${after}`;
}

function draw() {
	const latest = state.latest;
	const showsLatest = Boolean(latest) && (latest!.question === typed() || !typed());
	answer.hidden = !showsLatest || !(latest!.finished || latest!.error);
	answer.innerHTML = showsLatest ? answerHtml(latest!) : '';
	status.hidden = !working();
	if (latest && working()) {
		step.textContent = stepSaid(latest);
		bar.style.width = `${barPercent(latest).toFixed(1)}%`;
	}
	drawOffer();
	save();
}

setInterval(() => {
	if (working()) bar.style.width = `${barPercent(state.latest!).toFixed(1)}%`;
	drawOffer();
}, 250);

// ---- Asking, and picking an answer up again ----

async function follow(exchange: Exchange, response: Response) {
	const reader = response.body!.pipeThrough(new TextDecoderStream()).getReader();
	let pending = '';
	for (;;) {
		const { value, done } = await reader.read();
		if (done) break;
		const lines = (pending + value).split('\n');
		pending = lines.pop() ?? '';
		lines.filter((line) => line.trim()).forEach((line) => apply(exchange, JSON.parse(line)));
		draw();
	}
	if (leaving) return;
	if (!exchange.finished && !exchange.error) exchange.error = 'The connection dropped before the answer was done. Ask again.';
	draw();
}

async function refusal(response: Response): Promise<string> {
	const data = await response.json().catch(() => ({}));
	const seconds = typeof data.seconds === 'number' ? data.seconds : response.status === 429 ? COOLDOWN_MS / 1000 : 0;
	state.readyAt = Math.max(state.readyAt, Date.now() + seconds * 1000);
	if (typeof data.message === 'string') return data.message;
	return response.status === 404 || response.status === 405 ? OFF_SITE : "Ask AI isn't answering right now. Try again in a minute.";
}

function fresh(question: string): Exchange {
	return { question, sources: [], jobId: '', askedAt: Date.now(), stages: ['asking'], words: 0, ahead: 0, text: '', blocks: 0, problems: null, codeProblems: null, error: '', finished: false };
}

async function ask(question: string) {
	const exchange = fresh(question);
	state.latest = exchange;
	state.readyAt = Date.now() + COOLDOWN_MS;
	stageStarted.set(exchange, Date.now());
	draw();
	try {
		const body = JSON.stringify({ question, history: [] });
		const response = await fetch(ASK_ADDRESS, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body });
		if (!response.ok) {
			exchange.error = await refusal(response);
			return draw();
		}
		await follow(exchange, response);
	} catch {
		if (leaving) return;
		exchange.error = exchange.jobId ? 'The connection dropped before the answer was done. Ask again.' : OFF_SITE;
		draw();
	}
}

// The answer that was still coming when the last page closed: its events again from the start,
// which puts everything back as it was.
async function resume(exchange: Exchange) {
	if (!exchange.jobId) {
		exchange.error = 'The question was interrupted before it reached Ask AI. Ask again.';
		return draw();
	}
	Object.assign(exchange, { ...fresh(exchange.question), jobId: exchange.jobId, askedAt: exchange.askedAt });
	stageStarted.set(exchange, Date.now());
	try {
		const response = await fetch(RESULT_ADDRESS + exchange.jobId);
		if (!response.ok) {
			exchange.error = 'That answer is gone. Ask again.';
			return draw();
		}
		await follow(exchange, response);
	} catch {
		if (leaving) return;
		exchange.error = "Ask AI isn't answering right now. Try again in a minute.";
		draw();
	}
}

function askTyped() {
	const text = typed();
	if (text && !offer.disabled) ask(text);
}

// ---- Fitting into the search window ----

offer.addEventListener('click', askTyped);

document.addEventListener(
	'keydown',
	(event) => {
		if (event.key === 'Enter' && event.shiftKey && (event.target as Element | null)?.closest('site-search')) {
			event.preventDefault();
			event.stopPropagation();
			askTyped();
		}
	},
	true,
);

document.addEventListener('input', (event) => {
	if (!(event.target as Element | null)?.closest('site-search')) return;
	draw();
	clearTimeout(matchesTimer);
	matchesTimer = setTimeout(findMatches, MATCHES_DELAY_MS);
});

// Opening search on a page after asking shows the question again, so its results and answer come
// back together.
function restoreQuestion() {
	const input = searchInput();
	if (!input || input.value || !state.latest) return;
	input.value = state.latest.question;
	input.dispatchEvent(new Event('input', { bubbles: true }));
}

// Under the search box, above the results: Pagefind draws its form when search first opens, and
// its results after, so the two parts are put back in place whenever it changes.
function placeUnderSearchBox(container: Element) {
	const form = container.querySelector('form.pagefind-ui__form');
	const after = form?.querySelector('.pagefind-ui__search-clear') ?? form?.querySelector('input');
	if (after && after.nextElementSibling !== offer) after.after(offer, answer, matches);
}

function placeInSearch(search: Element) {
	const container = search.querySelector('.search-container');
	const frame = search.querySelector('.dialog-frame');
	const dialog = search.querySelector('dialog');
	if (!container || !frame || !dialog) return;
	new MutationObserver(() => placeUnderSearchBox(container)).observe(container, { childList: true, subtree: true });
	placeUnderSearchBox(container);
	frame.append(status);
	// The strip takes the window's own color, down over its padding too, so no result shows under it.
	dialog.addEventListener('toggle', () => {
		const color = getComputedStyle(dialog).backgroundColor;
		status.style.backgroundColor = color;
		status.style.boxShadow = `0 2rem 0 0 ${color}`;
	});
	search.querySelector('dialog')?.addEventListener('toggle', () => setTimeout(restoreQuestion, 50));
	search.querySelector('[data-open-modal]')?.addEventListener('click', () => setTimeout(restoreQuestion, 300));
}

document.addEventListener('click', (event) => {
	if ((event.target as Element | null)?.closest('[data-assistant-open]')) {
		document.querySelector<HTMLButtonElement>('site-search [data-open-modal]')?.click();
	}
});

const search = document.querySelector('site-search');
if (search) placeInSearch(search);
draw();
if (state.latest && !state.latest.finished && !state.latest.error) resume(state.latest);
