// Type2 用の自動影色。ましまし氏の msToonCoordinator v2.1 → VMDViewer の Metal 式を HLSL に移植。
// ユーザーは Type2 モーフで切替。Codex用覚書。無彩色の成分差で割ると白い衣装に NaN が出るため、先に分岐する。
static const float3 HQLuminance=float3(.2126,.7152,.0722);
float3 hqFromHSY(float3 hsy) {
    float h=frac(abs(hsy.x))*6;
    float m=1-abs(fmod(h,2)-1);
    float3 pure=h<1 ? float3(1,m,0) : h<2 ? float3(m,1,0) : h<3 ? float3(0,1,m)
               : h<4 ? float3(0,m,1) : h<5 ? float3(m,0,1) : float3(1,0,m);
    float luma=dot(pure,HQLuminance);
    float3 rich=hsy.z<luma ? pure*(hsy.z/luma) : lerp(pure,1,(hsy.z-luma)/(1-luma));
    return lerp(hsy.z.xxx,rich,hsy.y);
}
float3 hqShadowColor(float3 linearRGB) {
    float3 rgb=YRZ::ToGamma(saturate(linearRGB));
    float lo=min(rgb.r,min(rgb.g,rgb.b)), hi=max(rgb.r,max(rgb.g,rgb.b));
    float delta=hi-lo, hue=0;
    if (delta>1e-7) {
        hue=(rgb.g-rgb.r)/delta+1;
        if (rgb.g<=lo) hue=(rgb.r-rgb.b)/delta+5;
        if (rgb.r<=lo) hue=(rgb.b-rgb.g)/delta+3;
        hue/=6;
    }
    float luma=dot(rgb,HQLuminance);
    float3 diff=hqFromHSY(float3(hue,1,luma))-luma;
    uint c=abs(diff.r)>=abs(diff.g) ? 0 : 1;
    if (abs(diff.b)>abs(diff[c])) c=2;
    float sat=abs(diff[c])>1e-7 ? saturate((rgb[c]-luma)/diff[c]) : 0;
    if (luma<=0 || luma>=1) sat=1;
    sat=saturate(sat+.2*(1-luma*.76-sin(1.8*3.14159265*luma)*.065));
    luma=saturate(luma+.2*(-1+pow(max(0,1-sin(pow(luma,1.125)*1.57079633)),1.25)));
    float t=hue<.4 ? hue+.6 : hue-.4;
    t=cos(1.57079633*(t+pow(t,1.75)))*(1-pow(abs(2*t-1),32));
    hue+=t*(10.0/360.0);
    return YRZ::ToLinear(hqFromHSY(float3(hue-trunc(hue),sat,luma)))+max(linearRGB-1,0);
}
