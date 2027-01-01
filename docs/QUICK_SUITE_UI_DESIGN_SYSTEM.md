# Quick 家族统一 UI 设计与工程规范 v2.1（单一事实源 · 液态玻璃双模式体系）

> 适用于 **QuickNote（快捷笔记 · Tauri 2 + Vue 3）**、**QuickExtensions（快捷扩展 · SwiftUI macOS）**、**QuickZip（快捷压缩 · SwiftUI macOS）** 三款配套工具。
> 本规范 v2.1 由单一事实源 [`design-tokens/design-tokens.json`](../design-tokens/design-tokens.json) 与零依赖生成器 [`scripts/generate_design_tokens.py`](../scripts/generate_design_tokens.py) 强约束驱动，三仓内容严格一致。
> 各项目专属身份、模块架构、安全红线与页面改造映射，请参阅同目录下的 `PROJECT_PROFILE.md`。

---

## 1. 设计总纲与反 AI 味硬底线

1. **单一事实源，零双写漂移**：所有色板、语义色、三档玻璃、三档字号、同心圆角、三档弹簧、选中态与徽章契约均定义在 `design-tokens/design-tokens.json`，经 `python3 scripts/generate_design_tokens.py` 自动执行 **240 项 WCAG 2.1 对比度与弹簧物理公式校验**，生成平台消费代码：
   - QuickNote：`src/styles/generated-tokens.ts`（运行时注入 CSS 变量，消除 `tokens.css` 与 `themes.ts` 双写）
   - QuickExtensions：`mac/FrostClick/Views/GeneratedQuickSuiteTokens.swift`（`QuickDesignTokens` 命名空间，仅编入宿主 App 与单测 target，**严禁编入 `FrostClickFinder` 扩展 target**）
   - QuickZip：`QuickZipApp/Views/GeneratedQuickSuiteTokens.swift`（`QuickDesignTokens` 命名空间，仅编入 `QuickZipApp` target，**严禁编入 `QuickZipFinder` 扩展 target**）
2. **家族专属青蓝与柔和层级**：默认「经典极简」废除系统蓝 `#007AFF`，改用 Quick 家族专属偏青蓝（白日 `#066698` / 夜晚 `#4DC4F0` 配深墨 `#07141D`）；白日主画布由纯白降至 `#F5F5F7`（抬升卡片用 `#FFFFFF` 拉开干净层次）；夜晚明确拉开 **画布 → 表面 → 卡片** 两档层级（`#121418` → `#1C1F26` → `#252932`），并将 `classic` 夜晚悬浮侧栏抬升至 `#1D2129`（相对画布 `#121418` 亮度比 `1.143`，高于 `moss-pine` 的 `1.071` 基准），让侧栏与编辑区/工作台画布一眼可分。
3. **玻璃分三档，且必有「可透之物」**：液态玻璃严格写死 `capsule`（最透）→ `sidebar`（次之）→ `popover`（最实）三档，同屏重玻璃区域 `<= 5` 块；顶栏优先采用 **overlay** 方式叠在滚动内容之上，窗口底层叠加柔和双色相色板环境光晕（`ambientPrimary 11–13%` + `ambientSecondary 8–10%`），确保玻璃层下方真正有内容与色彩可透。
4. **严格同轴齐平与表单对齐**：macOS 窗口红绿灯、顶栏左右胶囊与居中标题/标签必须落在同一水平中轴线（`height: 48`, `centerY = 24pt/px`），垂直偏差 `<= 0.5px`；全站表单左侧标签列宽统一 `96pt`，输入控件与分段控制器统一高度 `32pt`。
5. **克制选中态与异常优先徽章**：
   - 侧栏、文件树与主导航选中态全家族统一为 **强调色 `12%` 底 + 强调色文字 + 左侧 `3px/pt` 竖条**，彻底废除整行实色填充；
   - **徽章（Pill）只标异常态**（警告 / 错误 / 轻提示更新圆点），正常态与数字计数一律禁用 Pill，计数使用纯等宽文字（`tabular-nums` / `.monospacedDigit()`）；
   - 杜绝无意义特性营销标签、双处重复大标题与等权 6 宫格 Bento 堆砌。
