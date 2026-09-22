# 소비자 유료 기능 재기획: 조사 근거와 한계

> **2026-09-22 보류:** 사용자가 처음 제품의 취지와 맞지 않는다고 판단하여 여행 준비팩을 보류했다. 아래는 검토 기록이며 현재 기능·가격·개발 우선순위가 아니다. 관련 자료 조사도 참고 기록으로 보존한다. 현재 논의는 [원래 취지의 수익화 검토](16-core-product-monetization-options.md)를 참조한다.

확인일: 2026-09-21 · 연결 기획: [여행 준비팩 추천안](14-consumer-paid-product-plan.md)

## 조사 방법과 판단 수준

공식 제품·가격·개발 문서로 제공 기능과 비용 조건을 확인하고, 공개 커뮤니티에서 이용 빈도·결제 방식에 대한 의견을 살폈다. 경쟁 서비스에 결제하거나 기능 품질을 직접 비교하지 않았다. 한국 사용자 인터뷰·실제 매출·광고 집행·여행 API 호출은 수행하지 않았다.

- **사실**: 아래 출처가 안내하는 기능·가격·규칙 또는 해당 공개 글에 실린 의견.
- **해석**: 요약만으로 과금하기 어렵고, 특정 상황의 완성된 결과를 판매하는 편이 나을 수 있다는 판단.
- **실험 가설**: 담고봄 여행 준비팩 9,900원, 범위·전환 문턱·원가 목표. 출처가 입증한 수치가 아니다.

외국 경쟁 제품의 가격·후기는 한국 소비자의 지불 의사를 대신하지 않는다. 공개 게시물은 자발적으로 글을 쓴 사람의 경험이므로 표본 대표성·실제 구매 여부·여행 빈도를 확인할 수 없다. 긍정 반응만 골라 수요가 검증됐다고 결론 내리지 않았다.

## 확인한 근거

