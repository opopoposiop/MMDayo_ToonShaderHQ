// ユーザー変更不可。DXR には隣のピクセルの微分がないため、レイで読んだテクスチャだけミップ 0 を使う。
#ifdef YRZ_PASS_Trace
#define HQ_SAMPLE(texture,s,uv) texture.SampleLevel(s,uv,0)
#else
#define HQ_SAMPLE(texture,s,uv) texture.Sample(s,uv)
#endif

float3 morphColor(float3 rgb,float4 times,float4 plus,float neutral) {
    return lerp(neutral.xxx,rgb*times.rgb+plus.rgb,times.a+plus.a);
}

// Codex用覚書。切り抜き・スフィア・Toon のアルファを全パスで同じ順に評価する。影だけ別の閾値式にすると穴が埋まる。
void evaluateMaterial(uint model, MMDMaterial m, float3 normal, float2 uv, float2 subUV,
                      out float4 base, out float3 tint, out float alpha) {
    uint first=TextureTable[model];
    float3 n=normalize(normal);
    base=1;
    if (m.tex>=0) base=HQ_SAMPLE(Textures[NonUniformResourceIndex(first+m.tex)],HQWrap,uv);
    base.rgb=morphColor(YRZ::ToLinear(base.rgb),m.textureMulValue,m.textureAddValue,1);
    if (m.spTex>=0 && m.spmode>=1 && m.spmode<=3) {
        uint idx=NonUniformResourceIndex(first+m.spTex);
        float2 sphereUV=float2(dot(n,CameraRight),-dot(n,CameraUp))*.5+.5;
        float4 sp=m.spmode==3 ? HQ_SAMPLE(Textures[idx],HQWrap,subUV) : HQ_SAMPLE(Textures[idx],HQClamp,sphereUV);
        sp.rgb=morphColor(YRZ::ToLinear(sp.rgb),m.sphereMulValue,m.sphereAddValue,m.spmode==2 ? 0 : 1);
        base.rgb=m.spmode==2 ? base.rgb+sp.rgb : base.rgb*sp.rgb;
        base.a*=sp.a;
    }
    float4 toon=1;
    float level=saturate(.5-.5*dot(n,-LightDirection));
    if (m.toonFlag && m.toonTex>=0 && m.toonTex<10)
        toon=ToonAtlas.SampleLevel(HQClamp,float2((m.toonTex+.5)/10.0,level),0);
    else if (!m.toonFlag && m.toonTex>=0)
        toon=HQ_SAMPLE(Textures[NonUniformResourceIndex(first+m.toonTex)],HQClamp,float2(.5,level));
    tint=morphColor(YRZ::ToLinear(toon.rgb),m.toonMulValue,m.toonAddValue,1);
    alpha=saturate(m.diffuse.a*base.a*toon.a);
}

// Codex用覚書。入射先にも同じ二段影と Type2 を使う。別の照明式にすると床に映った服だけ色が変わる。
float3 toonLight(MMDMaterial m, float3 textureColor, float3 tint, float3 n, float visibility) {
    float cosine=dot(n,-LightDirection);
    float direct=lerp(.5*smoothstep(-.17,-.13,cosine),1,smoothstep(.08,.12,cosine));
    float3 light=YRZ::ToLinear(LightColor), diffuse=YRZ::ToLinear(m.diffuse.rgb);
    float3 ambient=YRZ::ToLinear(m.ambient);
    float3 lit=textureColor*diffuse*(ambient+light*tint);
    float3 color=textureColor*diffuse*(ambient+light*tint*(direct*visibility));
    if (HQType2>=.5 && any(light>0))
        color=lerp(hqShadowColor(lit),lit,saturate(direct*visibility));
    color+=textureColor*(YRZ::ToLinear(m.specular)*light*pow(saturate(cosine),max(1.0,m.shininess))*visibility
         +HQRim*pow(saturate(1-abs(dot(n,CameraForward))),max(1.0,HQRimPower)));
    return color;
}
