shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D dye : filter_linear_mipmap,repeat_enable;
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec3 pigment=vec3(1.);
uniform bool slate=false;
uniform bool plaster=false;
varying vec3 world;
varying vec2 plane;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 size=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	plane=vec2(VERTEX.z*size.z,VERTEX.x*size.x);
}
void fragment(){
	float fade=1.-smoothstep(18.,81.,length(VERTEX));
	vec2 uv=vec2((world.x+world.z)*.25,world.y*.241);
	vec3 weather=texture(dye,uv*vec2(1.,.481)).rgb;
	vec3 grit=texture(stone,uv*vec2(1.,.9)).rgb;
	float noise=texture(dye,uv*vec2(.479,2.967)).b;
	vec3 paint=pigment*mix(.72,1.08,noise)*(.66+1.18*grit);
	paint*=.72+.43*weather.r;
	if(slate){
		vec2 tiles=plane*vec2(3.45,4.14);
		tiles.x+=mod(floor(tiles.y),2.)*.5;
		vec2 edges=abs(fract(tiles)-.5);
		float lip=smoothstep(.412,.492,edges.y);
		float space=smoothstep(.453,.49,edges.x);
		float change=fract(sin(dot(floor(tiles),vec2(.5261,5.369)))*259.71);
		paint*=mix(.73,(1.-.68*max(lip,space))*(.69+.32*change)*(.77+.32*fract(tiles.y)),fade);
		ROUGHNESS=.67;
	}else if(plaster){
		float line=abs(fract(world.y*.92)-.5);
		paint*=mix(.9,.77+.33*grit.b-.29*smoothstep(.473,.498,line),fade);
		ROUGHNESS=.86;
	}else{
		float h=world.y*5.6;
		float lip=smoothstep(.81,1.,fract(h));
		float board=.86+.16*fract(sin(floor(h)*27.147)*554.95);
		float ledge=(.81+.26*fract(h))*(1.-.573*lip)*board;
		paint*=mix(.84,ledge,fade);
		ROUGHNESS=.74+.11*noise;
	}
	ALBEDO=paint;
	SPECULAR=.235;
}
