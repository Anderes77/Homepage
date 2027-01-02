<script>
	import { onMount } from 'svelte';
	import 'maplibre-gl/dist/maplibre-gl.css';
	import { STIL, deutscheNamen, ladeMaplibre } from '#lib/karte.js';
	import { VERKEHR, UNBEKANNT } from '#lib/verkehr.js';
	import { streckenSchluessel } from '#lib/strecke.js';

	/** @typedef {{ id: string, name: string, lat: number, lng: number, kind?: string, trip?: string | null, visited_from?: string | null, travel_mode?: string | null, route?: [number, number][] | null, route_key?: string | null }} Ort */
	/** @type {{ orte: Ort[], onwahl: (ort: Ort) => void, onneu?: (lat: number, lng: number) => void }} */
	let { orte, onwahl, onneu } = $props();

	/** @type {HTMLDivElement | undefined} */
	let container = $state();
	let ohneWebgl = $state(false);
	/** @type {any} */
	let karte;

	/**
	 * Strecken je Reise: besuchte Orte mit gleicher Reise, nach Datum sortiert (ohne Datum ans Ende).
	 * Jede Strecke führt vom vorigen Ort zum nächsten; das Verkehrsmittel steht beim Zielort.
	 */
	function strecken() {
		/** @type {Record<string, Ort[]>} */
		const proReise = {};
		for (const o of orte) {
			if (o.kind === 'wish' || !o.trip) continue;
			(proReise[o.trip] ??= []).push(o);
		}
		const liste = [];
		for (const orteDerReise of Object.values(proReise)) {
			const sortiert = [...orteDerReise].sort((a, b) => (a.visited_from ?? '9999').localeCompare(b.visited_from ?? '9999'));
			for (let i = 1; i < sortiert.length; i++) {
				const von = sortiert[i - 1];
				const nach = sortiert[i];
				liste.push({ von, nach, modus: nach.travel_mode && VERKEHR[nach.travel_mode] ? nach.travel_mode : 'unbekannt' });
			}
		}
		return liste;
	}

	/**
	 * Gespeicherte Strecke, wenn sie noch zu Start, Ziel und Verkehrsmittel passt, sonst die gerade Linie.
	 * @param {{ von: Ort, nach: Ort, modus: string }} s
	 * @returns {[number, number][]}
	 */
	function linie(s) {
		const r = s.nach.route;
		if (r && r.length >= 2 && s.nach.route_key === streckenSchluessel(s.von, s.nach, s.modus)) return r;
		return [[s.von.lng, s.von.lat], [s.nach.lng, s.nach.lat]];
	}

	/** Mitte einer Linie für das Symbol (bei der geraden Linie genau die Hälfte) */
	function mitte(/** @type {[number, number][]} */ l) {
		if (l.length === 2) return /** @type {[number, number]} */ ([(l[0][0] + l[1][0]) / 2, (l[0][1] + l[1][1]) / 2]);
		return l[Math.floor(l.length / 2)];
	}

	onMount(() => {
		// Ohne WebGL2 kann MapLibre ab Version 6 nichts zeichnen
		if (!document.createElement('canvas').getContext('webgl2')) {
			ohneWebgl = true;
			return;
		}
		/** @type {import('maplibre-gl').Marker[]} */
		const marker = [];
		/** @type {import('maplibre-gl').Marker[]} */
		const symbole = [];
		let abgebrochen = false;

		// Erst im Browser laden: beim Build (prerender) gibt es kein WebGL
		ladeMaplibre().then((maplibregl) => {
			if (abgebrochen || !container) return;
			karte = new maplibregl.Map({
				container,
				style: STIL,
				center: [138, 36],
				zoom: 2.2
			});
			karte.addControl(new maplibregl.NavigationControl());
			karte.on('style.load', () => {
				karte.setProjection({ type: 'globe' });
				deutscheNamen(karte);
			});
			// Reiserouten: eine Ebene je Verkehrsmittel (eigene Farbe und eigenes Strichmuster)
			const liste = strecken();
			karte.on('load', () => {
				karte.addSource('strecken', {
					type: 'geojson',
					data: {
						type: 'FeatureCollection',
						features: liste.map((s) => ({
							type: 'Feature',
							properties: { modus: s.modus },
							geometry: { type: 'LineString', coordinates: linie(s) }
						}))
					}
				});
				/** @type {[string, { farbe: string, strich: number[] | null }][]} */
				const arten = [...Object.entries(VERKEHR), ['unbekannt', UNBEKANNT]];
				for (const [modus, v] of arten) {
					/** @type {Record<string, any>} */
					const paint = { 'line-color': v.farbe, 'line-width': 3 };
					if (v.strich) paint['line-dasharray'] = v.strich;
					karte.addLayer({
						id: `strecke-${modus}`,
						type: 'line',
						source: 'strecken',
						filter: ['==', ['get', 'modus'], modus],
						layout: { 'line-join': 'round', 'line-cap': 'round' },
						paint
					});
				}
			});

			// Symbol (🚄, 🚌 …) in der Mitte jeder Strecke, erst ab Zoom 5 sichtbar, damit es nicht überladen wirkt
			for (const s of liste) {
				const v = VERKEHR[s.modus];
				if (!v) continue;
				const el = document.createElement('span');
				el.className = 'verkehr';
				el.textContent = v.symbol;
				el.title = v.name;
				symbole.push(new maplibregl.Marker({ element: el }).setLngLat(mitte(linie(s))).addTo(karte));
			}
			const symboleZeigen = () => {
				for (const m of symbole) m.getElement().style.display = karte.getZoom() >= 5 ? '' : 'none';
			};
			karte.on('zoom', symboleZeigen);
			symboleZeigen();

			// Nur für Admins (onneu wird nur dann übergeben): Rechtsklick → neuen Ort hier anlegen
			if (onneu) {
				const neu = onneu;
				karte.on('contextmenu', (/** @type {any} */ e) => {
					const knopf = document.createElement('button');
					knopf.type = 'button';
					knopf.className = 'neu-knopf';
					knopf.textContent = '+ Neuer Ort hier';
					// Ohne weißen Kasten: nur der Knopf schwebt über der Stelle (Aussehen unten im style-Block)
					const popup = new maplibregl.Popup({ closeButton: false, className: 'neu-popup', offset: 8 })
						.setLngLat(e.lngLat)
						.setDOMContent(knopf)
						.addTo(karte);
					knopf.addEventListener('click', () => {
						popup.remove();
						neu(Number(e.lngLat.lat.toFixed(5)), Number(e.lngLat.lng.toFixed(5)));
					});
				});
			}

			for (const ort of orte) {
				const el = document.createElement('button');
				// Wunschziele bekommen einen eigenen Pin (weiß mit gestricheltem Ring)
				el.className = ort.kind === 'wish' ? 'pin wunsch' : 'pin';
				el.type = 'button';
				el.setAttribute('aria-label', ort.kind === 'wish' ? `${ort.name} (Wunschziel)` : ort.name);
				el.addEventListener('click', () => {
					karte.flyTo({ center: [ort.lng, ort.lat], zoom: 6, essential: true });
					onwahl(ort);
				});
				marker.push(new maplibregl.Marker({ element: el }).setLngLat([ort.lng, ort.lat]).addTo(karte));
			}
		});

		return () => {
			abgebrochen = true;
			marker.forEach((m) => m.remove());
			symbole.forEach((m) => m.remove());
			karte?.remove();
		};
	});
