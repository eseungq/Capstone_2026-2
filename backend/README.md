# backend · 백엔드 API

담당: 이승규 · 기준 문서: [백엔드 API 계약 v4](../docs/백엔드_API계약_v4.md)

현재 구현 범위 (11/25)
- 인증: 로그인·토큰 재발급·로그아웃, 역할(WORKER·ADMIN·DEVICE)별 접근 제어, 로그인 5회 실패 잠금
- 사진 접수(비동기): `POST /api/v1/inspections` → 202, 스레드 풀(1개, 11/04 실측으로 2→1)에서 AI 호출·응답 검증·정책 적용
- 검사 상세: `GET /api/v1/inspections/{id}` (AI·정책·판정·이미지 블록, 만료되는 이미지 주소)
- 검사 이력: `GET /api/v1/inspections` (부품·displayState·AI-작업자 불일치(`mismatch`, #32)·기간 필터, 페이지)
- 모니터링: `GET /api/v1/monitoring/parts` (부품별 요약), `GET /api/v1/monitoring/queue` (확인 필요 목록, 커서)
- 확인 필요 목록 정렬·필터: `sort=PRIORITY`(AI 불량 의심 우선, 커서 유지)와 예측 필터 `predictedQuality` (계약 6.4, #49)
- 작업자 확인: `POST /api/v1/inspections/{id}/confirm` (WORKER만)
- 일괄 FAIL: `POST /api/v1/inspections/confirm-batch` (WORKER, FAIL만 1\~50건, 건별 결과·순서 반환, 같은 요청은 처음 `batch_id` 유지, V11, 계약 6.7.1, #50)
- 판정 확인 요청·정정: `POST /api/v1/inspections/{id}/judgement-requests` (WORKER, 시스템 판정 건에 대기 1건), `GET /api/v1/admin/judgement-requests`, `POST /api/v1/admin/judgement-requests/{id}/resolve` (ADMIN, 유지·정정, 최초 판정은 보존, V12, 계약 6.12, #51). 상세 `judgementRequests`는 역할과 상관없이 요청자 이름·사유를 모두 보여 줌 (11/24 설계 확정)
- 자동 불량 AUTO_FAIL: 정책 `autoFailEnabled`(기본 꺼짐)·`failThreshold`. 불량 기준 등록·조정 `POST /api/v1/admin/policies/{id}/fail-threshold`(새 버전 `-f번호`), 켜기·끄기 `POST /api/v1/admin/policies/{id}/auto-fail`(새 버전 `-a번호`, 기준 없이 켜면 409 `AUTO_FAIL_NOT_CONFIGURED`). 판정 당시 기준은 검사에 `failThresholdApplied`로 보존 (V13 정책·V14 검사, 계약 4.1·6.9, #52). 원격 푸시는 `app.push.auto-failed` 기본 꺼짐, 앱은 폴링 내부 알림
- 재검사: `POST /api/v1/inspections/{id}/retry` (FAILED만, 새 검사 생성)
- 수동 판정 전환: `POST /api/v1/inspections/{id}/manual` (WORKER, 모든 FAILED, AI 상태 확인 안 함) → 새 검사(`source=MANUAL`, `AI_UNAVAILABLE`)를 기존 confirm으로 판정. FAILED 1건당 재검사·수동 전환 중 1건 (V6, 계약 6.10)
- 후보 기준치 비교: `GET /api/v1/admin/policies/{id}/simulation` (같은 모델·보정기 기록에 현재·후보 기준치 대입, 바뀌는 건의 작업자 PASS·FAIL·미확인, 조회만, 계약 6.9.1)
- 날짜별 이력·기준 상세: `GET /api/v1/admin/automation/daily?partCode&from&to` (KST 날짜 × 판정 당시 정책·모델·보정기 행, 최대 92일, 수동 전환·분석 실패 따로, 판정 확인 요청 집계), `GET /api/v1/admin/automation/daily/detail?partCode&date&policyId&band` (기준 주변 REVIEW 두 구간, 계약 6.13, #53). 날짜는 서울(KST) 기준이며 저장·조회 시각도 JVM 시간대와 상관없이 서울로 통일 (`Times`)
- AUTO_PASS 표본 재확인: AUTO_PASS 뒤 보정 확률 구간별 비율로 표본 추출(V8 `auto_pass_recheck`), `GET /api/v1/rechecks`, `POST /api/v1/inspections/{id}/recheck` (WORKER, 시스템 판정은 그대로), 상세 `recheck` 블록 (계약 6.11 [제안]). **기본 꺼 둠**: `APP_RECHECK_ENABLED=true`로 켬
- 공동시험 기록 (V9, 계약 6.11 [합의 11/18 김도현·홍승인]): 추출 규칙(`recheck_rule`, 버전 `v1-b40-80-p100-30-10` 자동 생성, 시험 이름 `APP_RECHECK_TRIAL_NAME` 선택)을 AUTO_PASS 판정 때 검사에 남기고 재처리도 그 규칙을 씀 · 관리자 확인함 `POST /api/v1/admin/rechecks/{id}/acknowledge` (재확인 FAIL만, 해결 완료 아님) · 요약 `GET /api/v1/admin/rechecks/summary` (규칙·구간별 건수, 결정 누락, 가중 추정, 가상 비교 비율, REVIEW·재확인 대기 시간, 화면 체류 시간) · REVIEW 확인·재확인 제출의 화면 체류 시간(`screenDwellMs`·`firstOpenedAt`·`openCount`, 선택) · 후보 기준치 비교에 예상 재확인 건수·재확인 라벨
- 부품 목록: `GET /api/v1/parts` (모델 사용 가능·정책 적용 여부)
- 모델 로드 확인: 접수·재검사·부품 목록·모니터링 공통 (아래 "실제 AI 연결")
- 관리자: `GET /api/v1/admin/models`, 정책 조회·등록·기준치 조정(새 버전)·적용·중지, 계정 잠금 해제 `POST /api/v1/admin/users/{loginId}/unlock`, 검사 기록 CSV 내보내기 `GET /api/v1/admin/inspections/export` (이력과 같은 필터, 최대 10,000건, 계약 6.1)
- 알림: 기기 토큰 등록·해제, Expo 푸시 발송 (`app.push.enabled` 기본 false면 로그만). 티켓까지만 확인하고 receipt 조회는 없음
- Mock AI 서버 (`mock-ai/`, Python)
- 점검 스크립트 (`scripts/`, 아래 표)

아직 없음: 앱 푸시 토큰 등록·수신(앱 쪽 미구현, 백엔드 발송은 구현). 통계 API는 합의본상 범위 제외 (앱 통계 화면은 시연용 Mock)

실제 AI 연결 시험: 11/04 DGX(e02)와 16개 항목 통과(B6만 보류), 동시 접수 측정 포함 ([통합 점검표](../docs/통합_점검표.md))

## 실행 방법

필요한 것: JDK 17\~24 (Gradle 8.14는 JDK 25 이상에서 실행되지 않음), Docker, Python 3.10 이상

아래 명령은 모두 `backend/` 폴더에서 실행합니다.

```bash
docker compose up -d                 # MySQL 8.4 (DB/계정/비밀번호: inspection)
./gradlew build                      # 컴파일 + 단위·통합 테스트 (통합은 Docker 필요, 없으면 건너뜀)
./gradlew bootRun                    # Flyway가 V1~V14와 개발용 시드(db/seed-dev) 적용

# 다른 터미널에서 Mock AI
cd mock-ai
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
uvicorn main:app --port 8090
```

- Swagger UI: http://localhost:8080/swagger-ui.html (오른쪽 위 Authorize에 Access Token 입력)
- 기본 JDK가 25 이상이면 `JAVA_HOME=$(/usr/libexec/java_home -v 24) ./gradlew build`처럼 낮은 JDK를 지정
- `docker-compose.yml`의 MySQL은 3306. 다른 포트의 컨테이너를 쓰면 `DB_PORT=3307 ./gradlew bootRun`처럼 지정. 같은 이름(`inspection-mysql`)의 컨테이너가 이미 있으면 `docker compose up`이 충돌하므로 `docker start inspection-mysql`로 그 컨테이너를 사용
- 이미 V1·V2만 적용된 DB에서도 그대로 실행하면 V3 이후가 추가 적용된다
- V5(무결성 제약)는 기존 행이 제약을 어기면 적용 중간에 실패한다. 오래된 개발 DB라면 먼저 김남균 `V5_precheck.sql`로 위반 0건을 확인하고, 위반이 있으면 `docker compose down -v`로 초기화

<!-- AUTO-GENERATED: application.yml의 ${...} 자리와 자주 바꾸는 app.* 값. application.yml을 고친 뒤 다시 생성 -->
환경 변수 (`src/main/resources/application.yml` 기준)

| 변수 | 기본값 | 설명 |
|---|---|---|
| `DB_HOST` | `localhost` | MySQL 주소 |
| `DB_PORT` | `3306` | MySQL 포트 (기존 컨테이너가 3307이면 지정) |
| `DB_NAME` | `inspection` | DB 이름 |
| `DB_USER` | `inspection` | DB 계정 |
| `DB_PASSWORD` | `inspection` | DB 비밀번호 (개발용) |
| `PUBLIC_BASE_URL` | `http://localhost:8080` | 이미지 주소의 앞부분. AI 서버·앱이 접근할 수 있는 주소여야 함 |
| `JWT_SECRET` | 개발용 고정 문자열 | 토큰 서명 키 (32바이트 이상). 운영에서는 반드시 지정 |
| `APP_AI_BASEURL` | `http://localhost:8090` | 기본 AI 서버 (`app.ai.base-url`, 개발은 Mock AI) |
| `APP_AI_PARTBASEURLS_<부품코드>` | 없음 | 부품별 AI 서버 (`app.ai.part-base-urls`). 예: `APP_AI_PARTBASEURLS_FRAME` |
| `APP_AI_READTIMEOUTMS` | `20000` | 분석 실행 타임아웃 (`app.ai.read-timeout-ms`) |
| `APP_AI_MODELCHECKENABLED` | `true` | `/internal/v1/models` 로드 확인 (`app.ai.model-check-enabled`) |
| `APP_PUSH_ENABLED` | `false` | Expo 푸시 실제 발송 (`app.push.enabled`, false면 로그만) |
| `APP_RECHECK_ENABLED` | `false` | AUTO_PASS 표본 재확인 (`app.recheck.enabled`, 계약 6.11). 켜면 판정마다 그때 규칙을 검사에 남김 |
| `APP_RECHECK_TRIAL_NAME` | 없음 | 표본 재확인 시험 회차 이름 (`app.recheck.trial-name`, 선택, 예: 공동시험 1차) |

다른 `app.*` 값도 Spring 규칙(점·하이픈을 빼고 대문자, 예: `APP_INSPECTION_ANALYSISPOOLSIZE`)으로 바꿀 수 있다.
<!-- /AUTO-GENERATED -->

## 테스트 계정 (개발용, `src/main/resources/db/seed-dev`)

| 계정 | 비밀번호 | 역할 |
|---|---|---|
| worker01 | Worker1234! | WORKER |
| admin01 | Admin1234! | ADMIN |
| device-door | Device1234! | DEVICE (사진 입력 프로그램) |

시드에는 Mock 모델 `mock-door-swin-t-v1`(보정기 `mock-cal-v1`, active)과 예시 정책 `example-door-p1`(passThreshold 0.05, 검증 범위 0.02\~0.08, ready·active)도 들어 있다. 실제 검증 값이 아니다.
실제 DOOR 모델 `door-swin-tiny-e20-8d042c7bfab2`(10/28)와 재학습 2회차 `door-swin-tiny-e02-28a2dd1cb40b-dev`(11/03, V5_2)도 보정기·정책 없이 **비활성**으로 등록되어 있다 (아래 "실제 AI 연결").
도어 Mock 시연 정책 `example-door-demo-0092`(Mock 모델, 기본 기준치 0.0092, 조정 범위 0.0084\~0.0092, ready·**비활성**)도 등록되어 있다 (V6_2, 11/12 AI 내부 평가, 아래 "시연 정책"). 먼저 넣은 `example-door-demo-0084`(V6_1)와 11/09 값 `example-door-demo-30`(V5_3, 외부 사진 사후 적용 참고값)은 비활성으로 남아 있다.
실제 도어 e02에는 시연 보정기 `door-e02-temperature-30962f5cac45-demo`와 정책 `door-e02-demo-0092`(0.0092)·`door-e02-demo-0084`(0.0084), 조정 범위 0.0084\~0.0092, 둘 다 ready·**비활성**이 등록되어 있다 (V7_1, 11/17 김도현). AI 서버가 이 보정기 없이 응답하면(calibratorVersion null) 정책과 호환되지 않아 REVIEW. 11/17 보정기를 켠 e02 서버(8785)로 0.84% 적용 → 정상 사진(보정 0.8761%) REVIEW(`ABOVE_THRESHOLD`) → 0.92% 적용 → 같은 사진 새 접수 AUTO_PASS를 실서버에서 확인했다 (점검표 F13, INS-000128·129, 통합 테스트 "도어 e02 시연 11/17 (V7_1)").
**운영 배포 시 `spring.flyway.locations`에서 `classpath:db/seed-dev`를 빼야 한다.**

## 동작 확인 (curl)

```bash
# 1) 로그인 (DEVICE)
DEV=$(curl -s -X POST localhost:8080/api/v1/auth/login -H 'Content-Type: application/json' \
  -d '{"loginId":"device-door","password":"Device1234!"}' | python3 -c 'import sys,json;print(json.load(sys.stdin)["data"]["accessToken"])')

# 2) 사진 접수 → 202, inspectionId 반환
curl -s -X POST localhost:8080/api/v1/inspections -H "Authorization: Bearer $DEV" \
  -F image=@sample.jpg -F partCode=DOOR

# 3) 작업자 로그인 후 상세 조회 (분석 중이면 displayState=ANALYZING, 1초 뒤 다시 조회)
WK=$(curl -s -X POST localhost:8080/api/v1/auth/login -H 'Content-Type: application/json' \
  -d '{"loginId":"worker01","password":"Worker1234!"}' | python3 -c 'import sys,json;print(json.load(sys.stdin)["data"]["accessToken"])')
curl -s localhost:8080/api/v1/inspections/<inspectionId> -H "Authorization: Bearer $WK"
```

| 확인 | 기대 결과 |
|---|---|
| 토큰 없이 `GET /api/v1/parts` | 401 `AUTH_TOKEN_INVALID` |
| WORKER 토큰으로 `POST /api/v1/inspections` | 403 `ACCESS_DENIED` |
| 비밀번호 5회 틀림 | 5번째부터 423 `AUTH_ACCOUNT_LOCKED` |
| 같은 `Idempotency-Key`·같은 사진 재전송 | 200, 기존 inspectionId |
| 같은 키·다른 사진 | 422 `IDEMPOTENCY_KEY_MISMATCH` |
| Mock 시나리오별 결과 | `mock-ai/README.md` 표 참고 (AUTO_PASS, REVIEW 사유별, Grad-CAM GENERATED·FAILED·NO_ACTIVATION·JPEG, FAILED 오류별) |
| 이미지 주소 | 상세의 `images.original.url`을 브라우저로 열면 원본 표시, 10분 뒤 404 |

관리자·기기 토큰

```bash
AD=$(curl -s -X POST localhost:8080/api/v1/auth/login -H 'Content-Type: application/json' \
  -d '{"loginId":"admin01","password":"Admin1234!"}' | python3 -c 'import sys,json;print(json.load(sys.stdin)["data"]["accessToken"])')

curl -s localhost:8080/api/v1/admin/models -H "Authorization: Bearer $AD"
curl -s 'localhost:8080/api/v1/admin/policies?partCode=DOOR&active=true' -H "Authorization: Bearer $AD"

# 정책 등록 → ready는 규칙으로 결정, active=false로 시작
curl -s -X POST localhost:8080/api/v1/admin/policies -H "Authorization: Bearer $AD" -H 'Content-Type: application/json' -d '{
  "modelVersion":"mock-door-swin-t-v1","calibratorVersion":"mock-cal-v1","policyVersion":"example-door-p2",
  "passThreshold":0.04,"validatedMin":0.02,"validatedMax":0.08,"metrics":{"sampleCount":100}}'

# 기준치 조정(새 버전 생성)·적용·중지
curl -s -X POST localhost:8080/api/v1/admin/policies/<policyId>/threshold -H "Authorization: Bearer $AD" \
  -H 'Content-Type: application/json' -d '{"passThreshold":0.03}'
curl -s -X POST localhost:8080/api/v1/admin/policies/<policyId>/activate -H "Authorization: Bearer $AD"
curl -s -X POST localhost:8080/api/v1/admin/policies/<policyId>/deactivate -H "Authorization: Bearer $AD"

# 검사 기록 CSV (이력과 같은 필터). mismatch=ANY면 AI와 작업자 판정이 엇갈린 확인 완료 건만 (#32)
curl -s 'localhost:8080/api/v1/admin/inspections/export?partCode=DOOR&mismatch=ANY' -H "Authorization: Bearer $AD" -o inspections.csv

# 후보 기준치 비교 (조회만, 계약 6.9.1). 예상 재확인 건수·재확인 라벨 포함
curl -s 'localhost:8080/api/v1/admin/policies/<policyId>/simulation?candidateThreshold=0.08' -H "Authorization: Bearer $AD"

# 표본 재확인 (계약 6.11, APP_RECHECK_ENABLED=true일 때). 목록·제출(WORKER, 화면 체류 시간 선택)·확인함(ADMIN, FAIL만)·요약
curl -s 'localhost:8080/api/v1/rechecks?status=DONE&result=FAIL&acknowledged=false' -H "Authorization: Bearer $AD"
curl -s -X POST localhost:8080/api/v1/inspections/<inspectionId>/recheck -H "Authorization: Bearer $WK" \
  -H 'Content-Type: application/json' -d '{"result":"FAIL","comment":"고정핀 들뜸","screenDwellMs":18250,"firstOpenedAt":"2026-11-19T10:02:11+09:00","openCount":2}'
curl -s -X POST localhost:8080/api/v1/admin/rechecks/<inspectionId>/acknowledge -H "Authorization: Bearer $AD" \
  -H 'Content-Type: application/json' -d '{"note":"라인 담당자에게 전달"}'
curl -s 'localhost:8080/api/v1/admin/rechecks/summary?from=2026-11-19T00:00:00%2B09:00&compareNearRate=0.5&compareMidRate=0.3&compareLowRate=0.1' -H "Authorization: Bearer $AD"

# 기기 토큰 등록·해제 (WORKER·ADMIN). 해제 경로의 [ ]는 인코딩 필수
curl -s -X POST localhost:8080/api/v1/notifications/devices -H "Authorization: Bearer $WK" \
  -H 'Content-Type: application/json' -d '{"token":"ExponentPushToken[abc]","platform":"IOS"}'
curl -s -X DELETE 'localhost:8080/api/v1/notifications/devices/ExponentPushToken%5Babc%5D' -H "Authorization: Bearer $WK"
```

점검 스크립트 (`scripts/`, Mock AI와 백엔드를 켠 상태에서 실행)

| 스크립트 | 용도 |
|---|---|
| `check-ai-connection.sh <AI 주소> <백엔드 공개 주소> [이미지]` | 실제 AI 연결 단계별 확인 (아래 "실제 AI 연결") |
| `e2e-flow.sh [백엔드 주소] [mock\|real]` | 정상·오류 전체 흐름. real은 정상 흐름만 실행하고 오류 흐름은 수동 명령 출력 |
| `measure-intake.py --mysql-container <컨테이너> --scenario <시나리오>` | 건수별 접수→완료 시간 |
| `demo-reset.sh` | **DB·저장소를 지우고** 시연 데이터 생성 (y 입력 후 진행, 백엔드는 끈 상태에서 실행) |

응답 헤더 `X-Trace-Id`와 서버 로그의 `[traceId]`가 같으면 추적 ID 연결이 정상이다. 분석 로그도 접수 요청과 같은 traceId로 남는다.

## 앱 연결

서버는 `server.address`를 지정하지 않아 모든 네트워크 주소(0.0.0.0)에서 듣는다. 앱에는 Mac 주소로 만든 기본 주소를 넣는다.

| | Tailscale (권장) | 같은 와이파이 |
|---|---|---|
| 조건 | Mac·iPhone이 같은 tailnet에 로그인 | Mac·iPhone이 같은 와이파이 (기기 간 통신을 막는 학교·공용 망은 불가) |
| Mac 주소 확인 | `tailscale ip -4` (100.x.x.x) | `ipconfig getifaddr en0` |
| 앱 기본 주소 | `http://<Mac 100.x>:8080/api/v1` | `http://<Mac 내부 IP>:8080/api/v1` |
| 백엔드 실행 | `PUBLIC_BASE_URL=http://<Mac 100.x>:8080 ./gradlew bootRun` | `PUBLIC_BASE_URL=http://<Mac 내부 IP>:8080 ./gradlew bootRun` |

- `PUBLIC_BASE_URL`은 이미지 주소의 앞부분이다. `localhost`로 두면 iPhone에서 이미지가 열리지 않는다. 앱과 AI 서버가 같은 값을 쓰므로 둘 다 연결할 때는 양쪽에서 접근되는 Tailscale 주소를 사용한다
- macOS 방화벽을 켠 경우: 시스템 설정 → 네트워크 → 방화벽 → 옵션에서 Java의 들어오는 연결을 허용
- iPhone 브라우저에서 `http://<주소>:8080/swagger-ui.html`이 열리면 네트워크는 정상이다
- Wi-Fi가 바뀌면 내부 IP도 바뀌므로 앱 주소와 `PUBLIC_BASE_URL`을 다시 맞춘다. Mac이 잠자기에 들어가면 연결이 끊긴다

## 실제 AI 연결

계약 v4 7장 규격의 실제 AI 서버로 바꾸는 방법. 모델 버전은 재학습 2회차 `door-swin-tiny-e02-28a2dd1cb40b-dev` (11/03, 이전 버전 e20은 비활성 유지. 시연 보정기·정책은 V7_1로 등록, 정책을 적용하지 않으면 분석 성공 건은 모두 REVIEW가 정상: GOOD은 `NO_ACTIVE_POLICY`, DEFECT는 `DEFECT_PREDICTED`. 정책 적용 후 AUTO_PASS는 위 "테스트 계정"의 e02 시연 설명 참고).

1. 활성 모델 전환. 검사항목당 active 모델은 1개(V5 제약)이므로 **끄는 문장을 먼저** 실행. Mock 모델의 예시 정책도 함께 중지 (그대로 두면 무결성 점검 I12에 걸림)
   ```sql
   UPDATE automation_policy SET active = FALSE WHERE policy_version = 'example-door-p1';
   UPDATE ai_model SET active = FALSE WHERE model_version = 'mock-door-swin-t-v1';
   UPDATE ai_model SET active = TRUE  WHERE model_version = 'door-swin-tiny-e02-28a2dd1cb40b-dev';
   ```
   Mock으로 되돌리기
   ```sql
   UPDATE ai_model SET active = FALSE WHERE model_version = 'door-swin-tiny-e02-28a2dd1cb40b-dev';
   UPDATE ai_model SET active = TRUE  WHERE model_version = 'mock-door-swin-t-v1';
   UPDATE automation_policy SET active = TRUE WHERE policy_version = 'example-door-p1';
   ```
2. 백엔드를 AI 서버 주소와 함께 실행. AI 서버가 원본 사진을 내려받으므로 `PUBLIC_BASE_URL`은 **AI 서버에서 접근 가능한 이 PC의 주소**. Tailscale이면 양쪽의 100.x 주소를 사용 (`tailscale ip -4`)
   ```bash
   APP_AI_BASEURL=http://<DGX 100.x>:<포트> PUBLIC_BASE_URL=http://<Mac 100.x>:8080 ./gradlew bootRun
   ```
   - 실행 타임아웃 `APP_AI_READTIMEOUTMS` 기본 20000 (11/09 시연용으로 10000에서 상향. 네트워크가 느리면 AI의 이미지 다운로드만 6\~9.5초)
   - 실제 AI에 `/internal/v1/models`가 없거나 형식이 다르면 `APP_AI_MODELCHECKENABLED=false` 추가 (아래 표)
   - 현재 값 (11/04): AI `http://100.81.8.101:8771`(DGX, 503 시험용은 8772), Mac `http://100.117.82.89:8080`, DB 포트 3307. IntelliJ에서는 실행 구성 환경변수에 `DB_PORT=3307;APP_AI_BASEURL=...;PUBLIC_BASE_URL=...`
   - AI는 허용된 출처의 이미지 주소만 받는다. `PUBLIC_BASE_URL`을 다른 포트·주소로 바꾸면 `422 IMAGE_ORIGIN_NOT_ALLOWED` → `AI_REQUEST_REJECTED`
   - **부품마다 AI 서버가 다를 때** (11/11 프레임·카울커버): `APP_AI_PARTBASEURLS_<부품코드>=<주소>`를 추가. `COWL_COVER`처럼 `_`가 든 코드도 그대로 쓰면 됨 (Spring이 키를 `cowl.cover`로 바꿔도 구분 기호를 무시하고 비교). 지정한 부품은 그 서버로, 나머지는 `APP_AI_BASEURL`로 추론 요청을 보내고, 모델 확인은 모든 서버의 `/internal/v1/models`를 합쳐 판단 (한 서버가 꺼져도 다른 서버 모델은 정상 판단)
     ```
     DB_PORT=3307;APP_AI_BASEURL=http://100.81.8.101:8771;APP_AI_PARTBASEURLS_FRAME=http://100.81.8.101:8774;APP_AI_PARTBASEURLS_COWL_COVER=http://100.81.8.101:8778;PUBLIC_BASE_URL=http://100.117.82.89:8080;APP_PUSH_ENABLED=true
     ```
   - 분석 스레드(`analysis-pool-size: 1`)는 부품 공통이라 도어·프레임 접수가 겹치면 차례로 처리
### 프레임 통합 모델 (11/11, V5_4)

- 모델 `frame-swin-tiny-unified-e08-2425d7e46572-dev`, 보정기 `frame-e08-temperature-5d4299808c3e-demo`, AI 서버 8774, 검사항목 `UNIFIED`(통합 불량, 임시 코드). seed에서 **active로 등록**
- 시연 정책 `frame-e08-demo-0367`: 기준치 3.67%, 검증 범위 3.00\~3.67% (평가 사진 정상 846/1,439 자동 통과, 불량 0/1,802). ready·비활성으로 등록되며 관리자 API로 적용
  ```bash
  curl -X POST $BE/api/v1/admin/policies/<policyId>/activate -H "Authorization: Bearer $AD"   # policyId는 GET /admin/policies?partCode=FRAME
  ```
- 카울커버 통합 모델 (11/11, V5_5): `cowl-cover-unified-swin-tiny-e08-458a07d46453-dev`, 보정기 `cowl-unified-e08-temperature-2d80fc926685-demo`, AI 서버 8778, 검사항목 `UNIFIED`. 시연 정책 `cowl-e08-demo-0163`: 기준치 1.63%, 검증 범위 1.00\~1.63% (사전 고정 기준을 평가 사진에 적용: 정상 109/1,250 자동 통과, 불량 0/1,281). 적용 방법은 프레임과 같음
- 보정기가 있는 실제 모델(프레임·카울커버)이라 GOOD이고 보정 확률이 3.67% 이하면 **실제 AI로 AUTO_PASS**, 넘으면 `ABOVE_THRESHOLD`, DEFECT는 `DEFECT_PREDICTED`(LayerCAM 생성)

3. 점검 스크립트로 확인
   ```bash
   scripts/check-ai-connection.sh http://<DGX 100.x>:<포트> http://<Mac 100.x>:8080 [이미지 파일]
   ```
   백엔드 응답 → AI `/internal/v1/models` → 사진 1장 접수 → 결과(reviewReason·gradcamStatus·inferenceTimeMs) 순서로 OK/실패와 원인 추정을 출력한다. AI에서 백엔드로 접근되는지는 Mac에서 확인할 수 없어 DGX에서 실행할 curl 명령을 함께 출력한다. 이미지를 주지 않으면 64x64 테스트 이미지를 쓰므로 실제 모델 확인에는 실제 부품 사진을 넣는다

모델 로드 확인 (`GET {AI}/internal/v1/models`, 실제 AI도 Mock과 같은 형식 확인 11/04. 해석 코드는 `ai/AiModelListParser` 한 곳)

| 결과 | 조건 | 접수·재검사 | `modelAvailable` |
|---|---|---|---|
| AVAILABLE | 목록에 있고 loadable=true | 정상 | true |
| NOT_LOADABLE | 목록에 없거나 loadable=false | 기록 없이 422 `MODEL_NOT_AVAILABLE` | false |
| UNKNOWN | 연결 실패·타임아웃·형식 오류·404 | 정상 접수, AI 오류면 분석 단계에서 FAILED | false |

| 설정 | 기본값 | 설명 |
|---|---|---|
| `app.ai.model-check-enabled` | true | false면 활성 모델이 있는 것만으로 AVAILABLE |
| `app.ai.model-check-ttl-seconds` | 30 | 조회 성공 결과 캐시 |
| `app.ai.model-check-failure-ttl-seconds` | 5 | 조회 실패 결과 캐시 |
| `app.ai.model-check-connect-timeout-ms`, `read-timeout-ms` | 2000, 2000 | 확인 전용 타임아웃 (분석용과 별개). Tailscale 지연이 최대 약 1초라 11/05에 500, 1000에서 올림. AI가 꺼져 있으면 접수가 최대 약 4초 늦어지고 실패 결과는 5초 캐시 |

- 실제 DEFECT 응답은 Grad-CAM base64가 약 1,546만 자(15.5MB)로 크다. AI 응답 파싱 문자열 한도는 `app.ai.max-response-string-chars`(기본 5,000만 자, Jackson 기본 2,000만 자)
- 실제 응답 원문 3종 회귀 테스트: `src/test/resources/ai-samples/` (15MB `02_DEFECT.json`은 저장소에 올리지 않음. 파일이 없으면 해당 테스트는 건너뜀)

## 시연 정책 (도어 Mock 0.92% ↔ 0.84%)

AI가 11/12 도어 e02 내부 평가를 다시 해 정한 시연 기준(기본 0.92%, 조정 하한 0.84%)을 보정기가 있는 Mock 모델로 재현한다. 내부 평가 1,159개 사진 그룹에서 0.92%는 정상 208/566·불량 0/593그룹, 0.84%는 정상 189/566·불량 0/593그룹이 자동 통과 (`metrics`에 기록). 독립 검증된 운영 정책이 아니다. 실제 e02도 11/17부터 시연 보정기(V7_1)와 정책 `door-e02-demo-0092`·`-0084`로 같은 순서를 실서버에서 재현한다 (점검표 F13).

1. Mock AI로 백엔드 실행 (`APP_AI_BASEURL=http://localhost:8090`), Mock 모델이 active인지 확인 (`GET /admin/models`)
2. ADMIN: `example-door-p1` 중지 → `example-door-demo-0092` 적용 (`POST /admin/policies/{id}/deactivate`, `/activate`)
3. Mock 시나리오 `GOOD_DEMO_0088`로 접수 (`PUT localhost:8090/mock/scenario`)

| 순서 | 동작 | 적용 정책 | 결과 |
|---|---|---|---|
| 1 | `GOOD_DEMO_0088` (보정 0.0088) 접수 | demo-0092 (0.0092) | AUTO_PASS (최종 PASS, SYSTEM) |
| 2 | 관리자 기준치 0.0084로 조정 `POST /admin/policies/{id}/threshold` `{"passThreshold":0.0084}` | 새 버전 `example-door-demo-0092-t1` 생성 (비활성). 적용 전 접수는 계속 AUTO_PASS | 범위 밖(예: 0.0083)은 `POLICY_THRESHOLD_OUT_OF_RANGE` |
| 3 | `-t1` 적용 후 같은 시나리오 접수 | demo-0092-t1 (0.0084) | REVIEW (ABOVE_THRESHOLD) |
| 4 | 원래 정책 `example-door-demo-0092` 다시 적용 후 접수 | demo-0092 (0.0092) | AUTO_PASS. 1·3번 기록은 0.0092·0.0084 그대로 |

통합 테스트 `PolicyIntegrationTest`의 "도어 시연 11/12 (V6_2)"가 위 순서를 그대로 확인한다. 카울커버 실서버 B 구간(1.63% → 1.00% → 복귀)과 같은 모양이다.
앱 Mock 화면(PR #24)은 0.84%에서 시작해 0.92%로 올리는 순서지만 같은 기준치·입력에서 같은 판정이 나온다. 11/09 값(`example-door-demo-30` 0.30, `GOOD_DEMO_ADJUST` 0.32 → 0.35)도 남아 있다.

이전 검사는 판정 당시 기준치(`pass_threshold_applied`)와 정책 버전을 그대로 유지한다. 실제 AI로 돌아갈 때는 시연 정책을 중지하고 README "실제 AI 연결" 전환 SQL을 다시 적용.

## 구조

```
auth/                로그인·재발급·로그아웃, JWT 필터, 401·403 공통 오류 응답
ai/                  AI 클라이언트, 요청·응답 형식, 응답 계약 검증, 모델 로드 확인
admin/               관리자 모델 조회, 정책 등록·조정·적용·중지·불량 기준·자동 불량 켜기, 후보 기준치 비교(PolicySimulation), 날짜별 이력(DailyHistory)
notification/        기기 토큰, Expo 푸시 발송
part/ monitoring/    부품 목록, 공정 모니터링
inspection/          접수(InspectionIntakeService), 비동기 분석(AnalysisDispatcher → InspectionAnalysisService),
                     정책 판정(PolicyEvaluator), 결과 저장(AnalysisResultWriter), 상세·이력 조회(InspectionQueryService·InspectionSpecs),
                     CSV 내보내기(InspectionExportService), 재검사·수동 판정, 일괄 FAIL, 판정 확인 요청·정정, 재시작 정리,
                     표본 재확인(RecheckSampler·RecheckSweeper·RecheckService·RecheckSummary)
storage/             로컬 이미지 저장, 서명된 만료 주소, 이미지 제공 API
config/              AppProperties(app.*), Security, 분석 스레드 풀, Swagger
common/              공통 응답·오류, traceId, 시각 변환
domain/              엔티티·리포지토리
resources/db/migration   V1 스키마, V2 부품, V3 인증, V4 모니터링·비동기·Grad-CAM, V5 무결성 제약(김남균),
                         V6 수동 판정, V7 도어 검사항목 UNIFIED, V8 표본 재확인, V9 재확인 공동시험 기록,
                         V10 재확인 CHECK 보강, V11 일괄 FAIL(batch_id), V12 판정 확인 요청, V13 자동 불량 정책, V14 자동 불량 검사
resources/db/seed-dev    개발용 계정·Mock 모델·예시 정책, 실제 DOOR 모델(비활성), 프레임·카울커버 모델과 시연 정책,
                         도어 시연 정책(비활성), 도어 e02 시연 보정기·정책(V7_1, 비활성)
mock-ai/             Mock AI 추론 서버 (FastAPI)
scripts/             연결 점검·전체 흐름·측정·시연 데이터
```

## 미확정(TBD) 값 위치

모두 `application.yml`의 `app.*`에 있으며 코드 수정 없이 바꿀 수 있다.

| 설정 | TBD |
|---|---|
| `app.upload.*` 허용 형식·용량·최소 해상도 | TBD-08 |
| `app.ai.base-url`, `part-base-urls`(부품별 AI 서버), `read-timeout-ms`, `retry-count` | TBD-01 |
| `app.storage.type`(local), `public-base-url` | TBD-01 |
| `app.auth.login-lock-threshold` | TBD-10 |
| `app.policy.min-sample-count` | TBD-03 |
| `app.push.enabled`, `expo-url` | TBD-14 |
| `app.recheck.*` 사용 여부(기본 false)·구간 경계(0.8·0.4)·비율(1.0·0.3·0.1)·시험 이름 | TBD-16 공동시험값 (11/18 김도현 합의, 장기 적용값은 시험 후). 판정 당시 규칙을 검사에 남기므로 값을 바꿔도 이미 판정된 건의 결정은 바뀌지 않음 |
| `app.inspection.analysis-pool-size` | 11/04 실측으로 1 (실제 AI가 한 건씩 처리). 처리량이 더 필요하면 재측정 |
| 검사항목 코드 `UNIFIED` (세 부품 공통, 도어는 V7에서 `SCRATCH` → `UNIFIED`) | TBD-04 확정 11/17 |

## 문제 해결

- `Public Key Retrieval is not allowed` 오류: 데이터소스 URL 끝에 `&allowPublicKeyRetrieval=true` 추가 (로컬 개발에서만)
- Flyway 체크섬 오류: 이미 적용된 마이그레이션 파일을 수정한 경우. 개발 중이면 `docker compose down -v`로 DB 볼륨을 지우고 다시 실행
- 분석이 계속 ANALYZING: Mock AI 서버가 켜져 있는지, `app.ai.base-url` 확인. 서버를 재시작하면 ANALYZING 건은 FAILED로 정리됨
- Mock AI가 이미지를 못 읽음(422 → FAILED `AI_REQUEST_REJECTED`): `app.storage.public-base-url`이 Mock AI에서 접근 가능한 주소인지 확인
- 로그인 423 `AUTH_ACCOUNT_LOCKED` (비밀번호 5회 실패): ADMIN 토큰으로 `POST /api/v1/admin/users/{loginId}/unlock` (Swagger 관리자 탭). 관리자 계정이 잠겼으면 DB에서 `UPDATE users SET locked = FALSE, failed_login_count = 0 WHERE login_id = 'admin01';`
- 분석이 10초 넘게 걸리거나 FAILED `AI_SERVER_TIMEOUT`: AI가 이 PC에서 사진을 내려받는 시간이 대부분. 이 PC의 **업로드** 속도와 Tailscale 연결을 먼저 확인 (11/09 실효 1.4Mbps에서 DEFECT 타임아웃). 실행 타임아웃은 20초
