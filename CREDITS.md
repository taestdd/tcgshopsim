# 출처 표기 (Credits)

게임 안 크레딧 화면과 스팀 페이지에도 아래 내용을 그대로 옮긴다.

## 이모지 그래픽 — Twemoji

- 사용 위치: `art/emoji/*.png` (카드 아트 60장, 세트 심볼 4개)
- 원본: [jdecked/twemoji](https://github.com/jdecked/twemoji) v15.1.0 `assets/svg/` (Twitter Twemoji의 커뮤니티 유지 포크)
- 저작권: Copyright (c) 2014–2021 Twitter; Copyright (c) 2022–present Jason Sofonia & Justine De Caires (저장소 LICENSE 파일 기준)
- 라이선스: [CC-BY 4.0](https://creativecommons.org/licenses/by/4.0/) — 전문은 `art/emoji/LICENSE-GRAPHICS.txt`
- 변경 사항: SVG를 512×512 PNG로 래스터라이즈했다. 파일 이름은 유니코드 코드포인트(16진수 소문자, FE0F 제외).
- 표기 문구: "Emoji graphics by Twemoji (https://github.com/jdecked/twemoji), licensed under CC-BY 4.0."

### OpenMoji 대신 Twemoji를 고른 이유

요청서의 열린 질문에 대한 답이다. 두 세트 모두 출처를 밝히면 상업적으로 쓸 수 있다. OpenMoji는 CC-BY-SA 4.0이라 그림을 고친 파생물도 같은 라이선스로 공개해야 하는데, Twemoji는 CC-BY 4.0이라 그런 조건이 없다. 카드 아트를 셰이더로 꾸미거나 손볼 일이 많은 상용 게임이라 조건이 가벼운 Twemoji를 골랐다.

## 폰트 — Pretendard

- 사용 위치: `fonts/pretendard/PretendardVariable.ttf` (가변 폰트, 굵기 100~900)
- 원본: [orioncactus/pretendard](https://github.com/orioncactus/pretendard) v1.3.9 (npm 패키지 `pretendard@1.3.9`의 `dist/public/variable/`)
- 저작권: Copyright (c) 2021, Kil Hyung-jin, with Reserved Font Name Pretendard
- 라이선스: SIL Open Font License 1.1 — 전문은 `fonts/pretendard/LICENSE.txt`
- 조건: 폰트 파일만 따로 판매할 수 없고, 고친 폰트는 "Pretendard"라는 이름을 쓸 수 없다. 게임에 넣어 배포하는 것은 문제없다.

## 폰트 — 나눔명조 (Nanum Myeongjo)

- 사용 위치: `fonts/nanum_myeongjo/NanumMyeongjo-Regular.ttf` — 가품 "서체 오류" 카드 이름 (코드에서 기울임을 준다)
- 원본: [google/fonts](https://github.com/google/fonts/tree/main/ofl/nanummyeongjo) `ofl/nanummyeongjo/`
- 저작권: Copyright (c) 2010, NHN Corporation, with Reserved Font Name Nanum, Naver Nanum, NanumMyeongjo 등 (디자인: Sandoll Communication)
- 라이선스: SIL Open Font License 1.1 — 전문은 `fonts/nanum_myeongjo/LICENSE.txt`
- 조건: Pretendard와 같다. 폰트 파일만 따로 팔 수 없고, 고친 폰트는 예약된 이름을 쓸 수 없다. 기울임은 폰트 파일을 고치지 않고 화면에서만 준다.

## 아직 시스템 폰트를 쓰는 곳

- 기호(✓ ★ ● ◆ ✦)가 Pretendard에 없으면 시스템 폰트로 넘어간다. 출시 전에 기호가 든 OFL 폰트를 넣거나 기호를 그림으로 바꾸는 것을 검토한다.