</script>

{#if ohneWebgl}
	<p class="hinweis">Dein Browser kann den Globus leider nicht anzeigen. Hier sind die Orte als Liste:</p>
	<ul>
		{#each orte as ort (ort.id)}
			<li><button type="button" onclick={() => onwahl(ort)}>{ort.name}</button></li>
		{/each}
	</ul>
{:else}
	<div class="globus" bind:this={container}></div>
{/if}

<style>
	.globus { height: min(70vh, 640px); border-radius: 12px; overflow: hidden; background: #0b1020; }
	/* Pin als kleine Zielscheibe */
	:global(.pin) {
		width: 22px; height: 22px; padding: 0; border-radius: 50%; cursor: pointer;
		border: 2px solid #fff;
		background: radial-gradient(circle, #ffd94d 0 25%, #d7263d 26% 50%, #1f5fbf 51% 75%, #fff 76%);
		box-shadow: 0 1px 4px rgb(0 0 0 / 0.5);
	}
	/* Rechtsklick-Knopf für Admins: kein Kasten, keine Spitze, nur ein Knopf in der Akzentfarbe */
	:global(.neu-popup .maplibregl-popup-content) {
		background: none;
		padding: 0;
		box-shadow: none;
	}
	:global(.neu-popup .maplibregl-popup-tip) { display: none; }
	:global(.neu-knopf) {
		padding: 0.35rem 0.75rem;
		border-radius: 999px;
		font-size: 0.9rem;
		box-shadow: 0 2px 8px rgb(0 0 0 / 0.35);
	}
	:global(.verkehr) {
		font-size: 18px; line-height: 1; padding: 2px; border-radius: 6px;
		background: rgb(255 255 255 / 0.85); box-shadow: 0 1px 3px rgb(0 0 0 / 0.35); pointer-events: none;
	}
	:global(.pin.wunsch) {
		background: #fff;
		border: 3px dashed #d7263d;
	}
</style>