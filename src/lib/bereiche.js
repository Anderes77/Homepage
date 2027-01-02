// Die Bereiche der Seite. Reihenfolge = Reihenfolge in Navigation und Kacheln.
/** @type {{ route: import('$app/types').RouteId, titel: string, text: string }[]} */
export const bereiche = [
	{ route: '/projekte', titel: 'Projekte', text: 'Apps und Webseiten' },
	{ route: '/bogen', titel: 'Bogen und Blasrohr', text: 'Ausrüstung und Trefferbuch' },
	{ route: '/twitch', titel: 'Twitch', text: 'Moderation' },
	{ route: '/gaming', titel: 'PC-Gaming', text: 'Spiele und Meinungen' },
	{ route: '/reisen', titel: 'Reisen', text: 'Globus und Fotos' },
	{ route: '/ueber-mich', titel: 'Über mich', text: 'Wer hinter der Seite steckt' }
];
