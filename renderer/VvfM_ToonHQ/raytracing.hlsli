// ユーザーが変更できるのは操作用 PMX と材質設定。距離は PMX のモデル座標で扱う。
// ユーザー変更不可。面番号・重心は同じフレームの変形後頂点に対応する。元の頂点を使うと腕を動かしても影が残る。
static const uint SelfRay=0, GroundRay=1, AORay=2, MirrorRay=3, FaceShadowRay=4;
struct Payload {
    uint kind;
    uint2 source;
    float hit;
    float2 bary;
    float faceRadius;
};
struct PatchData { float3 position; float3 normal; float2 uv; float2 subUV; };

PatchData patchAt(uint2 id,float2 bary) {
    uint model=NonUniformResourceIndex(id.x);
    float3 weights=float3(1-bary.x-bary.y,bary);
    PatchData p=(PatchData)0;
    [unroll] for (uint i=0;i<3;++i) {
        Vertex v=VB[model][IB[model][3*id.y+i]];
        p.position+=weights[i]*v.position;
        p.normal+=weights[i]*v.normal;
        p.uv+=weights[i]*v.uv;
        p.subUV+=weights[i]*v.exuv[0].xy;
    }
    p.normal=dot(p.normal,p.normal)>1e-12 ? normalize(p.normal) : float3(0,1,0);
    return p;
}

[shader("anyhit")]
void Filter(inout Payload ray, in BuiltInTriangleIntersectionAttributes attr) {
    uint2 id=uint2(InstanceID(),PrimitiveIndex());
    if (all(id==ray.source) || !Peekaboo[id.x]) { IgnoreHit(); return; }
    uint model=NonUniformResourceIndex(id.x);
    uint material=Faces[model][id.y];
    MMDMaterial m=MMDMaterials[model][material];
    bool selfShadow=ray.kind==SelfRay || ray.kind==FaceShadowRay;
    bool shadow=selfShadow || ray.kind==GroundRay;
    bool front=HitKind()==HIT_KIND_TRIANGLE_FRONT_FACE;
    // 影のレイは受け手から光へ進むため、片面材質は光源から見た表を採用する。
    if ((!(m.drawFlag&1) && (shadow ? front : !front)) ||
        (selfShadow && !(m.drawFlag&4)) || (ray.kind==GroundRay && !(m.drawFlag&2))) {
        IgnoreHit(); return;
    }
    float threshold=shadow ? AlphaThreshold : .98;
    if (m.diffuse.a<threshold) { IgnoreHit(); return; }
    PatchData p=patchAt(id,attr.barycentrics);
    float4 tex; float3 tint; float alpha;
    evaluateMaterial(id.x,m,p.normal,p.uv,p.subUV,tex,tint,alpha);
    if (alpha<threshold) { IgnoreHit(); return; }
    // 顔のすぐ隣にある同じ肌だけを滑らかな法線で置き換える。遠くの面や、別材質の前髪を飛ばすと落ち影が浮く。
    if (ray.kind==FaceShadowRay && id.x==ray.source.x && RayTCurrent()<ray.faceRadius) {
        if (material==Faces[model][ray.source.y]) {
            ray.hit=max(ray.hit,smoothstep(.5*ray.faceRadius,ray.faceRadius,RayTCurrent()));
            IgnoreHit();
        }
    }
}

[shader("closesthit")]
void Closest(inout Payload ray, in BuiltInTriangleIntersectionAttributes attr) {
    ray.hit=1;
    if (ray.kind!=MirrorRay) return;
    // ユーザー変更不可。最短の面が確定してから送信元の欄を再利用する。交差候補の段階で書くと面を誤って除外する。
    ray.source=uint2(InstanceID(),PrimitiveIndex());
    ray.bary=attr.barycentrics;
}

[shader("miss")]
void Miss(inout Payload ray) {
    // Codex用覚書。初期値は0。探索を続けた肌の部分影は、奥に何もなくても残す。
}

