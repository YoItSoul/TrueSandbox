import { getCollection } from 'astro:content';
import { OGImageRoute } from 'astro-og-canvas';

const entries = await getCollection('docs');
const pages = Object.fromEntries(entries.map(({ id, data }) => [id, data]));

export const { getStaticPaths, GET } = await OGImageRoute({
	param: 'slug',
	pages,
	getImageOptions: (_path, page) => ({
		title: page.title,
		description: 'True Sandbox Docs',
		logo: { path: './src/assets/og/cube.png', size: [200] },
		bgImage: { path: './src/assets/og/background.png' },
		padding: 88,
		font: {
			title: { families: ['Rubik'], weight: 'Black', size: 96, color: [242, 239, 230], lineHeight: 1.05 },
			description: { families: ['Rubik'], weight: 'SemiBold', size: 34, color: [255, 194, 75] },
		},
		fonts: ['./src/assets/og/Rubik.ttf'],
	}),
});
