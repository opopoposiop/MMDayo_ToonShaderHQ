using namespace Dayo;
#include "surface-address.hlsli"
#include "shadow-color.hlsli"

#include "material.hlsli"

// ユーザー変更不可。マップ生成と読み取りで同じ基底を使う。カメラ移動で影が泳がないよう中心をテクセルに丸める。
float4 lightClip(float3 world) {
    float3 forward = normalize(LightDirection);
    float3 up = abs(forward.y) < 0.99 ? float3(0,1,0) : float3(0,0,1);
    float3 right = normalize(cross(up,forward));
    up = cross(forward,right);
    float span = max(8.0, HQShadowSpan);
    float3 anchor = CameraPosition + CameraForward * (Perspective ? min(span, 32.0) : 0.0);
    float2 origin = round(float2(dot(anchor,right),dot(anchor,up))*1024/span)*span/1024;
    return float4((float2(dot(world,right),dot(world,up))-origin)/span,
                  0.5+dot(world-anchor,forward)/(8*span),1);
}

float shadowCoverage(Texture2D<float> map, float3 world, float bias) {
    float3 clip = lightClip(world).xyz;
    float2 uv = clip.xy * float2(0.5,-0.5) + 0.5;
    if (any(uv <= 0) || any(uv >= 1) || clip.z <= 0 || clip.z >= 1) return 0;
    int2 p = int2(uv*2048);
    float count = 0;
    [unroll] for (int y=-1; y<=1; ++y) [unroll] for (int x=-1; x<=1; ++x) {
        float caster = map.Load(int3(clamp(p+int2(x,y),0,2047),0));
        count += (clip.z-bias > caster) ? 1.0 : 0.0;
    }
    return count/9;
}

bool groundPoint(float2 pixel, out float3 world) {
    float2 ndc = (pixel / Resolution * 2 - 1) * float2(1,-1);
    float3 offset = CameraRight * ndc.x/ProjectionMatrix._11 + CameraUp * ndc.y/ProjectionMatrix._22;
    float3 origin = CameraPosition + (Perspective ? 0 : offset);
    float3 ray = CameraForward + (Perspective ? offset : 0);
    world=0;
    if (abs(ray.y)<1e-6 || -origin.y/ray.y <= 0 || LightDirection.y >= -0.001) return false;
    world=origin-ray*(origin.y/ray.y);
    return true;
}

#ifdef YRZ_PASS_Trace
#include "raytracing.hlsli"
#elif defined(YRZ_PASS_GroundPlane) || defined(YRZ_PASS_Publish)
float4 VS(float4 p:POSITION):SV_Position { return float4(p.xy,0,1); }
#ifdef YRZ_PASS_GroundPlane
float4 PS(float4 p:SV_Position):SV_Target {
    float a=HQGround*RTCoverage[uint2(p.xy)].y;
    return float4(0,0,0,a);
}
#else
float4 PS(float4 p:SV_Position):SV_Target {
    int2 at = int2(p.xy);
    float4 nd = StdNormal[at];
    // Dayo はこの色を PNG に直接書き、白背景ではさらにアルファを掛ける。ここで前乗算を解除する。
    float4 hdr = SceneHDR[at];
    Dayo::RTOutput[at] = float4(hdr.a > 1e-6 ? hdr.rgb/hdr.a : 0, hdr.a);
    Dayo::NormalDepth[at] = nd;
    Dayo::GBuffer1[at] = nd.w > 0 ? StdFace[at] : uint2(Inai,Inai);
    Dayo::GBuffer2[at] = StdBary[at];
    // デノイザはレンダラ直後に本体が実行する。後段の Bloom や輪郭を混ぜると細線まで平滑化される。
    if (DenoiserEnabled) {
        uint index=at.y*Resolution.x+at.x;
        OIDNBuf[index].color=hdr.a>1e-6 ? max(0,hdr.rgb/hdr.a) : 0;
        OIDNBuf[index].albedo=RTAlbedo[at].rgb;
        OIDNBuf[index].normal=nd.xyz;
    }
    uint stride=hqSurfaceStride();
    if (all(uint2(at)%stride==0)) {
        uint2 dst=hqSurfaceAddress(at);
        VvfMEmission[dst]=LayerEmission[at];
        VvfMScreen[dst]=LayerScreen[at];
        VvfMScreenLight[dst]=LayerScreenLight[at];
        VvfMNormalDepth[dst]=LayerNormalDepth[at];
        VvfMEdge[dst]=LayerEdge[at];
        VvfMOwnerWidth[dst]=LayerOwnerWidth[at];
        VvfMRTAO[dst]=RTCoverage[at].z;
    }
    discard;
    return 0;
}
#endif
#else
struct Surface {
    float4 clip:SV_Position;
    float3 world:TEXCOORD0;
    float3 normal:NORMAL;
    float2 uv:TEXCOORD1;
    float2 subUV:TEXCOORD2;
    float edge:TEXCOORD3;
};
Surface VS(float4 p:POSITION,float3 n:NORMAL,float2 uv:TEXCOORD0,float4 subUV:TEXCOORD1,float edge:EDGE) {
    Surface v;
#if defined(YRZ_PASS_LightMap) || defined(YRZ_PASS_GroundMap)
    v.clip=lightClip(p.xyz);
#else
    v.clip=mul(p,ViewProjectionMatrix);
#endif
    v.world=p.xyz; v.normal=n; v.uv=uv; v.subUV=subUV.xy; v.edge=edge;
    return v;
}

