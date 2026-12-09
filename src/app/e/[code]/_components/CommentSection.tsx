"use client";

import { useState, useTransition } from "react";
import { COMMENT_MAX } from "@/domain/constants";
import type { FeedItem } from "@/domain/views";
import { formatKst, formatKstTime, kstDayKey } from "@/lib/format";
import { Button, ErrorText } from "../../../_components/ui";
import { addCommentAction, deleteCommentAction } from "../actions";

export function CommentSection({
  code,
  recordId,
  comments,
  readOnly,
}: {
  code: string;
  recordId: string;
  comments: FeedItem["comments"];
  readOnly: boolean;
}) {
  const [draft, setDraft] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [pending, startTransition] = useTransition();

  if (readOnly && comments.length === 0) return null;

  function submit(e: React.FormEvent) {
    e.preventDefault();
    setError(null);
    startTransition(async () => {
      const result = await addCommentAction(code, recordId, draft);
      if (result.ok) setDraft("");
      else setError(result.error);
    });
  }

  function remove(commentId: string) {
    if (!window.confirm("이 댓글을 지울까요?")) return;
    setError(null);
    startTransition(async () => {
      const result = await deleteCommentAction(code, commentId);
      if (!result.ok) setError(result.error);
    });
  }

  return (
    <section aria-label="댓글" className="flex flex-col gap-2 border-t border-line pt-3">
      {comments.length > 0 && (
        <ul className="flex flex-col gap-2">
          {comments.map((c) => (
            <li
              key={c.id}
              className={`flex items-start gap-2 rounded-field px-3 py-2 ${c.byAuthor ? "bg-berry-tint" : "bg-paper"}`}
            >
              <div className="flex min-w-0 flex-1 flex-col">
                <span className="flex flex-wrap items-baseline gap-x-2 text-xs text-ink-soft">
                  <span className={`font-semibold ${c.byAuthor ? "text-berry-deep" : "text-ink"}`}>{c.label}</span>
                  {c.isMine && <span className="font-semibold text-berry-deep">내 댓글</span>}
                  <time dateTime={c.createdAt.toISOString()} title={formatKst(c.createdAt)}>
                    {kstDayKey(c.createdAt) === kstDayKey(new Date()) ? formatKstTime(c.createdAt) : formatKst(c.createdAt)}
                  </time>
                </span>
                <p className="whitespace-pre-wrap break-words text-base text-ink">{c.body}</p>
              </div>
              {!readOnly && c.isMine && (
                <button
                  type="button"
                  disabled={pending}
                  onClick={() => remove(c.id)}
                  className="min-h-11 shrink-0 rounded-field px-3 text-sm font-semibold text-danger hover:bg-danger-tint disabled:opacity-50"
                >
                  삭제
                </button>
              )}
            </li>
          ))}
        </ul>
      )}

      {!readOnly && (
        <form onSubmit={submit} className="flex gap-2">
          <input
            type="text"
            value={draft}
            onChange={(e) => setDraft(e.target.value)}
            maxLength={COMMENT_MAX}
            aria-label="댓글 쓰기"
            placeholder="댓글을 남겨 보세요"
            className="min-h-11 min-w-0 flex-1 rounded-field border border-line bg-card px-4 text-base text-ink focus:border-berry focus:ring-4 focus:ring-berry/15 focus:outline-none"
          />
          <Button type="submit" disabled={pending || draft.trim() === ""}>
            등록
          </Button>
        </form>
      )}

      <ErrorText>{error}</ErrorText>
    </section>
  );
}