6. **物理弹簧统一与无障碍降级**：全仓动效收敛为 `snappy` / `gentle` / `bouncy` 三档同源物理弹簧，所有弹窗从触发点缩放 `0.95 -> 1`（开 `180ms` / 关 `125ms`），完整支持 `prefers-reduced-motion` / `accessibilityReduceMotion` 与 `prefers-reduced-transparency` / `accessibilityReduceTransparency` 实色高对比降级。
7. **伴生应用静默探测与低耦合联动**：三款软件相互联动时必须通过路径 + `CFBundleIdentifier` 校验（排除 `/.Trash/`）动态探测，未安装时不污染菜单、不强依赖。

---

## 2. 窗口几何、红绿灯齐平与同心圆角阶梯

### 2.1 窗口与表单几何锚点

| 元素 | Token 常量 | 精确数值 | 约束与对齐规则 |
| --- | --- | --- | --- |
| 顶栏总高度（含专注模式安全条） | `geometry.titlebarHeight` | `48px` (`48pt`) | 中轴线固定 `y = 24`；采用 **overlay** 悬浮于滚动内容上方，滚动正文从下方穿过 |
| macOS 红绿灯中轴与安全留白 | `trafficLightCenterY` / `trafficLightSafeLeading` | `24` / `74` | 红绿灯中轴与 `24` 重合，左侧内容留白 `74` |
| 顶栏液态玻璃胶囊容器 | `geometry.capsuleHeight` | `32`（内边距 `2`） | 垂直居中于 `48` 顶栏；禁止在顶栏与内容区双处重复书写同一大标题 |
| 胶囊内图标按钮 | `geometry.capsuleButtonSize` | `28 × 28` | 圆角 `999`，图标 `15–16`，同组全员同高同轴 |
| 悬浮侧栏窗边留白 | `geometry.sidebarInset` | `8` | 外壳圆角 `14`，内项圆角 `8`（同心关系 `14 - 6 = 8`） |
| 表单左侧标签列宽 / 控件高度 | `formLabelWidth` / `formControlHeight` | `96` / `32` | 全站表单标签左齐或右齐定宽 `96`，输入框、路径条、分段器严格同高 `32` |
| 底部状态栏 / 左下角设置齿轮 | `statusbarHeight: 28` | 图标 `15–16` | 最左下角固定对称八齿设置齿轮（`gearshape`），仅发现更新时亮强调色圆点 |

### 2.2 同心圆角阶梯（`radii`）

遵循 `内圆角 = 外圆角 - 间距`，禁止直角套圆角或父子同圆角挤压：

| 层级 | Token (`CSS` / `Swift`) | 数值 | 典型用途 |
| --- | --- | --- | --- |
| 悬浮外壳 | `--radius-shell` / `QuickDesignTokens.Radii.shell` | `14`（`.continuous`） | 悬浮毛玻璃侧栏壳体、工作台统一内容外壳 |
| 浮层与分组卡片 | `--radius-panel` / `QuickDesignTokens.Radii.panel` | `12`（`.continuous`） | Popover、Sheet、命令面板、设置卡片、内容卡片 |
| 列表行与内部子项 | `--radius-item` / `QuickDesignTokens.Radii.item` | `8` | 侧栏导航项、文件树行、菜单行、设置子行 |
| 小控件与快捷键 | `--radius-sm` / `QuickDesignTokens.Radii.sm` | `6` | 输入框、小按钮、`<kbd>`、迷你缩略图内框 |
| 胶囊与灵动岛 | `--radius-pill` / `QuickDesignTokens.Radii.pill` | `999`（`.capsule`） | 顶栏胶囊组、弹簧分段控制器、灵动岛、异常态徽章 |

