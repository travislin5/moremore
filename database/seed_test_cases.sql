-- =========================================================
-- Senior Course Platform - Rich Test & Edge-Case Seed Data
-- Idempotent (INSERT IGNORE). Safe to run alongside real data.
-- Requires Migration 015 (courses.is_featured) applied first.
-- All times are UTC (e.g. 01:30 UTC = 09:30 Asia/Taipei).
-- =========================================================

SET NAMES utf8mb4;
SET time_zone = '+00:00';

-- 1. Extra sample senior users (so Admin rosters match enrolled_count)
INSERT IGNORE INTO users (
    id, email, display_name, first_name, last_name,
    phone_number, role, signup_method
) VALUES
('00000000-0000-4000-8000-000000000001', 'admin@seniorcourse.local', '樂齡學堂管理員', '管理員', '樂齡', '02-2345-6789', 'vendor_admin', 'dev'),
('00000000-0000-4000-8000-000000000002', 'mei.lin@seniorcourse.local', '林美華', '美華', '林', '0912-345-678', 'user', 'dev'),
('00000000-0000-4000-8000-000000000003', 'da.chen@seniorcourse.local', '陳大明', '大明', '陳', '0922-111-222', 'user', 'dev'),
('00000000-0000-4000-8000-000000000004', 'shu.wang@seniorcourse.local', '王淑芬', '淑芬', '王', '0933-888-999', 'user', 'dev'),
('00000000-0000-4000-8000-000000000005', 'test.senior5@seniorcourse.local', '張建華', '建華', '張', '0955-000-005', 'user', 'dev'),
('00000000-0000-4000-8000-000000000006', 'test.senior6@seniorcourse.local', '劉麗娟', '麗娟', '劉', '0955-000-006', 'user', 'dev'),
('00000000-0000-4000-8000-000000000007', 'test.senior7@seniorcourse.local', '黃國強', '國強', '黃', '0955-000-007', 'user', 'dev'),
('00000000-0000-4000-8000-000000000008', 'test.senior8@seniorcourse.local', '吳素珍', '素珍', '吳', '0955-000-008', 'user', 'dev'),
('00000000-0000-4000-8000-000000000009', 'test.senior9@seniorcourse.local', '蔡明哲', '明哲', '蔡', '0955-000-009', 'user', 'dev'),
('00000000-0000-4000-8000-000000000010', 'test.senior10@seniorcourse.local', '鄭雅惠', '雅惠', '鄭', '0955-000-010', 'user', 'dev');

-- 2. Diverse Courses Covering All Categories, Dates, Prices & Edge Cases
INSERT IGNORE INTO courses (
    id, title, description, category, instructor_name, cover_image_url,
    location_or_link, is_online, start_time, end_time,
    schedule_type, recurrence_days, series_end_date, total_sessions,
    capacity, enrolled_count, price_twd, is_featured,
    status, revision_number, review_notes, created_by, verified_by, verified_at
) VALUES
-- [0101] Featured + Paid + 數位科技 + 10 days out (tests Featured #1 in Recommended)
(
    '10000000-0000-4000-8000-000000000101',
    'AI 聊天助手入門：旅遊規劃與健康問答',
    '一步步帶您認識好用的語音 AI 助手！免打字也能用說的查詢火車時刻、規劃三日輕旅行、整理用藥提醒與食譜建議，現場小班教學，歡迎帶手機來練習。',
    '數位科技',
    '林柏宇 老師',
    'https://images.unsplash.com/photo-1519389950473-47ba0277781c?auto=format&fit=crop&w=1000&q=80',
    '信義社區學習中心 3樓 電腦教室',
    FALSE,
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 10 DAY), '02:00:00'),
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 10 DAY), '04:00:00'),
    'single', NULL, NULL, 1,
    16, 4, 350, TRUE,
    'published', 1, NULL,
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000001',
    DATE_SUB(UTC_TIMESTAMP(), INTERVAL 2 DAY)
),

