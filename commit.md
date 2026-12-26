# Commit 格式

**commit 訊息就是更新日誌。** `tool/release/notes.sh` 直接讀這些訊息產生 GitHub
release 的內容，所以一則寫壞的 commit 會在使用者讀得到的地方留下一個洞——而
commit 訊息推出去之後**改不了**，唯一的修法是 rebase。

`tool/check/commits.sh` 是 CI gate，不合格直接失敗。

---

## 提交前必須跑 `tool/commit.sh`

```sh
tool/commit.sh
```

**git hook 會自動跑，不用記得。** `tool/dev/setup.sh` 裝好 `.githooks` 之後
（`tool/run.sh` 第一次啟動時會自動裝），`pre-commit` 和 `pre-push` 各跑一次，
而且**真的會擋下來**：

| hook | 跑什麼 | 擋什麼 |
|---|---|---|
| `pre-commit` | `tool/commit.sh --no-check` | 提交時就該修的：stage 到建置產物、`main` 分支、有 merge commit、現有 commit 訊息不合格 |
| `pre-push` | 檢查實際要推送的 refs，再執行 `tool/commit.sh --push` | 上面全部，**外加落後 base**，以及 CI 的每一道 gate；沒有差異時不重跑，tag 不會被誤判成直接推 `main` |

**落後 base 在提交時只是警告、推送時才是 blocker。** 這兩個不是同一個問題：落後擋的是
*合併*，不是提交。要求每次提交前都先 rebase，等於一個下午 rebase 五次來記錄一份還沒
要去任何地方的工作 —— 然後大家就學會 `--no-verify` 了。

沒有 `commit-msg` hook：剛寫好的那一則在你提交的當下不會被檢查，要等下一次提交或
推送。所以提交完要再跑一次 `tool/commit.sh`，或提交前先用 `--message` 驗草稿。

另外三個 hook（`post-checkout`、`post-commit`、`post-merge`）只更新
`lib/core/build_info.g.dart`，不擋任何事。

真的要繞過時：`git commit --no-verify` / `git push --no-verify`。

手動跑也可以，**agent 尤其**：它只讀不寫 —— 不會 commit、不會
stage、不會 fetch、不改任何檔案 —— 但它會把「現在提交會出什麼事」一次講完：

| 它會講 | 為什麼你需要在提交**之前**知道 |
|---|---|
| 你在哪個分支、HEAD 是什麼、base 多久沒動 | 在 `main` 上提交、或拿一個上禮拜的 `origin/main` 判斷落後幾則，兩個都是白做工 |
| 落後 base 幾則、有沒有 merge commit | 兩個都會被 CI 擋，而且都只能用 rebase 修 |
| staged / unstaged / untracked 各是什麼 | 未追蹤的檔案 CI 看不到 —— 少 stage 一個新檔案，只會在 runner 上失敗 |
| 有沒有 stage 到不該進版控的東西 | `build/`、`.dart_tool/`、`build_info.g.dart` |
| 這次改動碰到哪些 feature 與範圍 | 挑 `<scope>`；跨太多區就不要寫 scope |
| 是不是只碰單一平台 | 提醒你 `Platform:` 該寫 `android` 或 `ios`，而不是 `all` |
| ARB 只改了一部分 | 少一個語系的 key 會無聲退回英文 |
| 訊息格式的樣板與三個會無聲失敗的規則 | 條目數對不齊、忘了寫 `Category` 行、署名 |
| 現有 commit 過不過 gate | 過不了只能 rebase，越早知道越便宜 |
| CI 的每一道 gate 過不過 | 推上去才發現，要多花一次 push、一次等待，通常還要一次 rebase |

**它預設會把 `.github/workflows/ci.yml` 的內容跑過一遍**（`tool/check.sh`），所以
不會發生「推上去才知道會紅」。改過程式碼之後要幾分鐘，幾乎都花在測試上；樹沒動過
只要幾秒，因為慢的步驟（analyze、codegen、測試等）有內容雜湊快取。

