// What the docs assistant searches (tools/docs_assistant/): every docs page cut into its sections,
// the API's definition files, the examples, and the Base mods' code and READMEs, as pieces of a
// few thousand characters each with where they came from. Written to dist/assistant/ after each
// build, beside the definitions the assistant type-checks its code with, so publishing the site
// publishes the assistant's knowledge too.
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
