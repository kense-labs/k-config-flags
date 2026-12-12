# k-config-flags

K0206 · 命令行参数桥接 · **实验性实现** · [MIT](LICENSE) · [生态目录](https://github.com/kense-labs/kense/tree/main/ecosystem)

解析长选项、等号或独立值、无值布尔开关和双横线终止符。按键检查来源层与一基参数位置，同层重复、非法路径和低层覆盖拒绝，失败保持配置和已用参数数。键为点分 ASCII 标识，最多 127 字节，值最多 1023 字节。不解析短选项或 shell 引号。 K3s 独立接口支持本地 YAML、片段、按命令过滤、单字符别名和早期启动选项。

## 使用与验证

在消费项目运行 `k add kense-labs/k-config-flags` 和 `k lock`，然后在源码中使用 `import config_flags;`。

[实现](config_flags.k) · [端到端示例](tests/e2e.k) · [验证记录与反例](verification/README.md)

~~~sh
k install --locked --offline
k test --locked --offline
k verify
k build --locked --offline
~~~

三种首项、六种次项与四个来源层，独立核对可覆盖性、重复和无效键，检查参数位置、键值及失败保留。端到端另测空层、负数值、布尔开关、空值、终止符和独立重放。 保留 72 项，新增 3 个命令×6³ 种片段、28 个路径选择、12 个插入位置和 144 个包装器选项组合。边界 903、904。未证明完整 YAML、并发目录变化或所有 CLI 语法。

[设计](DESIGN.md)、[接口草案](API.md)和[验收规划](ACCEPTANCE.md)保留立项时的约定。已验证边界以当前证据为准。
