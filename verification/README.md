# 有限域契约验证

- 实现提交 `1e4697a8bf879f3afe092e95fd813d2f42a87a39`，工具 `k v0.4.1-65-gaa152f5 (runtime ad0b647c1a57)`
- [端到端程序](../tests/e2e.k) 通过。验证范围为解析长选项、等号或独立值、无值布尔开关和双横线终止符。按键检查来源层与一基参数位置，同层重复、非法路径和低层覆盖拒绝，失败保持配置和已用参数数。键为点分 ASCII 标识，最多 127 字节，值最多 1023 字节。不解析短选项或 shell 引号。 K3s 独立接口支持本地 YAML、片段、按命令过滤、单字符别名和早期启动选项。
- [独立判据及枚举](model.k) 生成 904 个观察值，期望为真的有 575 个，为假的有 329 个。
- 输入边界为三种首项、六种次项与四个来源层，独立核对可覆盖性、重复和无效键，检查参数位置、键值及失败保留。端到端另测空层、负数值、布尔开关、空值、终止符和独立重放。 保留 72 项，新增 3 个命令×6³ 种片段、28 个路径选择、12 个插入位置和 144 个包装器选项组合。边界 903、904。未证明完整 YAML、并发目录变化或所有 CLI 语法。
- 契约文件 SHA-256 为 `90d55049ff431ed4565559d3050b901fc4be0c2b74960060fd087294b3d68a2a`。

## 结果

```text
states: 1807 generated, 904 distinct, 0 left on queue, depth 2
actions (times enabled): Done=903 Evaluate=903
VERDICT: PASS
states: 1809 generated, 905 distinct, 0 left on queue, depth 2
actions (times enabled): Done=904 Evaluate=904
VERDICT: PASS
```

TLC 穷举前 N−1 和全部 N 个观察值。每个编号由 K 测试程序的循环确定。每行包含编号、独立预期、实际判定与后置条件。模型校验判定相符且后置条件成立。检查对象是实际 K 代码在有限域内的结果表，不覆盖未枚举输入、真实并发交错、编译器正确性或外部服务行为。

## 反例

在临时副本把 `let append_mode = plus && slot >= 0;` 改为 `let append_mode = plus && slot < -1;` 后，第 74 号观察值出现反例。预期 1，实际 1，后置条件 0。模型中反转 Observed 判断也触发 ContractHolds 违规。原始源码未被更改。

## 复核

运行 `k run tests/e2e.k` 和 `k run verification/model.k`。正式复核使用 kense 主仓库的 [验证脚本](https://github.com/kense-labs/kense/blob/main/ecosystem/verify.py) 和 dmoka/skills 的 model-check-design 工具。
