<script>
	import { untrack } from 'svelte';
	/** @type {{ bilder: { url: string, caption: string }[], start?: number, onschliessen: () => void }} */
	let { bilder, start = 0, onschliessen } = $props();

	// Startbild nur beim Öffnen übernehmen, danach blättert die Galerie selbst
	let index = $state(untrack(() => start));
	let aktuell = $derived(bilder[index]);

	const weiter = () => (index = (index + 1) % bilder.length);
	const zurueck = () => (index = (index - 1 + bilder.length) % bilder.length);

	function taste(/** @type {KeyboardEvent} */ e) {
		if (e.key === 'ArrowRight') weiter();
		if (e.key === 'ArrowLeft') zurueck();
		if (e.key === 'Escape') onschliessen();
	}
</script>

<svelte:window onkeydown={taste} />

<div class="galerie" role="dialog" aria-modal="true" aria-label="Bildergalerie">
	<button class="zu" type="button" onclick={onschliessen} aria-label="Schließen">✕</button>
	<button class="pfeil links" type="button" onclick={zurueck} aria-label="Vorheriges Bild">‹</button>
	<figure>
		<img src={aktuell.url} alt={aktuell.caption} />
		{#if aktuell.caption}<figcaption>{aktuell.caption}</figcaption>{/if}
		<p>{index + 1} / {bilder.length}</p>
	</figure>
	<button class="pfeil rechts" type="button" onclick={weiter} aria-label="Nächstes Bild">›</button>
</div>

<style>
	.galerie { position: fixed; inset: 0; background: rgb(0 0 0 / 0.92); display: grid; grid-template-columns: auto 1fr auto; align-items: center; z-index: 10; color: #fff; }
	figure { margin: 0; text-align: center; }
	img { max-width: 100%; max-height: 82vh; object-fit: contain; }
	.pfeil, .zu { background: none; color: #fff; font-size: 2.5rem; border: none; padding: 1rem; }
	.zu { position: absolute; top: 0.5rem; right: 0.5rem; font-size: 1.6rem; }
</style>