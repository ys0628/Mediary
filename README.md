# Mediary : OCR과 바코드 인식 기반의 사용자 맞춤형 복약 안내 및 관리 서비스

## 작업 규칙
- 작업 전 main에서 `git pull`
- 작업은 브랜치(`app/기능이름`, `server/기능이름`)에서 진행
- 작업 후: `git add .` → `git commit` → `git push`
- 완료되면 Pull Request로 main에 합치기
- 인증키(`.env`)는 절대 올리지 않기

## 신규 패키지 추가 필요 시
- 사전에 공유
- 1명이 `app/`폴더 이동 후 `flutter pub add <패키지명>`으로 설치, `git add .` → `git commit` → `git push`
- 나머지: `git pull`, `app/`폴더에서 `flutter pub get`

## 폴더 구조
- app/: Flutter 앱
- server/: Express 서버 (예정)
