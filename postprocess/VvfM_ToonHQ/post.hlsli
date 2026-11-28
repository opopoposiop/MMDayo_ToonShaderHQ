// 全画面パスの共有仕様。ユーザーは同名 PMX の表示と ToonHQControl のモーフで操作する。
// Codex用覚書。Dayo の入出力はストレートの線形色。フィルター内部だけ前乗算し、透明な隣の色のにじみを防ぐ。
using namespace Dayo;
#include "../../renderer/VvfM_ToonHQ/surface-address.hlsli"
struct HQPixel {float4 position:SV_Position; float2 uv:TEXCOORD0;};
HQPixel VS(float4 p:POSITION,float2 uv:TEXCOORD0) {
    HQPixel o; o.position=float4(p.xy,0,1); o.uv=uv; return o;
}
float3 straight(float4 c) {return c.a>1e-6 ? c.rgb/c.a : 0;}
float4 associated(float3 c,float a) {return float4(c*a,a);}
int2 pixelAt(float2 uv) {return clamp(int2(floor(uv*Resolution)),int2(0,0),int2(Resolution)-1);}
float3 filteredScene(float2 uv) {
    float2 at=uv*Resolution-.5, f=frac(at);
    int2 origin=int2(floor(at));
    float4 sum=0;
    [unroll] for(int y=0;y<2;++y) [unroll] for(int x=0;x<2;++x) {
        float4 sample=ScreenTexture[clamp(origin+int2(x,y),0,int2(Resolution)-1)];
        sum+=associated(sample.rgb,sample.a)*(x?f.x:1-f.x)*(y?f.y:1-f.y);
    }
    return straight(sum);
}
static const float2 directions[8]={
    float2(1,0),float2(-1,0),float2(0,1),float2(0,-1),
    float2(.707107,.707107),float2(-.707107,.707107),float2(.707107,-.707107),float2(-.707107,-.707107)
};
