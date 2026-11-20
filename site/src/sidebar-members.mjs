// The members an API page documents, read from its own tables, for the sidebar and for anchors
// to link them by. A member is a row whose first cell starts with a call like `Players.all()` or
// `player:kick(reason)`, or a global's field like `Players.mostBots`; in a table whose first
// column is "Event", a bare event name like `PlayerJoined`; or in a table of methods or
// functions, a bare call like `kick(reason)`, which the sidebar names after how the page calls it
// (`player:kick()`). The
// sidebar reads the page's text with memberRowsOf; the rehype plugin, giving each such row an id,
// reads the built table the same way.

const QUALIFIED = /^([A-Za-z_]\w*(?:[.:][A-Za-z_]\w*)+)(\()?/;
const BARE = /^([A-Za-z_]\w*)$/;
const BARE_CALL = /^([A-Za-z_]\w*)\(/;
const EVENT_COLUMN = 'Event';
const CALL_COLUMNS = new Set(['Method', 'Function', 'Function or field', 'Member']);

export function memberOfCell(code, header) {
	const qualified = code.match(QUALIFIED);
	const isCall = qualified?.[2] === '(';
	const isOnGlobal = /^[A-Z]/.test(qualified?.[1] ?? '');
	if (qualified && !isCall && !isOnGlobal) {
		// A field of something you hold, like `shot.player`, or a message topic, like
		// `vehicles:setup`: not a call, so not in the list.
		return undefined;
	}
	if (qualified) {
		const isMethod = qualified[1].includes(':') && qualified[2] === '(';
		return { name: qualified[1], label: isMethod ? `${qualified[1]}()` : qualified[1] };
	}
	const bare = code.match(BARE);
	if (bare && header === EVENT_COLUMN) {
		return { name: `Events.${bare[1]}`, label: `Events.${bare[1]}` };
	}
	const call = code.match(BARE_CALL);
	if (call && CALL_COLUMNS.has(header)) {
		return { name: call[1], label: `${call[1]}()`, isBareCall: true };
	}
	return undefined;
}

// What the page calls a bare method on, like `player` for `player:kick(`, to name it in the
// sidebar.
function ownerOf(text, method) {
	return text.match(new RegExp(String.raw`\b([a-z]\w*):${method}\(`))?.[1];
}

// Bare methods the page never calls with an owner take the owner its other methods have most.
function namedAfterTheirOwners(members, text) {
	const owners = new Map(members.filter((member) => member.isBareCall).map((member) => [member.name, ownerOf(text, member.name)]));
	const counts = new Map();
	for (const owner of owners.values()) {
		if (owner) counts.set(owner, (counts.get(owner) ?? 0) + 1);
	}
	const usual = [...counts.entries()].sort((a, b) => b[1] - a[1])[0]?.[0];
	const title = (text.match(/^title:\s*(.+)$/m)?.[1] ?? '').toLowerCase();
	const callers = new Set([...text.matchAll(/\b([a-z]\w*):\w+\(/g)].map((call) => call[1]));
	const named = [...callers].find((owner) => owner.length > 3 && title.startsWith(owner.slice(0, -1)));
	return members.map((member) => {
		const owner = member.isBareCall ? (named ?? owners.get(member.name) ?? usual) : undefined;
		return owner ? { ...member, label: `${owner}:${member.name}()` } : member;
	});
}

export function anchorOf(name) {
	return name.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
}

function cellsOf(line) {
	return line.trim().replace(/^\|/, '').replace(/\|$/, '').split(/(?<!\\)\|/).map((cell) => cell.trim());
}

function firstCode(cell) {
	return cell.match(/`([^`]+)`/)?.[1];
}

// Every member row of a page's text, in order, each named once.
export function memberRowsOf(text) {
	const lines = text.replace(/\r\n/g, '\n').split('\n');
	const found = new Map();
	let header;
	for (let index = 0; index < lines.length; index++) {
		const line = lines[index];
		if (!line.trimStart().startsWith('|')) {
			header = undefined;
			continue;
		}
		if (header === undefined) {
			const isHeader = /^\s*\|\s*:?-{3,}/.test(lines[index + 1] ?? '');
			header = isHeader ? cellsOf(line)[0] : '';
			continue;
		}
		const code = firstCode(cellsOf(line)[0] ?? '');
		const member = code && memberOfCell(code, header);
		if (member && !found.has(member.name)) {
			found.set(member.name, member);
		}
	}
	return namedAfterTheirOwners([...found.values()], text);
}

function textOf(node) {
	if (node.type === 'text') return node.value;
	return (node.children ?? []).map(textOf).join('');
}

function firstCodeNode(node) {
	if (node.type === 'element' && node.tagName === 'code') return node;
	for (const child of node.children ?? []) {
		const found = firstCodeNode(child);
		if (found) return found;
	}
	return undefined;
}

function cellsOfRow(row) {
	return (row.children ?? []).filter((child) => child.type === 'element' && (child.tagName === 'td' || child.tagName === 'th'));
}

function rowsOf(table, section) {
	const part = (table.children ?? []).find((child) => child.type === 'element' && child.tagName === section);
	return (part?.children ?? []).filter((child) => child.type === 'element' && child.tagName === 'tr');
}

// A rehype plugin: each member row of a table gets an id from its name, so the sidebar can link
// to `/api/players/#players-all`.
export function anchorMemberRows() {
	return (tree) => {
		const used = new Set();
		const visit = (node) => {
			if (node.type === 'element' && node.tagName === 'table') {
				const header = textOf(cellsOfRow(rowsOf(node, 'thead')[0] ?? {})[0] ?? { type: 'text', value: '' }).trim();
				for (const row of rowsOf(node, 'tbody')) {
					const code = firstCodeNode(cellsOfRow(row)[0] ?? {});
					const member = code && memberOfCell(textOf(code), header);
					const anchor = member && anchorOf(member.name);
					if (anchor && !used.has(anchor) && !row.properties?.id) {
						used.add(anchor);
						row.properties = { ...row.properties, id: anchor };
					}
				}
				return;
			}
			(node.children ?? []).forEach(visit);
		};
		visit(tree);
	};
}
