# Quick 家族统一 UI 设计与工程规范（macOS 26 液态玻璃双模式体系）

> 适用于 **QuickNote（快捷笔记 · Tauri + Vue 3）**、**QuickExtensions（快捷扩展 · SwiftUI macOS）**、**QuickZip（快捷压缩 · SwiftUI macOS）** 三款配套工具。
> 提炼自 `QuickNote` 实测落地版本与个人技能规范库（`liquid-glass-micro-interactions`、`web-micro-interactions`、`design-engineering`、`refine-ui`）。
> 各项目专属身份、模块架构、安全红线与页面改造映射，请参阅同目录下的 `PROJECT_PROFILE.md`。

---

## 1. 设计总纲与核心原则

1. **内容优先、玻璃做框**：主工作区正文/列表画布保持高可读、低干扰底色；液态玻璃材质只落在**顶栏胶囊按钮组、悬浮侧栏卡片、弹出菜单、命令面板、底部状态胶囊（灵动岛）**等控制层，同屏重玻璃区域 `<= 5` 块。
2. **严格同轴齐平**：macOS 窗口红绿灯、顶栏左侧胶囊组、居中标题/标签、顶栏右侧胶囊组必须落在**同一水平中轴线（`y = 24pt/px`）**，控件间垂直偏差 `<= 0.5px`。
3. **白日 / 夜晚原生双模式 + 4 组 AAA 自然色板**：所有组件禁止硬编码明暗色值，统一由语义 Token 驱动，默认经典极简双色，同时内置 4 组高对比度成对日/夜主题。
4. **物理弹簧手感与无障碍降级**：所有切换滑块采用可打断弹簧物理（中途连点无缝掉头），所有弹窗从触发点缩放 `0.95 -> 1`（开慢关快），所有数字采用等宽数字（`tabular-nums` / `.monospacedDigit()`），并完整遵守 `prefers-reduced-motion` / `accessibilityReduceMotion` 及 `accessibilityReduceTransparency`。
5. **伴生应用静默探测与低耦合联动**：三款软件相互联动时（QuickNote ↔ QuickExtensions ↔ QuickZip）必须动态检测目标应用是否存在（路径 + `CFBundleIdentifier` 校验，排除废纸篓），**未安装时不污染菜单、不强依赖**。

---

## 2. 窗口几何、红绿灯齐平与同心圆角阶梯

### 2.1 顶栏与红绿灯同轴规格

| 元素 | 精确尺寸 | 对齐规则 |
| --- | --- | --- |
| 顶栏总高度（含专注模式安全条） | `48px` (`48pt`) | 中轴线固定在 `y = 24px` |
| macOS 红绿灯位置 | `{ x: 16, y: 24 }`（Tauri `trafficLightPosition`） | 红绿灯中轴与 `24px` 重合；左侧按钮安全留白 `74px` |
| 顶栏左右液态玻璃胶囊容器 | 高 `32px`、内边距 `2px`、圆角 `999px` | 垂直居中于 `48px` 顶栏（`centerY = 24px`） |
| 胶囊内图标按钮 | `28 × 28px`、圆角 `999px`、图标 `15–16px` | 组内全员同尺寸、同中轴，禁止出现高低不齐 |
| 居中标题胶囊 / 激活标签 | 高 `32px`（单文档）/ `30px`（多标签） | 与左右胶囊严格共线 |
| 底部状态栏 / 侧栏底栏 | 高 `28px`（编辑器）或 `38pt`（侧栏底栏） | 最左下角固定醒目设置齿轮入口（图标 `15–16px`，`opacity 0.78 -> 1`，有更新时亮提示点） |
| 专注 / 无打扰模式顶部安全区 | 保留 `48px` 无边框透明拖拽条 | 彻底隔开左上红绿灯与右上「退出专注模式 · Esc」胶囊，永不遮挡第 1 行正文，支持 `Esc` 一键退出 |

