import { supabase } from '#lib/supabase.js';

/**
 * Signierte Links für private Fotos holen, eine Stunde gültig.
 * @param {string[]} pfade
 * @returns {Promise<Record<string, string>>} Pfad → Link
 */
export async function fotoLinks(pfade) {
	if (pfade.length === 0) return {};
	const { data } = await supabase.storage.from('fotos').createSignedUrls(pfade, 3600);
	/** @type {Record<string, string>} */
	const links = {};
	for (const eintrag of data ?? []) {
		if (eintrag.path && eintrag.signedUrl) links[eintrag.path] = eintrag.signedUrl;
	}
	return links;
}