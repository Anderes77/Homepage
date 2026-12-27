<script>
	import { onMount } from 'svelte';
	import 'maplibre-gl/dist/maplibre-gl.css';
	import { STIL, deutscheNamen, ladeMaplibre } from '#lib/karte.js';

	/** @typedef {{ id: string, name: string, lat: number, lng: number, kind?: string }} Ort */
	/** @type {{ orte: Ort[], onwahl: (ort: Ort) => void, onneu?: (lat: number, lng: number) => void }} */
	let { orte, onwahl, onneu } = $props();

	/** @type {HTMLDivElement | undefined} */
	let container = $state();
	let ohneWebgl = $state(false);
	/** @type {any} */
	let karte;

	onMount(() => {
		// Ohne WebGL2 kann MapLibre ab Version 6 nichts zeichnen
		if (!document.createElement('canvas').getContext('webgl2')) {
			ohneWebgl = true;
			return;
		}
		/** @type {import('maplibre-gl').Marker[]} */
		const marker = [];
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
	:global(.pin.wunsch) {
		background: #fff;
		border: 3px dashed #d7263d;
	}
</style>