# 승무원 캐릭터 원화 (CC-001)

- 제작: ChatGPT 로그인 Codex CLI 내장 이미지 생성 (OpenAI), 1024x1536 → 저장소에는 JPG(품질 88)
- `Sketch/*_v01.jpg`: 1차 시안 (전원 비에 젖고 더러움)
- `Final/*_v02_Final.jpg`: 2차 시안, **확정본 (2026-12-12 사용자 확정)**. 아웃브레이크 초기 설정으로 더러움 3단계
  - 깨끗함: 01, 04, 07, 08, 11, 15, 17
  - 약간 더러움: 02, 03, 06, 09, 12, 13, 16, 20
  - 더러움(조금 젖고 진흙): 05, 10, 14, 18, 19
- 무장 배분: 권총 8 · 소총 6 · 산탄총 6

v01 공통 프롬프트 (각 캐릭터 프롬프트 앞에 붙임):
Photorealistic character concept art, full body, front three-quarter view, standing on a plain neutral grey studio background, soft cinematic lighting, game character design reference. An ordinary British civilian who is fleeing in a hurry during a zombie outbreak in Dorset, England; they have just helped steal a WWII Tiger tank from a tank museum. Contemporary everyday clothing that is dirty, torn and rain-soaked, light scratches, tense and exhausted expression, small makeshift gear. Realistic weapon handling. No text, no logos, no gore.

v02 공통 프롬프트 (뒤에 더러움 단계 문장 + 캐릭터 프롬프트):
Photorealistic character concept art, full body, front three-quarter view, standing on a plain neutral grey studio background, soft cinematic lighting, game character design reference. An ordinary British civilian in the first hours of a zombie outbreak in Dorset, England, fleeing in a hurry; they have just helped steal a WWII Tiger tank from a tank museum. Contemporary everyday clothing. Tense, alert expression. Realistic weapon handling. No text, no logos, no gore.
- 깨끗함: Condition: clothes clean, dry and neat, hair mostly tidy, no mud, no rain, only slightly dishevelled from running.
- 약간 더러움: Condition: mostly clean and dry, a little dust on trousers and shoes, one small scuff or tear, slightly messy hair.
- 더러움: Condition: moderately dirty, damp from light rain, some mud splashes on lower legs and sleeves, a few small tears, but not soaked or filthy.

