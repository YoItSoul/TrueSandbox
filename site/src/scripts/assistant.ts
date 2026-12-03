// The docs assistant's chat, on every docs page: an "Ask AI" button beside the search bar (or
// Shift+Enter in search) opens a panel with the conversation, and − minimizes it. Asking shows
// the pages that cover the question at once, then what the assistant is doing while it writes
// and checks an answer (tools/docs_assistant/server.py), then the answer, or why there's none. The conversation, and whether the panel is open, are kept in
// localStorage, so they're still there on the next page. An answer still being written goes on
// on the server; the next page picks it up again by its job's id from /assistant/result/<id>,
// which doesn't count as a new question. Answers are drawn from plain text with a small Markdown
// reader that escapes everything first, so nothing the model writes can become HTML of its own.

import '../styles/assistant.css';

type Source = { title: string; section: string; url: string; snippet: string };

type Exchange = {
	question: string;
	jobId: string;
	sources: Source[];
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

type Saved = { open: boolean; exchanges: Exchange[]; readyAt: number; unseen: boolean };

const KEY = 'truedocs-assistant';
const ASK_ADDRESS = '/assistant/ask';
const RESULT_ADDRESS = '/assistant/result/';
const MOST_EXCHANGES = 12;
const MOST_HISTORY_TURNS = 6;
const COOLDOWN_MS = 20000;
const OFF_SITE = 'The assistant only runs on truedocs.studioblack.dev.';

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

function load(): Saved {
	try {
		const saved = JSON.parse(localStorage.getItem(KEY) ?? '');
		if (saved && Array.isArray(saved.exchanges)) {
			return saved;
		}
	} catch {
		// Nothing kept yet, or something unreadable: start fresh.
	}
	return { open: false, exchanges: [], readyAt: 0, unseen: false };
}

const state = load();

// A page going away ends its requests. That isn't a failure: the next page picks the answer up.
let leaving = false;
addEventListener('pagehide', () => {
	leaving = true;
});

function save() {
	state.exchanges = state.exchanges.slice(-MOST_EXCHANGES);
	localStorage.setItem(KEY, JSON.stringify(state));
}

// ---- Drawing answers ----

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
			return link ? `<a href="${escaped(link)}">${label}</a>` : whole;
		});
}

