#!/usr/bin/env bash
# 把 Artifact 格式的頁面（無 doctype / head）包成可獨立開啟的完整 HTML，供 GitHub Pages 使用。
# 用法：bash scripts/build-pages.sh
# 注意：img/ 與 data/site.json 放在根目錄，是後台 admin.html 直接寫入的位置，這個腳本不會動它們。
set -euo pipefail
cd "$(dirname "$0")/.."

HEAD_LINES=20
# 標題、圖示與 SEO 標籤（description、canonical、分享預覽、結構化資料）都要搬進 <head> 才會被搜尋引擎讀到。
HEAD_RE='^<title>|^<link rel="(icon|apple-touch-icon|canonical)"|^<meta (name="description"|property="og:)|^<script type="application\/ld\+json">'

# 內容安全政策（CSP）：只允許頁面內這一段程式（以雜湊值比對）執行，並限制可連線的對象。
# 就算資料被塞進惡意內容，瀏覽器也不會執行外來程式，後台金鑰也無法被送到 GitHub 以外的地方。
# 注意：改過 prototype/*.html 一定要重跑這個腳本，否則雜湊值對不上，頁面的程式會被瀏覽器擋下。
csp() { # $1 來源  $2 額外的 connect-src  $3 額外的 img-src
  local hashes
  hashes=$(python3 - "$1" <<'PY'
import sys,re,hashlib,base64
s=open(sys.argv[1],encoding='utf-8').read()
print(' '.join("'sha256-%s'" % base64.b64encode(hashlib.sha256(m.encode()).digest()).decode() for m in re.findall(r'<script>(.*?)</script>', s, re.S)))
PY
)
  printf "default-src 'none'; script-src %s; style-src 'unsafe-inline' https://fonts.googleapis.com; font-src https://fonts.gstatic.com; img-src 'self' data:%s; connect-src 'self'%s; frame-src https://www.google.com https://www.instagram.com; base-uri 'none'; form-action 'none'" "$hashes" "$3" "$2"
}

wrap() { # $1 來源  $2 輸出  $3 額外的 <head> 內容（可省略）
  {
    printf '<!doctype html>\n<html lang="zh-Hant">\n<head>\n<meta charset="utf-8">\n<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">\n'
    [ -n "${3:-}" ] && printf '%s\n' "$3"
    printf '<style>:root{padding-top:env(safe-area-inset-top,0px);padding-bottom:env(safe-area-inset-bottom,0px)}body{margin:0}img{max-width:100%%}[hidden]{display:none!important}</style>\n'
    # 分頁標題與網站圖示必須放在 <head>：Safari 只讀 <head> 裡的 icon，放在 <body> 會顯示成預設的字母圖示。
    awk "NR<=$HEAD_LINES && /$HEAD_RE/" "$1"
    printf '</head>\n<body>\n'
    awk "!(NR<=$HEAD_LINES && /$HEAD_RE/)" "$1"
    printf '\n</body>\n</html>\n'
  } > "$2"
  echo "built $2"
}

NOINDEX='<meta name="robots" content="noindex, nofollow">'
REFERRER='<meta name="referrer" content="strict-origin-when-cross-origin">'
wrap prototype/index.html index.html "<meta http-equiv=\"Content-Security-Policy\" content=\"$(csp prototype/index.html '' '')\">
$REFERRER"
wrap prototype/admin.html admin.html "<meta http-equiv=\"Content-Security-Policy\" content=\"$(csp prototype/admin.html ' https://api.github.com' ' blob:')\">
<meta name=\"referrer\" content=\"no-referrer\">
$NOINDEX"
wrap docs/design-spec.html design.html "$NOINDEX"
wrap docs/admin-guide.html guide.html "$NOINDEX"
touch .nojekyll
