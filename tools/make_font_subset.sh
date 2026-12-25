#!/bin/zsh
# 字体子集重建：扫描全部 GDScript 提取用字 -> 思源黑体子集 -> assets/fonts/cjk.otf
# 游戏所有文本都活在代码里，所以扫描 .gd 即可全覆盖。改动文案后跑一次本脚本。
# 依赖：python3 + fontTools（pip3 install --user fonttools）
set -e
cd "${0:A:h}/.."

SRC_OTF="${1:-/tmp/hanfont/SourceHanSansCN-Bold.otf}"
if [ ! -f "$SRC_OTF" ]; then
  echo "缺少思源黑体源文件：$SRC_OTF"
  echo "下载：https://github.com/adobe-fonts/source-han-sans/releases（SubsetOTF/CN/Bold）"
  exit 1
fi

mkdir -p /tmp/fontsubset
python3 - <<'EOF'
import glob
chars = set()
for p in glob.glob('scripts/**/*.gd', recursive=True) + glob.glob('tools/*.gd'):
    with open(p, encoding='utf-8') as f:
        chars.update(f.read())
chars.update(chr(c) for c in range(0x20, 0x7F))
chars.update('·—…！？（）【】「」、，。：；％‰×÷±°·↑↓←→✦★☆◆◇●○')
chars.discard('\n'); chars.discard('\t')
open('/tmp/fontsubset/subset_text.txt', 'w', encoding='utf-8').write(''.join(sorted(chars)))
print('unique chars:', len(chars))
EOF

PYTHONPATH="$HOME/Library/Python/3.9/lib/python/site-packages" \
python3 -m fontTools.subset "$SRC_OTF" \
  --text-file=/tmp/fontsubset/subset_text.txt \
  --output-file="assets/fonts/cjk.otf" \
  --layout-features='*' --name-IDs='*'
ls -la assets/fonts/cjk.otf
echo "完成。记得跑一次：godot --headless --path . --import"
