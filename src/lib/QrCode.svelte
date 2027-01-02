<script>
	/** @type {{ text: string, groesse?: number }} */
	let { text, groesse = 180 } = $props();

	let bild = $state('');

	// qrcode erst im Browser laden, nur wenn ein QR-Code gebraucht wird
	$effect(() => {
		const inhalt = text;
		import('qrcode').then(({ default: QRCode }) =>
			QRCode.toDataURL(inhalt, { width: groesse, margin: 1, errorCorrectionLevel: 'M' })
		).then((url) => (bild = url));
	});
</script>

{#if bild}
	<img src={bild} alt="QR-Code zum Herunterladen" width={groesse} height={groesse} />
{/if}

<style>
	/* Weißer Rand, damit Handykameras den Code auch im dunklen Modus lesen */
	img { background: #fff; padding: 6px; border-radius: 8px; }
</style>