### 2.3 字号三档与排印基线（`typography`）

所有数值均采用无单位行高；`18px` 以下字重不低于 `400`；所有数字、字数、内存、百分比与版本号强制 `tabular-nums` / `.monospacedDigit()`：

| 档位 | Token (`CSS` / `Swift`) | 字号 | 行高 | 默认字重 | 用途 |
| --- | --- | --- | --- | --- | --- |
| 辅助说明 | `--font-size-caption` / `Typography.caption` | `11` | `1.35` | `500` | 副标签、快捷键、时间戳、次级说明 |
| 标准正文 | `--font-size-body` / `Typography.body` | `13` | `1.5` | `400` / `500` | 列表项、表单标签、按钮、设置项正文 |
| 分组标题 | `--font-size-title` / `Typography.title` | `15` | `1.35` | `600` | 卡片标题、分区标题、弹窗标题 |
| 页面大标题（基准） | `--font-size-page-title` / `Typography.pageTitle` | `20` | `1.2` | `600` | 页面唯一主标题（不与顶栏标题重复） |
| 等宽代码/计数 | `--font-size-mono` / `Typography.mono` | `12` | `1.5` | `400` | 路径、哈希、版本号、内存读数 |

---

## 3. 玻璃三档材质与「可透之物」规范

通透秘诀：**厚度靠 `1px/1pt` 全周边缘内高光环（`rimHighlight`）、顶部斜向高光（`topHighlight`）与 1px 外轮廓暗边，以及底层可透之物，绝不靠发灰的厚白底**。三档透明度与模糊度严格递增：`capsule`（最透）→ `sidebar`（次之）→ `popover`（最实）；v2.1 起将 `capsule` 与 `sidebar` 的内描边明确锁死 `1px/1pt`（禁止 `0.5px`/`0.75pt` 弱化玻璃边缘），并将边缘/顶部高光不透明度整体 **+30%**，确保静止状态下侧栏与顶栏胶囊边缘有一圈清晰可辨认的玻璃折射高光。

### 3.1 CSS 三档玻璃参数（QuickNote / Web）

| 档位 | 角色定位 | `backdrop-filter` | 白日 / 夜晚 tint 透明度 | 外描边（`1px`）/ 顶部高光 / 全周内高光环（`1px`） | `prefers-reduced-transparency: reduce` 降级 |
| --- | --- | --- | --- | --- | --- |
| `capsule` | 顶栏胶囊组、居中标题胶囊、分段外框（最透） | `blur(18px) saturate(180%)` | `0.62` / `0.60`（基于 `elevated`） | 边 `0.13 / 0.156` · 顶光 `1.00 / 0.28` · 全周环 `0.56 / 0.17` | 实色 `elevated` + 清晰边 `0.18 / 0.20` + 关高光/滤镜 |
| `sidebar` | 悬浮侧栏壳体、工作台面板（次之） | `blur(26px) saturate(185%)` | `0.74` / `0.74`（基于 `sidebar`） | 边 `0.137 / 0.15` · 顶光 `1.00 / 0.24` · 全周环 `0.52 / 0.15` | 实色 `sidebar` + 清晰边 `0.16 / 0.18` + 关高光/滤镜 |
| `popover` | 下拉菜单、Popover、命令面板、Sheet（最实） | `blur(34px) saturate(195%)` | `0.88` / `0.88`（基于 `elevated`） | 边 `0.12 / 0.14` · 顶光 `0.92 / 0.22` · 全周环 `0.42 / 0.12` | 实色 `elevated` + 清晰边 `0.20 / 0.24` + 关高光/滤镜 |

> CSS 落地建议：`.glass-capsule` 与 `.glass-sidebar` 使用 `border: var(--glass-capsule-border-width, 1px) solid var(--glass-capsule-border)`，并叠加双层内阴影 `inset 0 0 0 var(--glass-capsule-border-width, 1px) var(--glass-capsule-rim), inset 0 1px 0 var(--glass-capsule-highlight)`，在静止与滚动穿行态均呈现清晰折射高光环。

