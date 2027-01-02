// Feste Auswahl für den Bereich Projekte. Die Schlüssel müssen zu den
// check-Regeln in supabase/migrations/20270204120000_projekte.sql passen.

/** @type {Record<string, string>} */
export const STATUS = {
	fertig: 'Fertig',
	in_arbeit: 'In Arbeit',
	pausiert: 'Pausiert',
	idee: 'Idee'
};

/** @type {Record<string, string>} */
export const WERKZEUG = {
	app_inventor: 'App Inventor',
	web: 'Webseite (SvelteKit)',
	sonstiges: 'Sonstiges'
};

/**
 * Zeitraum lesbar machen, z. B. „Dez. 2026 – Jan. 2027“ oder „seit Dez. 2026“.
 * @param {string | null} von
 * @param {string | null} bis
 */
export function zeitraum(von, bis) {
	/** @param {string} d */
	const monat = (d) => new Date(d).toLocaleDateString('de-DE', { month: 'short', year: 'numeric' });
	if (von && bis) return `${monat(von)} – ${monat(bis)}`;
	if (von) return `seit ${monat(von)}`;
	if (bis) return `bis ${monat(bis)}`;
	return '';
}
