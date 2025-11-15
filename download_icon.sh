#!/bin/bash

# 下载跑步应用图标的脚本
# 使用免费的图标资源

echo "正在下载跑步应用图标..."

# 创建临时目录
TEMP_DIR="/tmp/daydayrun_icon"
mkdir -p "$TEMP_DIR"

# 方法1: 使用 Iconify API 下载 SVG 并转换为 PNG
echo "方法1: 从 Iconify 下载图标..."

# 下载 SVG 图标（跑步图标）
curl -s "https://api.iconify.design/mdi/run-fast.svg?color=%23FF6B35&width=1024&height=1024" -o "$TEMP_DIR/icon.svg"

if [ -f "$TEMP_DIR/icon.svg" ]; then
    echo "✓ SVG 图标下载成功"
    echo "注意: 需要将 SVG 转换为 PNG 格式"
    echo "可以使用在线工具: https://cloudconvert.com/svg-to-png"
    echo "或使用 ImageMagick: convert icon.svg -resize 1024x1024 icon.png"
else
    echo "✗ SVG 下载失败"
fi

# 方法2: 提供直接下载链接
echo ""
echo "方法2: 手动下载推荐"
echo "1. 访问 https://www.flaticon.com/search?word=running"
echo "2. 搜索 'running' 或 'fitness'"
echo "3. 选择喜欢的图标，下载 1024x1024 PNG 格式"
echo "4. 将下载的文件重命名为需要的尺寸"
echo ""
echo "或者使用在线图标生成器:"
echo "1. 访问 https://www.appicon.co/"
echo "2. 上传一张跑步相关的图片"
echo "3. 自动生成所有尺寸的图标"
echo "4. 下载并解压到项目目录"

# 显示当前图标目录
echo ""
echo "当前项目图标目录:"
echo "$(pwd)/DayDayRun/Assets.xcassets/AppIcon.appiconset/"