- **SwiftUI（QuickExtensions / QuickZip）对齐要点**：
  - 主窗启用 `.windowStyle(.hiddenTitleBar)` 或 `NSWindow.titlebarAppearsTransparent = true` + `.fullSizeContentView`，顶栏固定 `frame(height: 48)`；
  - 左侧保留红绿灯安全区（`padding(.leading, 74)`），顶部工具胶囊、搜索框、日夜切换按钮与系统红绿灯严格对齐于 `centerY = 24pt`；
  - 侧栏底栏最左侧保留独立可点击的 `gearshape` 齿轮按钮（或带清晰图标与更新高亮圆点的设置入口），右侧展示状态徽章与版本号（`.monospacedDigit()`）。

### 2.2 同心圆角阶梯（Nested Concentric Radii）

遵循 `内圆角 = 外圆角 - 间距`，避免出现生硬直角套圆角或内外弧度打架：

| 层级 | CSS Token | 数值 | 典型用途 |
| --- | --- | --- | --- |
| 悬浮外壳（侧栏 / 工作台卡片） | `--radius-shell` | `14px`（SwiftUI `.continuous` `14pt`） | 悬浮毛玻璃侧栏（距窗边 `8px`）、悬浮主画布 / Bento 主卡 |
| 浮层面板 / 设置分组卡片 | `--radius-panel` | `12px`（SwiftUI `.continuous` `12pt`） | 下拉菜单、Popover、命令面板、设置卡片 |
| 列表行 / 内部子项 | `--radius-item` | `8px`（紧凑弹层 `7px`） | 侧栏导航项、文件树行、菜单行 |
| 小徽标 / 输入框 | `--radius-sm` | `6px` | 输入框、快捷键 `<kbd>`、状态栏按钮 |
| 胶囊组 / 分段控制器 / 灵动岛 | `--radius-pill` | `999px`（SwiftUI `.capsule`） | 顶栏胶囊组、弹簧分段胶囊、灵动岛 Toast / 任务胶囊 |

---

## 3. 应用内多层液态玻璃材质配方

通透秘诀：**厚度靠顶部 1px 斜向高光与 1px 暗边外轮廓，不靠发灰的厚白底**。

### 3.1 CSS 配方（Tauri / Web）

```css
.glass-surface {
  background: var(--glass-bg);
  background-image: var(--glass-sheen);
  border: 1px solid var(--glass-border);
  box-shadow:
    inset 0 1px 0 var(--glass-highlight),
    var(--glass-shadow);
  backdrop-filter: blur(22px) saturate(185%);
  -webkit-backdrop-filter: blur(22px) saturate(185%);
}
```

| 层次 | 白日（Light） | 夜晚（Dark） |
| --- | --- | --- |
| 普通玻璃底色 `--glass-bg` | `rgba(255, 255, 255, 0.68)` | `rgba(30, 33, 40, 0.72)` |
| 弹出层底色 `--glass-bg-elevated` | `rgba(253, 254, 255, 0.84)` | `rgba(34, 37, 45, 0.86)` |
| 顶栏胶囊底色 `--glass-bg-capsule` | `rgba(255, 255, 255, 0.72)` | `rgba(36, 39, 48, 0.74)` |
| 1px 外暗边 `--glass-border` | `rgba(15, 23, 42, 0.105)` | `rgba(255, 255, 255, 0.11)` |
| 1px 顶部内高光 `--glass-highlight` | `rgba(255, 255, 255, 0.88)` | `rgba(255, 255, 255, 0.14)` |
| 160° 光泽渐变 `--glass-sheen` | `160deg, white 54% -> 10% -> slate 2.5%` | `160deg, white 8% -> 2% -> transparent` |
| 底部灵动岛 Toast | 深墨玻璃 `rgba(23, 25, 31, 0.88)` + 亮内边 | 炭墨玻璃 `rgba(18, 20, 26, 0.90)` + 亮内边 |

### 3.2 SwiftUI 等效实现（QuickExtensions / QuickZip）

