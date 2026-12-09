# 기록 댓글 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 홈 피드 기록에 발표 전까지 익명인 댓글을 달 수 있게 한다.

**Architecture:** 반응(reactions)과 같은 결. `comments` 테이블 → `src/domain/records.ts`의 추가/삭제 → `buildFeed`가 보는 사람 기준 라벨을 붙여 `FeedItem.comments`로 내려줌 → `FeedCard` 아래 `CommentSection` 클라이언트 컴포넌트.

**Tech Stack:** Next.js 16 (server actions), drizzle-orm + Postgres(테스트는 PGlite), vitest, Tailwind 4.

**Spec:** `docs/superpowers/specs/2026-12-09-record-comments-design.md`

## Global Constraints
- 댓글은 status `active`에서만 추가/삭제. 그 밖엔 `NOT_ACTIVE`.
- 본문 1~200자(`COMMENT_MAX = 200`), 앞뒤 공백 제거.
- 발표 전(`status !== "revealed"`) 다른 사람 댓글의 작성자 id·이름은 클라이언트로 보내지 않는다.
- 라벨: 기록 작성자 → `글쓴이`; 그 외 → 기록별 첫 댓글 순서로 `익명 1`, `익명 2`…; revealed면 실명.
- 알림 글귀에 이름 없음: `내 기록에 새 댓글이 달렸어요.` (path `""`), 기록 작성자 본인 댓글이면 보내지 않음.
- 모임 온도 활동량에 댓글 수 포함, 개인 점수에는 미포함.

## Review Focus
- 발표 전 FeedItem 직렬화에 댓글 작성자 id/이름이 섞이는 것 → Task 2 테스트로 `JSON.stringify(item)`에 이름이 없는지 고정.
- 같은 사람의 두 댓글이 서로 다른 번호를 받는 것 → Task 2 테스트.
- 남의 댓글/다른 이벤트 댓글 삭제 → Task 1 테스트(`NOT_YOURS`, `NOT_FOUND`).
- 기록 삭제 시 댓글 잔존 → Task 1 cascade 테스트.
- 마감 후 입력칸 노출 → Task 3에서 `readOnly`면 입력칸·삭제 버튼 숨김.

---

### Task 1: 스키마 + 도메인 (추가/삭제/알림/온도)

**Files:**
- Modify: `src/db/schema.ts` (comments 테이블, `Comment` 타입, `NOTIFICATION_KINDS`에 `"comment"`)
- Create: `drizzle/0006_*.sql` via `yarn db:generate`
- Modify: `src/domain/constants.ts` (`COMMENT_MAX = 200`)
- Modify: `src/domain/records.ts`, `src/domain/notifications.ts`, `src/domain/scoring.ts`
- Test: `src/domain/records.test.ts`

**Interfaces — Produces:**
- `comments`: `id uuid pk`, `recordId → records.id cascade`, `authorId → participants.id cascade`, `body text`, `createdAt tz default now`.
- `addComment(db, authorId, recordId, body, now): Promise<{ id: string }>`
- `deleteComment(db, authorId, commentId, now): Promise<void>`

- [ ] 테스트: `addComment`가 저장하고 기록 작성자에게 `comment` 알림을 쌓는다 / 작성자 본인 댓글은 알림 없음 / 201자·공백만 → `INVALID_BODY` / 진행 전 → `NOT_ACTIVE` / 다른 이벤트 기록 → `NOT_FOUND` / `deleteComment` 남의 것 → `NOT_YOURS`, 내 것은 삭제 / 기록 삭제 시 댓글도 사라짐 / 온도가 댓글 1개로 오른다.
- [ ] `yarn test src/domain/records.test.ts` → FAIL
- [ ] 구현. 검증은 `requireActive`·`findRecord` 재사용, 본문 검증은 `validateBody`를 최대 길이 인자로 일반화.
- [ ] `yarn db:generate`, `yarn test` → PASS
- [ ] Commit `feat: 기록 댓글 저장과 알림`

### Task 2: 피드 뷰에 댓글 라벨

**Files:** Modify `src/domain/views.ts`; Test `src/domain/views.test.ts`

**Interfaces — Produces:** `FeedItem.comments: { id: string; label: string; body: string; createdAt: Date; isMine: boolean; byAuthor: boolean }[]` (작성 시각 오름차순).

- [ ] 테스트: B,C,B 순 댓글 + 글쓴이 댓글 → 라벨 `익명 1`,`익명 2`,`익명 1`,`글쓴이`; `isMine`은 보는 사람 것만; 발표 전 `JSON.stringify(feed)`에 B·C 이름 없음; revealed면 라벨이 실명.
- [ ] FAIL 확인 → `buildFeed`에서 댓글을 한 번에 조회해 붙이기 → PASS
- [ ] Commit `feat: 피드에 익명 댓글 라벨`

### Task 3: UI + 액션 + 문서

**Files:**
- Modify: `src/app/e/[code]/actions.ts` (`addCommentAction(code, recordId, body)`, `deleteCommentAction(code, commentId)` — `toggleReactionAction`과 같은 모양)
- Create: `src/app/e/[code]/_components/CommentSection.tsx`
- Modify: `src/app/e/[code]/_components/FeedCard.tsx` (반응 줄 아래 `<CommentSection code item readOnly />`)
- Modify: `docs/USER_GUIDE.md` (목차 + `댓글 남기기` 절, 마감 후 문구, 비밀 표에 댓글 행, 기록 삭제 시 댓글도 사라짐)

- [ ] CommentSection: 댓글 목록(라벨, 시각 `formatKstTime`, 본문, 내 댓글 표시·삭제), `readOnly`가 아니면 한 줄 입력칸(maxLength 200) + `등록` 버튼. 댓글 0개이고 readOnly면 렌더링 안 함.
- [ ] `yarn lint && yarn test && yarn build` → 통과
- [ ] 개발 서버에서 댓글 달기/삭제 확인
- [ ] Commit `feat: 홈 기록에 익명 댓글 달기`
