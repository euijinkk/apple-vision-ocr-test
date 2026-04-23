# OCR 테스트 결과 보고서

## 개요

이 프로젝트는 iPhone 스크린타임 스크린샷에서 요약 카드의 총 사용시간을 추출하는 OCR 규칙의 초기 가능성을 검증하기 위한 실험이다.  
현재 실험 환경은 macOS의 Apple Vision 기반 CLI이며, 최종 목표는 iPhone에서 동일한 규칙을 재현하는 것이다.

현재 규칙의 목표는 다음과 같다.

- `어제` 또는 `Yesterday` 화면이면 요약 카드의 총 사용시간을 추출한다.
- `오늘` 또는 `Today` 화면이면 명시적으로 reject 한다.
- 요약 카드 날짜가 없으면 `summary_date_missing`으로 reject 한다.

## 테스트 방법

### 사용한 방식

- OCR 엔진: Apple Vision
- 실행 환경: macOS CLI
- 판정 방식: Swift 규칙 기반 추출
- 데이터 방식: fixture 이미지 + expected result 비교

### 현재 추출 규칙

1. `스크린 타임` 또는 `Screen Time` 앵커를 찾는다.
2. 요약 카드의 큰 사용시간 텍스트를 먼저 찾는다.
3. 그 사용시간 바로 위의 날짜 텍스트만 summary date로 인정한다.
4. summary date가 `어제` 또는 `Yesterday`면 성공한다.
5. summary date가 있는데 `오늘` 또는 `Today`면 `date_not_yesterday`로 실패한다.
6. summary date가 없으면 `summary_date_missing`으로 실패한다.

### 테스트 데이터

- fixture: [fixtures](/Users/euijinkk/Desktop/projects/second-brain/dev/ocr/test-project/fixtures)
- 결과 파일: [results](/Users/euijinkk/Desktop/projects/second-brain/dev/ocr/test-project/results)

검증 대상은 총 5개 fixture다.

| image_id | ui_profile | locale | expected_status | expected result |
| --- | --- | --- | --- | --- |
| `legacy_ko.png` | `legacy` | `ko` | `ok` | `어제, 4월 22일` / `4시간 2분` |
| `legacy_en.png` | `legacy` | `en` | `ok` | `Yesterday, April 22` / `4h 2m` |
| `ios26_ko.png` | `liquid-glass` | `ko` | `ok` | `어제, 4월 22일` / `15시간 2분` |
| `legacy_en_today.png` | `legacy` | `en` | `reject` | `date_not_yesterday` |
| `ios26_ko_today.png` | `liquid-glass` | `ko` | `reject` | `summary_date_missing` |

각 fixture는 `--repeat 5`로 반복 실행했다.

## 테스트 결과

### 정확도

- 총 5개 fixture 모두 기대 결과와 일치했다.
- 각 fixture를 5회씩 반복 실행한 결과, 총 25회 실행 모두 기대 결과와 일치했다.
- 즉 현재 데이터셋 기준으로는 `25/25` exact match다.

### 케이스별 결과

| image_id | 결과 |
| --- | --- |
| `legacy_ko.png` | 5회 모두 `어제, 4월 22일` / `4시간 2분` |
| `legacy_en.png` | 5회 모두 `Yesterday, April 22` / `4h 2m` |
| `ios26_ko.png` | 5회 모두 `어제, 4월 22일` / `15시간 2분` |
| `legacy_en_today.png` | 5회 모두 `date_not_yesterday` |
| `ios26_ko_today.png` | 5회 모두 `summary_date_missing` |

### 속도

관찰된 패턴은 모든 fixture에서 유사했다.

- 첫 실행은 대략 `0.67s ~ 0.83s`
- 이후 warm run은 대체로 `0.19s ~ 0.31s`
- 일부 reject 케이스에서 `0.50s` 수준의 단발성 느린 실행이 있었다

현재 결과만 보면:

- 첫 실행 비용은 분명히 존재한다
- 하지만 반복 실행 기준으로는 대부분 `0.2초대`에 수렴한다
- 적어도 macOS 실험 환경에서는 단일 이미지 처리 시간이 충분히 실용적이다

## 과정에서 확인한 점

### 1. OCR 자체보다 선택 로직이 더 중요했다

