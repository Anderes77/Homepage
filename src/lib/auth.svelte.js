import { supabase } from '#lib/supabase.js';

// Gemeinsamer Anmeldestatus für alle Seiten (Universal Reactivity aus dem Tutorial)
export const auth = $state({
	ready: false, // erst true, wenn die Sitzung geprüft ist
	/** @type {import('@supabase/supabase-js').Session | null} */
	session: null,
	isMember: false,
	isAdmin: false,
	aal: 'aal1',
	displayName: '', // Anzeigename aus profiles für die Begrüßung
	/** @type {string[]} Bereiche, die diese Person sehen darf */
	sections: []
});

let started = false;

export function startAuth() {
	if (started) return;
	started = true;
	supabase.auth.onAuthStateChange((_event, session) => {
		auth.session = session;
		// Supabase-Aufrufe nicht direkt im Callback abwarten, sondern danach
		setTimeout(loadRoles, 0);
	});
}

export async function loadRoles() {
	if (!auth.session) {
		auth.isMember = false;
		auth.isAdmin = false;
		auth.sections = [];
		auth.displayName = '';
		auth.ready = true;
		return;
	}
	const { data: aalData } = await supabase.auth.mfa.getAuthenticatorAssuranceLevel();
	auth.aal = aalData?.currentLevel ?? 'aal1';
	// Die RLS-Regeln liefern nur eigene Zeilen: so sehen wir Rolle und Mitgliedschaft
	const [{ data: admin }, { data: groups }, { data: sections }, { data: profil }] = await Promise.all([
		supabase.from('admins').select('user_id').maybeSingle(),
		supabase.from('memberships').select('group_id').limit(1),
		supabase.from('sections').select('id').order('sort'),
		supabase.from('profiles').select('display_name').eq('id', auth.session.user.id).maybeSingle()
	]);
	auth.isAdmin = !!admin;
	auth.isMember = (groups?.length ?? 0) > 0;
	auth.sections = (sections ?? []).map((s) => s.id);
	auth.displayName = profil?.display_name ?? '';
	auth.ready = true;
}