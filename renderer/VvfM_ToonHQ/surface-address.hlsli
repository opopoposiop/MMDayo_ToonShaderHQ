// ユーザー変更不可。幅 4096 × 高さ 2160 の共有画像を録画・リサイズ中も同じ DX12 リソースに保つ。
// Codex用覚書。Dayo 1.41 は参照側から先にリサイズする。送信側の画像を再確保すると古い GPU 記述子を読む。
uint hqSurfaceStride() {
    if (Resolution.x<=4096 && Resolution.y<=2160) return 1;
    uint s=1;
    uint2 extent=Resolution;
    while (extent.y>8847360u/extent.x) {
        s*=2;
        extent=(Resolution+s-1)/s;
    }
    return s;
}
uint2 hqSurfaceAddress(uint2 pixel) {
    if (Resolution.x<=4096 && Resolution.y<=2160) return pixel;
    uint s=hqSurfaceStride();
    uint row=(Resolution.x+s-1)/s;
    uint i=(pixel.y/s)*row+pixel.x/s;
    return uint2(i%4096u,i/4096u);
}