### 3.2 SwiftUI 三档玻璃与 macOS 26 约定（QuickExtensions / QuickZip）

统一读取 `QuickDesignTokens.Glass.capsule` / `.sidebar` / `.popover`（均含 `innerBorderWidth = 1`、`topHighlightOpacity(isDark:reducedTransparency:)` 与 `rimHighlightOpacity(isDark:reducedTransparency:)`）：

| 档位 | macOS 14–15 Material | Tint 透明度（日 / 夜） | 顶部高光 / 全周内高光环（`1pt`，日 / 夜） | macOS 26 (`#available(macOS 26.0, *)`) | `accessibilityReduceTransparency` 降级 |
| --- | --- | --- | --- | --- | --- |
| `capsule` | `.ultraThinMaterial` | `0.42` / `0.44`（`elevated`） | 顶 `1.00 / 0.28` · 全周 `0.56 / 0.17` | `.glassEffect(.regular.interactive(), in: .capsule)` + `1pt` 边缘高光与 `glassEffectID` 融合 | 实色 `elevated` + 高对比描边 |
| `sidebar` | `.thinMaterial` | `0.56` / `0.58`（`sidebar`） | 顶 `1.00 / 0.24` · 全周 `0.52 / 0.15` | `.glassEffect(.regular, in: .rect(cornerRadius: 14, style: .continuous))` + `1pt` 边缘高光 | 实色 `sidebar` + 高对比描边 |
| `popover` | `.regularMaterial` | `0.76` / `0.78`（`elevated`） | 顶 `0.90 / 0.22` · 全周 `0.42 / 0.12` | `.glassEffect(.regular, in: .rect(cornerRadius: 12, style: .continuous))` + 稳态背板 tint | 实色 `elevated` + 高对比描边 |

- **内容卡片（Bento / 设置卡片）**：白日保持 `elevated`（经典极简 `#FFFFFF`）与 `#F5F5F7` 画布形成柔和层次（QuickZip 可叠加 `.regularMaterial` + `78–85%` elevated tint 保持通透统一）；夜晚卡片用 `elevated`（如 `#252932`）明确高出于 `surface`（`#1C1F26`）与 `canvas`（`#121418`）。
- **可透之物（Ambient Glow + Overlay Topbar）**：
  - 窗口底层叠加双色相柔和环境光晕（`ambientPrimary` 11–13% + `ambientSecondary` 8–10%），绝非刺眼霓虹；
  - 主滚动区顶栏以 **overlay** 叠在内容上方，滚动内容留出顶部安全内边距，滚过顶栏下方时透过玻璃产生真实景深。

---

## 4. 白日 / 夜晚双模式、4 组自然色板与派生语义色

支持「白日 / 跟随系统 / 夜晚」三态持久化；顶栏提供太阳/月亮快捷切换按钮；设置页 4 组色板 2×2 卡片必须渲染**真实迷你界面缩略图**（含迷你红绿灯顶栏、迷你侧栏、卡片及左侧 3px 选中竖条，严禁使用抽象纯色条）。

### 4.1 4 组自然色板核心色值（单源校验全绿）

