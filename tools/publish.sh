#!/usr/bin/env bash
# 公開用：コミット済みの main を main と gh-pages の両方に送り、GitHub Pages の反映完了まで確認する。
# 使い方：git commit したあと  bash tools/publish.sh
set -euo pipefail
cd "$(dirname "$0")/.."
[ -z "$(git status --porcelain)" ] || { echo "未コミットの変更があります。先に git commit してください"; exit 1; }
# URL版に必要な部品が消えていないか（古いアーティファクトで上書きした場合の事故防止）
for s in 'apple-mobile-web-app-capable' 'manifest.webmanifest' 'audioSession' 'function appBox' 'let WR=W'; do
  grep -qF -- "$s" index.html || { echo "index.html に「$s」がありません。公開を中止しました"; exit 1; }
done
# スクリプトの構文チェック
node -e '
const h=require("fs").readFileSync("index.html","utf8");let n=0;
for(const m of h.matchAll(/<script>([\s\S]*?)<\/script>/g)){new (require("vm").Script)(m[1],{filename:"script"+(++n)})}
if(!n)throw new Error("script が見つかりません");console.log("構文チェックOK："+n+"個")'
# お知らせの書き忘れ防止：目次の最新番号より NEWS_VER が古ければ止める
node -e '
const h=require("fs").readFileSync("index.html","utf8");const v=Math.max(...[...h.matchAll(/^\/\/ \[v(\d+)\]/gm)].map(m=>+m[1])),n=+(h.match(/const NEWS_VER=(\d+)/)||[])[1];
if(!(n>=v)){console.error("お知らせが未更新です（目次 v"+v+"／NEWS_VER "+n+"）。v114 ブロックの NEWS と NEWS_VER を直してください");process.exit(1)}
console.log("お知らせOK：v"+n)'
# 他のチャットの更新を上書きしない（履歴が進んでいたら push は拒否される。--force は使わない）
git push --atomic origin HEAD:refs/heads/main HEAD:refs/heads/gh-pages
sha=$(git rev-parse HEAD); echo "送信完了：$sha"
command -v gh >/dev/null || { echo "gh が無いため、反映の確認は省略"; exit 0; }
for i in $(seq 1 40); do
  r=$(gh api "repos/Ursrn/cyber-alpha/actions/runs?head_sha=$sha" --jq '[.workflow_runs[]|select(.name=="pages build and deployment")][0]|"\(.status) \(.conclusion)"' 2>/dev/null || true)
  case "$r" in "completed success") echo "URLへの反映が完了しました"; exit 0;; "completed "*) echo "反映に失敗：$r"; exit 1;; esac
  sleep 8
done
echo "5分待っても反映完了を確認できませんでした（送信は済んでいます）"; exit 2
