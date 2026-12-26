// Foto im Browser verkleinern. Das neu gezeichnete Bild enthält keine
// EXIF-Daten mehr, also auch keine GPS-Position.
/**
 * @param {File} datei
 * @param {number} [maxKante]
 * @returns {Promise<Blob>}
 */
export async function verkleinern(datei, maxKante = 1600) {
	// from-image dreht Handyfotos richtig herum
	const bild = await createImageBitmap(datei, { imageOrientation: 'from-image' });
	const faktor = Math.min(1, maxKante / Math.max(bild.width, bild.height));
	const breite = Math.round(bild.width * faktor);
	const hoehe = Math.round(bild.height * faktor);

	const canvas = document.createElement('canvas');
	canvas.width = breite;
	canvas.height = hoehe;
	const ctx = canvas.getContext('2d');
	if (!ctx) throw new Error('Canvas wird nicht unterstützt');
	ctx.drawImage(bild, 0, 0, breite, hoehe);
	bild.close();

	return new Promise((ok, fehler) =>
		canvas.toBlob((blob) => (blob ? ok(blob) : fehler(new Error('Umwandeln fehlgeschlagen'))), 'image/jpeg', 0.85)
	);
}