| 预设 ID | 中文名 | 白日 `canvas / sidebar / surface / elevated / accent / text` | 夜晚 `canvas / sidebar / surface / elevated / accent (onAccent) / text` |
| --- | --- | --- | --- |
| `classic` | 经典极简（默认） | `#F5F5F7` / `#ECEEF2` / `#EAECEF` / `#FFFFFF` / **`#066698`** / `#1D1D1F` | `#121418` / **`#1D2129`** / `#1C1F26` / `#252932` / **`#4DC4F0`** (`#07141D`) / `#E8ECF2` |
| `paper-basalt` | 暖纸玄武 | `#FAF8F2` / `#F3EFE4` / `#EFEADC` / `#FFFDF8` / `#7A5D0F` / `#23211B` | `#121417` / `#171A1F` / `#1B1F24` / `#242930` / `#F0915A` (`#1A120D`) / `#E8EAED` |
| `moss-pine` | 青苔松夜 | `#F3F6EE` / `#EAF0E2` / `#E4EBDA` / `#FAFDF7` / `#34672B` / `#1C2B1A` | `#0C1411` / `#111C18` / `#15221D` / `#1F302A` / `#5FC79A` (`#081711`) / `#E3EEE8` |
| `glacier-tide` | 冰岩深潮 | `#F2F6F9` / `#E8F0F5` / `#E1EAF0` / `#FAFDFF` / `#1A6580` / `#142A36` | `#0A141E` / `#0F1C2A` / `#132232` / `#1D3146` / `#5BC0E3` (`#07141E`) / `#E2EDF4` |

### 4.2 随色板派生的语义色（禁止硬编码刺眼绿橙）

每组色板依据自身色温与色相独立派生 `success` / `warning` / `danger` / `info`（白日底色透明度 `12%`，夜晚底色透明度 `14%`），确保暖纸 `paper-basalt` 下柔和协调不打架：

| 预设 ID | 模式 | `success` | `warning` | `danger` | `info` |
| --- | --- | --- | --- | --- | --- |
| `classic` | Light / Dark | `#15663E` / `#58D69B` | `#8A4F04` / `#F3B958` | `#B82531` / `#FC8B94` | `#066698` / `#4DC4F0` |
| `paper-basalt` | Light / Dark | `#386332` / `#82CE8E` | `#8E4B11` / `#EEBC6F` | `#A63229` / `#F5948B` | `#285F73` / `#80C0DC` |
| `moss-pine` | Light / Dark | `#266134` / `#65CCA0` | `#83510C` / `#EEBE66` | `#A82E38` / `#F78E96` | `#1E606B` / `#70C9D5` |
| `glacier-tide` | Light / Dark | `#186650` / `#5FD2AF` | `#894F09` / `#F2C268` | `#B0283D` / `#FA909E` | `#1A6580` / `#5BC0E3` |

- **自动化 WCAG 2.1 门禁（240 项全检）**：
  - 正文 `text` 对 `canvas` / `sidebar` / `surface` / `elevated` 全部达 **AAA >= 7.0:1**（当前最低 **11.17:1**）；
  - `accent` 对 `canvas` / `sidebar` / `elevated`、`accent` 对 **12% 选中态合成底色**、`onAccent` 对 `accent` 全部达 **AA >= 4.5:1**（当前最低 **4.54:1**）；
  - 所有派生语义色对 `canvas` / `elevated` 以及 **Alpha 合成后的语义底色** 全部达 **AA >= 4.5:1**（当前最低 **4.75:1**）；
  - 禁止 `#007AFF` 出现在单源 Token 中，夜晚两档层级亮度与步长、以及 `classic` 夜晚侧栏/画布层级差（`>= moss-pine`）由脚本强检。

---

## 5. 选中态与徽章契约

### 5.1 统一选中态（侧栏 / 文件树 / 主导航）

- **背景**：`accent @ 12%`（`--selection-bg` / `palette.selectionBg`）
- **文字与图标**：`accent`（`--selection-fg` / `palette.selectionFg`）
- **左侧竖条**：宽 `3px/pt`、圆角 `2px/pt`、上下内缩 `6px/pt`、颜色 `accent`（`--selection-indicator` / `palette.selectionIndicator`）
- **明确禁止**：禁止整行实色高饱和填充（`fullRowSolidFillForbidden: true`）。

### 5.2 徽章极简契约（Badges for Exceptions Only）