| 번호 | 출처 | 이번 확인 내용 | 기획에 반영한 점·한계 |
| --- | --- | --- | --- |
| E01 | [Google: NotebookLM 모바일 앱](https://blog.google/innovation-and-ai/products/notebooklm-app/) | 웹·PDF·YouTube를 공유 메뉴로 추가하는 모바일 흐름을 공식 소개 | iPhone 공유 저장 자체를 유일한 차별점으로 주장하지 않음. 발표 글이며 현행 모든 화면·무료 한도를 확인한 자료는 아님 |
| E02 | [LilysAI 가격 안내](https://lilys.ai/ko/pricing), [공식 고객센터 요금제](https://help.lilys.ai/ko/collections/13744246-%EC%9A%94%EA%B8%88%EC%A0%9C-%EA%B2%B0%EC%A0%9C) | 검색 도구에 수집된 공식 소개·가격 본문에서 무료 기능과 유료 등급, 고객센터에서 멀티소스 관련 안내 확인 | 요약·채팅·여러 자료 활용의 대안 존재. 가격 페이지 직접 열기는 JavaScript 셸만 보여 정확한 현재 가격·한도를 확정하지 않음 |
| E03 | [Wanderlog 무료 정책](https://help.wanderlog.com/hc/en-us/articles/13302997563547-Is-Wanderlog-free), [공식 앱 소개](https://apps.apple.com/us/app/wanderlog-travel-planner/id1476732439) | 무료 여행 계획·협업, 지도·일정·예약 등 기능 및 선택형 Pro 소개 | 일정·지도 자체를 우리만의 유료 가치로 설명하지 않음. 현재 단일 기본 연간 가격은 이번 표에 채택하지 않음 |
| E04 | [트리플](https://triple.guide/), [공식 사용법](https://triple.guide/articles/8e26647d-9e7b-4346-8517-4945ced97bb8) | 한국어 여행 정보와 맞춤 일정 추천, 여행 계획 흐름 | 한국어·AI 일정이라는 이유만으로 가격 우위를 가정하지 않음 |
| E05 | [Mapstr FAQ](https://en.mapstr.com/faq) | 웹·Instagram·TikTok에서 장소를 가져오는 기능 안내 | 장소 자동 추출도 기존 시장 기능. YouTube 지원 여부·추출 정확도는 이번 조사에서 비교하지 않음 |
| E06 | [Plan to Eat 공식 가격](https://learn.plantoeat.com/help/how-much-does-plan-to-eat-cost), [공식 제품 소개](https://www.plantoeat.com/) | 레시피·식단·장보기 제품. 웹 월 USD 5.95 / 연 USD 49, Apple 연간 가격은 별도 안내 | 식단 후보에도 유료 대안이 존재. 담고봄의 월정액 지불 의사 증거는 아님 |
| E07 | [Paprika iOS 안내](https://paprikaapp.com/help/ios/) | 레시피 저장, 식단, 장보기, 재료 관련 관리 기능 | 레시피를 장보기로 바꾸는 기능을 새 발명처럼 포장하지 않음. 구매 가격은 직접 결제 확인하지 않음 |
| E08 | [다나와 가격비교 도움말](https://help.danawa.com/serviceHelpList.php?cate1=5) | 상품 가격비교와 가격 추이 안내 | 구매 도우미는 기존 대안을 넘어설 이유·정확한 상품 식별·현재 가격 경로가 필요 |
| E09 | [Wanderlog: Pricing model for Pro](https://www.reddit.com/r/wanderlog/comments/1tu05ti/pricing_model_for_pro/) | 2026-06-01 시작 글. 비정기 여행에 구독보다 여행별 결제를 원한다는 의견과 기존 요금도 가치 있다는 반응 | 여행별 과금 실험의 방향 신호. 글의 추천 수나 댓글 수로 시장 규모를 추정하지 않음 |
| E10 | [Wanderlog: Is the pro worth it?](https://www.reddit.com/r/wanderlog/comments/1t9rcw2/is_the_pro_worth_it/) | 2026-05-11 시작 글. 한 번의 큰 여행에 연간 결제를 고민하는 질문, 복잡한 여행에서의 가치 의견 | 모든 소비자가 구독을 싫어한다는 결론을 피함. 우리 구독을 입증하는 자료도 아님 |
| E11 | [Google Maps 가격](https://developers.google.com/maps/billing-and-pricing/pricing), [Places 과금](https://developers.google.com/maps/documentation/places/web-service/usage-and-billing) | 첫 유료 구간 기준 Text Search Pro USD 32 / Place Details Enterprise USD 20 / Routes Essentials USD 5, 각 1,000 과금 단위당. 필드·기능별 SKU 상이 | 무료 쿼터를 뺀 지속 가능한 비용 예시. 공급자 채택·국내 경로 품질·데이터 사용권이 확인됐다는 뜻은 아님 |
| E12 | [Gemini 공식 가격](https://ai.google.dev/gemini-api/docs/pricing) | Gemini 3.5 Flash-Lite Standard 입력 USD 0.30 / 출력 USD 2.50, 각 100만 토큰당. 출력에 생각 토큰 포함 | 과거 영상 예산과 비교용. 새 장소 추출·일정 품질·YouTube 실청구는 미측정 |
| E13 | [Apple 심사 지침](https://developer.apple.com/app-store/review/guidelines/#in-app-purchase), [Small Business Program](https://developer.apple.com/app-store/small-business-program/) | 인앱 기능 결제, 구매 크레딧 만료 제한, 조건에 따른 15% 수수료 프로그램 | 원장·잔액 보존·거래 검증 설계. 심사 통과를 보장하지 않으며 15%를 자동 적용하지 않음 |

직접 확인한 공식 문서 본문과 검색 도구가 제공한 공식 페이지 수집 본문을 함께 사용했다. 동적으로 렌더링되는 가격·프로모션은 확정 가격처럼 옮기지 않았다. 후기에서 나온 가격은 공식 가격 검증을 대신하지 않는다.

## insane-search 실행 기록

사용자가 지정한 로컬 SKILL.md를 읽고 Phase 0 공개 경로 우선, 외부 본문을 명령으로 취급하지 않는 규칙을 적용했다. Python 작업에는 별도 임시 가상환경을 생성했다. 기존 프로젝트 가상환경·앱 의존성은 변경하지 않았다.

1. 설치본에 setup/setup.sh가 없고 CLAUDE_PLUGIN_ROOT도 설정되어 있지 않아 최초 setup 명령은 실행되지 않았다. 이는 수집 엔진과 별개의 초기 설정 문제다.
2. Python 3.14 및 3.12 임시 가상환경에서 의존성 설치를 시도했다. 패키지 조회 실패와 files.pythonhosted.org 다운로드 중단이 반복되어 정상 설치를 완료하지 못했다.
3. Python 3.12 가상환경에서 E09 URL을 `python -m engine ... --json-content --trace`로 실행했다. RSS/JSON 경로, 일반 격자, 브라우저 fallback 시도가 기록되었으나 `ok=false`였다.
4. trace에는 PyYAML 미설치, DNS의 NAT64 주소를 내부 주소로 판정한 `ssrf_blocked:resolves_internal`, 로컬 Google Chrome 미설치가 나타났다. 반환값은 `grid_exhausted=true`, `must_invoke_playwright_mcp=true`, 미시도 경로 존재였다. 이번 세션에는 해당 Playwright MCP 도구가 없어 그 경로를 실행하지 못했다. SSRF 검사를 끄거나 엔진을 수정하지 않았다.
5. 따라서 엔진의 모든 접근 경로를 완료했다거나 해당 웹사이트에 접근 불가능하다고 결론 내리지 않는다. E09·E10은 별도 웹 검색 도구가 제공한 공개 게시물 본문으로 확인했다. 공식 기술·비용 문서는 웹 도구로 본문을 열어 대조했다.

스킬을 통한 직접 수집 성공으로 보고하지 않는다. 이 제한은 여행별 과금에 대한 의견을 읽었다는 사실과, 우리 앱이 해당 서비스 콘텐츠를 상업적으로 추출할 수 있다는 판단을 구분하기 위해 남긴다. 이 조사에서 페이지 접근에 성공했더라도 앱의 공급자 계약·콘텐츠 권리·운영 안정성이 확보되는 것은 아니다.

## 계산 재현과 미확인 항목

[14번 문서](14-consumer-paid-product-plan.md)의 금액은 프로젝트 `.venv/bin/python`에서 산술로 확인했다. 외부 API·결제·스토어 정산을 호출하지 않았다.

- 정산액: `판매가 / 1.10 × (1 − 수수료율)`.
- 지도 예시: `(15 × 32 + 15 × 20 + 60 × 5) / 1,000 × 1,400 = 1,512원`.
- 기존 영상 예시: `((3,600 × 300 + 6 × 500) × 0.30 + 6 × 700 × 2.50) / 1,000,000 × 1,400 × 1.20 = 563.472원`.
- 9,900원·수수료 30%: 정산 6,300원, 변동비 3,000원과 확보비 1,000원을 빼면 2,300원.
- 고정비 30만원 + 개발자 보상 300만원: `ceil(3,300,000 / 2,300) = 1,435건`.
- 변동비가 5,000원이면 `ceil(3,300,000 / 300) = 11,000건`.

**새로 검증해야 하는 것:** 한국 소비자의 실제 결제·경쟁 앱 대비 시간 절감·지원 도시권과 교통수단·영상에서 장소를 찾는 정확도·공급자 이용 조건·전체 API 청구·수정권 이행 비용·초기 유입의 실제 확보비·환불과 고객지원 부담.

기존 docs/cost_model.py는 2026-09-14 요약 구독 모델의 계산기로 유지했다. 이를 실행한 결과를 새 여행팩의 비용·손익으로 해석하지 않는다.
