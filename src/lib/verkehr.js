// Verkehrsmittel für die Reiseroute: Name, Symbol, Linienfarbe und Strichmuster (null = durchgezogen)
/** @type {Record<string, { name: string, symbol: string, farbe: string, strich: number[] | null }>} */
export const VERKEHR = {
	shinkansen: { name: 'Shinkansen', symbol: '🚄', farbe: '#1f5fbf', strich: null },
	zug: { name: 'Zug', symbol: '🚆', farbe: '#2e7d32', strich: null },
	ubahn: { name: 'U-Bahn', symbol: '🚇', farbe: '#7a3fd1', strich: [3, 1] },
	bus: { name: 'Bus', symbol: '🚌', farbe: '#c2410c', strich: [2, 1.5] },
	flug: { name: 'Flugzeug', symbol: '✈️', farbe: '#0f766e', strich: [0.6, 1.6] },
	auto: { name: 'Auto', symbol: '🚗', farbe: '#555555', strich: [2, 1.5] },
	faehre: { name: 'Fähre', symbol: '⛴️', farbe: '#0369a1', strich: [4, 2] },
	zu_fuss: { name: 'zu Fuß', symbol: '🚶', farbe: '#d7263d', strich: [0.2, 1.6] }
};

// Strecke ohne eingetragenes Verkehrsmittel
export const UNBEKANNT = { name: 'unbekannt', symbol: '', farbe: '#888888', strich: [2, 2] };
