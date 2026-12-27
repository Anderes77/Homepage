<script>
	import { onMount } from 'svelte';
	import 'maplibre-gl/dist/maplibre-gl.css';
	import { STIL, deutscheNamen, ladeMaplibre } from '#lib/karte.js';

	// Kleine Karte für die Admin-Seite: Klick oder Ziehen setzt den Pin, lat/lng gehen zurück ans Formular
	/** @type {{ lat: number, lng: number }} */
	let { lat = $bindable(), lng = $bindable() } = $props();

	/** @type {HTMLDivElement | undefined} */
	let container = $state();
	let ohneWebgl = $state(false);
	/** @type {any} */
	let karte;
	/** @type {any} */
	let pin;
	let vonKarte = false;

	const rund = (/** @type {number} */ x) => Number(x.toFixed(5));

	function setzen(/** @type {{ lat: number, lng: number }} */ p) {
		if (rund(p.lat) === lat && rund(p.lng) === lng) return;
		vonKarte = true;
		lat = rund(p.lat);
		lng = rund(p.lng);
	}

	onMount(() => {
		if (!document.createElement('canvas').getContext('webgl2')) {
			ohneWebgl = true;
			return;
		}
		let abgebrochen = false;
		ladeMaplibre().then((maplibregl) => {
			if (abgebrochen || !container) return;
			karte = new maplibregl.Map({ container, style: STIL, center: [lng, lat], zoom: 4 });
			karte.addControl(new maplibregl.NavigationControl());
			karte.on('style.load', () => {
				karte.setProjection({ type: 'globe' });
				deutscheNamen(karte);
			});
			pin = new maplibregl.Marker({ draggable: true, color: '#d7263d' }).setLngLat([lng, lat]).addTo(karte);
			pin.on('dragend', () => setzen(pin.getLngLat()));
			karte.on('click', (/** @type {any} */ e) => setzen(e.lngLat));
		});
		return () => {
			abgebrochen = true;
			karte?.remove();
		};
	});

	// Neue Werte (Klick, Ziehen, Adresssuche, Eingabe von Hand): Pin nachziehen.
	// Nur bei Änderungen von außen fliegt die Karte zum Ort.
	$effect(() => {
		const punkt = [lng, lat];
		if (!pin) return;
		pin.setLngLat(punkt);
		if (vonKarte) vonKarte = false;
		else karte.flyTo({ center: punkt, zoom: Math.max(karte.getZoom(), 11), essential: true });
	});
</script>

{#if ohneWebgl}
	<p>Dein Browser kann keine Karte anzeigen. Nutze die Adresssuche oder trage die Koordinaten von Hand ein.</p>
{:else}
	<div class="karte" bind:this={container}></div>
	<small>Auf die Karte klicken oder den Pin ziehen, um den Ort genau zu setzen.</small>
{/if}

<style>
	.karte { height: 320px; border-radius: 8px; overflow: hidden; border: 1px solid var(--rand); }
</style>
