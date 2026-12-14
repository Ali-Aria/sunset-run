shader_type sky;
render_mode use_debanding;
uniform sampler2D sky_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D sky_b : filter_linear_mipmap, repeat_enable;
uniform float bearing = -0.48;
uniform float altitude = 0.092;
uniform float gain = 0.179;
uniform float storm = 0.68;

void sky() {
	vec3 dir = normalize(EYEDIR);
	float lon = atan(dir.x,-dir.z) - bearing;
	float lat = asin(clamp(dir.y,-1.0,1.0));
	float el = max(0.004,lat);
	// The two photographs are aligned to the same sun and horizon.
	vec2 p1 = vec2(.59985 + lon / TAU, .5 - (el + .1074-altitude) / PI);
	vec2 p2 = vec2(.61182 + lon / TAU, .5 - max(.001,el * .88) / PI);
	vec3 clear = textureLod(sky_a,p1,0.0).rgb;
	vec3 veil = textureLod(sky_b,p2,0.0).rgb;
	vec3 sunlight = vec3(sin(bearing)*cos(altitude),sin(altitude),-cos(bearing)*cos(altitude));
	float dist = length(dir-sunlight);
	clear = min(clear,vec3(12.0,7.1,3.1));
	vec3 c = mix(clear,veil,storm*smoothstep(.03,.37,dist)+.07);
	float dusk = pow(1.-smoothstep(-.04,.52,el),1.4);
	c *= mix(vec3(.53,.71,.97), vec3(1.81,.82,.49),dusk);
	c *= mix(1.12,.57,smoothstep(.02,.46,el));
	c += vec3(.91,.203,.066)*exp(-el*10.5)*(.32+.68*exp(-dist*1.9));
	c *= gain;
	c *= 1./(1.+.155*max(c.r-.55,0.));
	c += vec3(1.0,.42,.12)*.62*exp(-dist*11.);
	c += vec3(1.0,.57,.23)*1.18*exp(-dist*46.);
	c += vec3(22.0,12.5,5.8)*(1.-smoothstep(.0145,.0166,dist));
	c = mix(vec3(.125,.134,.146),c,smoothstep(-.125,-.012,lat));
	COLOR = max(vec3(0.),c);
}
