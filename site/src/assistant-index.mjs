// What the docs assistant searches (tools/docs_assistant/): every docs page cut into its sections,
// the API's definition files, the examples, and the Base mods' code and READMEs, as pieces of a
// few thousand characters each with where they came from. Written to dist/assistant/ after each
// build, beside the definitions the assistant type-checks its code with, and api_names.txt, every
// global's functions and events and every type's methods by name, which goes in front of every
// question so the model reaches for names that exist, and api_known.json, every name a mod can
// use (the API's, and the Luau libraries' as their docs pages list them), which every answer is
// checked against before anyone sees it. Publishing the site publishes all of it.
import { mkdirSync, readdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { join, relative, sep } from 'node:path';
import { fileURLToPath } from 'node:url';
import GithubSlugger from 'github-slugger';

const MOST_CHARACTERS = 2400;
const REPOSITORY_FILES = 'https://github.com/YoItSoul/TrueSandbox/blob/dev/';
const REALMS = ['server', 'client', 'shared'];
const CLIENT_MARK = /[ \t]+-- client$/;

function filesIn(folder, wanted) {
	const found = [];
	for (const name of readdirSync(folder)) {
		const path = join(folder, name);
		if (statSync(path).isDirectory()) {
			found.push(...filesIn(path, wanted));
		} else if (wanted(name)) {
			found.push(path);
		}
	}
	return found.sort();
}

function posixPath(path) {
	return path.split(sep).join('/');
}

// Cuts text that's too long at blank lines, and a paragraph that's still too long at line ends.
function piecesOf(text) {
	const pieces = [];
	let piece = '';
	for (const paragraph of text.split(/\n{2,}/)) {
		if (piece && piece.length + paragraph.length + 2 > MOST_CHARACTERS) {
			pieces.push(piece);
			piece = '';
		}
		piece = piece ? `${piece}\n\n${paragraph}` : paragraph;
		while (piece.length > MOST_CHARACTERS) {
			const cut = piece.lastIndexOf('\n', MOST_CHARACTERS);
			const at = cut > MOST_CHARACTERS / 2 ? cut : MOST_CHARACTERS;
			pieces.push(piece.slice(0, at));
			piece = piece.slice(at).replace(/^\n+/, '');
		}
	}
	if (piece.trim()) {
		pieces.push(piece);
	}
	return pieces;
}

function frontmatterOf(source) {
	const match = source.match(/^---\r?\n([\s\S]*?)\r?\n---\r?\n/);
	const fields = {};
	for (const line of (match?.[1] ?? '').split(/\r?\n/)) {
		const field = line.match(/^(\w+):\s*['"]?(.*?)['"]?\s*$/);
		if (field) {
			fields[field[1]] = field[2];
		}
	}
	return { fields, body: match ? source.slice(match[0].length) : source };
}

// What a page's reader sees, give or take: no imports, and components named for what they show.
function readableBody(body) {
	return body
		.replace(/\r\n/g, '\n')
		.replace(/^import .*$/gm, '')
		// A page's code can name values it takes as made (given="guard: Character"), which the type
		// check supplies. Said as a comment, so the model knows its answer has to make them.
		.replace(
			/^([ \t]*)(```\w+)([^\n]*?)\s*given="([^"]+)"([^\n]*)$/gm,
			(_, indent, fence, before, given, after) =>
				`${indent}${fence}${before}${after}\n${indent}-- Assumes these, made by your own code: ${given}`,
		)
		// A file's name in its fence (title="server/guard.luau") goes on its first line, the way
		// the assistant names each file of an answer.
		.replace(
			/^([ \t]*)(```\w+)([^\n]*?)\s*title="([^"]+\.luau)"([^\n]*)$/gm,
			(_, indent, fence, before, path, after) => `${indent}${fence}${before}${after}\n${indent}-- ${path}`,
		)
		.replace(/<Example name="([^"]+)"\s*\/>/g, '(Example: $1)')
		.replace(/<[A-Z]\w*[^>]*\/>/g, '')
		.replace(/\n{3,}/g, '\n\n')
		.trim();
}

function pageAddress(docsFolder, file) {
	const slug = posixPath(relative(docsFolder, file)).replace(/\.mdx?$/, '').replace(/(^|\/)index$/, '');
	return slug ? `/${slug}/` : '/';
}

