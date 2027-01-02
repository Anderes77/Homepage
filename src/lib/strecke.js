// Echte Strecken zwischen zwei Orten einer Reise berechnen.
// Wird nur im Admin-Bereich beim Speichern aufgerufen; das Ergebnis steht danach in places.route,
// die Reisen-Seite fragt also nie selbst einen fremden Dienst ab.
//
// Dienste (beide mit Daten von OpenStreetMap, Hinweis auf der Reisen-Seite):
// - OSRM-Server der FOSSGIS für Auto, Bus und zu Fuß: höchstens 1 Anfrage pro Sekunde, kein Massenabruf
// - Overpass API für Gleise (Zug, Shinkansen, U-Bahn): wenige Abfragen am Tag, kleine Ausschnitte

const OSRM = 'https://routing.openstreetmap.de';
const OVERPASS = 'https://overpass-api.de/api/interpreter';

/** @typedef {[number, number]} Punkt  [Länge, Breite] wie in GeoJSON */
/** @typedef {{ lat: number, lng: number }} Ort */
/** @typedef {{ route: Punkt[] | null, endgueltig: boolean, hinweis: string }} Ergebnis */

/** Entfernung zweier Punkte in Metern (Haversine) */
export function abstand(/** @type {Ort} */ a, /** @type {Ort} */ b) {
	const r = Math.PI / 180;
	const dLat = (b.lat - a.lat) * r;
	const dLng = (b.lng - a.lng) * r;
	const h = Math.sin(dLat / 2) ** 2 + Math.cos(a.lat * r) * Math.cos(b.lat * r) * Math.sin(dLng / 2) ** 2;
	return 2 * 6371000 * Math.asin(Math.sqrt(h));
}

/**
 * Schlüssel einer Strecke: Ändert sich Start, Ziel oder Verkehrsmittel, passt die gespeicherte Strecke nicht mehr.
 * @param {Ort & { id: string }} von
 * @param {Ort} nach
 * @param {string} modus
 */
export function streckenSchluessel(von, nach, modus) {
	const p = (/** @type {Ort} */ o) => `${o.lat.toFixed(5)},${o.lng.toFixed(5)}`;
	return `${von.id}|${p(von)}|${p(nach)}|${modus}`;
}

/**
 * Bogen auf der Erdkugel (Großkreis) für Flug und Fähre, ohne fremden Dienst.
 * Längengrade laufen über ±180° hinaus weiter, damit die Linie die Datumsgrenze sauber überquert.
 * @param {Ort} a
 * @param {Ort} b
 * @returns {Punkt[]}
 */
export function grosskreis(a, b, schritte = 64) {
	const r = Math.PI / 180;
	const [f1, l1, f2, l2] = [a.lat * r, a.lng * r, b.lat * r, b.lng * r];
	const d = abstand(a, b) / 6371000;
	if (d < 1e-6) return [[a.lng, a.lat], [b.lng, b.lat]];
	/** @type {Punkt[]} */
	const punkte = [];
	for (let i = 0; i <= schritte; i++) {
		const t = i / schritte;
		const A = Math.sin((1 - t) * d) / Math.sin(d);
		const B = Math.sin(t * d) / Math.sin(d);
		const x = A * Math.cos(f1) * Math.cos(l1) + B * Math.cos(f2) * Math.cos(l2);
		const y = A * Math.cos(f1) * Math.sin(l1) + B * Math.cos(f2) * Math.sin(l2);
		const z = A * Math.sin(f1) + B * Math.sin(f2);
		let lng = Math.atan2(y, x) / r;
		const lat = Math.atan2(z, Math.sqrt(x * x + y * y)) / r;
		// Sprung über die Datumsgrenze vermeiden
		if (punkte.length) {
			const vorher = punkte[punkte.length - 1][0];
			while (lng - vorher > 180) lng -= 360;
			while (lng - vorher < -180) lng += 360;
		}
		punkte.push([lng, lat]);
	}
	return punkte;
}

/**
 * Linie vereinfachen (Douglas-Peucker) und auf 5 Nachkommastellen (ca. 1 m) runden.
 * Toleranz in Grad: 0.0003 ≈ 30 m, das sieht man auf dem Globus nicht.
 * @param {Punkt[]} punkte
 * @returns {Punkt[]}
 */