-- [0102] Almost Full (8/10, 僅剩 2 名) + Paid + 運動保健 (tests Popular #1 & scarcity)
(
    '10000000-0000-4000-8000-000000000102',
    '椅子瑜珈與核心平衡：保護膝蓋輕鬆練',
    '全程坐姿與扶椅輔助完成，完全不需要趴在地板上！重點舒緩下背僵硬、強化大腿與平衡感，預防日常跌倒，特別適合膝關節容易不適的長輩。',
    '運動保健',
    '陳怡君 物理治療師',
    'https://images.unsplash.com/photo-1518611012118-696072aa579a?auto=format&fit=crop&w=1000&q=80',
    '大安樂齡教室 2樓 韻律廳',
    FALSE,
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 6 DAY), '01:30:00'),
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 6 DAY), '03:00:00'),
    'single', NULL, NULL, 1,
    10, 8, 200, FALSE,
    'published', 1, NULL,
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000001',
    DATE_SUB(UTC_TIMESTAMP(), INTERVAL 5 DAY)
),

-- [0103] Starting Tomorrow (+1d) + Free + Low fill (1/20) + 生活保健
(
    '10000000-0000-4000-8000-000000000103',
    '冬季護心與量血壓正確姿勢講座',
    '冬天早晚溫差大，如何正確掌握血壓變化？資深護理師現場示範居家血壓計的標準量測步驟、記錄方式與保暖要訣，免費入場並贈送大字體血壓紀錄本。',
    '生活保健',
    '鄭惠敏 護理師',
    'https://images.unsplash.com/photo-1576091160550-2173dba999ef?auto=format&fit=crop&w=1000&q=80',
    '中山區民活動中心 1樓 禮堂',
    FALSE,
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 1 DAY), '06:00:00'),
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 1 DAY), '07:30:00'),
    'single', NULL, NULL, 1,
    20, 1, 0, FALSE,
    'published', 1, NULL,
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000001',
    DATE_SUB(UTC_TIMESTAMP(), INTERVAL 10 DAY)
),

-- [0104] Recurring (4 dates, 1 holiday skipped => 3 active) + Featured + Paid + 藝文手作
(
    '10000000-0000-4000-8000-000000000104',
    '手沖咖啡與慢活品飲（四週期課）',
    '從認識淺焙、中深焙咖啡豆開始，親手練習溫杯、悶蒸與畫圓注水技巧。每堂課皆附精選單品豆試飲與點心，一起在香氣中享受悠閒午後！',
    '藝文手作',
    '許家豪 咖啡師',
    'https://images.unsplash.com/photo-1495474472287-4d71bcdd2085?auto=format&fit=crop&w=1000&q=80',
    '松山文創生活教室 1樓 咖啡吧台區',
    FALSE,
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 8 DAY), '06:30:00'),
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 8 DAY), '08:30:00'),
    'recurring', '3', DATE_ADD(UTC_DATE(), INTERVAL 29 DAY), 3,
    12, 5, 800, TRUE,
    'published', 1, NULL,
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000001',
    DATE_SUB(UTC_TIMESTAMP(), INTERVAL 1 DAY)
),

-- [0105] FULL (6/6) + Free + Starting in 3 days + 藝文手作 (tests Full pushed to bottom)
(
    '10000000-0000-4000-8000-000000000105',
    '手作乾燥花祝福卡片（溫馨小班）',
    '運用天然乾燥滿天星、尤加利葉與手作棉紙，親手拼貼出獨一無二的節慶祝福卡片。材料全程免費提供，成品可立即帶回家贈送親友。',
    '藝文手作',
    '楊雅雯 老師',
    'https://images.unsplash.com/photo-1490750967868-88aa4486c946?auto=format&fit=crop&w=1000&q=80',
    '文化中心 2樓 手作教室 A',
    FALSE,
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 3 DAY), '06:00:00'),
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 3 DAY), '08:00:00'),
    'single', NULL, NULL, 1,
    6, 6, 0, FALSE,
    'published', 1, NULL,
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000001',
    DATE_SUB(UTC_TIMESTAMP(), INTERVAL 4 DAY)
),

