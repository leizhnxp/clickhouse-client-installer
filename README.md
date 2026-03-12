# ClickHouse 安装脚本集合

本目录包含两个 ClickHouse 安装脚本及完整的测试报告。

## 文件说明

### 📜 安装脚本
- **`install_clickhouse_smart.sh`** - 智能安装脚本，避免重复下载
- **`install_clickhouse_protected.sh`** - 保护安装脚本，用户交互确认

### 📋 测试报告
- **`clickhouse_scripts_test_report.md`** - 完整的测试报告，包含功能对比、错误处理验证和使用建议

## 快速使用

### 智能脚本（推荐用于开发/CI环境）
```bash
# 运行智能安装脚本
./install_clickhouse_smart.sh

# 查看帮助
./install_clickhouse_smart.sh --help
```

### 保护脚本（推荐用于生产环境）
```bash
# 运行保护安装脚本
./install_clickhouse_protected.sh

# 查看帮助
./install_clickhouse_protected.sh --help
```

## 主要差异

| 特性 | 智能脚本 | 保护脚本 |
|------|----------|----------|
| 重复下载避免 | ✅ 智能检查 | ❌ 总是下载 |
| 用户交互 | 无交互，全自动 | 有交互，用户确认 |
| 适用场景 | 自动化、开发环境 | 生产环境、手动管理 |

## 安全说明

- 两脚本都在用户权限范围内运行（`~/.local/` 目录）
- 不需要 sudo 权限
- 安装位置：`~/.local/share/clickhouse/versions/`
- 符号链接：`~/.local/bin/clickhouse`

## 系统要求

- Linux 系统
- curl 命令
- 基本的 shell 环境

---

*最后更新: 2026年3月12日*