Payload castRay(uint kind,uint2 source,float3 origin,float3 direction,float distance,float faceRadius=0) {
    RayDesc ray;
    ray.Origin=origin; ray.Direction=direction; ray.TMin=.001; ray.TMax=distance;
    Payload result=(Payload)0;
    result.kind=kind; result.source=source; result.faceRadius=faceRadius;
    // Codex用覚書。反射は一番近い面の色が必要。最初に候補になった面で探索を打ち切れるのは遮蔽判定だけ。
    uint flags=RAY_FLAG_FORCE_NON_OPAQUE;
    if (kind!=MirrorRay) flags|=RAY_FLAG_ACCEPT_FIRST_HIT_AND_END_SEARCH;
    TraceRay(TLAS,flags,0xff,0,0,0,ray,result);
    return result;
}

float3 fromAxis(float3 axis,float3 localDir) {
    float3 up=abs(axis.y)<.95 ? float3(0,1,0) : float3(1,0,0);
    float3 tangent=normalize(cross(up,axis));
    return tangent*localDir.x+cross(axis,tangent)*localDir.y+axis*localDir.z;
}

// Codex用覚書。時刻で点を回転させると、髪が静止していても影の縁の濃さが変わる。
float2 diskSample(uint i, uint count) {
    float angle=i*2.39996323;
    return sqrt((i+.5)/count)*float2(cos(angle),sin(angle));
}

float shadowSample(uint kind,uint2 source,float3 origin,float3 direction,float3 normal,float faceRadius) {
    float blocked=castRay(kind,source,origin,direction,1e5,faceRadius).hit;
    if (kind!=FaceShadowRay) return blocked;
    // ユーザー変更不可。滑らかな肌の明暗は遮蔽されなかった光だけに掛ける。髪や帽子が遮った光は復活させない。
    float skinLight=smoothstep(-FACE_SHADOW_COS_WIDTH,FACE_SHADOW_COS_WIDTH,dot(normal,direction));
    return lerp(1.0,blocked,skinLight);
}

float shadowAt(uint kind,uint2 source,float3 position,uint sampleCount,float3 normal=0,float faceRadius=0) {
    if (!(dot(LightDirection,LightDirection)>1e-12)) return 0;
    float3 light=-normalize(LightDirection);
    float3 origin=position+light*.003;
    float softness=HasRTControl ? HQRTSoftness : DEFAULT_RTSoftness;
    if (softness<=0) return shadowSample(kind,source,origin,light,normal,faceRadius);
    float spread=tan(radians(softness));
    float sum=0;
    [loop] for (uint i=0;i<sampleCount;++i) {
        float3 direction=normalize(fromAxis(light,float3(spread*diskSample(i,sampleCount),1)));
        sum+=shadowSample(kind,source,origin,direction,normal,faceRadius);
    }
    return sum/sampleCount;
}

float surfaceShadow(uint2 id,PatchData p,uint material,uint drawFlag,uint count) {
    float radius=GetHQMatValue(id.x,material).FaceShadowRadius;
    uint kind=(radius>0 && (drawFlag&4)) ? FaceShadowRay : SelfRay;
    return shadowAt(kind,id,p.position,count,p.normal,radius);
}

float3 shadeMirrorHit(Payload ray) {
    uint2 id=ray.source;
    uint model=NonUniformResourceIndex(id.x);
    uint material=Faces[model][id.y];
    MMDMaterial m=MMDMaterials[model][material];
    PatchData p=patchAt(id,ray.bary);
    float4 tex; float3 tint; float alpha;
    evaluateMaterial(id.x,m,p.normal,p.uv,p.subUV,tex,tint,alpha);
    // ユーザー変更可。鏡の影は最多本数を優先する。全て隠した作品は従来の照明で描く。
    uint mirrorCount=HQMirrorShadow32 ? 32u : HQMirrorShadow16 ? 16u :
                     HQMirrorShadow8 ? 8u : HQMirrorShadow4 ? 4u : 0u;
    float visibility=1;
    // Codex用覚書。反射の探索が戻ってから光源を調べる。交差シェーダー内で呼ぶと再帰深度が2になる。
    if (mirrorCount>0 && SelfShadowMode && HQShadow>0 && (m.drawFlag&8))
        visibility-=HQShadow*surfaceShadow(id,p,material,m.drawFlag,mirrorCount);
    return toonLight(m,tex.rgb,tint,p.normal,visibility);
}

