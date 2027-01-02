// Etappe 13: Alle Fotos aus dem Bucket "fotos" auf den PC sichern.
// Aufruf im Repo-Ordner:  node --env-file=.env scripts/fotos-sichern.mjs D:\Sicherung\homepage\2027-01-02\fotos
// Meldet sich als Admin an (E-Mail, Passwort, Code aus der Authenticator-App).
// Nur mit Zwei-Faktor sieht ein Admin laut RLS alle Fotos. Kein Secret Key nötig, nichts wird gespeichert.
import { createClient } from '@supabase/supabase-js';
import { mkdir, writeFile } from 'node:fs/promises';
import { dirname, join, resolve, sep } from 'node:path';
import { pathToFileURL } from 'node:url';

const BUCKET = 'fotos';

/**
 * Fragt eine Zeile im Terminal ab. Mit versteckt = true erscheinen Sternchen statt der Eingabe (Passwort).
 * @param {string} text
 * @param {boolean} [versteckt]
 * @returns {Promise<string>}
 */
function frage(text, versteckt = false) {
	const stdin = process.stdin;
	process.stdout.write(text);
	return new Promise((fertig) => {
		let eingabe = '';
		stdin.setRawMode(true);
		stdin.setEncoding('utf8');
		stdin.resume();
		/** @param {string} tasten */
		const beiTaste = (tasten) => {
			for (const t of tasten) {
				if (t === '\r' || t === '\n') {
					stdin.setRawMode(false);
					stdin.pause();
					stdin.off('data', beiTaste);
					process.stdout.write('\n');
					fertig(eingabe.trim());
					return;
				}
				if (t === '\u0003') process.exit(130); // Strg+C
				if (t === '\u007f' || t === '\b') {
					if (eingabe) {
						eingabe = eingabe.slice(0, -1);
						process.stdout.write('\b \b');
					}
				} else if (t >= ' ') {
					eingabe += t;
					process.stdout.write(versteckt ? '*' : t);
				}
			}
		};
		stdin.on('data', beiTaste);
	});
}

/**
 * Listet alle Dateien unterhalb von ordner, auch in Unterordnern.
 * Ordner erkennt man daran, dass sie keine id haben.
 * @param {any} storage  supabase.storage.from(BUCKET)
 * @param {string} ordner
 * @returns {Promise<string[]>}
 */
export async function alleDateien(storage, ordner = '') {
	/** @type {string[]} */
	const pfade = [];
	const seite = 1000;
	for (let offset = 0; ; offset += seite) {
		const { data, error } = await storage.list(ordner, { limit: seite, offset, sortBy: { column: 'name', order: 'asc' } });
		if (error) throw new Error(`Liste von "${ordner || '/'}": ${error.message}`);
		for (const e of data) {
			const pfad = ordner ? `${ordner}/${e.name}` : e.name;
			if (e.id === null) pfade.push(...(await alleDateien(storage, pfad)));
			else if (e.name !== '.emptyFolderPlaceholder') pfade.push(pfad);
		}
		if (data.length < seite) break;
	}
	return pfade;
}

async function main() {
	const ziel = process.argv[2];
	if (!ziel) throw new Error('Bitte den Zielordner angeben, z. B. D:\\Sicherung\\homepage\\2027-01-02\\fotos');
	const zielAbs = resolve(ziel);
	// Schutz: nie in den Repo-Ordner sichern (Fotos gehören nie ins öffentliche Repository)
	const repo = process.cwd().toLowerCase();
	if (zielAbs.toLowerCase() === repo || zielAbs.toLowerCase().startsWith(repo + sep)) {
		throw new Error('Der Zielordner liegt im Repo-Ordner. Bitte einen Ordner außerhalb wählen.');
	}

	const url = process.env.SUPABASE_URL;
	const key = process.env.SUPABASE_PUBLISHABLE_KEY;
	if (!url || !key) throw new Error('SUPABASE_URL oder SUPABASE_PUBLISHABLE_KEY fehlt. Mit --env-file=.env starten.');
	const supabase = createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });

	const email = await frage('E-Mail (Admin): ');
	const password = await frage('Passwort: ', true);
	const login = await supabase.auth.signInWithPassword({ email, password });
	if (login.error) throw new Error(`Anmeldung: ${login.error.message}`);

	const faktoren = await supabase.auth.mfa.listFactors();
	const totp = faktoren.data?.totp?.[0];
	if (!totp) throw new Error('Keine Authenticator-App verbunden. Ohne Zwei-Faktor sieht der Admin nicht alle Fotos.');
	const code = await frage('Code aus der Authenticator-App: ');
	const mfa = await supabase.auth.mfa.challengeAndVerify({ factorId: totp.id, code });
	if (mfa.error) throw new Error(`Zwei-Faktor: ${mfa.error.message}`);

	const storage = supabase.storage.from(BUCKET);
	const pfade = await alleDateien(storage);
	console.log(`${pfade.length} Dateien im Bucket "${BUCKET}" gefunden.`);

	let fehler = 0;
	for (const [i, pfad] of pfade.entries()) {
		const { data, error } = await storage.download(pfad);
		if (error) {
			fehler++;
			console.error(`  Fehler bei ${pfad}: ${error.message}`);
			continue;
		}
		const datei = join(zielAbs, ...pfad.split('/'));
		await mkdir(dirname(datei), { recursive: true });
		await writeFile(datei, Buffer.from(await data.arrayBuffer()));
		process.stdout.write(`\r  ${i + 1} / ${pfade.length}`);
	}
	console.log(`\nFertig: ${pfade.length - fehler} von ${pfade.length} Dateien gesichert nach ${zielAbs}`);
	await supabase.auth.signOut();
	if (fehler) process.exitCode = 1;
}

// Nur ausführen, wenn direkt gestartet (nicht beim Import im Test)
if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
	main().catch((e) => {
		console.error(`\nAbbruch: ${e.message}`);
		process.exitCode = 1;
	});
}