이 문제는 “글자를 읽을 수 있느냐”보다 “읽은 값 중 어떤 값을 정답으로 고르느냐”가 더 중요했다.  
예를 들어 앱 리스트의 시간이나 화면 하단의 문구를 잘못 선택하면 OCR 자체가 잘 동작해도 최종 결과는 틀린다.

### 2. 날짜 판단은 아무 텍스트로 하면 안 됐다

초기에는 화면 어디에 있는 `오늘` 또는 `Today`도 날짜 판단 근거로 잡힐 수 있었다.  
이 방식은 `오늘 오후 10:34에 업데이트됨` 같은 상태 문구를 날짜로 오인하게 만들었다.

이를 수정해:

- 먼저 요약 카드의 큰 사용시간을 찾고
- 그 바로 위 날짜만 summary date로 인정하도록 바꾸었다

그 결과 `ios26_ko_today.png`는 `date_not_yesterday`가 아니라 `summary_date_missing`으로 더 정확하게 해석되게 되었다.

### 3. UI 세대 차이는 있지만 같은 규칙 축으로 대응 가능했다

- `legacy + ko`
- `legacy + en`
- `liquid-glass + ko`

이 3개 성공 케이스가 모두 같은 기본 전략 안에서 처리되었다.  
즉 현재까지는 완전히 다른 OCR 파이프라인을 따로 만들 필요는 없었다.

## 시사점

### 1. MVP 가능성은 충분히 있다

현재 fixture 기준으로는:

- 구 UI와 신 UI를 일부 커버했고
- 한국어와 영어를 일부 커버했고
- reject 케이스도 최소 2개 확보했다

따라서 “어제 화면의 총 사용시간 추출”이라는 좁은 범위에서는 MVP 가능성이 높다.

### 2. 실패를 명시적으로 분리한 것이 중요하다

현재는 성공만 보는 것이 아니라 아래 실패를 구분한다.

- `date_not_yesterday`
- `summary_date_missing`

이렇게 해야 실제 서비스에서 “틀린 성공” 대신 “의미 있는 실패”를 반환할 수 있다.

### 3. macOS는 빠른 실험 환경으로 매우 유효하다

규칙을 바꾸고 fixture 전체를 반복 실행하는 루프는 macOS에서 매우 빠르게 돌릴 수 있었다.  
따라서 로직 설계와 반례 대응은 계속 macOS에서 진행하는 것이 효율적이다.

## 한계점

### 1. 데이터셋이 아직 매우 작다

현재 fixture는 5개뿐이다.  
`25/25`는 고무적이지만, 일반화 성능을 말하기에는 표본이 너무 적다.

### 2. 아직 iPhone 실기기 성능을 검증하지 않았다

현재 결과는 macOS Apple Vision 기준이다.  
macOS와 iPhone은 같은 Vision 계열 API를 사용하지만, 속도와 체감 성능이 동일하다고 보장할 수 없다.

### 3. locale / ui_profile 축이 아직 완전히 닫히지 않았다

아직 남은 주요 축:

- `liquid-glass + en`

추가 가능 축:

- `ja`

### 4. 배치 평가 러너가 아직 없다

현재는 fixture별 결과 JSON은 저장하고 있지만, `expected.json` 전체를 자동 비교해 성공률과 실패 통계를 내는 러너는 아직 없다.

## 현재 결론

현재까지의 결과만 보면, 이 OCR 규칙은 **작은 범위의 Screen Time 요약 추출 문제에는 충분히 유망하다.**  
특히 “어제 화면만 성공으로 인정”하는 제한을 두면, 성공/실패 판정이 비교적 안정적으로 동작한다.

다만 아직은 **MVP 후보**이지 **일반화된 완성본**은 아니다.  
다음 단계의 핵심은 두 가지다.

1. `liquid-glass + en` fixture 추가
2. iPhone 실기기에서 같은 fixture를 돌려 정확도와 속도를 다시 측정

## 다음 단계

1. `liquid-glass + en` 케이스 추가
2. `expected.json` 전체 자동 비교 러너 구현
3. React Native 테스트 샌드박스 + iOS native Apple Vision bridge 구축
4. iPhone 실기기에서 fixture 전체 재검증