void materialAt(Surface v,MMDMaterial m,bool front,out float4 base,out float3 tint,out float alpha) {
    if (!front && !(m.drawFlag & 1)) discard;
    evaluateMaterial(ModelIndex,m,v.normal,v.uv,v.subUV,base,tint,alpha);
    if (alpha<=0.00001) discard;
}

#if defined(YRZ_PASS_LightMap) || defined(YRZ_PASS_GroundMap)
float PS(Surface v,uint face:SV_PrimitiveID,bool front:SV_IsFrontFace):SV_Target {
    MMDMaterial m=MMDMaterials[ModelIndex][Faces[ModelIndex][face]];
#ifdef YRZ_PASS_LightMap
    if (!(m.drawFlag & 4) || !SelfShadowMode || HQShadow<=0) discard;
#else
    if (!(m.drawFlag & 2) || HQGround<=0) discard;
#endif
    float4 base; float3 tint; float a;
    materialAt(v,m,front,base,tint,a);
    if (a<0.5) discard;
    return v.clip.z;
}
#elif defined(YRZ_PASS_StandardIDs) || defined(YRZ_PASS_Receivers)
struct Standard {
    float4 nd:SV_Target0; uint2 ids:SV_Target1; float2 bary:SV_Target2;
#ifdef YRZ_PASS_StandardIDs
    float4 albedo:SV_Target3;
#endif
};
Standard PS(Surface v,uint face:SV_PrimitiveID,bool front:SV_IsFrontFace,float3 b:SV_Barycentrics) {
    MMDMaterial m=MMDMaterials[ModelIndex][Faces[ModelIndex][face]];
    float4 base; float3 tint; float a;
    materialAt(v,m,front,base,tint,a);
    Standard o;
#ifdef YRZ_PASS_Receivers
    if (a<.98) discard;
#else
    if (a<AlphaThreshold) discard;
    o.albedo=float4(saturate(base.rgb*YRZ::ToLinear(m.diffuse.rgb)),1);
#endif
    o.nd=float4(normalize(v.normal),mul(float4(v.world,1),ViewMatrix).z);
    o.ids=uint2(ModelIndex,face); o.bary=b.yz;
    return o;
}
#else
struct Shading {
    float4 color:SV_Target0;
    float4 emission:SV_Target1;
    float4 screen:SV_Target2;
    float4 screenLight:SV_Target3;
#ifdef YRZ_PASS_Opaque
    float4 nd:SV_Target4;
    float4 edge:SV_Target5;
    float2 ownerWidth:SV_Target6;
#endif
};
Shading PS(Surface v,uint face:SV_PrimitiveID,bool front:SV_IsFrontFace) {
    uint matID=Faces[ModelIndex][face];
    MMDMaterial m=MMDMaterials[ModelIndex][matID];
    float4 tex; float3 tint; float a;
    materialAt(v,m,front,tex,tint,a);
#ifdef YRZ_PASS_Opaque
    if (a<.98) discard;
    a=1;
#else
    if (a>=.98) discard;
#endif
    HQMatValue annotation=GetHQMatValue(ModelIndex,matID);
    bool screen=annotation.ProjectedScreen>.5;
    float3 n=normalize(v.normal);
    float cosine=dot(n,-LightDirection);
    float visibility=1;
#ifdef YRZ_PASS_Opaque
    float4 coverage=RTCoverage[uint2(v.clip.xy)];
    visibility-=HQShadow*coverage.x;
#else
    if ((m.drawFlag & 8) && SelfShadowMode && HQShadow>0)
        visibility-=HQShadow*shadowCoverage(SunDepth,v.world,.00012+.00035*(1-saturate(cosine)));
#endif
    float3 color=toonLight(m,tex.rgb,tint,n,visibility);
    float3 diffuse=YRZ::ToLinear(m.diffuse.rgb), ambient=YRZ::ToLinear(m.ambient);
#ifdef YRZ_PASS_Opaque
    if (abs(v.world.y)<.025) color*=1-HQGround*coverage.y;
    float4 reflected=RTReflection[uint2(v.clip.xy)];
    color=lerp(color,reflected.rgb,reflected.a);
#else
    if (abs(v.world.y)<.025 && LightDirection.y < -.001 && HQGround>0)
        color*=1-HQGround*shadowCoverage(FloorDepth,v.world,.00015);
#endif
    Shading o;
    o.color=float4(color*a,a);
    o.emission=float4(screen ? 0 : max(0,(diffuse+ambient*.5)*tex.rgb*.5)*max(0,annotation.Emission)*a,a);
    o.screen=float4(screen ? a : 0,0,0,a);
    o.screenLight=float4(screen ? color*a : 0,a);
#ifdef YRZ_PASS_Opaque
    o.nd=float4(n,mul(float4(v.world,1),ViewMatrix).z);
    o.edge=float4(YRZ::ToLinear(m.edgeColor.rgb),saturate(m.edgeColor.a));
    o.ownerWidth=float2(ModelIndex+1,(m.drawFlag & 16) ? max(0,v.edge*m.edgeSize) : 0);
#endif
    return o;
}
#endif
#endif
