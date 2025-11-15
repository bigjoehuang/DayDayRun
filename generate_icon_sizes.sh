#!/bin/bash

# 生成所有需要的图标尺寸
# 需要安装 ImageMagick: brew install imagemagick

ICON_DIR="DayDayRun/Assets.xcassets/AppIcon.appiconset"
SOURCE_ICON="$ICON_DIR/AppIcon-1024.png"

if [ ! -f "$SOURCE_ICON" ]; then
    echo "错误: 找不到源图标文件 $SOURCE_ICON"
    exit 1
fi

echo "正在生成所有图标尺寸..."

# 检查是否安装了 ImageMagick
if ! command -v convert &> /dev/null; then
    echo "错误: 需要安装 ImageMagick"
    echo "请运行: brew install imagemagick"
    exit 1
fi

# 生成各种尺寸
convert "$SOURCE_ICON" -resize 40x40 "$ICON_DIR/icon-20x20@2x.png"
convert "$SOURCE_ICON" -resize 60x60 "$ICON_DIR/icon-20x20@3x.png"
convert "$SOURCE_ICON" -resize 58x58 "$ICON_DIR/icon-29x29@2x.png"
convert "$SOURCE_ICON" -resize 87x87 "$ICON_DIR/icon-29x29@3x.png"
convert "$SOURCE_ICON" -resize 80x80 "$ICON_DIR/icon-40x40@2x.png"
convert "$SOURCE_ICON" -resize 120x120 "$ICON_DIR/icon-40x40@3x.png"
convert "$SOURCE_ICON" -resize 120x120 "$ICON_DIR/icon-60x60@2x.png"
convert "$SOURCE_ICON" -resize 180x180 "$ICON_DIR/icon-60x60@3x.png"
convert "$SOURCE_ICON" -resize 152x152 "$ICON_DIR/icon-76x76@2x.png"
convert "$SOURCE_ICON" -resize 167x167 "$ICON_DIR/icon-83.5x83.5@2x.png"

echo "✓ 所有图标尺寸生成完成！"
echo "图标位置: $ICON_DIR"

