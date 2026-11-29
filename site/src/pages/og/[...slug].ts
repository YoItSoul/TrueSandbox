import { getCollection } from 'astro:content';
import { OGImageRoute } from 'astro-og-canvas';

const entries = await getCollection('docs');
const pages = Object.fromEntries(entries.map(({ id, data }) => [id, data]));

const sections: Record<string, string> = {
	api: 'API reference',
	start: 'Make a mod',
	host: 'Host a server',
	play: 'Play',
};

function sectionOf(path: string): string {
	return sections[path.split('/')[0]] ?? 'True Sandbox Docs';
}

export const { getStaticPaths, GET } = await OGImageRoute({
	param: 'slug',
	pages,
	getImageOptions: (path, page) => ({
		title: page.title,
		description: sectionOf(path),
		bgImage: { path: './src/assets/og/background.png' },
		padding: 96,
		font: {
			title: { families: ['Rubik'], weight: 'Black', size: 104, color: [242, 239, 230], lineHeight: 1.05 },
			description: { families: ['Rubik'], weight: 'SemiBold', size: 38, color: [255, 194, 75] },
		},
		fonts: ['./src/assets/og/Rubik.ttf'],
	}),
});
