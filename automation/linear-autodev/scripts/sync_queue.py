#!/usr/bin/env python3
"""把 Linear 项目中全部未完成任务一次性合并进本地 queue.json。

用法（由 sync-queue.sh 调用）：
    orca linear list ... --json | python3 sync_queue.py \
        --project tender-master --team JWA --workspace jwangkun --queue ~/.linear-autodev/queue.json

行为：
- 读取 stdin 中 `orca linear list --filter open --json` 的输出；
- 只保留 project.name == --project 且 state.type 不在 completed/canceled/duplicate 的 issue；
- 与已有 queue.json 按 issue_id 去重合并：已有条目保留其本地状态/分支/验证证据，
  新条目以 status=queued 入队；Linear 已关闭的条目从队列移除；
- 队列按 issue 编号（JWA-11 → JWA-29）升序排列，保证依赖顺序；
- 原子写回 queue.json 并输出同步摘要。
"""

import argparse
import json
import os
import re
import sys
from datetime import datetime

CLOSED_STATE_TYPES = {"completed", "canceled", "duplicate"}


def issue_number(issue_id: str) -> int:
    match = re.search(r"(\d+)$", issue_id or "")
    return int(match.group(1)) if match else 10**9


def now_iso() -> str:
    return datetime.now().astimezone().isoformat(timespec="seconds")


def load_queue(path: str, workspace: str, team: str, project: str) -> dict:
    if os.path.exists(path):
        try:
            with open(path, encoding="utf-8") as fh:
                doc = json.load(fh)
            if isinstance(doc, dict):
                doc.setdefault("queue", [])
                return doc
        except (OSError, ValueError) as exc:
            print(f"[sync-queue] 警告：读取 {path} 失败（{exc}），将重建队列", file=sys.stderr)
    return {
        "workspace": workspace,
        "team": team,
        "project": project,
        "queue": [],
    }


def initial_status(issue: dict) -> str:
    """新进入本地队列的条目状态。

    Linear 中已是 In Review 的条目（例如旧批次历史任务 JWA-30~53）不应在新队列里
    被当成 queued 重复消费；In Progress 视为已被他人认领，也不抢单。
    """
    name = ((issue.get("state") or {}).get("name") or "").strip().lower()
    if name == "in review":
        return "in_review"
    if name == "in progress":
        return "claimed_external"
    return "queued"


def new_entry(issue: dict, stamp: str) -> dict:
    state = issue.get("state") or {}
    return {
        "issue_id": issue.get("identifier"),
        "linear_uuid": issue.get("id"),
        "title": issue.get("title"),
        "url": issue.get("url"),
        "priority": issue.get("priorityLabel"),
        "status": initial_status(issue),
        "linear_state": state.get("name"),
        "branch": None,
        "started_at": None,
        "finished_at": None,
        "result": None,
        "error": None,
        "asked_to": None,
        "asked_at": None,
        "asked_count": 0,
        "question": None,
        "commit": None,
        "verification": None,
        "enqueued_at": stamp,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="同步 Linear 未完成任务到本地队列")
    parser.add_argument("--project", required=True)
    parser.add_argument("--team", required=True)
    parser.add_argument("--workspace", required=True)
    parser.add_argument("--queue", required=True)
    args = parser.parse_args()

    try:
        data = json.load(sys.stdin)
    except ValueError as exc:
        print(f"[sync-queue] 无法解析 orca linear 输出：{exc}", file=sys.stderr)
        return 1

    if not data.get("ok"):
        print(f"[sync-queue] orca linear 返回失败：{data.get('error') or data}", file=sys.stderr)
        return 1

    issues = (data.get("result") or {}).get("issues") or []
    open_issues = {}
    for issue in issues:
        if (issue.get("project") or {}).get("name") != args.project:
            continue
        state_type = (issue.get("state") or {}).get("type")
        if state_type in CLOSED_STATE_TYPES:
            continue
        identifier = issue.get("identifier")
        if identifier:
            open_issues[identifier] = issue

    doc = load_queue(args.queue, args.workspace, args.team, args.project)
    existing = {
        row.get("issue_id"): row
        for row in (doc.get("queue") or [])
        if isinstance(row, dict) and row.get("issue_id")
    }

    stamp = now_iso()
    queue = []
    added = 0
    for identifier in sorted(open_issues, key=issue_number):
        issue = open_issues[identifier]
        state = (issue.get("state") or {}).get("name")
        row = existing.get(identifier)
        if row is None:
            row = new_entry(issue, stamp)
            added += 1
        else:
            row["title"] = issue.get("title") or row.get("title")
            row["linear_uuid"] = issue.get("id") or row.get("linear_uuid")
            row["url"] = issue.get("url") or row.get("url")
            row["priority"] = issue.get("priorityLabel") or row.get("priority")
            row["linear_state"] = state
        queue.append(row)

    doc["workspace"] = args.workspace
    doc["team"] = args.team
    doc["project"] = args.project
    doc["synced_at"] = stamp
    doc["queue"] = queue

    os.makedirs(os.path.dirname(os.path.abspath(args.queue)), exist_ok=True)
    tmp_path = f"{args.queue}.tmp"
    with open(tmp_path, "w", encoding="utf-8") as fh:
        json.dump(doc, fh, ensure_ascii=False, indent=2)
        fh.write("\n")
    os.replace(tmp_path, args.queue)

    counts = {}
    for row in queue:
        status = row.get("status") or "unknown"
        counts[status] = counts.get(status, 0) + 1
    queued_ids = [row["issue_id"] for row in queue if row.get("status") == "queued"]
    summary = ", ".join(f"{key}={value}" for key, value in sorted(counts.items()))
    print(f"[sync-queue] synced={len(queue)} added={added} ({summary}) -> {args.queue}")
    if queued_ids:
        print(f"[sync-queue] queued order: {' '.join(queued_ids)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