```swift
struct QuickGlassCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    var cornerRadius: CGFloat = 14

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let borderOpacity: Double = contrast == .increased
            ? 0.35
            : (colorScheme == .dark ? 0.12 : 0.10)

        content
            .background {
                if reduceTransparency {
                    shape.fill(colorScheme == .dark ? Color(nsColor: .controlBackgroundColor) : Color.white)
                } else {
                    shape
                        .fill(colorScheme == .dark ? .ultraThinMaterial : .regularMaterial)
                        .overlay(
                            shape.fill(
                                LinearGradient(
                                    colors: colorScheme == .dark
                                        ? [.white.opacity(0.08), .white.opacity(0.02), .clear]
                                        : [.white.opacity(0.55), .white.opacity(0.10), .black.opacity(0.02)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        )
                }
            }
            .overlay(
                shape.strokeBorder(
                    (colorScheme == .dark ? Color.white : Color.black).opacity(borderOpacity),
                    lineWidth: 1
                )
            )
            .overlay(
                // 顶部 1px 斜向高光边，塑造玻璃折射厚度感
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(reduceTransparency ? 0 : (colorScheme == .dark ? 0.18 : 0.85)),
                            .clear
                        ],
                        startPoint: .top,
                        endPoint: .center
                    ),
                    lineWidth: 1
                )
            )
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.32 : 0.08),
                radius: 12, x: 0, y: 5
            )
    }
}
```

---

## 4. 白日 / 夜晚双模式 + 4 组 AAA 自然色板

支持「白日 / 跟随系统 / 夜晚」三态持久化，顶栏右侧胶囊提供极简**太阳 / 月亮切换按钮**（单击秒切日/夜，右键恢复跟随系统；设置页以 2×2 双预览卡片展示 4 组预设）：

| 预设 ID | 中文名 | 风格定位 | 白日 `canvas / surface / accent / text` | 夜晚 `canvas / surface / accent / text` |
| --- | --- | --- | --- | --- |
| `classic` | 经典极简（默认） | 苹果纸感与深邃炭灰 | `#FFFFFF` / `#F3F4F6` / `#007AFF` / `#1D1D1F` | `#181A1E` / `#22252C` / `#4DA3FF` / `#E7EAF0` |
| `paper-basalt` | 暖纸玄武 | 护眼长文写作阅读 | `#FAF8F2` / `#EFEADC` / `#7A5D0F` / `#23211B` | `#15171A` / `#1F2328` / `#F0915A` / `#E8EAED` |
| `moss-pine` | 青苔松夜 | 笔记与代码开发 | `#F3F6EE` / `#E4EBDA` / `#386C2E` / `#1C2B1A` | `#0E1714` / `#172420` / `#5FC79A` / `#E3EEE8` |
| `glacier-tide` | 冰岩深潮 | 冷静克制工具台 | `#F2F6F9` / `#E1EAF0` / `#1F6F8B` / `#142A36` | `#0B1622` / `#132434` / `#4FB3D9` / `#E2EDF4` |

---

## 5. 灵动旗舰版微交互参数表（Web & SwiftUI 对照）

| 组件 / 交互点 | 视觉与物理规则 | Web / CSS 参数 | SwiftUI 参数 |
| --- | --- | --- | --- |
| **弹簧分段胶囊**（侧栏导航 / 主题三态 / 视图切换） | 高光玻璃滑块跟踪文字实宽，连点半路继承速度无缝掉头 | 纯函数阻尼弹簧 `k = 320, c = 23`（`translateX` + `width`） | `matchedGeometryEffect` + `.spring(duration: 0.35, bounce: 0.14)` |
| **按钮按压回弹** | 按下即刻微缩，松手回弹，严禁 `transition: all` | `:active { transform: scale(0.96); }`（`110–120ms`） | `ButtonStyle`：`scaleEffect(isPressed ? 0.96 : 1.0)` + `.spring(duration: 0.18, bounce: 0.15)` |
| **玻璃弹出层（菜单 / Popover / 弹窗）** | 锚定触发点缩放，忌 `scale(0)`；**关比开快（70%）** | 入 `180ms cubic-bezier(0.22,1,0.36,1)` `0.95 -> 1`；出 `125ms` | `.scale(scale: 0.95, anchor: .topTrailing).combined(with: .opacity)` |
| **日夜切换按钮** | 单图标太阳/月亮旋转形变 + 主题平滑过渡 | View Transitions API `clip-path: circle(0 -> R)`，降级为短暂渐变 | `.contentTransition(.symbolEffect(.replace))` + 主题平滑过渡 |
| **底部灵动岛状态胶囊 Toast** | 底部居中（状态栏上方 `14px`），不遮挡左右信息，宽高圆角弹性变化 | `DynamicIslandToast`（旧文 `100ms` 淡出，新文 `0.92 -> 1` 长入） | 底部 overlay Capsule + `.spring(duration: 0.42, bounce: 0.22)` |
| **悬浮侧栏进出** | 距边缘 `8px`、圆角 `14px`，平滑展开收起 | `<Transition name="sidebar-float">`（`220ms`） | `.transition(.move(edge: .leading).combined(with: .opacity))` |
| **数字与计数** | 实时字数、进度百分比、文件大小、版本号零抖动 | `font-variant-numeric: tabular-nums` | `.monospacedDigit()` |
| **无障碍降级** | 关闭弹性与波纹，降低透明度时退回高对比语义面 | `@media (prefers-reduced-motion: reduce)` + JS `matchMedia` 检查 | `@Environment(\.accessibilityReduceMotion)` + `accessibilityReduceTransparency` |

