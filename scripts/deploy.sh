#!/usr/bin/env bash
# 운영 서버에서 앱을 새 커밋으로 다시 배포한다. DB 컨테이너와 pgdata 볼륨은 건드리지 않는다.
#
# 사용법 (저장소 폴더 안에서):
#   git fetch origin && bash scripts/deploy.sh [커밋|origin/main]
#
# 1. DB를 backups/에 백업한다. 실패하면 멈춘다.
# 2. 지정한 커밋으로 fast-forward 한다.
# 3. app 서비스만 다시 빌드해 띄운다.
# 4. 앱이 응답하는지 최대 2분 동안 확인한다.
set -euo pipefail

TARGET="${1:-origin/main}"
BACKUP_DIR="backups"
BACKUP_KEEP=14
HEALTH_TIMEOUT=120

log() { printf '\n==> %s\n' "$*"; }
fail() { printf '\n[배포 실패] %s\n' "$*" >&2; exit 1; }

if ! [[ "$TARGET" =~ ^([0-9a-f]{7,40}|origin/main)$ ]]; then
  fail "배포할 커밋은 커밋 해시나 origin/main이어야 해요: $TARGET"
fi

cd "$(git rev-parse --show-toplevel)"

# --- 사전 확인 ---------------------------------------------------------------
if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
  git status --short --untracked-files=no
  fail "저장소에 커밋하지 않은 변경이 있어요. 정리한 뒤 다시 실행해 주세요."
fi
if [ -e docker-compose.override.yml ]; then
  fail "docker-compose.override.yml이 있어요(이미지 전송 방식). 이 스크립트는 서버에서 빌드하는 방식만 지원해요."
fi
if ! git cat-file -e "${TARGET}^{commit}" 2>/dev/null; then
  fail "커밋을 찾을 수 없어요: $TARGET (먼저 git fetch origin 을 실행해 주세요)"
fi
command -v curl >/dev/null || fail "curl이 필요해요."

APP_PORT="$(grep -E '^APP_PORT=' .env 2>/dev/null | tail -n 1 | cut -d= -f2- | tr -d "\"' \r" || true)"
APP_PORT="${APP_PORT:-3000}"
[[ "$APP_PORT" =~ ^[0-9]+$ ]] || fail ".env의 APP_PORT가 숫자가 아니에요: $APP_PORT"

# --- 1. 백업 -----------------------------------------------------------------
log "DB 백업"
if [ -z "$(docker compose ps --status running -q db)" ]; then
  fail "db 컨테이너가 실행 중이 아니에요. 처음 설치라면 README의 '배포' 절차를 먼저 따라 주세요."
fi
mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"
BACKUP_FILE="$BACKUP_DIR/manito-$(date +%F-%H%M%S).sql"
# 덤프에는 개인정보가 들어 있으니 본인만 읽을 수 있게 만든다.
if ! (umask 077 && docker compose exec -T db sh -c 'pg_dump -U "$POSTGRES_USER" "$POSTGRES_DB"' > "$BACKUP_FILE.tmp"); then
  rm -f "$BACKUP_FILE.tmp"
  fail "pg_dump가 실패했어요. 배포하지 않았어요."
fi
if [ ! -s "$BACKUP_FILE.tmp" ]; then
  rm -f "$BACKUP_FILE.tmp"
  fail "백업 파일이 비어 있어요. 배포하지 않았어요."
fi
mv "$BACKUP_FILE.tmp" "$BACKUP_FILE"
echo "백업: $BACKUP_FILE ($(wc -c < "$BACKUP_FILE") bytes)"
# 최근 것만 남긴다.
ls -1t "$BACKUP_DIR"/manito-*.sql 2>/dev/null | tail -n +$((BACKUP_KEEP + 1)) | xargs -r rm -f --

# --- 2. 코드 갱신 ------------------------------------------------------------
PREV="$(git rev-parse HEAD)"
log "코드 갱신: ${PREV:0:7} → $(git rev-parse --short "$TARGET")"
git merge --ff-only "$TARGET" || fail "fast-forward 할 수 없어요. 서버의 브랜치가 갈라졌는지 확인해 주세요."
NEW="$(git rev-parse HEAD)"

# --- 3. 앱만 다시 빌드 ---------------------------------------------------------
log "앱 빌드"
docker compose build app
log "앱 재시작 (db는 그대로)"
docker compose up -d --no-deps app
docker image prune -f >/dev/null || true

# --- 4. 상태 확인 ------------------------------------------------------------
log "응답 확인: http://127.0.0.1:$APP_PORT/ (최대 ${HEALTH_TIMEOUT}초)"
deadline=$((SECONDS + HEALTH_TIMEOUT))
until curl -fsS -o /dev/null --max-time 5 "http://127.0.0.1:$APP_PORT/"; do
  if [ "$SECONDS" -ge "$deadline" ]; then
    docker compose logs --tail 100 app || true
    cat >&2 <<EOF

[배포 실패] 앱이 ${HEALTH_TIMEOUT}초 안에 응답하지 않았어요. 자동으로 되돌리지 않았어요.
위 로그를 확인한 뒤, 되돌리려면 서버의 저장소 폴더에서:

  git reset --hard $PREV
  docker compose up -d --build --no-deps app

새 마이그레이션이 이미 적용돼 이전 코드가 뜨지 않으면, 앱을 멈추고 DB를 백업으로 복원하세요:
  $BACKUP_FILE
  (복원 방법은 README의 '백업' 절)
EOF
    exit 1
  fi
  sleep 3
done

log "배포 완료: ${PREV:0:7} → ${NEW:0:7}"
