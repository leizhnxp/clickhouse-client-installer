#!/bin/bash

# ClickHouse 智能安装脚本 - 避免重复下载
set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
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

check_command() {
    if ! command -v $1 &> /dev/null; then
        print_error "$1 命令未找到，请先安装"
        exit 1
    fi
}

# 从 GitHub API 获取最新版本号
get_latest_version() {
    print_info "正在查询最新版本..."
    local latest_tag=$(curl -s "https://api.github.com/repos/ClickHouse/ClickHouse/releases/latest" | grep '"tag_name"' | cut -d'"' -f4)

    if [ -z "$latest_tag" ]; then
        print_error "无法从 GitHub API 获取版本信息"
        return 1
    fi

    # 去掉 v 前缀和 -stable 后缀，输出纯版本号
    echo $latest_tag | sed 's/^v//' | sed 's/-stable$//'
}

# 检查本地版本是否存在
check_local_version() {
    local version=$1
    local version_file="$2/$version"

    if [ -f "$version_file" ]; then
        return 0  # 版本存在
    else
        return 1  # 版本不存在
    fi
}

# 检查符号链接是否指向指定版本
check_current_link() {
    local version=$1
    local versions_dir=$2
    local bin_dir=$3

    local link_target="$bin_dir/clickhouse"
    local version_file="$versions_dir/$version"

    if [ -L "$link_target" ] && [ "$(readlink "$link_target")" = "$version_file" ]; then
        return 0  # 符号链接正确
    else
        return 1  # 符号链接不正确或不存在
    fi
}

install_clickhouse() {
    print_info "ClickHouse 智能安装脚本启动..."

    # 检查必要命令
    check_command "curl"

    # 创建目录结构
    local versions_dir="$HOME/.local/share/clickhouse/versions"
    local bin_dir="$HOME/.local/bin"

    mkdir -p "$versions_dir"
    mkdir -p "$bin_dir"

    # 步骤1：获取最新版本号（不下载文件）
    local latest_version
    if ! latest_version=$(get_latest_version); then
        print_error "获取版本信息失败"
        exit 1
    fi

    print_info "最新版本: $latest_version"

    # 步骤2：检查本地是否已有此版本
    if check_local_version "$latest_version" "$versions_dir"; then
        print_info "版本 $latest_version 已存在于本地"

        # 步骤3：检查符号链接是否正确
        if check_current_link "$latest_version" "$versions_dir" "$bin_dir"; then
            print_info "当前已是最新版本 $latest_version，无需任何操作"
            print_info "验证: $($bin_dir/clickhouse --version | head -1)"
            return 0
        else
            print_info "更新符号链接指向最新版本..."
            ln -sf "$versions_dir/$latest_version" "$bin_dir/clickhouse"
            print_info "符号链接已更新"
            print_info "当前版本: $($bin_dir/clickhouse --version | head -1)"
            return 0
        fi
    fi

    # 步骤4：版本不存在，开始下载安装
    print_info "本地未找到版本 $latest_version，开始下载..."

    cd "$versions_dir"
    if ! curl -s https://clickhouse.com/ | sh; then
        print_error "下载 ClickHouse 失败"
        exit 1
    fi

    # 验证下载的文件
    if [ ! -f "clickhouse" ]; then
        print_error "下载的文件不存在"
        exit 1
    fi

    chmod +x clickhouse

    # 验证下载的版本是否正确
    local downloaded_version=$(./clickhouse --version | grep -oP 'ClickHouse server version \K[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+' | head -1)

    if [ "$downloaded_version" != "$latest_version" ]; then
        print_warn "下载的版本 ($downloaded_version) 与预期版本 ($latest_version) 不匹配"
        print_warn "使用实际下载的版本号"
        latest_version="$downloaded_version"
    fi

    # 重命名并创建符号链接
    mv clickhouse "$latest_version"
    print_info "已保存版本: $latest_version"

    ln -sf "$versions_dir/$latest_version" "$bin_dir/clickhouse"
    print_info "已创建符号链接"

    # 验证安装
    if [ -x "$bin_dir/clickhouse" ]; then
        print_info "安装成功！"
        print_info "当前版本: $($bin_dir/clickhouse --version | head -1)"

        # 检查 PATH
        if ! echo "$PATH" | grep -q "$bin_dir"; then
            print_warn "提示: $bin_dir 不在 PATH 中"
            print_warn "请将以下行添加到您的 ~/.bashrc 或 ~/.zshrc:"
            echo "export PATH=\"\$HOME/.local/bin:\$PATH\""
        fi
    else
        print_error "安装验证失败"
        exit 1
    fi
}

show_help() {
    echo "ClickHouse 智能安装脚本 - 避免重复下载"
    echo ""
    echo "特性:"
    echo "  • 下载前检查版本，避免重复下载"
    echo "  • 智能符号链接管理"
    echo "  • 版本验证和错误处理"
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