function docsPieces(docsFolder) {
	const pieces = [];
	for (const file of filesIn(docsFolder, (name) => /\.mdx?$/.test(name))) {
		const { fields, body } = frontmatterOf(readFileSync(file, 'utf-8'));
		const address = pageAddress(docsFolder, file);
		const slugger = new GithubSlugger();
		const sections = readableBody(body).split(/^(?=## )/m);
		for (const section of sections) {
			const heading = section.match(/^## (.+)$/m)?.[1];
			const where = heading ? `${address}#${slugger.slug(heading)}` : address;
			const title = heading ? `${fields.title} › ${heading}` : fields.title;
			const lead = heading ? '' : `${fields.description ?? ''}\n\n`;
			for (const text of piecesOf(lead + section)) {
				pieces.push({ kind: 'docs', title, url: where, member: fields.member ?? '', text });
			}
		}
	}
	return pieces;
}

function codePieces(root, folder, kind, wanted) {
	const pieces = [];
	for (const file of filesIn(join(root, folder), wanted)) {
		const path = posixPath(relative(root, file));
		const text = readFileSync(file, 'utf-8').replace(/\r\n/g, '\n');
		for (const piece of piecesOf(text)) {
			pieces.push({ kind, title: path, url: REPOSITORY_FILES + path, member: '', text: piece });
		}
	}
	return pieces;
}

function apiPieces(root) {
	const pieces = [];
	for (const file of filesIn(join(root, 'api'), (name) => name.endsWith('.d.luau'))) {
		const name = posixPath(relative(root, file));
		const text = readFileSync(file, 'utf-8').replace(/\r\n/g, '\n');
		for (const piece of piecesOf(text)) {
			pieces.push({ kind: 'api', title: name, url: REPOSITORY_FILES + name, member: '', text: piece });
		}
	}
	return pieces;
}

// The same joining as tools/build_definitions.sh: types, common, then the realm's own file, with
// lines marked "-- client" kept (unmarked) only on players' games.
function realmDefinitions(root, realm) {
	const joined = ['types', 'common', realm]
		.map((name) => readFileSync(join(root, 'api', `${name}.d.luau`), 'utf-8').replace(/\r\n/g, '\n'))
		.join('\n');
	return joined
		.split('\n')
		.filter((line) => realm === 'client' || !CLIENT_MARK.test(line))
		.map((line) => line.replace(CLIENT_MARK, ''))
		.join('\n');
}

function baseType(type) {
	return type.trim().replace(/<.*$/, '');
}

// "Net (server): broadcast, listen, sendTo", one line for each global in each set of realms
// where it's the same, then each type's methods. Only functions and events: fields and option
// keys are on the pages the search finds.
function apiNames(members) {
	const callable = new Map();
	for (const [name, forms] of Object.entries(members)) {
		const parts = name.match(/^(\w+)([.:])(\w+)$/);
		const declaration = forms[0].declaration;
		if (!parts || !(declaration.includes('->') || declaration.includes('Signal'))) {
			continue;
		}
		const owned = callable.get(parts[1]) ?? [];
		owned.push({ method: parts[2] === ':', name: parts[3] });
		callable.set(parts[1], owned);
	}
	const globals = [];
	for (const [name, forms] of Object.entries(members)) {
		for (const form of name.includes('.') || name.includes(':') ? [] : forms) {
			const declared = form.declaration.match(/^declare (\w+): (.*)$/);
			const types = declared ? [name, ...declared[2].split('&').map(baseType)] : [];
			const names = [...new Set(types.flatMap((type) => (callable.get(type) ?? []).map((member) => member.name)))];
			if (names.length) {
				globals.push(`${name} (${form.realms.join('/')}): ${names.join(', ')}`);
			}
		}
	}
	const methods = [...callable]
		.map(([type, owned]) => [type, [...new Set(owned.filter((member) => member.method).map((member) => member.name))]])
		.filter(([, names]) => names.length)
		.map(([type, names]) => `${type}: ${names.join(', ')}`);
	return `${[...new Set(globals)].join('\n')}\n\nMethods, called as value:method():\n${methods.join('\n')}\n`;
}

const LUAU_LIBRARIES = ['math', 'string', 'table', 'vector', 'buffer', 'bit32', 'utf8', 'coroutine', 'os', 'debug'];

// Every Head.member a mod can write: each type's and global's members from api.json, a global's
// declared types' members under the global's own name, and the Luau libraries' functions from
// their docs pages, which list only what mods get. `methods` is every name that can follow a
// colon: the API's methods and the string library's, since text:upper() works. `globals` is
// every name a mod gets without asking: the API's globals and the Luau libraries.
function knownNames(members, docsFolder) {
	const heads = {};
	const methods = new Set();
	const globals = new Set(LUAU_LIBRARIES);
	const add = (head, name) => (heads[head] ??= new Set()).add(name);
	// A method is declared either as one (function Player:kick) or as a field taking self first
	// (Connection.disconnect: (self: Connection) -> ()); both are called with a colon.
	for (const [name, forms] of Object.entries(members)) {
		const parts = name.match(/^(\w+)([.:])(\w+)$/);
		if (parts) {
			add(parts[1], parts[3]);
			if (parts[2] === ':' || /\(self\b/.test(forms[0].declaration)) methods.add(parts[3]);
		}
	}
	for (const [name, forms] of Object.entries(members)) {
		for (const form of name.includes('.') || name.includes(':') ? [] : forms) {
			const declared = form.declaration.match(/^declare (\w+): (.*)$/);
			for (const type of declared ? declared[2].split('&').map(baseType) : []) {
				(heads[type] ?? []).forEach((member) => add(name, member));
			}
			if (declared) {
				add(name, '');
				globals.add(name);
			}
		}
	}
	for (const library of LUAU_LIBRARIES) {
		const page = readFileSync(join(docsFolder, 'api', `${library}.mdx`), 'utf-8');
		for (const [, member] of page.matchAll(new RegExp(`\\b${library}\\.(\\w+)`, 'g'))) {
			add(library, member);
			if (library === 'string') methods.add(member);
		}
	}
	const listed = Object.fromEntries(Object.entries(heads).map(([head, names]) => [head, [...names].filter(Boolean).sort()]));
	return { heads: listed, methods: [...methods].sort(), globals: [...globals].sort() };
}

// Each function's and method's declaration, by every name a mod could write it under: its own
// (ServerNet.broadcast), its global's (Net.broadcast), and a method's bare name (:giveWeapon), so
// the assistant can show the model the exact arguments of whatever an answer uses.
function apiDeclarations(members) {
	const declarations = {};
	const add = (name, line) => (declarations[name] ??= []).includes(line) || declarations[name].push(line);
	const typesOf = new Map();
	for (const [name, forms] of Object.entries(members)) {
		for (const form of name.includes('.') || name.includes(':') ? [] : forms) {
			const declared = form.declaration.match(/^declare (\w+): (.*)$/);
			for (const type of declared ? declared[2].split('&').map(baseType) : []) {
				typesOf.set(type, [...(typesOf.get(type) ?? []), name]);
			}
		}
	}
	for (const [name, forms] of Object.entries(members)) {
		const parts = name.match(/^(\w+)([.:])(\w+)$/);
		if (!parts || !forms[0].declaration.includes('->') && !forms[0].declaration.startsWith('function')) {
			continue;
		}
		for (const form of forms) {
			const line = `${form.declaration}   [${form.realms.join(', ')}${form.experimental ? ', experimental' : ''}]`;
			add(name, line);
			(typesOf.get(parts[1]) ?? []).forEach((global) => add(`${global}${parts[2]}${parts[3]}`, line));
			if (parts[2] === ':') add(`:${parts[3]}`, line);
		}
	}
	return declarations;
}

// Each table type's fields, like "UILabelOptions: { text: string, role: UIRole?, ... }", so an
// answer that passes options gets the keys they really have.
function apiShapes(members) {
	const shapes = {};
	for (const [name, forms] of Object.entries(members)) {
		const parts = name.match(/^(\w+)\.(\w+)$/);
		const field = forms[0].declaration.match(/^(?:read )?\w+\.\w+: (.*)$/);
		if (parts && field && /^[A-Z]/.test(parts[1])) {
			(shapes[parts[1]] ??= []).push(`${parts[2]}: ${field[1]}`);
		}
	}
	return Object.fromEntries(Object.entries(shapes).map(([type, fields]) => [type, `{ ${fields.join(', ')} }`]));
}

export function writeAssistantIndex(siteFolder, outFolder) {
	const root = join(siteFolder, '..');
	const isLuau = (name) => name.endsWith('.luau');
	const isReadme = (name) => name === 'README.md';
	const pieces = [
		...docsPieces(join(siteFolder, 'src', 'content', 'docs')),
		...apiPieces(root),
		...codePieces(root, 'examples', 'example', (name) => isLuau(name) || name === 'mod.toml'),
		...codePieces(root, 'base', 'base', (name) => isLuau(name) || isReadme(name) || name === 'mod.toml'),
	];
	mkdirSync(outFolder, { recursive: true });
	writeFileSync(join(outFolder, 'index.json'), JSON.stringify({ pieces }));
	for (const realm of REALMS) {
		writeFileSync(join(outFolder, `${realm}.d.luau`), realmDefinitions(root, realm));
	}
	const members = JSON.parse(readFileSync(join(siteFolder, 'src', 'data', 'api.json'), 'utf-8'));
	writeFileSync(join(outFolder, 'api_names.txt'), apiNames(members));
	const known = knownNames(members, join(siteFolder, 'src', 'content', 'docs'));
	writeFileSync(join(outFolder, 'api_known.json'), JSON.stringify(known));
	writeFileSync(join(outFolder, 'api_declarations.json'), JSON.stringify(apiDeclarations(members)));
	writeFileSync(join(outFolder, 'api_shapes.json'), JSON.stringify(apiShapes(members)));
	return pieces.length;
}

export function assistantIndex() {
	return {
		name: 'assistant-index',
		hooks: {
			'astro:build:done': ({ dir, logger }) => {
				const siteFolder = fileURLToPath(new URL('..', import.meta.url));
				const count = writeAssistantIndex(siteFolder, join(fileURLToPath(dir), 'assistant'));
				logger.info(`Wrote ${count} pieces for the docs assistant`);
			},
		},
	};
}
