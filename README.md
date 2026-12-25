<div align="center">

# PlainCraft Menu Localization

**整合包客户端菜单、配置界面与硬编码文本简体中文兜底补丁（Minecraft 1.21.1 · Fabric）**

![Minecraft 1.21.1](https://img.shields.io/badge/Minecraft-1.21.1-62B47A?style=flat-square)
![Fabric Loader](https://img.shields.io/badge/Loader-Fabric-DBD0B4?style=flat-square)
![Environment Client](https://img.shields.io/badge/Environment-Client-5B9BD5?style=flat-square)
![Java 21+](https://img.shields.io/badge/Java-21%2B-ED8B00?style=flat-square)
![License ARR](https://img.shields.io/badge/License-ARR-lightgrey?style=flat-square)
[![GitHub Stars](https://img.shields.io/github/stars/My-World-Traveling-the-World/PlainCraft-Menu-Localization?style=flat-square)](https://github.com/My-World-Traveling-the-World/PlainCraft-Menu-Localization/stargazers)
[![GitHub Issues](https://img.shields.io/github/issues/My-World-Traveling-the-World/PlainCraft-Menu-Localization?style=flat-square)](https://github.com/My-World-Traveling-the-World/PlainCraft-Menu-Localization/issues)

</div>

## 解决的问题

2026 年 12 月 25 日修正河流预热详情参数，第三项现在显示任务上限。已启用汉化构件的 4468 个词条中只有该词条变化，其他文件逐字节相同。`build.ps1` 允许源码与精修包已经没有重叠键，仍检查精修包有词条且最终词库非空。当前客户端文件名沿用 `0.1.7-local`，内部元数据沿用既有 `0.1.6-local`，本轮通过 Loom 重新打包后替换启用文件。

补充整合包中缺失简体中文翻译的设置页、配置页、按钮、分类、提示文本与按键绑定，同时解决两类传统资源包无法覆盖的问题：

1. **避免反向覆盖精修资源包**：通过独立的 `zzzz_plaincraft_menu_localization` 命名空间加载兜底词条，并在使用 `build.ps1` 打包时自动读取整合包的 `CHS.zip` 精修资源包，剔除与 `CHS.zip` 重叠的键，保证精修译文优先级不被兜底词条覆盖。
2. **Java 硬编码菜单文本与动态分组名**：针对未走语言键的硬编码界面字符串，提供可选客户端 Mixin 补齐汉化。

> **覆盖边界**：涵盖标准 Fabric/Minecraft 语言键、设置页/配置页/按钮/分类/提示与按键绑定，以及 Sodium Extra 粒子命名空间分组标题；不处理光影包内部选项与图片文字，不修改任何原模组 JAR。

## 目标模组与运行端

| 项 | 值 |
| --- | --- |
| 模组 ID | `plaincraft-menu-localization` |
| 当前版本 | `0.1.6-local` |
| 目标范围 | 整合包内缺失中文菜单的多模组语言键；可选 Mixin 针对 `kerria`（Sodium 兼容入口）与 `sodium-extra`（粒子命名空间分组） |
| 运行端（`environment`） | `client`（仅客户端） |
| 许可证 | `ARR`（见 `fabric.mod.json`） |

## 实现机制

1. **语言键生成与精修剔除**：
   - `tools/generate_menu_localization.ps1` 扫描 mods 目录，对比各模组 `en_us.json` 与 `zh_cn.json`、结合 `overrides/` 人工校对库（`manual_zh_cn.json` 1138 条、`manual_english.json` 85 条、`patch_900_keys.json` 900 条），并扫描 `assets/*/particles/*.json` 补全 Sodium Extra 动态粒子列表键与 `*.tooltip` 对应的基础标签，写入 `src/main/resources/assets/zzzz_plaincraft_menu_localization/lang/zh_cn.json`（当前仓库基线 4468 条），同时输出审计 CSV 与扫描报告至 `build/`。
   - 历史 `0.1.4-local` 基线曾记录：源码全库 6742 条，与 `CHS.zip` 重叠 2307 条，最终打包 4435 条兜底翻译，并复核 900 个精修目标（其中 859 条相对上一版产生实际文本变化）。
2. **可选客户端 Mixin**（`plaincraft-menu-localization.mixins.json`，`required: false`, `defaultRequire: 0`，目标模组不存在时不生效）：
   - `KerriaSodiumEntrypointMixin`（`@Pseudo`，目标 `me.decce.kerria.compat.sodium.SodiumEntrypoint`）：将 `registerConfigLate` 中硬编码的 `"General"` 替换为 `"常规"`。
   - `SodiumExtraConfigMixin`（`@Pseudo`，目标 `me.flashyreese.mods.sodiumextra.client.config.SodiumExtraConfig`）：在 `particleNamespaceName` 中将 30 个模组命名空间（如 `adorablehamsterpets`、`biomesoplenty`、`kaleidoscope_cookery`、`plaincraft_erdtree_sanctuary` 等）映射为中文友好分组名。

```mermaid
flowchart LR
    A["模组 JAR 与 overrides 词库"] -->|"tools/generate_menu_localization.ps1"| B["源码 zzzz_plaincraft_menu_localization/lang/zh_cn.json"]
    B --> C{"build.ps1 打包过滤"}
    D["外部精修包 CHS.zip"] -->|"提取已有 zh_cn 键"| C
    C -->|"剔除重叠键 + 编译可选 Mixin"| E["最终客户端补丁 JAR"]
```

## 依赖关系

- `fabricloader`: `>=0.16.0`
- `minecraft`: `1.21.1`
- `java`: `>=21`

编译期仅依赖 Fabric Loader 与 Sponge Mixin（无需额外 Fabric API 编译依赖）；`Kerria` 与 `Sodium Extra` 均通过 `@Pseudo` + `defaultRequire: 0` 可选注入，不作为硬依赖。

## 构建方式

### 方式一：生成词库并执行带 `CHS.zip` 冲突过滤的打包

```powershell
.\tools\generate_menu_localization.ps1 -ModsDirectory '<整合包 mods 目录路径>'
.\build.ps1 -PreferredResourcePack '<整合包 resourcepacks/CHS.zip 路径>'
```

说明：`build.ps1` 会从 `CHS.zip` 过滤重叠语言键并调用 `javac`/`jar` 打包（建议显式传入 `-PreferredResourcePack` 参数指定本地精修包位置）。

### 方式二：标准 Gradle 构建（使用当前仓库内置词库与 Mixin）

```powershell
.\gradlew.bat build
```

## 整合包当前状态

- 作为整合包客户端常驻菜单汉化补丁启用，与 `CHS.zip` 精修资源包协同分工，负责补充未被精修包覆盖的菜单、配置与动态粒子分类译文。
---

## 🧩 云游四海生态

本项目属于 **[云游四海（PlainCraft）](https://github.com/My-World-Traveling-the-World)** Minecraft 1.21.1 Fabric 开源模组生态：

- 🌏 **[云游四海组织主页](https://github.com/My-World-Traveling-the-World)** — 全生态 44 个公开模组/组件索引与世界生成架构总览
- 🔌 **[PlainCraft-Worldgen-API](https://github.com/My-World-Traveling-the-World/PlainCraft-Worldgen-API)** — 公共世界生成与负载协同前置契约（`roadweaver_api`）
- 🌊 **[Streams-Reflowing](https://github.com/My-World-Traveling-the-World/Streams-Reflowing)** → 🏯 **[PlainCraft-Great-Wall](https://github.com/My-World-Traveling-the-World/PlainCraft-Great-Wall)** → 🛤️ **[Roadweaver-Remastered](https://github.com/My-World-Traveling-the-World/Roadweaver-Remastered)** — 主世界严格串行生成核心三部曲
