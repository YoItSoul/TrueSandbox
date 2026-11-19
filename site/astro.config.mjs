// @ts-check
import { defineConfig } from 'astro/config';
import starlight from '@astrojs/starlight';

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

export default defineConfig({
	site: siteAddress,
	base: siteBase,
	markdown: { rehypePlugins: [prefixInternalLinks] },
	redirects: { '/start/servers': '/host/', '/next/v0-2': '/api/changes-0-2/' },
	integrations: [
		starlight({
			title: 'True Sandbox Docs',
			description: 'Host a True Sandbox server and build mods for it with Luau: copy-paste hosting steps, realms, typed services, and examples.',
			logo: { src: './src/assets/logo.svg', alt: 'True Sandbox' },
			favicon: '/favicon.svg',
			customCss: ['./src/styles/theme.css'],
			lastUpdated: false,
			pagination: true,
			expressiveCode: {
				themes: ['github-dark-default', 'github-light-default'],
				styleOverrides: { borderRadius: '0.6rem' },
			},
			sidebar: [
				{ label: 'Home', link: '/' },
				{
					label: 'Play',
					items: [{ label: 'Join a server', slug: 'play' }],
				},
				{
					label: 'Host a server',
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
					items: [
						{ label: 'Change a mod', slug: 'start/change-a-mod' },
						{ label: 'Your first mod', slug: 'start/first-mod' },
						{ label: 'Realms', slug: 'start/realms' },
						{ label: 'Mod format', slug: 'start/mod-format' },
						{ label: 'Make a map in TrenchBroom', slug: 'start/maps-trenchbroom' },
						{ label: 'Make a map in Blender', slug: 'start/maps-blender' },
						{ label: 'Bring over a Hammer map', slug: 'start/maps-from-hammer' },
						{ label: 'Units and directions', slug: 'start/units' },
						{ label: 'Editor setup', slug: 'start/editor-setup' },
						{ label: 'Debugging', slug: 'start/debugging' },
						{ label: 'API stability', slug: 'start/api-stability' },
						{ label: 'Example mods', slug: 'start/examples' },
						{ label: 'How base mods talk', slug: 'start/base-mod-contracts' },
					],
				},
				{
					label: 'API reference',
					items: [
						{ label: 'Overview', slug: 'api' },
						{ label: 'Changes in 0.2', slug: 'api/changes-0-2' },
						{
							label: 'Core',
							items: ['api/log', 'api/timers', 'api/storage', 'api/database', 'api/files', 'api/sql', 'api/config', 'api/mod', 'api/events', 'api/messages', 'api/permissions', 'api/translations'],
						},
						{
							label: 'World',
							items: ['api/entities', 'api/saving', 'api/players', 'api/characters', 'api/physics', 'api/use', 'api/interactions', 'api/zones', 'api/seats', 'api/vehicles', 'api/navigation', 'api/weapons', 'api/damage', 'api/status', 'api/effects', 'api/spawnlist', 'api/undo', 'api/maps'],
						},
						{
							label: 'Networking',
							items: ['api/net', 'api/http', 'api/voice'],
						},
						{
							label: 'Client',
							items: ['api/ui', 'api/session', 'api/text', 'api/input', 'api/sound', 'api/materials', 'api/lights', 'api/looks', 'api/arms', 'api/models', 'api/lines', 'api/cameras', 'api/console'],
						},
						{ label: 'Types', slug: 'api/types' },
					],
				},
			],
		}),
	],
});