[shader("raygeneration")]
void TraceScene() {
    uint2 pixel=DispatchRaysIndex().xy;
    bool surface=StdNormal[pixel].w>0;
    uint2 id=uint2(Inai,Inai);
    float4 coverage=0, reflection=0;
    PatchData p=(PatchData)0;
    // 直射影は AO と鏡像用の本数から独立させる。旧作も同じ分布で光源を見に行く。
    uint sampleCount = HQShadow32 ? 32u : (HQShadow16 ? 16u : 8u);
    if (surface) {
        id=StdFace[pixel];
        p=patchAt(id,StdBary[pixel]);
        uint model=NonUniformResourceIndex(id.x);
        uint material=Faces[model][id.y];
        MMDMaterial m=MMDMaterials[model][material];
        if (SelfShadowMode && HQShadow>0 && (m.drawFlag&8))
            coverage.x=surfaceShadow(id,p,material,m.drawFlag,sampleCount);
        float3 incident=Perspective ? normalize(p.position-CameraPosition) : CameraForward;
        float3 n=dot(p.normal,incident)>0 ? -p.normal : p.normal;
        float3 origin=p.position+n*.003;
        float radius=HasRTControl ? HQRTRadius : DEFAULT_RTRadius;
        if (AOVisible && HQAO>0 && radius>.001) {
            // ユーザー変更可。録画用32本は常に回転。16本の回転スイッチを共用すると、旧作の固定16本まで回ってしまう。
            bool rotateAO=HQAO32 || (HQAO16 ? HQAORotate16 : HQAOPreview);
            uint aoCount = HQAO32 ? 32u : HQAO16 ? 16u : (HQAOPreview || HQAO8) ? 8u : 4u;
            float sn=0, cs=1;
            if (rotateAO) {
                // ユーザー変更不可。画素に固定した17方位。時間で回すと静止中の床にもちらつきが出る。
                uint phase=(3u*pixel.x+5u*pixel.y)%17u;
                sincos(phase*(6.28318530718/17.0),sn,cs);
            }
            float hits=0;
            [loop] for (uint i=0;i<aoCount;++i) {
                float2 d=diskSample(i,aoCount);
                if (rotateAO) d=float2(cs*d.x-sn*d.y,sn*d.x+cs*d.y);
                float3 direction=fromAxis(n,float3(d,sqrt(1-dot(d,d))));
                hits+=castRay(AORay,id,origin,direction,radius).hit;
            }
            // ユーザー変更不可。本数で割り、濃さのモーフがどちらの画質でも同じ意味になるようにする。
            coverage.z=hits/aoCount;
        }
        float strength=HasRTControl ? HQRTReflect : DEFAULT_RTReflect;
        float weight=saturate(GetHQMatValue(id.x,material).Reflection)*saturate(strength);
        if (weight>0) {
            Payload r=castRay(MirrorRay,id,origin,reflect(incident,n),1e5);
            if (r.hit) reflection=float4(shadeMirrorHit(r),weight);
        }
    }
    // 背景の高さゼロの床にも影を出す。手前の不透明面が床を隠すときは地面レイを省く。
    if (TotalMaterialCount>0 && HQGround>0 && (!surface || abs(p.position.y)<.025)) {
        float3 floorPosition;
        if (groundPoint(pixel+.5,floorPosition))
            coverage.y=shadowAt(GroundRay,id,floorPosition,sampleCount);
    }
    RTCoverage[pixel]=coverage;
    RTReflection[pixel]=reflection;
}
