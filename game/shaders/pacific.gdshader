shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform vec3 sun_vec=vec3(-.47,.09,-.88);
uniform sampler2D swell : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable,filter_linear_mipmap;
uniform sampler2D reflection : source_color,filter_linear,repeat_disable;
uniform bool reflected=false;
uniform vec2 sector_offset=vec2(0.);
varying vec3 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 p=world.xz+sector_offset;
	vec3 v=normalize(world-CAMERA_POSITION_WORLD);
	float dist=length(VERTEX);
	float t=TIME;
	vec2 gust=texture(noise_tex,p*.0024+t*.00099).rg;
	vec3 wave=texture(swell,p*.0035+vec2(-.0008,.0021)*t).rgb;
	vec3 ripple=texture(swell,p*.018-vec2(.001,.0067)*t+.011*wave.rg).rgb;
	vec3 cap=texture(swell,p.yx*.062-vec2(.012,.004)*t).rgb;
	vec2 s=((wave.rg-.5)*.32+(ripple.rg-.5)*.21+(cap.rg-.5)*.12)*(.48+.64*gust.x);
	vec3 n=normalize(vec3(s.x,1.,s.y));
	vec3 r=reflect(v,n);
	float d=length(r-sun_vec);
	float facing=clamp(dot(n,-v),0.,1.);
	float fres=pow(1.-facing,4.);
	float strip=exp(-10.5*length(normalize(v.xz)-normalize(sun_vec.xz)));
	vec3 water=mix(vec3(.008,.028,.048),vec3(.027,.085,.10),gust.x);
	vec3 sky=mix(vec3(.148,.19,.235),vec3(.125,.204,.272),smoothstep(0.,.58,r.y));
	sky+=vec3(.77,.285,.089)*strip;
	if(reflected){
		vec2 st=vec2(SCREEN_UV.x,1.-SCREEN_UV.y)+vec2(s.x,-s.y)*.161*vec2(.54,1.);
		vec3 scene=texture(reflection,clamp(st,vec2(.001),vec2(.999))).rgb;
		sky=mix(sky,scene*vec3(.894,.898,.957),.86);
	}
	vec3 c=mix(water,sky,.18+.48*fres);
	float sun=exp(-26.*d)*2.8+exp(-d*d*1190.)*11.;
	c+=vec3(1.,.49,.143)*sun;
	c+=vec3(.88,.342,.148)*strip*(.08+.36*wave.b)*(.23+.74*fres);
	c+=smoothstep(.84,.98,.38*cap.b+.62*ripple.b)*.235;
	c *= (.73+.39*wave.b+.17*gust.g);
	float mist=1.-exp(-.00063*dist);
	c=mix(c,vec3(.453,.352,.274)+vec3(.24,.11,.038)*strip,mist);
	ALBEDO=c;
}