- **仅用于异常态**：扩展未启用、路径权限缺失、校验失败、更新待安装提示圆点等需要用户注意的状态才允许使用语义徽章；
- **正常态与计数禁 Pill**：正常运行、功能已就绪、默认配置摘要、文件数量/项目计数严禁使用彩色或灰色 Pill 胶囊；数字计数统一使用纯等宽文字（`tabular-nums` / `.monospacedDigit()`），空态禁止堆砌特性营销 Pill。

---

## 6. 三档统一物理弹簧与微交互规范

严格采用 SwiftUI ↔ Web 同源谐振子换算公式：$k = (2\pi / T)^2$，$c = 4\pi(1 - \text{bounce}) / T$，杜绝散落硬编码弹簧参数：

| 档位 | SwiftUI `(duration, bounce)` | Web `(stiffness, damping, mass)` | 典型使用场景 |
| --- | --- | --- | --- |
| `snappy` | `0.22` / `0.10` | `815.67` / `51.41` / `1` | 按钮按压回弹（`scale 0.96`）、悬停微反馈、开关、校验轻抖恢复 |
| `gentle` | `0.35` / `0.14` | `322.27` / `30.88` / `1` | 弹簧分段胶囊滑块、侧栏选中态滑移、悬浮侧栏进出、标签 FLIP 指示器、目录树折叠展开 |
| `bouncy` | `0.42` / `0.22` | `223.80` / `23.34` / `1` | 底部灵动岛状态胶囊形态伸展、成功对勾弹性弹出、拖放悬停回弹、图标工坊悬停放大 |

补充微交互基线：
- **开慢关快**：弹出层/菜单打开 `180ms`（`cubic-bezier(0.22, 1, 0.36, 1)`，起点 `scale 0.95` 锚定触发点），关闭 `125ms`（约 70%）；
- **错误与校验反馈**：灵动岛失败态及表单校验失败字段执行水平轻抖 **`4px/pt × 2` 次** + 对应字段 `danger` 描边；
- **列表入场与进度反馈**：命令面板/概览卡片入场 stagger `12ms`（上限 8 项）；灵动岛支持进行中伸展、成功对勾描边动画、失败轻抖与多消息合并；
- **无障碍降级**：开启 `prefers-reduced-motion` / `accessibilityReduceMotion` 时取消弹性、缩放、波纹与轻抖，直达终态。

---

## 7. 图标工艺与跨仓同步工作流

- **统一线宽**：自定义 SVG 使用 `18×18` viewBox、`stroke-width="1.45"`、`currentColor` 驱动；SwiftUI 使用 `SF Symbols` 统一 `.medium` 字重；严禁使用 Emoji 充当系统控件图标。
- **左下角设置齿轮**：对称八齿齿轮轮廓 + 中央圆孔（SF Symbols `gearshape`），悬停轻旋，仅发现更新时亮起强调色提示点。
- **跨仓同步与 CI 校验命令**（三仓均执行且零依赖）：

```bash
# 重新校验并生成当前仓库对应的平台 Token 文件
python3 scripts/generate_design_tokens.py

# 只读校验（240 项 WCAG 对比度 + 弹簧公式 + 禁止 #007AFF + 玻璃 1px 描边与夜晚层级 + 生成产物一致性）
python3 scripts/generate_design_tokens.py --check
```

同步文件路径：
- `quick-note`: `design-tokens/design-tokens.json`、`scripts/generate_design_tokens.py`、`src/styles/generated-tokens.ts`、`docs/QUICK_SUITE_UI_DESIGN_SYSTEM.md`
- `quick-extensions`: `design-tokens/design-tokens.json`、`scripts/generate_design_tokens.py`、`mac/FrostClick/Views/GeneratedQuickSuiteTokens.swift`、`docs/QUICK_SUITE_UI_DESIGN_SYSTEM.md`
- `quick-zip`: `design-tokens/design-tokens.json`、`scripts/generate_design_tokens.py`、`QuickZipApp/Views/GeneratedQuickSuiteTokens.swift`、`Docs/QUICK_SUITE_UI_DESIGN_SYSTEM.md`
