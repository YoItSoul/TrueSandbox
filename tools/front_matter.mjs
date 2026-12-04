// Checks that every docs page's front matter (the --- block at its top) is YAML the site build
// can read, with a title, and names the file and line of each one that isn't. A colon in a
// description reads as a nested mapping and stops the whole build, so it fails here first.
//
//   node tools/front_matter.mjs <site folder>
//
// It reads the YAML with the site's own parser (site/node_modules/yaml, from `npm ci`), so it
// fails exactly where the build would.

import { readdirSync, readFileSync, statSync } from 'node:fs';
import { createRequire } from 'node:module';
import { join, relative, resolve } from 'node:path';

const site = process.argv[2];
const docs = join(site, 'src', 'content', 'docs');
const FRONT_MATTER = /^---\r?\n([\s\S]*?)\r?\n---\r?\n/;

function yamlParser() {
	try {
		return createRequire(resolve(site, 'package.json'))('yaml');
	} catch {
		console.log(`The site's YAML parser isn't installed. Run npm ci in ${site} first.`);
		process.exit(1);
	}
}

function pagesIn(folder) {
	return readdirSync(folder).flatMap((name) => {
		const path = join(folder, name);
		if (statSync(path).isDirectory()) return pagesIn(path);
		return /\.mdx?$/.test(name) ? [path] : [];
	});
}

// Each problem with a page's front matter, as "file:line: what's wrong".
function problemsIn(YAML, path) {
	const shown = relative(process.cwd(), path).replaceAll('\\', '/');
	const front = FRONT_MATTER.exec(readFileSync(path, 'utf-8'));
	if (!front) return [`${shown}:1: it doesn't start with front matter (a --- block with its title)`];
	const document = YAML.parseDocument(front[1], { prettyErrors: false });
	if (document.errors.length > 0) {
		return document.errors.map((error) => {
			// The YAML starts on the page's second line, after the opening ---.
			const line = front[1].slice(0, error.pos[0]).split('\n').length + 1;
			return `${shown}:${line}: its front matter isn't YAML the site can read: ${error.message.split('\n')[0]}`;
		});
	}
	const fields = document.toJS();
	if (!fields || typeof fields.title !== 'string' || fields.title.trim() === '') {
		return [`${shown}:2: its front matter has no title`];
	}
	return [];
}

const YAML = yamlParser();
const pages = pagesIn(docs);
const problems = pages.flatMap((path) => problemsIn(YAML, path));
for (const problem of problems) console.log(problem);
if (problems.length > 0) {
	console.log(`${problems.length} docs page front matter problem(s). A value with a colon in it needs quotes, or rewording.`);
	process.exit(1);
}
console.log(`Every docs page's front matter reads (${pages.length} pages)`);