CI 跑在 Linux 上：會呼叫 `sed`、`awk` 之類指令的測試，在 macOS 過了，在 CI 仍可能
失敗。

快取的 key 是那一步真正會讀到的檔案的**內容**雜湊 —— 不是 mtime。`dart format`、
切分支、checkout 都會動到 mtime 卻沒有改變程式碼的意思，而一個 `git switch` 之後
就把整個測試套件重跑一次的快取，是沒有人會留著的快取。改一個 byte 就會重跑；改完
又改回去也還是命中（每個檢查保留最近 8 組 key）。

**只有成功會被快取。** 失敗重跑很便宜，失敗被藏起來不便宜。

```sh
tool/commit.sh --message <草稿檔>   # 額外驗一份還沒提交的訊息
tool/commit.sh --no-check          # 只看簡報，不跑 gate
DPIP_NO_CACHE=1 tool/commit.sh     # 什麼都不信，全部重跑
```

它不會替你判斷「這是不是一件事」，那件事沒有辦法自動判斷（見
[一個 commit 一件事](#一個-commit-一件事)）；它只會在改動跨了太多 feature、
或文件和程式混在一起的時候，提醒你停一下。

---

## 格式

```
<type>(<scope>): <英文摘要>

Platform: <all|android|ios>

<Category>(<locale>): <更新日誌條目>
<Category>(<locale>): <更新日誌條目>
```

摘要行給 `git log` 讀，條目行給使用者讀。有條目就一定要有 `Platform:`（見
[平台](#平台)）；沒有條目的 commit 只要摘要行。

**沒有散文說明。** 為什麼這樣做、試過什麼、踩到什麼坑，全部寫在程式碼註解裡
——那是下一個改這段程式的人會看到的地方，而更新日誌的讀者一項都用不到。

---

## 摘要行

```
feat(mesh): show the radio's own packet counters
└┬─┘ └─┬┘  └──────────────┬──────────────────┘
 type scope              摘要
```

### type

| type | 用在 | 要寫更新日誌條目嗎？ |
|---|---|---|
| `feat` | 使用者拿到新東西 | **必填** |
| `fix` | 修正使用者遇得到的錯誤行為 | **必填** |
| `perf` | 一樣的行為，更少的資源 | **必填** |
| `refactor` | 一樣的行為，更好的結構 | 通常不寫 |
| `docs` | 只有文件 | 通常不寫 |
| `test` | 只有測試 | 通常不寫 |
| `build` | 建置、發布、相依套件 | 通常不寫 |
| `ci` | workflow、gate | 通常不寫 |
| `style` | 只有排版，沒有語意 | 通常不寫 |
| `chore` | 其他雜務 | 通常不寫 |
| `revert` | 回退某個 commit | 通常不寫 |

**選 type 的判準是「使用者看不看得到」，不是「改了哪個資料夾」。**

- 把一個使用者可見的行為改動藏在 `build:` 底下，gate 就不會要求條目，它也就不會
  出現在任何更新日誌裡
- 加一個 142 行的腳本不是 `docs:`，就算它旁邊有文件

### scope

選填，對應功能區。只能用小寫英文、數字和 `.` `_` `-`，而且只能寫一個。常用的：

- 功能：`map` `weather` `eew` `earthquake` `notify` `home` `location` `share`
  `settings` `more` `data` `update` `changelog` `widget` `l10n` `mesh`
- 只動單一平台的原生程式、建置或 workflow：`android` `ios`
- 發布流程：`release`

跨多個區的改動就**不要寫 scope**——硬填一個會讓人誤以為範圍很小。

### 摘要本身

- **英文，純 ASCII。** 中文在下面的區塊，不在這裡
- **祈使句**：`add`、`fix`、`stop`、`show`。不是 `added`、`fixes`、`adding`
- **不是名詞片語**：`commit message rules` ✗ → `define a bilingual commit format` ✓
- 最多 **72 字元**，結尾**不加句號**
- 說明**做了什麼給使用者**，不是碰了哪個檔案

---

## 更新日誌條目

**這是這份格式存在的理由。** 每一行 `Category(locale): 文字` 都是更新日誌的一個
條目，`tool/release/notes.sh` 用一條正則表達式把它們抓出來。

```
feat(map): overlay radar echo on the map

Platform: all

New(zh-Hant): 地圖可以疊加雷達回波
New(en-US): the map can overlay radar echo
```

### 格式

```
New(zh-Hant): 地圖可以疊加雷達回波
└┬┘ └──┬──┘  └────────┬────────┘
分類    語系            條目文字
```

| 分類 | 進更新日誌的哪一區 |
|---|---|
| `New` | 🌟 新功能 |
| `Optimization` | 🔌 最佳化 |
| `Fix` | 🐞 錯誤修正 |

**分類是宣告的，不是從 `<type>` 推的。** 所以一個 `chore:` 的 commit 如果真的
修好了使用者看得到的東西，寫一行 `Fix(...)` 它就會出現。

條目太長可以換行，**續行開頭要縮排**，`notes.sh` 才會把它接回同一條；沒縮排的續行會
無聲消失。

### 語系

| | |
|---|---|
| **必填** | `zh-Hant`、`en-US` |
| 選填 | `zh-Hans` `zh-Hant-HK` `ja-JP` `ko-KR` `th-TH` `vi-VN` `id-ID` `fil-PH` |

必填的兩個是 app 自己的語言，和所有其他人的退路。選填的有人寫就有，沒有就退回
英文——app 內會依讀者的語系挑，挑不到才退。

**gate 會檢查各語言的條目數量對得起來。** 中文寫了兩則、英文只寫一則，那些讀者
拿到的就是一份少一條的清單，而且不會有任何徵兆。

這兩項（必填語系、數量對齊）gate 只對 `feat`、`fix`、`perf` 檢查。其他 type 寫了條目，
要自己對。

### 寫什麼

**一行講完一件使用者感覺得到的事。**

```
✗ New(zh-Hant): 重構 changelog repository 並加入分頁
✓ New(zh-Hant): 更新日誌改成捲到底再載入下一頁，開啟快很多
```

- 寫**結果**，不是實作。`ETag`、`domain 契約`、`分層 gate` 都是 diff 的事
- 不用寫「為什麼」——那是給審查者的，寫在程式碼註解裡
- 一則 commit 可以有多行，也可以跨分類；但**超過三行就回去看**
  [一個 commit 一件事](#一個-commit-一件事)

### 沒有條目的 commit

`docs` `test` `build` `ci` `style` `chore` `refactor` 通常不寫任何一行，就不會
出現在更新日誌裡。`feat` / `fix` / `perf` **至少要有一行**，gate 會擋。

---

## 平台

**有更新日誌條目的 commit 一定要寫 `Platform:`**，放在條目**之前**（見
[範例](#範例)）。

- 只接受 `all`、`android`、`ios`：兩個平台都影響寫 `all`，只影響一個就寫那一個
- **沒寫或寫錯都會被擋下**：`tool/check/commits.sh`（git hook 與 CI 都跑它）直接報錯，
  `tool/release/notes.sh` 遇到沒寫的 commit 也會中止，不產生更新日誌。`all` 是明確的
  判斷，不寫不是：把不寫當成 `all`，只影響一個平台卻忘了寫的改動就會被標成兩個都有
- 沒有條目的 commit（`docs`、`ci`、`chore` 等）不需要寫，寫了也會檢查值
- 更新日誌會在該項前面放對應的平台圖示

---

## 一個 commit 一件事

**這條 gate 驗不了**——沒有辦法判斷兩個改動算不算「同一件事」。把它做成猜測式
的檢查會擋掉正當的跨模組修改，然後大家開始想辦法繞過它，那比沒有檢查更糟。
它靠 review，所以寫在這裡。

### 為什麼

- 更新日誌**一則 commit 一個項目**。兩件事塞在一起，使用者會看到一個「A 和 B」
  的條目，而它在三個分類裡只能選一個
- revert 一件事不會連帶 revert 另一件
- `git bisect` 才指得出是哪一個改動

### 徵兆

看到這些就停下來想一下：

| 徵兆 | 例子 |
|---|---|
| 摘要裡有 **and** | `show one language and draw the tags locally` |
| 摘要在**列舉** | `cut releases from tags, notes from commits, symbols from both` |
| 條目講的是**互不相關的兩件事** | 一行講語言、另一行講圖示 |
| 一個檔案是**文件**、另一個是**程式** | `AGENTS.md` + `tool/check/commits.sh` |
| 需要**兩個 type** 才講得清楚 | 一半是 `fix` 一半是 `feat` |

這五個都不是硬性錯誤——`fix: stop A and B from racing` 是合法的，兩者是同一個
競態。但它們值得停一下。

### 怎麼拆

```sh
git reset --mixed HEAD~1     # 保留變更，取消 commit
git add <第一組檔案>
git commit
git add <第二組檔案>
git commit
```

同一個檔案裡有兩件事的話，先寫出中間狀態、commit、再寫回最終狀態、再 commit。

---

## 禁止（gate 會擋）

- **有條目卻沒寫 `Platform:`**，或寫了 `all`、`android`、`ios` 以外的值
- **`Co-Authored-By:`** 任何形式
- **任何工具署名**：`Generated with`、🤖、agent 名稱、模型名稱

commit 的作者是人。工具把自己寫進紀錄，等於讓歷史對「誰為這個改動負責」說謊
——而那份紀錄正是幾年後有人要問「當初為什麼這樣做」時會去讀的東西。

---

## 範例

### 只影響 Android 的修正

```
fix(notify): stop the crash when Android 14 starts the service

Platform: android

Fix(zh-Hant): 修正 Android 14 上升級後第一則地震速報會讓 app 閃退
Fix(en-US): fix the app crashing on the first earthquake alert after an
  upgrade on Android 14
```

### 一則 commit，兩個條目

```
perf(changelog): fetch one page at a time

Platform: all

Optimization(zh-Hant): 更新日誌改成捲到底再載入下一頁，開啟快很多
Optimization(en-US): the changelog loads a page at a time and opens faster
Fix(zh-Hant): 修正某一頁載入失敗會清空整個清單
Fix(en-US): a failed page no longer clears the list already on screen
```

### 多一個語言

有人寫了就有，沒寫就退回英文。

```
fix(changelog): show one language instead of both

Platform: all

Fix(zh-Hant): 更新日誌不再中英文一起顯示
Fix(en-US): the changelog no longer shows both languages at once
Fix(ja-JP): 更新履歴が日本語と英語を同時に表示しなくなりました
```

### 不進更新日誌的

```
chore(deps): bump the pubspec lockfile
ci: cache the Swift package resolution
```

### 錯的長什麼樣

```
✗ New(zh-Hant): 重構 changelog repository，改用 cursor 分頁，並把 pageSize
    移到 domain 契約（分層 gate 說 presentation 不能伸進 data）
```

實作細節、檔名、分層規則——**全部在 diff 裡**，而更新日誌的讀者一項都用不到。

---

## 更新日誌怎麼組成

三個區塊由條目的 `Category` 決定，**不是**由 commit 的 `<type>` 推導——所以訊息
裡寫的分類和日誌上的分類不可能對不起來。

**繁體中文直接展開；其他每個語言各自摺在 `<details>` 裡**，並用
`<!-- dpip-lang:xx -->` 標記包起來。app 內只會顯示讀者語系的那一份：找不到完全
相符就找同語言、再找不到就退回英文（`<details>` 是 HTML，app 的 Markdown 渲染器
不支援，不處理的話十種語言會全部攤在同一頁）。

每一項後面標上**真正寫它的人**，以及該則 commit 的連結。

歸屬先看 `Co-authored-by:` trailer，沒有就由 CI 拿 SHA 問 GitHub 這則 commit 的作者
帳號，再沒有才退回 git 的顯示名稱。要的是 GitHub 帳號，不是顯示名稱 —— 顯示名稱
@ 不到任何人，用名字去搜又會搜出不只一個帳號，猜錯比不標更糟。

| | 涵蓋範圍 | 為什麼 |
|---|---|---|
| **快照** `26w33a` | 上一個 tag 到現在 | 讀的人已經有前一個了，只需要增量 |
| **正式版** `26.1` | **上一個正式版**到現在 | 從 `26.1` 升到 `26.2` 的人一個快照都沒看過，只給增量等於只告訴他一小部分 |

**每一則條目都會標上平台圖示**，依 `Platform:` 而定——只影響一個平台就標一個，`all` 兩個都標。
只標單平台的話，其餘每一行都變成「兩個平台都有」和「沒有人說」分不出來，而那是
兩件不同的事。

正式版會累積期間所有快照的內容，**每一則行尾標上它第一次出現在哪個測試版**：

```
- ⬢ ⬡ 更新日誌改成捲到底再載入下一頁 — @whes1015 (<commit 連結>) · `26w33b`
- ⬡ 修正 iOS 上拖曳雷達時間軸會跟不上手指 — @whes1015 (<commit 連結>)
```

跑測試版的人用它對照自己已經有什麼；**沒有標記的就是這一版才第一次出現**，誰都
還沒看過。快照本身的條目全部來自它自己，所以不標。

> **這裡只能 rebase 合併**，squash 和 merge commit 在 repo 設定裡都關掉了。
> 每則條目的平台圖示、作者、快照標記、commit 連結，四樣都是從那則 commit 的 SHA
> 推導的 —— squash 之後只剩一個 SHA，四樣就全部指向同一坨。

---

## 合併前必須 rebase

CI 會擋兩件事（`ci.yml` 的「Branch is rebased on the base」）：

| 擋什麼 | 為什麼 |
|---|---|
| 分支裡有 **merge commit** | `tool/check/commits.sh` 用 `--no-merges` 走訪——merge 訊息是產生的不是寫的——所以**任何從 merge 進來的東西都不會被檢查**。用 merge 就等於繞過整個 gate |
| 分支**落後** base | 它是對著一個已經不存在的 main 測過的；通過的那些 gate 描述的是一棵沒有人會拿到的樹 |

```sh
git fetch origin
git rebase origin/main
git push --force-with-lease
```

**PR 裡任何一則不合格，整個 CI 就失敗。** gate 走的是分支自己的頂端
（`github.event.pull_request.head.sha`）而不是 checkout 出來的合併節點——
pull request 會建一個分支併入 base 的合成 merge，而這個 gate 判的每一則都必須
是有人真的寫過的。

### gate 只看 commit，不看 PR 標題與描述

**PR 的標題和描述完全不在檢查範圍內。** 被判的是分支上每一則 commit ——
它們是有人真的寫過的東西，而標題預設是從分支名生出來的（`Fix/version week`），
描述可以是空的。

這樣是安全的，**前提是合併方式只有 rebase**，而那是 repo 設定裡強制的：
Settings → Pull requests 只勾了 `Allow rebase merging`。所以進 main 的就是被
gate 判過的那些 commit 本身，每一則也各自保留自己的條目、作者與快照標記。

把 squash 打開就會破壞這個前提 —— 進 main 的會變成標題加描述，而那兩樣沒有任何
東西在看。`332fb8f3 Fix report (#529)` 就是還開著 squash 時這樣進來的，而且改不掉了。

---

## 不合格怎麼辦

CI 會印出哪一則、哪裡不對。因為訊息無法事後修改：

```sh
git rebase -i <base>        # 把有問題的標成 reword
git push --force-with-lease
```

用 `--force-with-lease` 而不是 `--force`：期間有人推過東西它會拒絕，而那正是
`--force` 會無聲摧毀別人工作的情況。

推之前先在本機驗：

```sh
tool/check/commits.sh origin/main..HEAD
```
