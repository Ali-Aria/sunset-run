shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D base_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grit_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D verge : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rain = .34;
varying vec3 point;

float bar(float x,float w){
	float fw = clamp(fwidth(x)*.66,.001,.72);
	return 1.-smoothstep(-fw,fw,abs(x)-w);
}
void vertex(){point=VERTEX;}
void fragment(){
	vec2 uv=UV;
	float x=abs(uv.x);
	vec3 ran=texture(noise_tex,uv*vec2(.027,.0083)).rgb;
	vec3 low=texture(noise_tex,uv*vec2(.0049,.0061)+.37).rgb;
	vec3 fine=texture(noise_tex,uv*.17).rgb;
	vec2 tc=uv*.192;
	vec3 gravel=texture(base_tex,tc).rgb;
	vec3 pitted=texture(base_tex,vec2(-uv.y,uv.x)*.056+ran.rg*.047).rgb;
	float rough=texture(rough_tex,tc).r;
	vec3 c=mix(gravel,pitted,.28);
	float patina=.51+.40*ran.g+.37*low.b;
	float ruts=pow(abs(sin((x-.037)*1.665)),5.);
	float wear=(1.-smoothstep(.02,.42,min(abs(x-1.04),abs(x-2.65))))*(.35+.65*ran.b);
	float lane=1.-smoothstep(3.54,3.86,x);
	float moss= smoothstep(4.24,5.15,x + ran.r*.42 + fine.g*.17);
	c *= vec3(.70,.74,.79)*patina*(.94-.24*wear-.14*(1.-lane));
	c=mix(c,texture(verge,uv*.37).rgb*.65,moss);
	float runoff=smoothstep(.41,.79,ran.r*.71+low.g*.44+fine.r*.13+wear*.095);
	float wet=clamp(rain*(.25+runoff*1.52+wear*.52)+.16*low.g,0.,1.);
	float shade=smoothstep(2080.,2290.,uv.y)*(1.-smoothstep(3510.,3770.,uv.y));
	wet=mix(wet,.78+.22*runoff,shade);
	wet*=1.-moss;
	c*=1.-.37*wet;
	float line1=bar(x-.111,.061);
	float line2=bar(x-3.76,.074);
	float scuff=clamp(.26+fine.r*.63+fine.g*.4+ran.r*.4-gravel.b*.87,.15,1.);
	c=mix(c,vec3(.88,.48,.059)*(.71+.34*fine.r),line1*scuff);
	c=mix(c,vec3(.80,.773,.70),line2*scuff);
	// Painted lay-by at the harbour, aligned to Roadbook's stopping zone.
	if(uv.y>10709. && uv.y<10791. && uv.x>2.61){
		float stripe=bar(uv.x-3.76,.204);
		float cap=bar(abs(uv.y-10750.)-40.,.15)*bar(uv.x-3.78,1.10);
		float blue=max(stripe*bar(uv.y-10750.,40.),cap);
		c=mix(c,vec3(.024,.52,.84),blue*.94);
	}
	float decal=max(line1,line2);
	float bore=smoothstep(4559.,4568.,uv.y)*(1.-smoothstep(5022.,5030.,uv.y));
	float lamp=.5+.5*cos(uv.y*.698132);
	float farfade=smoothstep(31.,118.,-VERTEX.z);
	vec2 bump=texture(grit_tex,tc).xy*2.-1.;
	vec2 tilted=texture(grit_tex,tc*.32).xy*2.-1.;
	vec3 T=normalize(dFdx(VERTEX)*dFdy(uv).y-dFdy(VERTEX)*dFdx(uv).y);
	vec3 B=normalize(cross(NORMAL,T));
	vec2 grad=mix(bump,tilted,.26)*(.28-.09*wet)*(1.-.67*farfade)+(fine.gb-.5)*.017;
	NORMAL=normalize(NORMAL+T*grad.x+B*grad.y);
	ALBEDO=c*mix(1.,.27,bore);
	SPECULAR=.318+wet*.22;
	ROUGHNESS=clamp(mix(.45+.29*rough,.25+.13*ran.b,wet)+.075*decal+.06*farfade,.19,.93);
	METALLIC=.036*wet;
	EMISSION=bore*vec3(.89,.44,.146)*(.05+.075*lamp)*(.38+2.3*c);
}