-- [0106] Online + Free + Far future (+25d) + 0 enrolled + 數位科技 (tests low_fill & free_first)
(
    '10000000-0000-4000-8000-000000000106',
    '高鐵與台鐵手機訂票實作班（線上）',
    '在家用手機就能學會訂車票、選靠窗座位、申請敬老半價優惠與電子車票驗票！老師放大畫面逐步操作，不怕跟不上。',
    '數位科技',
    '周建國 講師',
    'https://images.unsplash.com/photo-1474487548417-781cb71495f3?auto=format&fit=crop&w=1000&q=80',
    'https://meet.google.com/sen-ior-rail',
    TRUE,
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 25 DAY), '02:00:00'),
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 25 DAY), '03:30:00'),
    'single', NULL, NULL, 1,
    30, 0, 0, FALSE,
    'published', 1, NULL,
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000001',
    DATE_SUB(UTC_TIMESTAMP(), INTERVAL 12 DAY)
),

-- [0107] Higher Price (NT$ 1200) + Multi-day Recurring + 運動保健
(
    '10000000-0000-4000-8000-000000000107',
    '銀髮肌力與防跌訓練班（每週二、四）',
    '由專業運動指導員帶領，運用彈力帶與徒手訓練循序增強下肢肌力與握力，六堂完整進階課程，讓您走路更穩更有活力。',
    '運動保健',
    '王俊傑 教練',
    'https://images.unsplash.com/photo-1571019613454-1cb2f99b2d8b?auto=format&fit=crop&w=1000&q=80',
    '士林運動中心 4樓 多功能教室',
    FALSE,
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 18 DAY), '01:00:00'),
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 18 DAY), '02:30:00'),
    'recurring', '2,4', DATE_ADD(UTC_DATE(), INTERVAL 35 DAY), 6,
    15, 3, 1200, FALSE,
    'published', 1, NULL,
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000001',
    DATE_SUB(UTC_TIMESTAMP(), INTERVAL 3 DAY)
),

-- [0108] PENDING REVIEW (Admin #1 attention priority; hidden from seniors)
(
    '10000000-0000-4000-8000-000000000108',
    '中醫穴道按摩：改善失眠與肩頸痠痛',
    '認識合谷、內關、風池等居家保健常用穴位，學習溫和按壓手法與睡前放鬆儀式，幫助提升睡眠品質與舒緩肩頸緊繃。',
    '生活保健',
    '蔡宗翰 中醫師',
    'https://images.unsplash.com/photo-1544161515-4ab6ce6db874?auto=format&fit=crop&w=1000&q=80',
    '中正樂齡中心 2樓 健康教室',
    FALSE,
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 5 DAY), '06:00:00'),
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 5 DAY), '08:00:00'),
    'single', NULL, NULL, 1,
    18, 0, 150, FALSE,
    'pending_review', 1, NULL,
    '00000000-0000-4000-8000-000000000001', NULL, NULL
),

-- [0109] NEEDS REVISION (Admin #2 attention priority; hidden from seniors)
(
    '10000000-0000-4000-8000-000000000109',
    '雲端相簿整理與自動備份教學',
    '手機容量總是滿了嗎？教您將珍貴的家人照片安全備份到 Google 相簿，並建立旅遊相簿與親友一鍵分享。',
    '數位科技',
    '張志明 老師',
    'https://images.unsplash.com/photo-1512941937669-90a1b58e7e9c?auto=format&fit=crop&w=1000&q=80',
    '社區活動中心 2樓 第一教室',
    FALSE,
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 9 DAY), '02:00:00'),
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 9 DAY), '04:00:00'),
    'single', NULL, NULL, 1,
    15, 0, 0, FALSE,
    'needs_revision', 1,
    '請補充是否需要學員提前準備 Google 帳號密碼，並確認教室 Wi-Fi 連線人數上限。',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000001',
    DATE_SUB(UTC_TIMESTAMP(), INTERVAL 1 DAY)
),

