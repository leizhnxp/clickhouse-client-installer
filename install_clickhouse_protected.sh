#!/bin/bash

# ClickHouse 覆盖安装脚本 - 避免相同版本覆盖，但允许用户选择
set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_question() {
    echo -e "${BLUE}[QUESTION]${NC} $1"
}

check_command() {
    if ! command -v $1 &> /dev/null; then
        print_error "$1 命令未找到，请先安装"
        exit 1
    fi
}

# 用户确认函数
ask_user_confirmation() {
    local question="$1"
    local default="${2:-N}"  # 默认为 N

    if [ "$default" = "Y" ]; then
        prompt="[Y/n]"
    else
        prompt="[y/N]"
    fi

    while true; do
        print_question "$question $prompt"
        read -r response

        # 如果用户直接回车，使用默认值
        if [ -z "$response" ]; then
            response="$default"
        fi

        case "$response" in
            [Yy]|[Yy][Ee][Ss])
                return 0  # 用户选择是
                ;;
            [Nn]|[Nn][Oo])
                return 1  # 用户选择否
                ;;
            *)
                print_warn "请输入 y 或 n"
                ;;
        esac
    done
}

install_clickhouse() {
    print_info "ClickHouse 覆盖保护安装脚本启动..."

    # 检查必要命令
    check_command "curl"

    # 创建目录结构
    local versions_dir="$HOME/.local/share/clickhouse/versions"
    local bin_dir="$HOME/.local/bin"

    print_info "创建目录结构..."
    mkdir -p "$versions_dir"
    mkdir -p "$bin_dir"

    # 切换到版本目录
    cd "$versions_dir"

    # 总是先下载（保持原有逻辑）
    print_info "正在下载 ClickHouse..."
    if ! curl -s https://clickhouse.com/ | sh; then
        print_error "下载 ClickHouse 失败"
        exit 1
    fi

    # 检查下载的文件是否存在
    if [ ! -f "clickhouse" ]; then
        print_error "下载的 ClickHouse 文件不存在"
        exit 1
    fi

    # 设置执行权限
    chmod +x clickhouse

    # 获取版本号
    print_info "检测版本信息..."
    local version=$(./clickhouse --version | grep -oP 'ClickHouse server version \K[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+' | head -1)

    if [ -z "$version" ]; then
        print_error "无法获取版本号"
        rm -f clickhouse  # 清理下载的文件
        exit 1
    fi

    print_info "检测到版本: $version"

    # 检查版本是否已存在
    local version_file="$version"
    local link_target="$bin_dir/clickhouse"

    if [ -f "$version_file" ]; then
        print_warn "版本 $version 已存在于本地"

        # 检查当前符号链接状态
        if [ -L "$link_target" ] && [ "$(readlink "$link_target")" = "$versions_dir/$version_file" ]; then
            print_info "当前符号链接已指向此版本"

            if ask_user_confirmation "版本 $version 已安装且已激活，是否重新安装？"; then
                print_info "用户选择重新安装..."
                rm -f "$version_file"
                mv clickhouse "$version_file"
                print_info "已重新安装版本: $version"
            else
                print_info "跳过安装，保持当前版本"
                rm -f clickhouse  # 删除刚下载的文件
                print_info "当前版本: $($link_target --version | head -1)"
                return 0
            fi
        else
            print_info "版本存在但未激活"

            if ask_user_confirmation "是否用新下载的文件替换现有版本？"; then
                print_info "替换现有版本文件..."
                rm -f "$version_file"
                mv clickhouse "$version_file"
                print_info "已替换版本文件: $version"
            else
                print_info "保留现有版本文件，仅更新符号链接"
                rm -f clickhouse  # 删除刚下载的文件
            fi

            # 无论如何都要更新符号链接
            print_info "更新符号链接..."
            ln -sf "$versions_dir/$version_file" "$link_target"
            print_info "符号链接已更新"
        fi
    else
        # 版本不存在，直接安装
        mv clickhouse "$version_file"
        print_info "已保存新版本: $version"

        # 创建符号链接
        print_info "创建符号链接..."
        ln -sf "$versions_dir/$version_file" "$link_target"
        print_info "已创建符号链接"
    fi

    # 验证安装
    print_info "验证安装..."
    if [ -x "$link_target" ]; then
        print_info "安装成功！"
        print_info "当前版本: $($link_target --version | head -1)"

        # 检查 PATH
        if ! echo "$PATH" | grep -q "$bin_dir"; then
            print_warn "提示: $bin_dir 不在 PATH 中"
            print_warn "请将以下行添加到您的 ~/.bashrc 或 ~/.zshrc:"
            echo "export PATH=\"\$HOME/.local/bin:\$PATH\""
        fi

        # 显示本地已安装的版本
        print_info "本地已安装的版本："
        ls -la "$versions_dir" | grep -E '^-.*[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$' | awk '{print "  " $9}' || echo "  (无其他版本)"
    else
        print_error "安装验证失败"
        exit 1
    fi

    print_info "ClickHouse 安装完成！"
}

show_help() {
    echo "ClickHouse 覆盖保护安装脚本"
    echo ""
    echo "特性:"
    echo "  • 总是下载最新版本"
    echo "  • 检测版本冲突并询问用户处理方式"
    echo "  • 智能符号链接管理"
    echo "  • 显示本地已安装版本"
    echo ""
    echo "行为说明:"
    echo "  • 如果版本已存在且已激活 -> 询问是否重新安装"
    echo "  • 如果版本已存在但未激活 -> 询问是否替换文件"
    echo "  • 如果版本不存在 -> 直接安装"
    echo ""
    echo "用法: $0 [选项]"
    echo ""
    echo "选项:"
    echo "  -h, --help     显示帮助信息"
    echo "  -v, --verbose  显示详细信息"
}

main() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_help
                exit 0
                ;;
            -v|--verbose)
                set -x
                shift
                ;;
            *)
                print_error "未知参数: $1"
                show_help
                exit 1
                ;;
        esac
    done

    install_clickhouse
}

main "$@"