export function vereinfachen(punkte, toleranz = 0.0003) {
	if (punkte.length <= 2) return punkte.map(([x, y]) => [runden(x), runden(y)]);
	const behalten = new Uint8Array(punkte.length);
	behalten[0] = behalten[punkte.length - 1] = 1;
	/** @type {[number, number][]} */
	const stapel = [[0, punkte.length - 1]];
	while (stapel.length) {
		const [a, b] = /** @type {[number, number]} */ (stapel.pop());
		const [ax, ay] = punkte[a];
		const [bx, by] = punkte[b];
		const dx = bx - ax;
		const dy = by - ay;
		const laenge = Math.hypot(dx, dy) || 1e-12;
		let maxAbstand = 0;
		let index = -1;
		for (let i = a + 1; i < b; i++) {
			const [px, py] = punkte[i];
			const d = Math.abs(dy * px - dx * py + bx * ay - by * ax) / laenge;
			if (d > maxAbstand) {
				maxAbstand = d;
				index = i;
			}
		}
		if (index > 0 && maxAbstand > toleranz) {
			behalten[index] = 1;
			stapel.push([a, index], [index, b]);
		}
	}
	return punkte.filter((_, i) => behalten[i]).map(([x, y]) => [runden(x), runden(y)]);
}
const runden = (/** @type {number} */ x) => Math.round(x * 1e5) / 1e5;

/** Kurz warten (OSRM erlaubt höchstens eine Anfrage pro Sekunde) */
export const warten = (/** @type {number} */ ms) => new Promise((r) => setTimeout(r, ms));

/**
 * Straße oder Fußweg über OSRM.
 * @param {Ort} von
 * @param {Ort} nach
 * @param {'car' | 'foot'} profil
 * @returns {Promise<Ergebnis>}
 */
async function osrm(von, nach, profil) {
	const url = `${OSRM}/routed-${profil}/route/v1/driving/${von.lng},${von.lat};${nach.lng},${nach.lat}?overview=full&geometries=geojson`;
	const antwort = await fetch(url);
	if (!antwort.ok) return { route: null, endgueltig: false, hinweis: `OSRM antwortet mit Fehler ${antwort.status}` };
	const daten = await antwort.json();
	if (daten.code !== 'Ok' || !daten.routes?.length) {
		return { route: null, endgueltig: true, hinweis: 'Keine Straßenverbindung gefunden, gerade Linie bleibt' };
	}
	return { route: daten.routes[0].geometry.coordinates, endgueltig: true, hinweis: '' };
}

/** Welche Gleise für welches Verkehrsmittel, und bis zu welcher Entfernung wir es versuchen */
// anteil: Breite des Streifens um die Luftlinie (Anteil der Entfernung), zwischen minM und maxM Metern.
// Der Shinkansen weicht stark von der Luftlinie ab (Küste), hat aber wenige Gleise, deshalb ein breiter Streifen.
const GLEISE = {
	shinkansen: { filter: '["railway"="rail"]["highspeed"="yes"]', maxKm: 1500, anteil: 0.2, minM: 5000, maxM: 100000 },
	zug: { filter: '["railway"="rail"][!"service"]', maxKm: 600, anteil: 0.15, minM: 2000, maxM: 25000 },
	ubahn: { filter: '["railway"~"^(subway|light_rail)$"][!"service"]', maxKm: 80, anteil: 0.15, minM: 1000, maxM: 5000 }
};

/**
 * Bahnstrecke: Gleise in einem Streifen entlang der Luftlinie bei Overpass laden,
 * daraus ein Netz bauen und im Browser den kürzesten Weg suchen (Dijkstra).
 * @param {Ort} von
 * @param {Ort} nach
 * @param {'shinkansen' | 'zug' | 'ubahn'} modus
 * @returns {Promise<Ergebnis>}
 */
async function bahn(von, nach, modus) {
	const { filter, maxKm, anteil, minM, maxM } = GLEISE[modus];
	const km = abstand(von, nach) / 1000;
	if (km > maxKm) return { route: null, endgueltig: true, hinweis: `Über ${maxKm} km sucht die Seite keine Gleise, gerade Linie bleibt` };

	// Streifen um die Luftlinie: Breite wächst mit der Entfernung, beim zweiten Versuch doppelt so breit
	for (const faktor of [1, 2]) {
		const radius = Math.round(Math.min(maxM, Math.max(minM, km * 1000 * anteil)) * faktor);
		const linie = grosskreis(von, nach, Math.max(2, Math.ceil(km / 25)));
		const around = linie.map(([lng, lat]) => `${lat.toFixed(4)},${lng.toFixed(4)}`).join(',');
		// out skel geom: nur Punkte und Verbindungen, ohne Namen und Tags (spart gut die Hälfte der Daten)
		const abfrage = `[out:json][timeout:25];way${filter}(around:${radius},${around});out skel geom;`;
		const antwort = await fetch(OVERPASS, {
			method: 'POST',
			headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
			body: 'data=' + encodeURIComponent(abfrage)
		});
		if (!antwort.ok) return { route: null, endgueltig: false, hinweis: `Overpass antwortet mit Fehler ${antwort.status}` };
		const daten = await antwort.json();
		const weg = kuerzesterWeg(daten.elements ?? [], von, nach, Math.max(3000, radius));
		if (weg) return { route: weg, endgueltig: true, hinweis: '' };
		await warten(1000);
	}
	return { route: null, endgueltig: true, hinweis: 'Keine durchgehenden Gleise gefunden, gerade Linie bleibt' };
}

