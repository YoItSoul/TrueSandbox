// @ts-check
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { defineConfig } from 'astro/config';
import starlight from '@astrojs/starlight';
import { anchorMemberRows, anchorOf, memberRowsOf } from './src/sidebar-members.mjs';

const siteBase = process.env.SITE_BASE ?? '/';
const siteAddress = process.env.SITE_ADDRESS;

function withBase(link) {
	const isInternal = typeof link === 'string' && link.startsWith('/') && !link.startsWith('//');
	if (!isInternal || siteBase === '/' || link.startsWith(siteBase + '/')) {
		return link;
	}
	return siteBase + link;
}

function prefixInternalLinks() {
	const fixNode = (node) => {
		if (node.type === 'element' && node.properties?.href) {
			node.properties.href = withBase(node.properties.href);
		}
		for (const attribute of node.attributes ?? []) {
			if (attribute.name === 'href') {
				attribute.value = withBase(attribute.value);
			}
		}
		for (const child of node.children ?? []) {
			fixNode(child);
		}
	};
	return (tree) => fixNode(tree);
}

const docsFolder = new URL('./src/content/docs/', import.meta.url);

function titleOf(file) {
	const title = readFileSync(file, 'utf-8').match(/^title:\s*['"]?(.+?)['"]?\s*$/m);
	if (!title) {
		throw new Error(`${file.pathname} has no title.`);
	}
	return title[1];
}

const byFunctionsThenMethods = (a, b) => Number(a.label.includes(':')) - Number(b.label.includes(':')) || a.label.localeCompare(b.label);

// Each API page is a group in the sidebar: the page itself, then its members, by name, with
// methods (like widget:destroy()) after the functions. An area with a folder of member pages
// beside it (api/ui.mdx and api/ui/) lists those pages; any other lists the members in its own
// tables, each linking to its row on the page (src/sidebar-members.mjs). Both are read again each
// build, so a member added or removed shows up or goes with nothing to keep in step by hand.
function area(slug) {
	const page = new URL(`${slug}.mdx`, docsFolder);
	const folder = new URL(`${slug}/`, docsFolder);
	const members = existsSync(folder)
		? readdirSync(folder)
				.filter((file) => /\.mdx?$/.test(file))
				.map((file) => ({ label: titleOf(new URL(file, folder)), slug: `${slug}/${file.replace(/\.mdx?$/, '')}` }))
		: memberRowsOf(readFileSync(page, 'utf-8')).map((member) => ({ label: member.label, link: `/${slug}/#${anchorOf(member.name)}` }));
	if (members.length === 0) {
		return slug;
	}
	return { label: titleOf(page), collapsed: true, items: [{ label: 'Overview', slug }, ...members.sort(byFunctionsThenMethods)] };
}

function areas(slugs) {
	const labelOf = (item) => (typeof item === 'string' ? titleOf(new URL(`${item}.mdx`, docsFolder)) : item.label);
	return slugs.map(area).sort((a, b) => labelOf(a).localeCompare(labelOf(b)));
}

export default defineConfig({
	site: siteAddress,
	base: siteBase,
	markdown: { rehypePlugins: [prefixInternalLinks, anchorMemberRows] },
	// Astro doesn't add the base to a redirect's target.
	redirects: { '/start/servers': withBase('/host/'), '/next/v0-2': withBase('/api/changes-0-2/') },
	integrations: [
		starlight({
			title: 'True Sandbox Docs',
			description: 'Make mods in Luau and host your own True Sandbox server.',
			logo: { dark: './src/assets/logo.svg', light: './src/assets/logo-light.svg', alt: 'True Sandbox' },
			favicon: '/favicon.svg',
			head: [{ tag: 'meta', attrs: { name: 'theme-color', content: '#ffc24b' } }],
			customCss: ['./src/styles/theme.css'],
			components: {
				Head: './src/components/Head.astro',
				PageTitle: './src/components/MemberTitle.astro',
				MarkdownContent: './src/components/MemberContent.astro',
			},
			lastUpdated: false,
			pagination: true,
			expressiveCode: {
				themes: ['github-dark-default', 'github-light-default'],
				useStarlightUiThemeColors: true,
				styleOverrides: { borderRadius: '0.6rem' },
			},
			sidebar: [
				{ label: 'Home', link: '/' },
				{
					label: 'Play',
					collapsed: true,
					items: [
						{ label: 'Join a server', slug: 'play' },
						{ label: 'Make a film', slug: 'play/filmmaking' },
						{ label: 'Replays', slug: 'play/replays' },
					],
				},
				{
					label: 'Host a server',
					collapsed: true,
					items: [
						{ label: 'Pick a way', slug: 'host' },
						{ label: 'Host from the game', slug: 'host/from-the-game' },
						{ label: 'Dedicated server on Windows', slug: 'host/windows' },
						{ label: 'Dedicated server on Linux', slug: 'host/linux' },
						{ label: 'On a rented server', slug: 'host/rented' },
						{ label: 'Let friends in', slug: 'host/ports' },
						{ label: 'Make it yours', slug: 'host/make-it-yours' },
						{ label: 'Your own mods', slug: 'host/mods' },
						{ label: 'Keep it running', slug: 'host/keep-it-running' },
						{ label: 'Admins and bans', slug: 'host/admins' },
						{ label: 'Web requests', slug: 'host/web-requests' },
						{ label: "Your server's data", slug: 'host/your-data' },
						{ label: 'Fix a problem', slug: 'host/fix' },
					],
				},
				{
					label: 'Make a mod',
					collapsed: true,
					items: [
						{ label: 'Never programmed before?', slug: 'start/programming' },
						{ label: 'Change a mod', slug: 'start/change-a-mod' },
						{ label: 'Your first mod', slug: 'start/first-mod' },
						{ label: 'Realms', slug: 'start/realms' },
						{ label: 'Mod format', slug: 'start/mod-format' },
						{ label: 'Make a map in TrenchBroom', slug: 'start/maps-trenchbroom' },
						{ label: 'Make a map in Blender', slug: 'start/maps-blender' },
						{ label: 'Bring over a Hammer map', slug: 'start/maps-from-hammer' },
						{ label: 'Make a player model', slug: 'start/player-model' },
						{ label: 'Make a weapon', slug: 'start/weapon' },
						{ label: 'Make a vehicle', slug: 'start/vehicle' },
						{ label: 'Make a game mode', slug: 'start/game-mode' },
						{ label: 'Make a tool', slug: 'start/tool' },
						{ label: 'Make a scripted entity', slug: 'start/scripted-entity' },
						{ label: 'Make an NPC', slug: 'start/npc' },
						{ label: 'Script a film', slug: 'start/scripted-film' },
						{ label: 'Animate a body', slug: 'start/animation' },
						{ label: 'Add an interaction', slug: 'start/interactions' },
						{ label: 'Make a HUD', slug: 'start/hud' },
						{ label: 'Write a shader', slug: 'start/shaders' },
						{ label: 'Keep data between games', slug: 'start/saving-data' },
						{ label: 'Talk between server and client', slug: 'start/server-and-client' },
						{ label: 'Units and directions', slug: 'start/units' },
						{ label: 'Naming', slug: 'start/naming' },
						{ label: 'Editor setup', slug: 'start/editor-setup' },
						{ label: 'Debugging', slug: 'start/debugging' },
						{ label: "Work only while it's needed", slug: 'start/idle-work' },
						{ label: 'Test your mod', slug: 'start/testing' },
						{ label: 'API stability', slug: 'start/api-stability' },
						{ label: 'Example mods', slug: 'start/examples' },
						{ label: 'How base mods talk', slug: 'start/base-mod-contracts' },
						{ label: 'Checking ranks and roles', slug: 'start/ranks-and-roles' },
					],
				},
				{
					label: 'API reference',
					collapsed: true,
					items: [
						{ label: 'Overview', slug: 'api' },
						{ label: 'Changes in 0.2', slug: 'api/changes-0-2' },
						{
							label: 'Core',
							collapsed: true,
							items: areas(['api/log', 'api/timers', 'api/storage', 'api/random', 'api/database', 'api/files', 'api/sql', 'api/json', 'api/config', 'api/mod', 'api/events', 'api/messages', 'api/permissions', 'api/roles', 'api/freedoms', 'api/translations', 'api/globals', 'api/math', 'api/string', 'api/table', 'api/vector', 'api/rotation', 'api/buffer', 'api/bit32', 'api/utf8', 'api/coroutine', 'api/os', 'api/debug', 'api/tests']),
						},
						{
							label: 'World',
							collapsed: true,
							items: areas(['api/entities', 'api/saving', 'api/players', 'api/characters', 'api/movement', 'api/animation', 'api/physics', 'api/use', 'api/interactions', 'api/zones', 'api/seats', 'api/vehicles', 'api/navigation', 'api/weapons', 'api/damage', 'api/status', 'api/effects', 'api/decals', 'api/spawnlist', 'api/tools', 'api/undo', 'api/maps']),
						},
						{
							label: 'Networking',
							collapsed: true,
							items: areas(['api/net', 'api/http', 'api/voice']),
						},
						{
							label: 'Client',
							collapsed: true,
							items: areas(['api/ui', 'api/session', 'api/text', 'api/input', 'api/sound', 'api/materials', 'api/lights', 'api/looks', 'api/arms', 'api/models', 'api/lines', 'api/cameras', 'api/console']),
						},
						{ label: 'Types', slug: 'api/types' },
					],
				},
			],
		}),
	],
});