-- [0110] DRAFT (Admin only)
(
    '10000000-0000-4000-8000-000000000110',
    '傳統書法靜心入門（草稿規劃中）',
    '從握筆姿勢與基本永字八法開始，透過書寫春聯與靜心格言沉澱心靈。目前仍在確認毛筆材料包廠商。',
    '藝文手作',
    '何明德 老師',
    NULL,
    '文化中心 3樓 書畫室',
    FALSE,
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 20 DAY), '06:00:00'),
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 20 DAY), '08:00:00'),
    'single', NULL, NULL, 1,
    12, 0, 300, FALSE,
    'draft', 1, NULL,
    '00000000-0000-4000-8000-000000000001', NULL, NULL
),

-- [0111] REJECTED (Admin only)
(
    '10000000-0000-4000-8000-000000000111',
    '進階百岳登山體能營（測試退件）',
    '長距離陡坡負重訓練與百岳路線介紹。',
    '運動保健',
    '趙志強 領隊',
    NULL,
    '陽明山遊客中心集合',
    FALSE,
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 14 DAY), '00:00:00'),
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 14 DAY), '04:00:00'),
    'single', NULL, NULL, 1,
    10, 0, 500, FALSE,
    'rejected', 1,
    '活動體能負荷過高，較不適合樂齡平台初次參加的長輩，建議改為平緩步道健走課程。',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000001',
    DATE_SUB(UTC_TIMESTAMP(), INTERVAL 3 DAY)
),

-- [0112] PAST / ENDED PUBLISHED COURSE (hidden from seniors; past tier in Admin)
(
    '10000000-0000-4000-8000-000000000112',
    '秋季公園晨間伸展（已結束歷史課程）',
    '在微涼晨風中進行溫和全身伸展與深呼吸，喚醒一天的好精神。',
    '運動保健',
    '李秀蘭 教練',
    'https://images.unsplash.com/photo-1544367567-0f2fcb009e0b?auto=format&fit=crop&w=1000&q=80',
    '陽光公園 榕樹下廣場',
    FALSE,
    TIMESTAMP(DATE_SUB(UTC_DATE(), INTERVAL 5 DAY), '00:30:00'),
    TIMESTAMP(DATE_SUB(UTC_DATE(), INTERVAL 5 DAY), '02:00:00'),
    'single', NULL, NULL, 1,
    20, 2, 0, FALSE,
    'published', 1, NULL,
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000001',
    DATE_SUB(UTC_TIMESTAMP(), INTERVAL 15 DAY)
),

-- [0113] CANCELLED COURSE (Admin bottom tier)
(
    '10000000-0000-4000-8000-000000000113',
    '平板電腦繪圖初體驗（已取消）',
    '使用觸控筆在平板上輕鬆畫出彩色插畫與賀卡。因講師臨時請假，本梯次取消。',
    '數位科技',
    '黃雅婷 老師',
    NULL,
    '社區活動中心 2樓 第二教室',
    FALSE,
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 7 DAY), '06:00:00'),
    TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 7 DAY), '08:00:00'),
    'single', NULL, NULL, 1,
    12, 0, 250, FALSE,
    'cancelled', 1, NULL,
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000001',
    DATE_SUB(UTC_TIMESTAMP(), INTERVAL 6 DAY)
);

-- 3. Sessions for Recurring Courses [0104] (with 1 holiday skip!) & [0107]
INSERT IGNORE INTO course_sessions (
    id, course_id, session_number, start_time, end_time, status, note
) VALUES
-- [0104] Hand-drip coffee: 4 weekly sessions, #3 skipped for holiday
('30000000-0000-4000-8000-000000000101', '10000000-0000-4000-8000-000000000104', 1,
 TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 8 DAY), '06:30:00'),
 TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 8 DAY), '08:30:00'), 'scheduled', NULL),
