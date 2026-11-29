# MMDayo ToonShader HQ

MikuMikuDayo 1.41 向けの RTX トゥーンシェーダー v0.6.2 です。前髪や衣装の落ち影、足元の陰、鏡に映る影を調整できます。Windows と、DirectX Raytracing（DXR）に対応した GeForce RTX・ドライバーが必要です。

[v0.6.2 リリースページ](https://github.com/opopoposiop/MMDayo_ToonShaderHQ/releases/tag/v0.6.2) · [RTX 版 ZIP をダウンロード](https://github.com/opopoposiop/MMDayo_ToonShaderHQ/releases/download/v0.6.2/MMDayo_ToonShaderHQ_RTX_v0.6.2.zip) · [MikuMikuDayo 本体](https://github.com/pennennennennennenem/MikuMikuDayo)

![迷彩柄の帽子に手を添え、街並みを背に遠くを見る浅草みどりのRTX描画例](docs/images/asakusa-midori-rtx.png)

RTX 版で撮影した浅草みどり。モデルはくれよん（crayon）氏制作の ver.1.12、原作は大童澄瞳『映像研には手を出すな！』です。[モデル作者の利用規約](https://nicocrayon.exblog.jp/23844271/)

## 導入して標準シーンを開く

1. ZIP を展開し、`renderer`・`postprocess`・`sample` の3フォルダーをまとめて、書き込み可能な作業フォルダーの `MikuMikuDayo.exe` と同じ階層にコピーします。同名のフォルダーには中身を追加します。

   ```text
   作業フォルダー/
   ├─ MikuMikuDayo.exe
   ├─ renderer/
   │  ├─ VvfM_ToonHQ.fxdayo
   │  └─ VvfM_ToonHQ/
   ├─ postprocess/VvfM_ToonHQ/
   └─ sample/VvfM_ToonHQ/Standard.dayo
   ```

2. MikuMikuDayo を起動し、「開く」で `sample/VvfM_ToonHQ/Standard.dayo` を選びます。0～30フレームを再生すると、見本の人物が腕を上げます。
3. 自分のモデルで使うには、標準シーンを別名で保存して PMX を追加し、モデル一覧で見本の人物 `HQFigure` を非表示にします。

## 影の設定

画質はモデル一覧で操作用 PMX の表示を切り替えて選びます。標準シーンには各 PMX が読み込み済みです。

| 調整したいもの | 操作 |
| --- | --- |
| 人物が落とす影 | `ToonHQShadow16` で16本、`ToonHQShadow32` で32本。両方を隠すと8本です。 |
| 足元や指の隙間の陰（AO） | 録画用の `ToonHQAO16` と `ToonHQAO32` を隠し、`ToonHQAOPreview` を表示すると回転8本です。録画用を表示すると16本または32本になり、32本が優先されます。 |
| 鏡に映る顔の落ち影 | 鏡にする床の材質に `mirror.txt` を割り当てます。`ToonHQMirrorShadow` で始まる PMX の末尾（4・8・16・32）が影の本数です。使いたい本数を表示し、オフにするときはすべて隠します。 |

### 口元からあごの影を滑らかにする

`Renderer` の材質設定で人物の顔の肌を選び、`VvfM_ToonHQ/materials/face.txt` を割り当てます。浅草みどり ver.1.12 では「顔」が対象です。通常表示と鏡像の両方で、前髪や帽子の落ち影を残したまま、あごの階段状の影を和らげます。元の見え方に戻すには、顔に以前の材質設定を割り当て直します。[顔用プリセット](renderer/VvfM_ToonHQ/materials/face.txt)

## 既存の作品に追加する

1. 作品を別名で保存し、`Renderer` メニューで `VvfM_ToonHQ.fxdayo` を選びます。
2. `sample/VvfM_ToonHQ` から `ToonHQControl.pmx` と `ToonHQRT.pmx` を追加します。`ToonHQControl` には `Defaults.vmd` を、`ToonHQRT` には `RTDefaults.vmd` を適用します。
3. `postprocess/VvfM_ToonHQ` から `HQAO.pmx`、`HQDiffusion.pmx`、`HQBloom.pmx`、`HQFinish.pmx`、`HQFXAA.pmx` の順に追加します。画質を選ぶ PMX は `sample/VvfM_ToonHQ` から追加できます。

## ライセンス

独自のコードと標準サンプルは MIT ライセンスです。配布 ZIP には移植元のコード、Type2 の影色、共有トゥーン画像の出典と利用条件が入っています。[MIT ライセンス全文](LICENSE) · [第三者の著作権表示と利用条件](NOTICES.md)
