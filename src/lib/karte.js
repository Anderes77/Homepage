// Gemeinsame Einstellungen für Globus und Kartenauswahl
// ?url: Vite liefert die Worker-Datei als eigene Datei aus (im Entwicklungsserver und im Build).
// Ohne das findet MapLibre seinen Worker nicht („Worker failed to load“) und zeichnet keine Karte.
import workerUrl from 'maplibre-gl/dist/maplibre-gl-worker.mjs?url';
export const STIL = 'https://tiles.openfreemap.org/styles/liberty';

/**
 * Länder-, Orts- und Gewässernamen auf Deutsch anzeigen (Rückfall: Englisch, dann Originalname).
 * Straßennummern und Hausnummern bleiben unverändert.
 * @param {any} karte
 */
export function deutscheNamen(karte) {
	for (const layer of karte.getStyle().layers) {
		if (layer.type !== 'symbol' || !layer.layout?.['text-field']) continue;
		if (layer['source-layer'] === 'place' || layer['source-layer'] === 'water_name') {
			karte.setLayoutProperty(layer.id, 'text-field', ['coalesce', ['get', 'name:de'], ['get', 'name_en'], ['get', 'name']]);
		}
	}
}

/** MapLibre erst im Browser laden und den Worker-Pfad setzen. */
export async function ladeMaplibre() {
	const maplibregl = await import('maplibre-gl');
	maplibregl.setWorkerUrl(workerUrl);
	return maplibregl;
}