---

## 6. 图标工艺规范

- **统一线宽与几何**：自定义 SVG 使用 `18×18` viewBox、`stroke-width="1.45"`、`stroke-linecap="round"`、`stroke-linejoin="round"`；SwiftUI 使用 `SF Symbols` 同一 `weight: .medium`。
- **禁用 Emoji 充当系统控件图标**。
- **左下角设置齿轮**：必须使用**连续闭合八齿对称齿轮轮廓 + 中央圆孔**（SF Symbols 用 `gearshape`；Web SVG 复用 `QuickNote` 中 `Icon.vue` 的 `settings` 八齿路径），悬停轻旋 `35°`，发现应用更新时右上角亮起 `6.5px` 强调色提示点。

---

## 7. 跨仓库同步与 UI 改造复用指令

本规范已同步至三款项目文档目录：
- `quick-note/docs/QUICK_SUITE_UI_DESIGN_SYSTEM.md`（配套 `quick-note/docs/PROJECT_PROFILE.md`）
- `quick-extensions/docs/QUICK_SUITE_UI_DESIGN_SYSTEM.md`（配套 `quick-extensions/docs/PROJECT_PROFILE.md`）
- `quick-zip/Docs/QUICK_SUITE_UI_DESIGN_SYSTEM.md`（配套 `quick-zip/Docs/PROJECT_PROFILE.md`）

在 `quick-extensions` 或 `quick-zip` 仓库中启动 UI 升级时，可直接粘贴以下指令（AI 将结合本规范与本仓 `PROJECT_PROFILE.md` 精准实施）：

```text
请先阅读本项目的统一 UI 设计规范与项目属性文档：
1. 本仓库 docs/QUICK_SUITE_UI_DESIGN_SYSTEM.md（或 Docs/QUICK_SUITE_UI_DESIGN_SYSTEM.md）
2. 本仓库 docs/PROJECT_PROFILE.md（或 Docs/PROJECT_PROFILE.md）

严格遵守 PROJECT_PROFILE.md 中的安全红线与既有业务契约，按 QUICK_SUITE_UI_DESIGN_SYSTEM.md 第 1–6 节对当前项目执行 macOS 26 液态玻璃双模式 UI 升级（全部单测与安全校验零回归）：
1. 顶栏统一 48pt 高度，红绿灯与顶栏液态玻璃胶囊按钮组严格水平中轴齐平（centerY = 24pt）。
2. 全站升级应用内多层液态玻璃卡片（continuous 同心圆角 14/12/8/capsule + 顶部 1px 斜向高光 + 暗边厚度），主内容区保持纯净高对比可读，完整支持 accessibilityReduceTransparency 降级。
3. 接入白日 / 跟随系统 / 夜晚双模式（顶栏太阳/月亮切换钮 + 设置页弹簧分段胶囊与 4 组 AAA 自然色板 classic / paper-basalt / moss-pine / glacier-tide 2×2 双预览卡片）。
4. 分段切换升级为可打断弹簧胶囊（matchedGeometryEffect + .spring(duration: 0.35, bounce: 0.14)），状态反馈升级为底部居中灵动岛胶囊，数字统一 .monospacedDigit()，完整支持 accessibilityReduceMotion 降级。
5. 左下角保留醒目 gearshape 设置入口（有应用内更新时亮起强调色提示点）。
```
