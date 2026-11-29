# Report-image fonts

These files are the fonts from the approved eq-report-pic package. Flutter
loads them in fallback order and bundles one copy across architectures.

| File | Family | Licence |
|---|---|---|
| `mplus-2p-bold.ttf` | M+ 2p Bold, Copyright (c) 2019 M+ FONTS PROJECT | Free software, unlimited permission to use, copy and distribute, with or without modification |
| `GenShinGothic-Bold.ttf` | Gen Shin Gothic Bold, based on Source Han Sans, Copyright © 2014, 2015 Adobe Systems Incorporated | SIL Open Font License 1.1 |
| `NotoSansTC-Black.ttf` | Noto Sans TC Black, Copyright (c) 2014–2021 Adobe | SIL Open Font License 1.1 |

### Gen Shin Gothic Bold

The [20150607 upstream release](https://ftp.iij.ad.jp/pub/osdn.jp/users/8/8637/genshingothic-20150607.zip)
contains the identical TTF and the full license in `GenShinGothic-OFL.txt`.
Its TTF name table records these notices:

> [Source Han Sans] Copyright © 2014, 2015 Adobe Systems Incorporated
> (http://www.adobe.com/), with Reserved Font Name 'Source'.
>
> [M+ OUTLINE FONTS] Copyright(c) 2015 M+ FONTS PROJECT

### Noto Sans TC Black

`NotoSansTC-OFL.txt` is the [Google Fonts upstream license](https://github.com/google/fonts/blob/b950a7257470b900078f2bf3223823a8602de7e1/ofl/notosanstc/OFL.txt)
for the 2.004-H2 family. Its Adobe copyright and reserved name match the TTF
name table.

### M+ 2p Bold

> Copyright(c) 2019 M+ FONTS PROJECT
>
> This font is free software. Unlimited permission is granted to use, copy,
> and distribute it, with or without modification, either commercially or
> noncommercially. THIS FONT IS PROVIDED "AS IS" WITHOUT WARRANTY.

### Renderer notices

`third-party-notices.txt` covers the Rust crates.
`rust-library-copyright.html` covers the Rust standard library.

The renderer embeds an offline basemap derived from ExpTech's z8 base-map
tiles. Data: ExpTech Studio (exptech.dev). The
[ExpTech data terms](https://exptech.dev/docs/api/start/license/) list upstream
basemap identification as provisional. Story retains the geographic coverage
diagnostic in its footer.