('30000000-0000-4000-8000-000000000102', '10000000-0000-4000-8000-000000000104', 2,
 TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 15 DAY), '06:30:00'),
 TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 15 DAY), '08:30:00'), 'scheduled', NULL),
('30000000-0000-4000-8000-000000000103', '10000000-0000-4000-8000-000000000104', 3,
 TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 22 DAY), '06:30:00'),
 TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 22 DAY), '08:30:00'), 'cancelled', '國定假日停課乙次'),
('30000000-0000-4000-8000-000000000104', '10000000-0000-4000-8000-000000000104', 4,
 TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 29 DAY), '06:30:00'),
 TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 29 DAY), '08:30:00'), 'scheduled', NULL),

-- [0107] Senior strength training: 6 scheduled sessions
('30000000-0000-4000-8000-000000000105', '10000000-0000-4000-8000-000000000107', 1,
 TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 18 DAY), '01:00:00'),
 TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 18 DAY), '02:30:00'), 'scheduled', NULL),
('30000000-0000-4000-8000-000000000106', '10000000-0000-4000-8000-000000000107', 2,
 TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 20 DAY), '01:00:00'),
 TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 20 DAY), '02:30:00'), 'scheduled', NULL),
('30000000-0000-4000-8000-000000000107', '10000000-0000-4000-8000-000000000107', 3,
 TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 25 DAY), '01:00:00'),
 TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 25 DAY), '02:30:00'), 'scheduled', NULL),
('30000000-0000-4000-8000-000000000108', '10000000-0000-4000-8000-000000000107', 4,
 TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 27 DAY), '01:00:00'),
 TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 27 DAY), '02:30:00'), 'scheduled', NULL),
('30000000-0000-4000-8000-000000000109', '10000000-0000-4000-8000-000000000107', 5,
 TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 32 DAY), '01:00:00'),
 TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 32 DAY), '02:30:00'), 'scheduled', NULL),
('30000000-0000-4000-8000-000000000110', '10000000-0000-4000-8000-000000000107', 6,
 TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 34 DAY), '01:00:00'),
 TIMESTAMP(DATE_ADD(UTC_DATE(), INTERVAL 34 DAY), '02:30:00'), 'scheduled', NULL);

-- 4. Matching Enrollments (100% synced with enrolled_count above)
INSERT IGNORE INTO enrollments (id, user_id, course_id, status) VALUES
-- [0101] 4 enrolled
('20000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000101', 'confirmed'),
('20000000-0000-4000-8000-000000000102', '00000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000101', 'confirmed'),
('20000000-0000-4000-8000-000000000103', '00000000-0000-4000-8000-000000000004', '10000000-0000-4000-8000-000000000101', 'confirmed'),
('20000000-0000-4000-8000-000000000104', '00000000-0000-4000-8000-000000000005', '10000000-0000-4000-8000-000000000101', 'confirmed'),

-- [0102] 8 enrolled (8/10 = 80% full, 僅剩 2 名)
('20000000-0000-4000-8000-000000000105', '00000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000102', 'confirmed'),
('20000000-0000-4000-8000-000000000106', '00000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000102', 'confirmed'),
('20000000-0000-4000-8000-000000000107', '00000000-0000-4000-8000-000000000004', '10000000-0000-4000-8000-000000000102', 'confirmed'),
('20000000-0000-4000-8000-000000000108', '00000000-0000-4000-8000-000000000005', '10000000-0000-4000-8000-000000000102', 'confirmed'),
('20000000-0000-4000-8000-000000000109', '00000000-0000-4000-8000-000000000006', '10000000-0000-4000-8000-000000000102', 'confirmed'),
('20000000-0000-4000-8000-000000000110', '00000000-0000-4000-8000-000000000007', '10000000-0000-4000-8000-000000000102', 'confirmed'),
('20000000-0000-4000-8000-000000000111', '00000000-0000-4000-8000-000000000008', '10000000-0000-4000-8000-000000000102', 'confirmed'),
('20000000-0000-4000-8000-000000000112', '00000000-0000-4000-8000-000000000009', '10000000-0000-4000-8000-000000000102', 'confirmed'),

