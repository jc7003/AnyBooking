#!/usr/bin/env python3
"""PreToolUse hook：修改 .dart 檔之前，這個 session 必須已載入 flutter-dev skill。

Claude Code 從 stdin 傳入工具呼叫的 JSON。若要修改的是 .dart 檔，
而 session 紀錄（transcript）中找不到 flutter-dev skill 的載入紀錄，就擋下這次修改，
並告訴 Claude 先載入 skill。其他情況一律放行（exit 0、不輸出）。
"""

import json
import sys

SKILL = "flutter-dev"
COMMAND_TAG = f"<command-name>/{SKILL}</command-name>"


def _loaded_in(entry: dict) -> bool:
    """這一筆紀錄是否為載入 flutter-dev：Claude 呼叫 Skill 工具，或使用者輸入 /flutter-dev。

    只看這兩種結構，不做全文搜尋，避免指令內容或工具輸出剛好含有這段文字而誤判。
    """
    message = entry.get("message") or {}
    content = message.get("content")
    if entry.get("type") == "assistant" and isinstance(content, list):
        return any(
            isinstance(c, dict)
            and c.get("type") == "tool_use"
            and c.get("name") == "Skill"
            and (c.get("input") or {}).get("skill") == SKILL
            for c in content
        )
    if entry.get("type") == "user":
        if isinstance(content, str):
            return COMMAND_TAG in content
        if isinstance(content, list):
            return any(
                isinstance(c, dict)
                and c.get("type") == "text"
                and COMMAND_TAG in (c.get("text") or "")
                for c in content
            )
    return False


def _skill_loaded(transcript: str) -> bool:
    try:
        with open(transcript, encoding="utf-8") as f:
            for line in f:
                if SKILL not in line:
                    continue  # 快速略過不相關的紀錄
                try:
                    if _loaded_in(json.loads(line)):
                        return True
                except ValueError:
                    continue
    except OSError:
        pass  # 讀不到紀錄時視為尚未載入
    return False


def main() -> None:
    try:
        data = json.load(sys.stdin)
    except ValueError:
        return
    path = (data.get("tool_input") or {}).get("file_path") or ""
    if not path.endswith(".dart"):
        return

    if _skill_loaded(data.get("transcript_path") or ""):
        return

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
                        "（如果剛剛已經載入，是紀錄還沒寫入，直接再試一次即可。）"
                    ),
                }
            },
            ensure_ascii=False,
        )
    )


if __name__ == "__main__":
    main()
