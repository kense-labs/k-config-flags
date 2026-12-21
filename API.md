# 命令行参数桥接接口草案

建议导入名为 `config_flags`。以下为讨论用伪签名，未承诺 K ABI。

```text
lookup(rows, key) -> i64
has(rows, key) -> bool
get(rows, key) -> const u8[:]
get_or(rows, key, fallback) -> const u8[:]
get_bool(rows, key, fallback) -> bool
parse_flags(args, layer, rows, err, consumed) -> i64
flags_diagnostic(rc) -> const u8[:]
```

| 契约 | 含义 |
| --- | --- |
| 输入 | 配置层与字段声明，首个夹具使用「为命令行参数桥接构造最小有效配置层与字段声明，调用 parse_flags。对照组覆盖默认值、空文件和显式覆盖」 |
| 成功 | 返回配置结果及来源，可按[验收用例](ACCEPTANCE.md)复核 |
| 失败 | 保留错误分类和出错上下文。同层冲突返回键路径 |
| 生命周期 | 调用方持有输入。跨调用保存的数据须显式复制或转移所有权 |

## K3s 启动配置（实验性实现）

- k3s_args(argv, out) 读取 K3S_CONFIG_FILE，回退到首个 --config、-c（支持等号）和 /etc/rancher/k3s/config.yaml。expand_config 可注入环境值和默认路径。没有主文件时仍读取同名 .d 目录，缺少两者时原样返回。
- yaml_args(documents, command, out) 将有序 YAML 映射转换为参数。保留键首次出现顺序，后续同名键替换，带 + 的键追加。数组逐项输出，空数组清空，单字符键只加一条短横线。Argument.text 保存完整参数，file 为一基文件序号，0 表示命令行，line 为一基键行号或参数位置。
- server 与 etcd-snapshot 使用固定上游 e9ea7119 的命令名和别名表，agent 不过滤。配置在命令后插入，etcd-snapshot 有子命令时插在子命令后。用户参数原样后置，由下游命令处理最终覆盖。
- find_string 按文件查找首个列表项，+ 使用逗号连接。k3s_startup(argv, privileged, out) 和可注入环境的 startup 处理 debug、data-dir、prefer-bundled-bin，兼容包装器单独解析各选项的顺序。早期查找遵循环境路径或默认路径，不用 --config。调用方指定特权模式。ctr、kubectl、crictl 的配置读取错误设为 warning。

以上入口成功返回 0。路径或来源类型不支持返回 1，读取或大小错误为 2，YAML 或键值错误为 3，参数预算错误为 4。失败保留旧输出。要求本地普通文件和稳定目录，拒绝符号链接、远程 URL、重复键、嵌套映射值和 NUL。主文件及最多 256 个片段，单件 1 MiB、合计 8 MiB，1024 个键、4096 条值记录、单参数 4096 字节。仅支持所列 YAML 标量和扁平列表子集，不保证任意浮点格式或多文档等价。parse_flags 仍保留原单值契约。
