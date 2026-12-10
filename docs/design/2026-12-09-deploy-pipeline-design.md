# 배포 파이프라인 설계 (짧은 설계)

## 왜

지금은 운영 서버에 SSH로 들어가 손으로 `git pull && docker compose up -d --build`를 해야 한다. `main`에 머지된 코드를 검사한 뒤, 승인 한 번으로 DB를 지키면서 배포하고 싶다.

## 목표 / 하지 않을 것

- 목표: `main` 푸시(또는 수동 실행) → 검사(lint·test·build) → 승인 → 백업 → 앱만 재빌드 → 상태 확인.
- 하지 않을 것: 최초 서버 구축 자동화, 이미지 레지스트리, 방법 B(이미지 전송) 지원, 자동 롤백.
- 실패로 치는 것: DB 컨테이너나 `pgdata` 볼륨이 지워지거나 다시 만들어지는 것, 백업 없이 배포가 진행되는 것.

## 접근

1. **GitHub Actions + 러너 기본 ssh (선택)**: 서버 키를 서드파티 액션에 넘기지 않는다. 호스트 키를 Secrets로 고정한다.
2. 서드파티 SSH 액션(appleboy/ssh-action 등): 쓰기 쉽지만 서버 키를 외부 코드에 맡긴다.
3. 레지스트리에 이미지를 올리고 서버가 받기: 서버 빌드 부담이 사라지지만 레지스트리 인증과 설정이 늘어난다. 지금 규모에 과하다.

사용자가 1번과 `production` 환경 승인 게이트를 골랐다.

## 결정 사항

- 트리거: `workflow_dispatch`(수동 실행)만. 처음에는 `main` push에도 돌았지만, Secrets가 없는 포크에서 매번 실패하므로 뺐다. 검사는 `ci.yml`이 PR과 push마다 따로 돈다. 동시성 그룹 하나, 진행 중인 배포는 취소하지 않음.
- `check` 잡: Node 24, `yarn install --frozen-lockfile`, `yarn lint`, `yarn test`, `yarn build`.
- `deploy` 잡: `environment: production`(Required reviewers는 사용자가 GitHub 설정에서 켠다). 검사를 통과한 커밋(`GITHUB_SHA`)을 배포한다.
- 서버에서는 `git fetch` 후 **배포할 커밋의** `scripts/deploy.sh`를 `git show`로 꺼내 실행한다. 그래서 첫 배포에도 동작하고, 스크립트 변경이 그 배포에 바로 반영된다.
- `scripts/deploy.sh`:
  1. 추적 파일에 로컬 변경이 있거나 `docker-compose.override.yml`(방법 B)이 있으면 멈춘다.
  2. `backups/manito-YYYY-MM-DD-HHMMSS.sql`로 pg_dump. 실패하거나 비면 멈춘다. 최근 14개만 남긴다. 권한 600.
  3. 이전 커밋을 기록하고 `git merge --ff-only <커밋>`.
  4. `docker compose build app` → `docker compose up -d --no-deps app`. db 서비스와 볼륨은 건드리지 않는다. 남은 dangling 이미지 정리.
  5. `127.0.0.1:$APP_PORT/`에 최대 2분 curl. 실패하면 로그와 되돌리는 명령(이전 커밋 + 백업 파일)을 출력하고 실패 종료.
- `backups/`는 `.gitignore`와 `.dockerignore` 둘 다에 넣는다(덤프가 이미지에 들어가면 안 된다).
- Secrets: `DEPLOY_HOST`, `DEPLOY_USER`, `DEPLOY_SSH_KEY`, `DEPLOY_KNOWN_HOSTS`, `DEPLOY_PATH`, 선택 `DEPLOY_PORT`.
- README '업데이트' 절에 설정 방법을 추가한다.

## 빌더에게 맡기는 것

스크립트의 메시지 문구, 로그 줄 수, 워크플로 단계 이름.
