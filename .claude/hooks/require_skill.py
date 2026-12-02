#!/usr/bin/env python3
"""PreToolUse hook：某些操作之前，這個 session 必須已載入對應的 skill。

| 操作 | 需要的 skill |
|---|---|
| Edit／Write／MultiEdit 一個 .dart 檔 | flutter-dev |
| Edit／Write／MultiEdit `supabase/` 底下的檔案 | supabase-dev |
| Bash 執行 git commit 或 git push | git-workflow |
| Bash 執行 supabase CLI | supabase-dev |

Claude Code 從 stdin 傳入工具呼叫的 JSON。需要的 skill 不在 session 紀錄（transcript）中，
就擋下這次操作，並告訴 Claude 先載入。其他情況一律放行（exit 0、不輸出）。
"""

import json
import re
import sys

# 只認「指令位置」的 git：開頭，或 && || ; | ( 換行之後。字串、heredoc 內文中間出現的不算
GIT_WRITE = re.compile(
    r"(?:^|[;&|(\n])\s*git\s+(?:-\S+\s+\S+\s+)*(?:commit|push)\b", re.MULTILINE
)
# supabase CLI，同樣只認指令位置
SUPABASE_CLI = re.compile(r"(?:^|[;&|(\n])\s*supabase\s", re.MULTILINE)
PROJECT_SUPABASE = re.compile(r"(?:^|/)supabase/")


def required_skill(data: dict) -> tuple[str, str] | None:
    """回傳（skill 名稱, 原因），不需要 skill 時回傳 None。"""
    tool = data.get("tool_name") or ""
    tool_input = data.get("tool_input") or {}
    if tool == "Bash":
        if GIT_WRITE.search(tool_input.get("command") or ""):
            return "git-workflow", "執行 git commit／push 之前"
        if SUPABASE_CLI.search(tool_input.get("command") or ""):
            return "supabase-dev", "執行 supabase CLI 之前"
        return None
    path = tool_input.get("file_path") or ""
    if path.endswith(".dart"):
        return "flutter-dev", "修改 .dart 檔之前"
    if PROJECT_SUPABASE.search(path) and "/.claude/" not in path:
        return "supabase-dev", "修改 supabase/ 底下的檔案之前"
    return None


def loaded_in(entry: dict, skill: str) -> bool:
    """這一筆紀錄是否為載入 skill：Claude 呼叫 Skill 工具，或使用者輸入 /<skill>。

    只看這兩種結構，不做全文搜尋，避免指令內容或工具輸出剛好含有這段文字而誤判。
    """
    content = (entry.get("message") or {}).get("content")
    if entry.get("type") == "assistant" and isinstance(content, list):
        return any(
            isinstance(c, dict)
            and c.get("type") == "tool_use"
            and c.get("name") == "Skill"
            and (c.get("input") or {}).get("skill") == skill
            for c in content
        )
    if entry.get("type") == "user":
        tag = f"<command-name>/{skill}</command-name>"
        if isinstance(content, str):
            return tag in content
        if isinstance(content, list):
            return any(
                isinstance(c, dict)
                and c.get("type") == "text"
                and tag in (c.get("text") or "")
                for c in content
            )
    return False


def skill_loaded(transcript: str, skill: str) -> bool:
    try:
        with open(transcript, encoding="utf-8") as f:
            for line in f:
                if skill not in line:
                    continue  # 快速略過不相關的紀錄
                try:
                    if loaded_in(json.loads(line), skill):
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
    need = required_skill(data)
    if need is None:
        return
    skill, when = need
    if skill_loaded(data.get("transcript_path") or "", skill):
        return

    print(
        json.dumps(
            {
                "hookSpecificOutput": {
                    "hookEventName": "PreToolUse",
                    "permissionDecision": "deny",
                    "permissionDecisionReason": (
                        f"{when}必須先載入 {skill} skill（CLAUDE.md）。"
                        f"請先呼叫 Skill 工具載入 {skill}，依照其中的規則再執行。"
                        "（如果剛剛已經載入，是紀錄還沒寫入，直接再試一次即可。）"
                    ),
                }
            },
            ensure_ascii=False,
        )
    )


if __name__ == "__main__":
    main()
