#!/usr/bin/env python3
"""PreToolUse hook：修改 .dart 檔之前，這個 session 必須已載入 flutter-dev skill。

Claude Code 從 stdin 傳入工具呼叫的 JSON。若要修改的是 .dart 檔，
而 session 紀錄（transcript）中找不到 flutter-dev skill 的載入紀錄，就擋下這次修改，
並告訴 Claude 先載入 skill。其他情況一律放行（exit 0、不輸出）。
"""

import json
import re
import sys

LOADED = re.compile(
    r'"skill"\s*:\s*"flutter-dev"'  # Claude 呼叫 Skill 工具
    r"|<command-name>/?flutter-dev</command-name>"  # 使用者輸入 /flutter-dev
)


def main() -> None:
    try:
        data = json.load(sys.stdin)
    except ValueError:
        return
    path = (data.get("tool_input") or {}).get("file_path") or ""
    if not path.endswith(".dart"):
        return

    transcript = data.get("transcript_path") or ""
    try:
        with open(transcript, encoding="utf-8") as f:
            if any(LOADED.search(line) for line in f):
                return
    except OSError:
        pass  # 讀不到紀錄時視為尚未載入

    print(
        json.dumps(
            {
                "hookSpecificOutput": {
                    "hookEventName": "PreToolUse",
                    "permissionDecision": "deny",
                    "permissionDecisionReason": (
                        "修改 .dart 檔之前必須先載入 flutter-dev skill"
                        "（CLAUDE.md「Flutter」）。請先呼叫 Skill 工具載入 flutter-dev，"
                        "依照其中的慣例再修改。"
                    ),
                }
            },
            ensure_ascii=False,
        )
    )


if __name__ == "__main__":
    main()
