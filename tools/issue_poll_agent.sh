#!/bin/zsh
# 이슈 폴링을 Claude 세션이 아니라 맥의 launchd 에서 돌린다.
#   tools/issue_poll_agent.sh install    # 등록하고 바로 시작 (3시간마다 issue_poll.py check. 주기는 INTERVAL=초 로 바꾼다)
#   tools/issue_poll_agent.sh uninstall  # 멈추고 등록 해제
#   tools/issue_poll_agent.sh status     # 등록 상태와 최근 기록
# 새 코멘트는 build/issue-inbox.jsonl 에 쌓이고 맥 알림이 뜬다. 기록은 build/issue-poll-agent.log.
set -e
LABEL=com.carrotlab.kanatrip.issuepoll
ROOT=${0:A:h:h}
PLIST=~/Library/LaunchAgents/$LABEL.plist
PY=$(command -v python3)
INTERVAL=${INTERVAL:-10800}

case "$1" in
install)
  mkdir -p "$ROOT/build" ~/Library/LaunchAgents
  cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array><string>$PY</string><string>$ROOT/tools/issue_poll.py</string><string>check</string></array>
  <key>WorkingDirectory</key><string>$ROOT</string>
  <key>StartInterval</key><integer>$INTERVAL</integer>
  <key>RunAtLoad</key><true/>
  <key>StandardOutPath</key><string>$ROOT/build/issue-poll-agent.log</string>
  <key>StandardErrorPath</key><string>$ROOT/build/issue-poll-agent.log</string>
  <key>EnvironmentVariables</key>
  <dict><key>PATH</key><string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin</string></dict>
</dict>
</plist>
EOF
  launchctl bootout gui/$(id -u)/$LABEL 2>/dev/null || true
  launchctl bootstrap gui/$(id -u) "$PLIST"
  echo "등록함: $LABEL (${INTERVAL}초마다)"
  ;;
uninstall)
  launchctl bootout gui/$(id -u)/$LABEL 2>/dev/null || true
  rm -f "$PLIST"
  echo "해제함: $LABEL"
  ;;
status)
  launchctl print gui/$(id -u)/$LABEL 2>/dev/null | grep -E "state|last exit|run interval" || echo "등록 안 됨"
  tail -5 "$ROOT/build/issue-poll-agent.log" 2>/dev/null || true
  ;;
*)
  echo "사용법: $0 install|uninstall|status"; exit 2 ;;
esac