/**
 * Kürzester Weg über ein Gleisnetz aus Overpass-Wegen (out geom liefert nodes und geometry).
 * @param {{ type: string, id?: number, nodes?: number[], geometry?: { lat: number, lon: number }[] }[]} elemente
 * @param {Ort} von
 * @param {Ort} nach
 * @param {number} maxFang  so weit darf der nächste Gleispunkt vom Ort entfernt sein (Meter)
 * @returns {Punkt[] | null}
 */
export function kuerzesterWeg(elemente, von, nach, maxFang) {
	/** @type {Map<number, Ort>} */
	const knoten = new Map();
	/** @type {Map<number, [number, number][]>} Nachbarn mit Entfernung */
	const kanten = new Map();
	/** @type {Map<number, number>} zu welchem Weg ein Knoten gehört (für die Verbindung paralleler Gleise) */
	const weg = new Map();
	const verbinden = (/** @type {number} */ a, /** @type {number} */ b, /** @type {number} */ m) => {
		if (!kanten.has(a)) kanten.set(a, []);
		/** @type {[number, number][]} */ (kanten.get(a)).push([b, m]);
	};
	for (const w of elemente) {
		if (w.type !== 'way' || !w.nodes || !w.geometry || w.nodes.length !== w.geometry.length) continue;
		for (let i = 0; i < w.nodes.length; i++) {
			const g = w.geometry[i];
			if (!g) continue;
			knoten.set(w.nodes[i], { lat: g.lat, lng: g.lon });
			if (!weg.has(w.nodes[i])) weg.set(w.nodes[i], w.id ?? 0);
			if (i > 0 && w.geometry[i - 1]) {
				const m = abstand({ lat: w.geometry[i - 1].lat, lng: w.geometry[i - 1].lon }, { lat: g.lat, lng: g.lon });
				verbinden(w.nodes[i - 1], w.nodes[i], m);
				verbinden(w.nodes[i], w.nodes[i - 1], m);
			}
		}
	}
	if (knoten.size === 0) return null;

	// Mehrgleisige Strecken: Jedes Gleis ist in OpenStreetMap ein eigener Weg, verbunden nur über Weichen.
	// Deshalb nahe nebeneinander liegende Punkte verschiedener Wege (bis BRUECKE Meter) verbinden,
	// mit Aufschlag, damit die Suche normale Gleise bevorzugt. Raster für schnelle Nachbarsuche.
	const BRUECKE = 30;
	const zelle = 0.0004; // ca. 30–45 m
	/** @type {Map<string, number[]>} */
	const raster = new Map();
	for (const [id, k] of knoten) {
		const s = `${Math.floor(k.lat / zelle)},${Math.floor(k.lng / zelle)}`;
		if (!raster.has(s)) raster.set(s, []);
		/** @type {number[]} */ (raster.get(s)).push(id);
	}
	for (const [id, k] of knoten) {
		const zy = Math.floor(k.lat / zelle);
		const zx = Math.floor(k.lng / zelle);
		for (let dy = -1; dy <= 1; dy++) {
			for (let dx = -1; dx <= 1; dx++) {
				for (const anderer of raster.get(`${zy + dy},${zx + dx}`) ?? []) {
					if (anderer <= id || weg.get(anderer) === weg.get(id)) continue;
					const m = abstand(k, /** @type {Ort} */ (knoten.get(anderer)));
					if (m <= BRUECKE) {
						verbinden(id, anderer, m * 3 + 20);
						verbinden(anderer, id, m * 3 + 20);
					}
				}
			}
		}
	}

	const naechster = (/** @type {Ort} */ o) => {
		let bester = -1;
		let besteM = Infinity;
		for (const [id, k] of knoten) {
			const m = abstand(o, k);
			if (m < besteM) {
				besteM = m;
				bester = id;
			}
		}
		return besteM <= maxFang ? bester : -1;
	};
	const start = naechster(von);
	const ziel = naechster(nach);
	if (start < 0 || ziel < 0) return null;

	// Dijkstra mit einfachem Binär-Heap
	/** @type {Map<number, number>} */
	const dist = new Map([[start, 0]]);
	/** @type {Map<number, number>} */
	const vorher = new Map();
	/** @type {[number, number][]} */
	const heap = [[0, start]];
	const hoch = (/** @type {number} */ i) => {
		while (i > 0) {
			const p = (i - 1) >> 1;
			if (heap[p][0] <= heap[i][0]) break;
			[heap[p], heap[i]] = [heap[i], heap[p]];
			i = p;
		}
	};
	const runter = (/** @type {number} */ i) => {
		for (;;) {
			const l = 2 * i + 1;
			const r = l + 1;
			let k = i;
			if (l < heap.length && heap[l][0] < heap[k][0]) k = l;
			if (r < heap.length && heap[r][0] < heap[k][0]) k = r;
			if (k === i) break;
			[heap[k], heap[i]] = [heap[i], heap[k]];
			i = k;
		}
	};
	while (heap.length) {
		const [d, u] = heap[0];
		const letztes = /** @type {[number, number]} */ (heap.pop());
		if (heap.length) {
			heap[0] = letztes;
			runter(0);
		}
		if (d > (dist.get(u) ?? Infinity)) continue;
		if (u === ziel) break;
		for (const [v, m] of kanten.get(u) ?? []) {
			const neu = d + m;
			if (neu < (dist.get(v) ?? Infinity)) {
				dist.set(v, neu);
				vorher.set(v, u);
				heap.push([neu, v]);
				hoch(heap.length - 1);
			}
		}
	}
	if (!dist.has(ziel)) return null;

	/** @type {Punkt[]} */
	const pfad = [];
	for (let k = ziel; ; k = /** @type {number} */ (vorher.get(k))) {
		const o = /** @type {Ort} */ (knoten.get(k));
		pfad.push([o.lng, o.lat]);
		if (k === start) break;
	}
	pfad.reverse();
	// Vom Ort zum ersten Gleispunkt und vom letzten Gleispunkt zum Ort
	return [[von.lng, von.lat], ...pfad, [nach.lng, nach.lat]];
}

