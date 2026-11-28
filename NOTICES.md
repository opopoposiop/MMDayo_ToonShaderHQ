# 出典とライセンス

この配布物の独自コード、標準シーン、人物・床の見本、操作用 PMX と初期設定 VMD には MIT ライセンスを適用しています。[本プロジェクトのライセンス](LICENSE)

## VMDViewer for Mac

二段のトゥーン照明、Type2、画面効果は VMDViewer for Mac の Metal 実装から Dayo 用 HLSL に移植しました。Dayo の変形後の頂点、材質、ポストプロセスに合わせて変更しています。[移植元のソース](https://github.com/opopoposiop/VMDviewer_for_Mac/tree/dcb9ed04caf9aa8c075b0310b7480a51f876a727) · [移植元の MIT ライセンス全文](licenses/VMDViewer-LICENSE.txt)

## Type2 の自動影色

`renderer/VvfM_ToonHQ/shadow-color.hlsli` の HSY 変換は、ましまし氏の msToonCoordinator v2.1 の `ShadeColor/ShadeColor_common.fxsub` に由来します。原作のヘッダーには、基になった舞力介入P氏の full.fx v1.4 の記載があります。本移植では無彩色の除算を保護し、線形 HDR と表示色の間で変換しています。原作者の利用条件は「エフェクト自体の使用・改変・再配布は自己責任で実行してください。」です。[原作者の解説](https://note.com/mashimashi_note/n/n2c2144638054) · [移植元の権利表示](https://github.com/opopoposiop/VMDviewer_for_Mac/blob/dcb9ed04caf9aa8c075b0310b7480a51f876a727/THIRD_PARTY_NOTICES.md#mstooncoordinator-v21-shadow-color-equations)

## 共有トゥーン画像

`renderer/VvfM_ToonHQ/shared-toon.png` は、three.js r169 の MMDLoader に由来する32 × 32画素の画像10枚を、移植元の SharedToon から番号順に連結したものです。著作権表示は「Copyright © 2010-2024 three.js authors」です。[three.js MMDLoader r169](https://github.com/mrdoob/three.js/blob/r169/examples/jsm/loaders/MMDLoader.js) · [three.js r169 の MIT ライセンス全文](licenses/three.js-r169-LICENSE.txt)

## README の掲載画像

浅草みどりの描画例は、くれよん（crayon）氏制作のモデル ver.1.12 を使って撮影しました。原作は大童澄瞳『映像研には手を出すな！』です。[掲載画像](docs/images/asakusa-midori-rtx.png) · [モデル作者の配布案内・利用規約](https://nicocrayon.exblog.jp/23844271/)
