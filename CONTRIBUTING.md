# 기여 안내

이슈와 Pull Request를 환영합니다. 큰 변경은 먼저 이슈로 방향을 이야기해 주세요.

## 개발 환경

Node.js 24와 Yarn 1이 필요합니다. 별도 DB 없이 바로 실행됩니다(개발 서버는 내장 DB를 씁니다).

```bash
git clone https://github.com/park-gwimong/manito-web.git && cd manito-web
yarn install
yarn dev
```

자세한 내용은 [README의 빠른 시작](README.md#빠른-시작)을 보세요.

## PR을 올리기 전에

아래 명령이 모두 통과해야 합니다. 지금은 PR에서 검사가 자동으로 돌지 않으니, 올리기 전에 직접 실행해 결과를 확인해 주세요.

```bash
yarn lint
yarn test
yarn build
yarn tsc --noEmit    # 라우트 타입이 필요하므로 빌드(또는 yarn next typegen) 뒤에 실행
```

- 규칙을 바꾸는 변경에는 `src/domain`에 테스트를 함께 넣어 주세요.
- 스키마를 바꿨다면 `yarn db:generate`로 만든 마이그레이션을 함께 커밋해 주세요.
- 화면(`src/app`)은 DB 스키마를 직접 읽지 않고 `src/domain`의 함수만 호출합니다. 이 경계를 유지해 주세요.
- 이 프로젝트의 Next.js는 최신 버전이라 익숙한 API와 다를 수 있습니다. 코드를 쓰기 전에 `node_modules/next/dist/docs/`의 문서를 확인하세요([AGENTS.md](AGENTS.md) 참고).

## 가장 중요한 규칙

이 서비스에서 가장 중요한 것은 **발표 전에 배정과 판정 결과가 새지 않는 것**입니다. 화면, 응답 데이터, 오류 메시지, 점수가 오르는 시점 어느 쪽으로도 드러나지 않는지 살펴 주세요. 익명으로 보이는 정보(댓글 작성자 등)도 마찬가지입니다.

## 커밋과 PR

- 커밋 메시지는 `feat:`, `fix:`, `docs:`, `ci:`, `chore:` 같은 머리말 뒤에 한국어로 무엇을 바꿨는지 적습니다. (예: `fix: 댓글 시각 표시 다듬기`)
- PR 하나에는 한 가지 변경만 담아 주세요.
- 화면이 바뀌면 전후 스크린샷을 붙여 주세요.
- 사용자나 운영자가 알아야 할 변경이면 [CHANGELOG.md](CHANGELOG.md)의 `Unreleased`에 한 줄을 더해 주세요.

## 보안 문제

취약점은 공개 이슈로 올리지 말고 [SECURITY.md](SECURITY.md)의 방법으로 알려 주세요.

## 라이선스

기여한 내용은 이 저장소의 [MIT 라이선스](LICENSE)로 배포됩니다.