-- [0103] 1 enrolled
('20000000-0000-4000-8000-000000000113', '00000000-0000-4000-8000-000000000005', '10000000-0000-4000-8000-000000000103', 'confirmed'),

-- [0104] 5 enrolled
('20000000-0000-4000-8000-000000000114', '00000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000104', 'confirmed'),
('20000000-0000-4000-8000-000000000115', '00000000-0000-4000-8000-000000000004', '10000000-0000-4000-8000-000000000104', 'confirmed'),
('20000000-0000-4000-8000-000000000116', '00000000-0000-4000-8000-000000000006', '10000000-0000-4000-8000-000000000104', 'confirmed'),
('20000000-0000-4000-8000-000000000117', '00000000-0000-4000-8000-000000000008', '10000000-0000-4000-8000-000000000104', 'confirmed'),
('20000000-0000-4000-8000-000000000118', '00000000-0000-4000-8000-000000000010', '10000000-0000-4000-8000-000000000104', 'confirmed'),

-- [0105] 6 enrolled (6/6 = FULL!)
('20000000-0000-4000-8000-000000000119', '00000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000105', 'confirmed'),
('20000000-0000-4000-8000-000000000120', '00000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000105', 'confirmed'),
('20000000-0000-4000-8000-000000000121', '00000000-0000-4000-8000-000000000004', '10000000-0000-4000-8000-000000000105', 'confirmed'),
('20000000-0000-4000-8000-000000000122', '00000000-0000-4000-8000-000000000005', '10000000-0000-4000-8000-000000000105', 'confirmed'),
('20000000-0000-4000-8000-000000000123', '00000000-0000-4000-8000-000000000006', '10000000-0000-4000-8000-000000000105', 'confirmed'),
('20000000-0000-4000-8000-000000000124', '00000000-0000-4000-8000-000000000007', '10000000-0000-4000-8000-000000000105', 'confirmed'),

-- [0107] 3 enrolled
('20000000-0000-4000-8000-000000000125', '00000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000107', 'confirmed'),
('20000000-0000-4000-8000-000000000126', '00000000-0000-4000-8000-000000000007', '10000000-0000-4000-8000-000000000107', 'confirmed'),
('20000000-0000-4000-8000-000000000127', '00000000-0000-4000-8000-000000000009', '10000000-0000-4000-8000-000000000107', 'confirmed'),

-- [0112] Past course: 2 enrolled
('20000000-0000-4000-8000-000000000128', '00000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000112', 'confirmed'),
('20000000-0000-4000-8000-000000000129', '00000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000112', 'confirmed');

-- 5. Sample Review History Events (for Admin History Timeline testing)
INSERT IGNORE INTO course_review_events (
    id, course_id, decision, revision_number, notes, reviewer_id
) VALUES
('40000000-0000-4000-8000-000000000101', '10000000-0000-4000-8000-000000000108', 'submitted', 1, NULL, '00000000-0000-4000-8000-000000000001'),
('40000000-0000-4000-8000-000000000102', '10000000-0000-4000-8000-000000000109', 'submitted', 1, NULL, '00000000-0000-4000-8000-000000000001'),
('40000000-0000-4000-8000-000000000103', '10000000-0000-4000-8000-000000000109', 'needs_revision', 1, '請補充是否需要學員提前準備 Google 帳號密碼，並確認教室 Wi-Fi 連線人數上限。', '00000000-0000-4000-8000-000000000001'),
('40000000-0000-4000-8000-000000000104', '10000000-0000-4000-8000-000000000111', 'submitted', 1, NULL, '00000000-0000-4000-8000-000000000001'),
('40000000-0000-4000-8000-000000000105', '10000000-0000-4000-8000-000000000111', 'rejected', 1, '活動體能負荷過高，較不適合樂齡平台初次參加的長輩，建議改為平緩步道健走課程。', '00000000-0000-4000-8000-000000000001');