/**
 * Strecke für ein Verkehrsmittel berechnen.
 * @param {Ort} von
 * @param {Ort} nach
 * @param {string} modus  Schlüssel aus verkehr.js
 * @returns {Promise<Ergebnis>}
 */
export async function berechneStrecke(von, nach, modus) {
	try {
		/** @type {Ergebnis} */
		let e;
		if (modus === 'auto' || modus === 'bus') e = await osrm(von, nach, 'car');
		else if (modus === 'zu_fuss') e = await osrm(von, nach, 'foot');
		else if (modus === 'shinkansen' || modus === 'zug' || modus === 'ubahn') e = await bahn(von, nach, modus);
		else if (modus === 'flug' || modus === 'faehre') e = { route: grosskreis(von, nach), endgueltig: true, hinweis: '' };
		else e = { route: null, endgueltig: true, hinweis: '' };
		return e.route ? { ...e, route: vereinfachen(e.route) } : e;
	} catch (fehler) {
		// Netzwerkfehler: nicht speichern, beim nächsten Speichern erneut versuchen
		return { route: null, endgueltig: false, hinweis: 'Dienst nicht erreichbar: ' + /** @type {Error} */ (fehler).message };
	}
}

/**
 * Besuchte Orte je Reise nach Datum (ohne Datum ans Ende) und die Strecken dazwischen.
 * Dieselbe Reihenfolge wie auf dem Globus.
 * @template {Ort & { id: string, kind?: string, trip?: string | null, visited_from?: string | null, travel_mode?: string | null }} T
 * @param {T[]} orte
 * @returns {{ von: T, nach: T, modus: string }[]}
 */
export function streckenListe(orte) {
	/** @type {Record<string, T[]>} */
	const proReise = {};
	for (const o of orte) {
		if (o.kind === 'wish' || !o.trip) continue;
		(proReise[o.trip] ??= []).push(o);
	}
	const liste = [];
	for (const orteDerReise of Object.values(proReise)) {
		const sortiert = [...orteDerReise].sort((a, b) => (a.visited_from ?? '9999').localeCompare(b.visited_from ?? '9999'));
		for (let i = 1; i < sortiert.length; i++) {
			liste.push({ von: sortiert[i - 1], nach: sortiert[i], modus: sortiert[i].travel_mode || 'unbekannt' });
		}
	}
	return liste;
}
