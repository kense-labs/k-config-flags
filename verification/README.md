# 有限域契约验证

- 实现提交 `07bccc03cbaa9296b6e118b75071895417942494`，工具 `k v0.4.1-65-gaa152f5 (runtime ad0b647c1a57)`
- [端到端程序](../tests/e2e.k) 通过。验证范围为解析长选项、等号或独立值、无值布尔开关和双横线终止符。按键检查来源层与一基参数位置，同层重复、非法路径和低层覆盖拒绝，失败保持配置和已用参数数。键为点分 ASCII 标识，最多 127 字节，值最多 1023 字节。不解析短选项或 shell 引号。
- [独立判据及枚举](model.k) 生成 72 个观察值，期望为真的有 16 个，为假的有 56 个。
- 输入边界为三种首项、六种次项与四个来源层，独立核对可覆盖性、重复和无效键，检查参数位置、键值及失败保留。端到端另测空层、负数值、布尔开关、空值、终止符和独立重放。
- 契约文件 SHA-256 为 `33c6e6183e37707ef98085ccc3dd60d82d04f136d1d383a60c826a32b7b82e3d`。

## 结果

```text
states: 143 generated, 72 distinct, 0 left on queue, depth 2
actions (times enabled): Done=71 Evaluate=71
VERDICT: PASS
states: 145 generated, 73 distinct, 0 left on queue, depth 2
actions (times enabled): Done=72 Evaluate=72
VERDICT: PASS
```

TLC 穷举前 N−1 和全部 N 个观察值。每个编号由 K 测试程序的循环确定。每行包含编号、独立预期、实际判定与后置条件。模型校验判定相符且后置条件成立。检查对象是实际 K 代码在有限域内的结果表，不覆盖未枚举输入、真实并发交错、编译器正确性或外部服务行为。

## 反例

在临时副本把 `rows[old].layer >= layer` 改为 `rows[old].layer > layer` 后，第 1 号观察值出现反例。预期 0，实际 0，后置条件 0。模型中反转 Observed 判断也触发 ContractHolds 违规。原始源码未被更改。

## 复核

运行 `k run tests/e2e.k` 和 `k run verification/model.k`。正式复核使用 kense 主仓库的 [验证脚本](https://github.com/kense-labs/kense/blob/main/ecosystem/verify.py) 和 dmoka/skills 的 model-check-design 工具。