function paragraph(block: string): string {
	const lines = block.split('\n');
	if (lines.every((line) => /^\s*([-*]|\d+\.)\s/.test(line))) {
		return `<ul>${lines.map((line) => `<li>${inline(escaped(line.replace(/^\s*([-*]|\d+\.)\s/, '')))}</li>`).join('')}</ul>`;
	}
	const heading = block.match(/^#{1,4}\s+(.*)$/);
	return heading ? `<p><strong>${inline(escaped(heading[1]))}</strong></p>` : `<p>${inline(escaped(block)).replace(/\n/g, '<br>')}</p>`;
}

function rendered(text: string): string {
	return text
		.split(/```/)
		.map((part, at) =>
			at % 2 === 0
				? part.split(/\n{2,}/).filter((block) => block.trim()).map(paragraph).join('')
				: `<pre class="assistant-code"><code>${escaped(part.replace(/^[^\n]*\n/, '').replace(/\n$/, ''))}</code></pre>`,
		)
		.join('');
}

function problemList(summary: string, problems: string[]): string {
	const listed = problems.map((problem) => `<li>${escaped(problem)}</li>`).join('');
	return `<details class="assistant-bad"><summary>${summary}</summary><ul>${listed}</ul></details>`;
}

function answerHtml(exchange: Exchange): string {
	if (exchange.problems) {
		return (
			"<p>I couldn't write an answer that checks out against the API, so I'm not showing one. The pages above cover what you asked.</p>" +
			problemList("What didn't check out", exchange.problems)
		);
	}
	if (!exchange.text) {
		return '';
	}
	const code = exchange.blocks ? ', and its code passes the type check against the API' : '';
	const checked = `<p class="assistant-good">Checked: every API name in this answer exists${code}. Test it in the game too.</p>`;
	const withheld = exchange.codeProblems
		? "<p class=\"assistant-bad\">The code for this didn't pass the check against the API, so it isn't shown. The pages above show how these calls are made.</p>" +
			problemList("What didn't check out", exchange.codeProblems)
		: '';
	return rendered(exchange.text) + checked + withheld;
}

function sourcesHtml(exchange: Exchange): string {
	const cards = exchange.sources
		.filter((source) => safeLink(source.url))
		.map((source) => {
			const section = source.section ? `<span class="assistant-section">› ${escaped(source.section)}</span>` : '';
			const snippet = source.snippet ? `<span class="assistant-snippet">${escaped(source.snippet)}</span>` : '';
			return `<li><a href="${escaped(source.url)}"><strong>${escaped(source.title)}</strong> ${section}</a>${snippet}</li>`;
		});
	if (!cards.length) {
		return '';
	}
	const said = exchange.finished ? 'The pages it read' : 'These pages cover this. Take a look while I write a checked answer:';
	return exchange.finished
		? `<details class="assistant-sources"><summary>${said} (${cards.length})</summary><ul>${cards.join('')}</ul></details>`
		: `<div class="assistant-sources"><p>${said}</p><ul>${cards.join('')}</ul></div>`;
}

// ---- What it's doing ----

const STEP_SAID: Record<string, (exchange: Exchange) => string> = {
	asking: () => 'Sending your question',
	waiting: (exchange) => `Waiting for ${exchange.ahead} other question${exchange.ahead === 1 ? '' : 's'}`,
	reading: (exchange) => `Reading the ${exchange.sources.length} pages it found`,
	writing: (exchange) => `Writing an answer (${exchange.words} words)`,
	checking: () => 'Checking it against the API',
	fixing: (exchange) => `Fixing what the check found (${exchange.words} words)`,
};

const stageStarted = new Map<Exchange, number>();
const barReached = new Map<Exchange, number>();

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

function progressHtml(exchange: Exchange): string {
	const steps = exchange.stages.map((stage, at) => {
		const current = at === exchange.stages.length - 1;
		const said = (STEP_SAID[stage] ?? (() => stage))(exchange);
		return `<li class="${current ? 'assistant-now' : 'assistant-done'}">${escaped(said)}${current ? '…' : ''}</li>`;
	});
	const found = exchange.sources.length ? [`<li class="assistant-done">Found ${exchange.sources.length} pages</li>`] : [];
	return (
		`<div class="assistant-progress"><div class="assistant-bar"><span data-bar style="width: ${barPercent(exchange).toFixed(1)}%"></span></div>` +
		`<ul class="assistant-steps">${[...found, ...steps].join('')}</ul></div>`
	);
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
		state.unseen = !state.open;
	}
}

// ---- The panel ----

// "Ask AI" sits beside the search bar, and opens the chat. A dot on it says an answer is coming,
// or came while the chat was minimized.
const SPARKLE =
	'<svg aria-hidden="true" viewBox="0 0 24 24" width="16" height="16" fill="currentColor"><path d="M12 2l1.9 5.6L19.5 9.5l-5.6 1.9L12 17l-1.9-5.6L4.5 9.5l5.6-1.9zM19 14l.9 2.6 2.6.9-2.6.9L19 21l-.9-2.6-2.6-.9 2.6-.9z"/></svg>';
const launcher = document.createElement('button');
launcher.type = 'button';
launcher.className = 'assistant-launcher';
launcher.setAttribute('aria-label', 'Ask the docs with AI');
launcher.title = 'Ask the docs with AI (Shift+Enter in search)';
launcher.innerHTML = `${SPARKLE}<span class="assistant-launcher-label">Ask AI</span>`;

const panel = document.createElement('section');
panel.className = 'assistant-panel';
panel.setAttribute('aria-label', 'Ask the docs');
panel.innerHTML = `
	<header class="assistant-header">
		<strong>Ask the docs</strong>
		<button type="button" data-new>New chat</button>
		<button type="button" data-close aria-label="Minimize" title="Minimize: the chat is kept">−</button>
	</header>
	<div class="assistant-log" data-log aria-live="polite"></div>
	<form class="assistant-form" data-form>
		<textarea data-question rows="2" maxlength="1500" aria-label="Your question" placeholder="How do I make a door open when someone presses a button?"></textarea>
		<div class="assistant-row"><span data-note></span><button type="submit" data-send>Ask</button></div>
	</form>`;

const log = panel.querySelector<HTMLElement>('[data-log]')!;
const form = panel.querySelector<HTMLFormElement>('[data-form]')!;
const question = panel.querySelector<HTMLTextAreaElement>('[data-question]')!;
const sendButton = panel.querySelector<HTMLButtonElement>('[data-send]')!;
const note = panel.querySelector<HTMLElement>('[data-note]')!;
const USUAL_NOTE = 'Answers are checked against the API before you see them.';

function exchangeHtml(exchange: Exchange): string {
	const asked = `<div class="assistant-question">${rendered(exchange.question)}</div>`;
	const doing = exchange.finished || exchange.error ? '' : progressHtml(exchange);
	const failed = exchange.error ? `<p class="assistant-bad">${escaped(exchange.error)}</p>` : '';
	return `${asked}<div class="assistant-answer">${sourcesHtml(exchange)}${doing}${answerHtml(exchange)}${failed}</div>`;
}

function draw() {
	panel.hidden = !state.open;
	const busy = state.exchanges.some((exchange) => !exchange.finished && !exchange.error);
	launcher.classList.toggle('assistant-busy', busy);
	launcher.classList.toggle('assistant-unseen', !busy && !state.open && state.unseen);
	launcher.setAttribute('aria-expanded', String(state.open));
	const intro = '<p class="assistant-intro">Ask how to make something with the API. You get the pages that cover it at once, then a checked answer.</p>';
	// Someone reading the pages higher up keeps their place; at the bottom, it follows along.
	const following = log.scrollHeight - log.scrollTop - log.clientHeight < 60;
	const kept = log.scrollTop;
	log.innerHTML = state.exchanges.length ? state.exchanges.map(exchangeHtml).join('') : intro;
	log.scrollTop = following ? log.scrollHeight : kept;
	save();
}

// The bar moves between events too, so it never looks stuck.
setInterval(() => {
	const pending = state.exchanges.filter((exchange) => !exchange.finished && !exchange.error);
	const bars = log.querySelectorAll<HTMLElement>('[data-bar]');
	pending.forEach((exchange, at) => bars[at] && (bars[at].style.width = `${barPercent(exchange).toFixed(1)}%`));
	countDown();
}, 250);

function countDown() {
	const left = Math.ceil((state.readyAt - Date.now()) / 1000);
	const busy = state.exchanges.some((exchange) => !exchange.finished && !exchange.error);
	note.textContent = left > 0 ? `You can ask again in ${left} s.` : USUAL_NOTE;
	sendButton.disabled = busy || left > 0;
}

function setOpen(open: boolean) {
	state.open = open;
	state.unseen = state.unseen && !open;
	draw();
	if (open) question.focus();
}

// ---- Asking, and picking answers up again ----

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
	if (!exchange.finished && !exchange.error) {
		exchange.error = 'The connection dropped before the answer was done. Ask again.';
	}
	draw();
}

async function refusal(response: Response): Promise<string> {
	const data = await response.json().catch(() => ({}));
	const seconds = typeof data.seconds === 'number' ? data.seconds : response.status === 429 ? COOLDOWN_MS / 1000 : 0;
	state.readyAt = Math.max(state.readyAt, Date.now() + seconds * 1000);
	if (typeof data.message === 'string') return data.message;
	return response.status === 404 || response.status === 405 ? OFF_SITE : "The assistant isn't answering right now. Try again in a minute.";
}

function historyTurns(): { role: string; text: string }[] {
	const answered = state.exchanges.filter((exchange) => exchange.text);
	const turns = answered.flatMap((exchange) => [
		{ role: 'user', text: exchange.question },
		{ role: 'assistant', text: exchange.text },
	]);
	return turns.slice(-MOST_HISTORY_TURNS);
}

function fresh(text: string): Exchange {
	return { question: text, jobId: '', sources: [], stages: ['asking'], words: 0, ahead: 0, text: '', blocks: 0, problems: null, codeProblems: null, error: '', finished: false };
}

async function ask(text: string) {
	const history = historyTurns();
	const exchange = fresh(text);
	state.exchanges.push(exchange);
	stageStarted.set(exchange, Date.now());
	state.readyAt = Date.now() + COOLDOWN_MS;
	draw();
	try {
		const body = JSON.stringify({ question: text, history });
		const response = await fetch(ASK_ADDRESS, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body });
		if (!response.ok) {
			exchange.error = await refusal(response);
			draw();
			return;
		}
		await follow(exchange, response);
	} catch {
		if (leaving) return;
		exchange.error = exchange.jobId ? 'The connection dropped before the answer was done. Ask again.' : OFF_SITE;
		draw();
	}
}

// An answer that was still coming when the last page closed: start it again from the top, since
// replaying its events puts everything back as it was.
async function resume(exchange: Exchange) {
	if (!exchange.jobId) {
		exchange.error = 'The question was interrupted before it reached the assistant. Ask again.';
		return draw();
	}
	Object.assign(exchange, { ...fresh(exchange.question), jobId: exchange.jobId });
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
		exchange.error = "The assistant isn't answering right now. Try again in a minute.";
		draw();
	}
}

form.addEventListener('submit', (event) => {
	event.preventDefault();
	const text = question.value.trim();
	if (!text || sendButton.disabled) return;
	question.value = '';
	ask(text);
});

question.addEventListener('keydown', (event) => {
	if (event.key === 'Enter' && !event.shiftKey) {
		event.preventDefault();
		form.requestSubmit();
	}
});

launcher.addEventListener('click', () => setOpen(!state.open));
panel.querySelector('[data-close]')!.addEventListener('click', () => setOpen(false));
panel.querySelector('[data-new]')!.addEventListener('click', () => {
	state.exchanges = [];
	draw();
});
document.addEventListener('click', (event) => {
	if ((event.target as Element | null)?.closest('[data-assistant-open]')) setOpen(true);
});

// ---- From the search bar ----

// Shift+Enter in search, or the button above its results, asks the assistant what was typed. The
// chat opens with it; if it can't ask yet (an answer is still coming, or the cooldown), the
// question waits in the box.
function askFromSearch(text: string) {
	const dialog = document.querySelector<HTMLDialogElement>('site-search dialog');
	dialog?.close();
	document.body.removeAttribute('data-search-modal-open');
	setOpen(true);
	if (!text.trim()) return;
	if (sendButton.disabled) {
		question.value = text.trim();
		return;
	}
	ask(text.trim());
}

function searchText(): string {
	return document.querySelector<HTMLInputElement>('site-search input[type="search"], site-search .pagefind-ui__search-input')?.value ?? '';
}

document.addEventListener(
	'keydown',
	(event) => {
		const inSearch = (event.target as Element | null)?.closest('site-search');
		if (inSearch && event.key === 'Enter' && event.shiftKey) {
			event.preventDefault();
			event.stopPropagation();
			askFromSearch(searchText());
		}
	},
	true,
);

function addSearchHint(search: Element) {
	const container = search.querySelector('.search-container');
	if (!container || container.querySelector('.assistant-search-hint')) return;
	const hint = document.createElement('p');
	hint.className = 'assistant-search-hint';
	hint.innerHTML = `<button type="button">${SPARKLE} Ask AI</button><span>or press <kbd>Shift</kbd>+<kbd>Enter</kbd> to ask the assistant about what you typed.</span>`;
	hint.querySelector('button')!.addEventListener('click', () => askFromSearch(searchText()));
	container.prepend(hint);
}

const search = document.querySelector('site-search');
if (search) {
	search.after(launcher);
	addSearchHint(search);
} else {
	document.body.append(launcher);
	launcher.classList.add('assistant-launcher-corner');
}
document.body.append(panel);
draw();
state.exchanges.filter((exchange) => !exchange.finished && !exchange.error).forEach(resume);