| # | 파일 접두어 | 이름 | 나이 | 배경 | 무장 | 캐릭터 프롬프트 |
|---|---|---|---|---|---|---|
| 01 | CC_MaggieHollis_Crew01 | 매기 홀리스 | 62 | 전차 박물관 자원봉사 해설사. 티거를 누구보다 잘 안다 | 권총 (웨블리 리볼버, 전시품) | 62-year-old woman, retired museum volunteer guide, grey bob haircut, reading glasses on a cord, knitted cardigan over a blouse, lanyard with blank ID card, sensible shoes, holding an old Webley revolver |
| 02 | CC_DanielOkafor_Crew02 | 대니얼 오카포 | 34 | 시내버스 기사. 마지막 운행 중 승객을 잃었다 | 산탄총 (펌프액션) | 34-year-old Black British man, bus driver, short hair, high-visibility vest over a pale blue uniform shirt, black trousers, holding a pump-action shotgun |
| 03 | CC_TomWhitcombe_Crew03 | 톰 윗컴 | 19 | 대학 신입생. 군 기지에서 소총을 주웠다 | 소총 (L85A2) | 19-year-old young white man, university student, messy hair, grey hoodie under an open rain jacket, jeans, trainers, overstuffed backpack, awkwardly holding a British L85A2 assault rifle |
| 04 | CC_PriyaNair_Crew04 | 프리야 나이르 | 29 | 응급실 간호사. 병원이 무너지는 걸 봤다 | 권총 (글록 17) | 29-year-old British Indian woman, A&E nurse, hair tied back, navy hospital scrubs with a stained apron, fob watch, trainers, small medical bag, holding a Glock 17 pistol |
| 05 | CC_GarethPryce_Crew05 | 개러스 프라이스 | 51 | 도싯 농부. 원래 총을 다루던 사람 | 산탄총 (수평 쌍대) | 51-year-old weathered white man, Dorset farmer, stubble, flat cap, waxed green jacket, wellington boots, cartridge belt, holding a side-by-side double-barrel shotgun |
| 06 | CC_SophieTurner_Crew06 | 소피 터너 | 24 | 카페 바리스타. 앞치마도 못 벗고 도망쳤다 | 산탄총 (펌프액션) | 24-year-old white woman, barista, dyed short hair, nose ring, black t-shirt with a brown work apron, black jeans, worn sneakers, holding a pump-action shotgun |
| 07 | CC_ArthurBell_Crew07 | 아서 벨 | 70 | 왕립기갑군단 퇴역 전차 조종수. 다시 전차에 오른다 | 권총 (브라우닝 하이파워) | 70-year-old white man, retired army tank driver veteran, thin white hair, tweed jacket with a regimental tie, beret folded in pocket, walking-stick-straight posture, holding a Browning Hi-Power pistol |
| 08 | CC_LeahMorgan_Crew08 | 리아 모건 | 38 | 회사원이자 엄마. 아이에게 돌아가는 게 목표 | 권총 (글록 19) | 38-year-old white woman, office worker and mother, shoulder-length brown hair, torn navy blazer, white blouse, trousers, one shoe swapped for a trainer, phone in hand, holding a Glock 19 pistol |
| 09 | CC_KenjiWatanabe_Crew09 | 켄지 와타나베 | 45 | 일본인 관광객·사진가. 박물관 견학 중이었다 | 소총 (볼트액션 사냥총) | 45-year-old Japanese man, tourist and photographer, short black hair, outdoor technical jacket, cargo trousers, DSLR camera strap across chest, holding a bolt-action hunting rifle |
| 10 | CC_CallumReid_Crew10 | 캘럼 리드 | 27 | 자동차 정비공. 엔진을 살릴 수 있는 사람 | 산탄총 (상하 쌍대) | 27-year-old Scottish white man, mechanic, ginger beard, oil-stained dark blue overalls tied at the waist, grey t-shirt, tool belt with spanners, holding an over-under shotgun |
| 11 | CC_FatimaHaddad_Crew11 | 파티마 하다드 | 33 | 약사. 약국의 약을 가방 가득 챙겼다 | 권총 (SIG P226) | 33-year-old British Arab woman, pharmacist, dark headscarf, white pharmacist coat over a long cardigan, crossbody bag full of medicine, holding a SIG P226 pistol |
| 12 | CC_OwenDavies_Crew12 | 오언 데이비스 | 22 | 음식 배달 라이더. 길을 가장 잘 안다 | 권총 (발터 P99) | 22-year-old Welsh white man, food delivery rider, cycling helmet, bright windbreaker, cycling gloves, large insulated delivery backpack, holding a Walther P99 pistol |
| 13 | CC_EleanorShaw_Crew13 | 엘리너 쇼 | 41 | 경찰 민간 보조요원. 순찰차에서 카빈을 챙겼다 | 소총 (G36 카빈) | 41-year-old Black British woman, police community support officer, braided hair tied back, hi-vis police-style jacket without text, stab vest, radio, holding a Heckler and Koch G36 carbine |
| 14 | CC_MarcusGreen_Crew14 | 마커스 그린 | 30 | 헬스 트레이너. 힘으로 문을 연다 | 산탄총 (펌프액션) | 30-year-old muscular mixed-race man, personal trainer, shaved head, black tracksuit jacket over a tank top, gym bag, holding a pump-action shotgun |
| 15 | CC_RosaDelgado_Crew15 | 로사 델가도 | 36 | 식당 셰프. 칼도 총도 다룬다 | 권총 (베레타 92) | 36-year-old Spanish woman, restaurant chef, dark hair in a bun, white chef jacket with sleeves rolled up, checked trousers, kitchen knife in belt, holding a Beretta 92 pistol |
| 16 | CC_IanFletcher_Crew16 | 이언 플레처 | 55 | 학교 관리인. 열쇠 꾸러미로 모든 문을 연다 | 소총 (.22 볼트액션) | 55-year-old balding white man, school caretaker, grey work fleece, work trousers, big ring of keys on belt, holding a .22 bolt-action rifle |
| 17 | CC_ChloeBennett_Crew17 | 클로이 베넷 | 26 | 박물관 기념품점 직원. 탈취 계획을 처음 제안했다 | 소총 (L85A2) | 26-year-old white woman, museum gift shop staff, ponytail, plain dark green staff polo shirt without logo, jeans, walkie-talkie, holding a British L85A2 assault rifle |
| 18 | CC_VictorNovak_Crew18 | 빅토르 노바크 | 48 | 폴란드인 화물차 기사. 대형 차량 운전 경험 | 산탄총 (펌프액션) | 48-year-old Polish white man, lorry driver, stocky, short grey beard, checked flannel shirt, padded gilet, work boots, holding a pump-action shotgun |
| 19 | CC_HannahPrice_Crew19 | 해나 프라이스 | 31 | 수의사. 침착한 저격 담당 | 소총 (스코프 사냥총) | 31-year-old white woman, veterinarian, auburn hair in a braid, green vet scrubs under a quilted jacket, stethoscope around neck, holding a scoped bolt-action hunting rifle |
| 20 | CC_DavidAshby_Crew20 | 데이비드 애슈비 목사 | 58 | 마을 교회 목사. 일행의 정신적 지주 | 권총 (리볼버) | 58-year-old white man, Church of England vicar, grey hair, black clerical shirt with white collar, dark coat, small worn bible in pocket, holding a revolver |
