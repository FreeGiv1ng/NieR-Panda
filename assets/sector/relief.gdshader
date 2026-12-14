shader_type spatial;
render_mode diffuse_lambert,specular_disabled;

// Vertex channels are authored in tools/p6_env/bake.gd. No TIME dependency:
// the campaign supplies a clock that stops on pause and resets on retry.
uniform float clock_s;
uniform float clean : hint_range(0,1);
uniform float drive;
uniform float integrity = 1.;
uniform float restored;
uniform float done;
varying vec3 light_tint;
varying vec3 pigment;

void vertex() {
	int mode = int(UV.x+0.5);
	float p = UV.y;
	float t = clock_s;
	vec3 paint = COLOR.rgb;
	vec3 mint = vec3(0.48,0.82,0.75);
	float glow = 0.0;
	if (mode == 1) {
		// Contra-rotating encoder dials.
		float a = p * (t * 0.74 + 0.13*sin(t*1.4));
		mat2 spin = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
		VERTEX.xz = spin * (VERTEX.xz-UV2)+UV2;
		NORMAL.xz = spin * NORMAL.xz;
		glow = 0.11;
	} else if (mode == 2) {
		float packet = 2.0*fract(p+t*0.23)-1.0;
		VERTEX.z += packet*UV2.x*UV2.y;
		VERTEX.y -= smoothstep(0.91,1.,abs(packet))*0.20;
		paint = mix(paint,mint,done);
		glow = 0.21;
	} else if (mode == 3) {
		glow = 0.08+0.25*smoothstep(0.1,0.95,sin(t*3.0-p*6.283));
	} else if (mode >= 4 && mode <= 6) {
		// Offset file layers reseat; dark remnants shrink into the stack.
		float dirty = 1.-clean;
		float sway = sin(p*16.7+t*1.55);
		if (mode == 6) {
			VERTEX.y -= 5.5*clean;
			VERTEX.y += dirty*(0.28*sin(p*35.0+t*1.9)-0.19);
			VERTEX.x += dirty*UV2.x*(0.67*sway+0.36);
			VERTEX.z += dirty*0.46*cos(t*1.2+p*32.0);
		} else {
			VERTEX.x += UV2.x*dirty*(sway*0.34+0.37*sin(31.0*p));
			VERTEX.z += dirty*0.34*cos(26.0*p+t*0.8);
			VERTEX.y += 0.10*UV2.y*sin(9.1*p+t);
			paint = mix(paint,vec3(0.68,0.83,0.82),0.59*clean);
			if (mode==5) {
				paint = mix(vec3(0.78,0.48,0.38),mint,clean);
				glow = 0.22;
			}
		}
	} else if (mode == 7 || mode == 8) {
		float wave = 0.5+0.5*sin(t*2.3+p);
		float online = step(UV2.x+0.5,integrity*6.0);
		VERTEX.y += (mix(-0.94,(wave-0.5)*(0.45+0.64*drive),online))*(1.0-done);
		if (mode==8) {
			paint = mix(paint,mint,max(done,drive));
			paint = mix(vec3(0.19,0.27,0.26),paint,online);
			glow = online*(0.05+wave*0.29+0.14*done);
		}
	} else if (mode >= 10) {
		vec2 radial = vec2(cos(UV2.x),sin(UV2.x));
		float chaos = (1.0-restored)*(0.40+0.60*drive);
		if (mode == 12) {
			float f = fract(t*0.24+p);
			VERTEX.xz += radial*(2.8-5.6*f)*UV2.y;
			VERTEX.y -= pow(abs(2.0*f-1.0),4.0)*5.0 + 5.7*restored;
			VERTEX.y += 0.28*chaos*sin(t*4.0+p*13.0);
		} else {
			float beat = sin(t*1.45+p-UV2.y*0.47);
			VERTEX.xz += radial*(0.31*beat*chaos + 0.18*restored);
			VERTEX.y += chaos*(0.48*beat+0.11*sin(t*4.4+p*4.0));
			paint = mix(paint,vec3(0.42,0.56,0.55),restored*0.89);
			if (mode==11) {
				paint = mix(paint,mint,restored);
				glow = 0.16 + chaos*(0.21+0.17*beat);
			}
		}
	}
	// Every moving surface stays below the playable plane, including cast shadows.
	VERTEX.y = min(VERTEX.y,-0.12);
	pigment = pow(paint,vec3(2.2));
	light_tint = pigment*glow;
}

void fragment() {
	ALBEDO = pigment;
	ROUGHNESS = 0.83;
	EMISSION = light_tint;
}
