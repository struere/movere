// The spring step from src/init.luau, for one number.
export interface Spring {
	value: number;
	velocity: number;
	target: number;
}

export function stepSpring(s: Spring, frequency: number, zeta: number, dt: number): void {
	const w = 2 * Math.PI * frequency;
	const d = s.value - s.target;
	const v = s.velocity;
	let c11: number, c12: number, c21: number, c22: number;
	if (Math.abs(zeta - 1) < 1e-4) {
		const e = Math.exp(-w * dt);
		[c11, c12, c21, c22] = [e * (1 + w * dt), e * dt, -e * w * w * dt, e * (1 - w * dt)];
	} else if (zeta < 1) {
		const e = Math.exp(-zeta * w * dt);
		const wd = w * Math.sqrt(1 - zeta * zeta);
		const c = Math.cos(wd * dt);
		const sn = Math.sin(wd * dt);
		const alpha = (zeta * w) / wd;
		[c11, c12, c21, c22] = [e * (c + alpha * sn), (e * sn) / wd, (-e * w * w * sn) / wd, e * (c - alpha * sn)];
	} else {
		const g = w * Math.sqrt(zeta * zeta - 1);
		const r1 = -zeta * w + g;
		const r2 = -zeta * w - g;
		const e1 = Math.exp(r1 * dt);
		const e2 = Math.exp(r2 * dt);
		const k = 1 / (2 * g);
		[c11, c12, c21, c22] = [(r1 * e2 - r2 * e1) * k, (e1 - e2) * k, -w * w * (e1 - e2) * k, (r1 * e1 - r2 * e2) * k];
	}
	s.value = s.target + c11 * d + c12 * v;
	s.velocity = c21 * d + c22 * v;
}

export function atRest(s: Spring, frequency: number, precision: number): boolean {
	return Math.abs(s.value - s.target) <= precision && Math.abs(s.velocity) <= precision * 2 * Math.PI * frequency;
}
