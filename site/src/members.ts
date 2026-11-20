// The API's members as the member pages show them: their declarations and realms from
// src/data/api.json (written by tools/api_members.py from the API's definitions), and the member
// pages themselves, found by the name in their `member` frontmatter.

import { getCollection, type CollectionEntry } from 'astro:content';
import api from './data/api.json';

export type Realm = 'server' | 'client' | 'shared';
export interface Form {
	declaration: string;
	realms: Realm[];
	experimental: boolean;
}

const forms = api as unknown as Record<string, Form[]>;
const realmOrder: Realm[] = ['server', 'client', 'shared'];
const longSignature = 44;

// A type can be named with or without "type ": "UILabel" is "type UILabel".
export function resolved(name: string): string {
	return name in forms || !(`type ${name}` in forms) ? name : `type ${name}`;
}

export function formsOf(name: string): Form[] {
	const found = forms[resolved(name)];
	if (!found) {
		throw new Error(`There's no "${name}" in the API (src/data/api.json). Check the spelling, or run tools/check_api.sh to read the API again.`);
	}
	return found;
}

export function exists(name: string): boolean {
	return resolved(name) in forms;
}

export function realmsOf(name: string): Realm[] {
	const all = new Set(formsOf(name).flatMap((form) => form.realms));
	return realmOrder.filter((realm) => all.has(realm));
}

function closingIndex(text: string, open: number): number {
	const pairs: Record<string, string> = { '(': ')', '{': '}', '[': ']', '<': '>' };
	let depth = 0;
	for (let index = open; index < text.length; index++) {
		if (text[index] in pairs) depth++;
		else if (Object.values(pairs).includes(text[index]) && !(text[index] === '>' && text[index - 1] === '-')) depth--;
		if (depth === 0) return index;
	}
	return -1;
}

function topLevelParts(text: string): string[] {
	const parts: string[] = [];
	let depth = 0;
	let start = 0;
	for (let index = 0; index < text.length; index++) {
		const letter = text[index];
		if ('({[<'.includes(letter)) depth++;
		else if (')}]'.includes(letter) || (letter === '>' && text[index - 1] !== '-')) depth--;
		else if (letter === ',' && depth === 0) {
			parts.push(text.slice(start, index).trim());
			start = index + 1;
		}
	}
	const last = text.slice(start).trim();
	return last ? [...parts, last] : parts;
}

function asFunction(name: string, type: string): string | undefined {
	let generics = '';
	let rest = type;
	if (rest.startsWith('<')) {
		const end = closingIndex(rest, 0);
		generics = rest.slice(0, end + 1);
		rest = rest.slice(end + 1);
	}
	if (!rest.startsWith('(')) return undefined;
	const end = closingIndex(rest, 0);
	if (end < 0 || !rest.slice(end + 1).startsWith(' -> ')) return undefined;
	const parameters = rest.slice(1, end);
	const answer = rest.slice(end + 5);
	return written(`function ${name}${generics}`, parameters, answer);
}

function written(head: string, parameters: string, answer: string): string {
	const returns = answer === '()' ? '' : `: ${answer}`;
	const oneLine = `${head}(${parameters})${returns}`;
	if (oneLine.length <= longSignature || !parameters) return oneLine;
	const lines = topLevelParts(parameters).map((part) => `    ${part},`);
	return `${head}(\n${lines.join('\n')}\n)${returns}`;
}

// How a declaration reads on a member page: a function the way Luau writes one, and a field with
// whether it can only be read.
export function shown(declaration: string): string {
	const method = declaration.match(/^function (\S+?)\((.*)\)(?:: (.*))?$/);
	if (method) return written(`function ${method[1]}`, method[2], method[3] ?? '()');
	const field = declaration.match(/^(read |write )?([\w.:[\]"]+): (.*)$/);
	if (field) {
		const asCall = field[1] ? undefined : asFunction(field[2], field[3]);
		if (asCall) return asCall;
		const access = field[1] === 'read ' ? '  -- read only' : '';
		return `${field[2]}: ${field[3]}${access}`;
	}
	return declaration;
}

export type MemberPage = CollectionEntry<'docs'>;

let pagesByName: Promise<Map<string, MemberPage>> | undefined;

async function readMemberPages(): Promise<Map<string, MemberPage>> {
	const pages = new Map<string, MemberPage>();
	for (const page of await getCollection('docs')) {
		for (const name of [page.data.member, ...page.data.covers].filter((name): name is string => !!name)) {
			pages.set(resolved(name), page);
		}
	}
	return pages;
}

export function memberPages(): Promise<Map<string, MemberPage>> {
	pagesByName ??= readMemberPages();
	return pagesByName;
}

export async function pageOf(name: string): Promise<MemberPage> {
	const page = (await memberPages()).get(resolved(name));
	if (!page) {
		throw new Error(`No member page is about "${name}". Add one, or name it in a page's covers.`);
	}
	return page;
}

export function linkOf(page: MemberPage): string {
	return `/${page.id}/`;
}
