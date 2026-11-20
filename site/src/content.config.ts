import { defineCollection } from 'astro:content';
import { z } from 'astro/zod';
import { docsLoader } from '@astrojs/starlight/loaders';
import { docsSchema } from '@astrojs/starlight/schema';

// A member page (src/content/docs/api/<area>/<name>.mdx) is about one part of the API, named in
// `member` as src/data/api.json names it ("UI.label", "UIWidget:destroy"). Its signature and
// realms come from there, so they can't drift from the API. `covers` names the other parts it
// documents, like the widget type it gives back; naming a type covers that type's fields.
// `summary` is its line in the area's overview table, under `group` if the table has groups.
const memberFields = z.object({
	member: z.string().optional(),
	covers: z.array(z.string()).default([]),
	summary: z.string().optional(),
	group: z.string().optional(),
	related: z.array(z.string()).default([]),
	guide: z.string().optional(),
});

export const collections = {
	docs: defineCollection({ loader: docsLoader(), schema: docsSchema({ extend: memberFields }) }),
};
