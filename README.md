# PlainCraft 菜单汉化补丁

独立的 Minecraft 1.21.1 Fabric 客户端资源 Mod，用于补充整合包中缺失的简体中文菜单、设置、按钮和配置项。

## 生成

```powershell
.\tools\generate_menu_localization.ps1 -ModsDirectory 'D:\minecraft\Plain Craft Launcher 2\.minecraft\versions\【云游四海】WAYFARING\mods'
.\build.ps1
```

生成器会比较每个 Mod 的 `en_us.json` 与 `zh_cn.json`，处理菜单类语言键，并输出审计 CSV、扫描报告和翻译缓存。扫描器发现 `*.tooltip` 时，也会自动收录对应的基础标签；同时扫描 `assets/*/particles/*.json`，补齐 Sodium Extra 动态粒子列表使用的标准语言键。

构建时会读取 `resourcepacks/CHS.zip` 中全部简体中文语言键，将这些键从菜单汉化 Mod 的最终 JAR 中排除。源码仍保留完整翻译库，但运行时由 CHS 精修资源包负责重叠词条，本 Mod 只补充 CHS 未覆盖的缺口。这样不会因独立 `zzzz` 命名空间再次覆盖精修翻译。

当前 `0.1.4-local` 基线：源码 6742 条，CHS 重叠 2307 条，最终打包 4435 条兜底翻译；本版复核 900 个精修目标，其中 859 条相对上一版产生实际文本变化。

## 范围

- 标准 Fabric/Minecraft 语言键。
- 设置页、配置页、按钮、分类、提示文本和按键绑定。
- 不修改任何原 Mod JAR。
- 对少量 Java 中直接写死的菜单英文使用可选 Mixin；目标 Mod 不存在时不加载对应修补。
- 将 Sodium Extra 粒子页中直接由命名空间生成的英文分组标题替换为中文友好名称。
- 不处理光影包内部选项和图片文字。
