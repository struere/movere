// Everything on the site that is specific to this library.
// Benchmark ids match the first column of the table in docs/DESIGN.md.
export const LIBRARY = {
	id: 'movere',
	name: 'Movere',
	title: 'Tweens & springs for Roblox',
	description: 'Fast, strictly typed cubic-bezier tweens and springs for Roblox and Luau, with no Tween instances.',
	summary:
		'Movere is an animation library for Roblox. Tweens and springs can be interrupted at any moment without a jump, and no Tween or NumberValue instances are created.',
	gettingStarted: 'Install Movere, start a tween or spring, and honor reduced motion.',
	design: 'The curve solver, the exact spring solution, and the shared scheduler.',
	tabs: ['Tween', 'Spring', 'Group'],
	readings: [
		{ label: 'Number spring', benchmark: 'spring_number_critical' },
		{ label: 'Number tween', benchmark: 'tween_number' },
		{ label: 'UDim2 tween', benchmark: 'tween_UDim2' },
	],
	benchmarks: {
		bezier_standard: 'Curve: Standard',
		bezier_easeInOut: 'Curve: EaseInOut',
		tween_number: 'Tween: number',
		tween_UDim2: 'Tween: UDim2',
		tween_Color3: 'Tween: Color3',
		tween_CFrame_slerp: 'Tween: CFrame',
		spring_number_critical: 'Spring: number',
		spring_UDim2_critical: 'Spring: UDim2',
		spring_number_underdamped: 'Spring: number, bouncy',
	},
	capabilitiesTitle: 'What Movere handles',
	capabilities: [
		{
			title: 'Interruption without a jump',
			text: 'SetTarget continues from the current value. Springs keep their velocity as well, so a change of direction looks like one movement.',
		},
		{
			title: 'Steady on bad frames',
			text: 'Springs use the exact solution of the motion instead of small simulated steps. A long frame lands where it should and cannot make one explode.',
		},
		{
			title: 'Reduced motion',
			text: 'Set Full, Reduced or Off for everything, for a group, or for a single track. Reduced is shorter and never bounces; Off goes straight to the target.',
		},
		{
			title: 'Idle means idle',
			text: 'All tracks share one frame connection, which disconnects when the last one stops. A failing callback or curve is warned and never stalls the others.',
		},
	],
};

export const ECOSYSTEM = [
	{ id: 'celer', name: 'Celer', role: 'Networking' },
	{ id: 'nuntiare', name: 'Nuntiare', role: 'Signals' },
	{ id: 'purgare', name: 'Purgare', role: 'Cleanup' },
	{ id: 'servare', name: 'Servare', role: 'Collections' },
	{ id: 'indicare', name: 'Indicare', role: 'Mouse' },
	{ id: 'fluere', name: 'Fluere', role: 'Reactive state' },
	{ id: 'movere', name: 'Movere', role: 'Animation' },
	{ id: 'premere', name: 'Premere', role: 'Input' },
	{ id: 'volvere', name: 'Volvere', role: 'Virtual lists' },
	{ id: 'tingere', name: 'Tingere', role: 'Color' },
	{ id: 'condere', name: 'Condere', role: 'Config' },
];
