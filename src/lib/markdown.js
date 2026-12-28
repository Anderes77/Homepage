// Markdown sicher in HTML umwandeln: marked wandelt um, DOMPurify entfernt alles Gefährliche.
// marked selbst bereinigt nichts (siehe marked.js.org), deshalb immer beides zusammen.
// Nur im Browser aufrufen (DOMPurify braucht das DOM), zum Beispiel aus onMount.

/** @type {((text: string) => string) | null} */
let umwandeln = null;

export async function ladeMarkdown() {
	if (umwandeln) return umwandeln;
	const [{ marked }, { default: DOMPurify }] = await Promise.all([import('marked'), import('dompurify')]);
	// Links in neuem Tab öffnen, ohne dass die fremde Seite Zugriff auf unsere bekommt
	DOMPurify.addHook('afterSanitizeAttributes', (knoten) => {
		if (knoten.tagName === 'A') {
			knoten.setAttribute('target', '_blank');
			knoten.setAttribute('rel', 'noopener noreferrer');
		}
	});
	umwandeln = (text) => DOMPurify.sanitize(/** @type {string} */ (marked.parse(text, { gfm: true, breaks: true, async: false })));
	return umwandeln;
}
