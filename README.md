# k-config-flags

K0206 · 命令行参数桥接 · **v0.2.0** · K `>=0.8.5` · [MIT](LICENSE) · [生态目录](https://github.com/kense-labs/kense/tree/main/ecosystem)

解析长选项、等号或独立值、无值布尔开关和双横线终止符。按键检查来源层与一基参数位置，同层重复、非法路径和低层覆盖拒绝，失败保持配置和已用参数数。键为点分 ASCII 标识，最多 127 字节，值最多 1023 字节。不解析短选项或 shell 引号。 K3s 独立接口支持本地 YAML、片段、按命令过滤、单字符别名和早期启动选项。

## 架构与安装

根门面 [`config_flags.k`](config_flags.k) 暴露公开类型与 API，核心实现隔离在 [`internal/`](internal/) 目录。

在消费项目运行以下命令安装并锁定兼容版本，随后在源码中 `import config_flags;`：

```sh
k add kense-labs/k-config-flags --version "^0.2.0"
k lock
k audit
```

## 本地验证与版本演进

[实现](config_flags.k) · [端到端测试](tests/e2e.k) · [形式化验证与反例](verification/README.md) · [变更日志](CHANGELOG.md)

```sh
k task ci
# 或分步执行：
k install --locked --offline
k test --locked --offline
k verify
k build --locked --offline
k publish --dry-run
```

验证域：三种首项、六种次项与四个来源层，独立核对可覆盖性、重复和无效键，检查参数位置、键值及失败保留。端到端另测空层、负数值、布尔开关、空值、终止符和独立重放。 保留 72 项，新增 3 个命令×6³ 种片段、28 个路径选择、12 个插入位置和 144 个包装器选项组合。边界 903、904。未证明完整 YAML、并发目录变化或所有 CLI 语法。

[设计](DESIGN.md)、[接口草案](API.md)与[验收规划](ACCEPTANCE.md)保留立项约定；版本演进遵循 [SemVer 2.0.0](https://github.com/kense-labs/kense/blob/main/ecosystem/VERSIONING.md)。
