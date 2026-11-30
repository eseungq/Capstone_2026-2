-- V5 제약 위반 테스트: "-- EXPECT ERROR:" 아래 문장은 모두 거부되어야 정상.
-- 실행: V1~V14 적용된 DB에서 Workbench "오류 시 중지"를 끄고 전체 실행 (또는 mysql --force).
-- 11/05: N27(FAILED 예측값)·N28(GOOD+NO_ACTIVATION) 추가, DEFECT+NO_ACTIVATION 정상 행 추가
-- 11/11: V6 수동 판정 반영. N10 제약 이름 v6로 변경, 정상 수동 판정 행 추가, N29~N33 추가 (33건)
-- 11/20: V8·V9 표본 재확인 반영. 정상 규칙·AUTO_PASS·재확인 행 추가, N34~N43 추가 (43건)
-- 11/24: V10 반영. 결정 행 없는 AUTO_PASS 4건 추가, N44~N49 추가 (49건)
-- 11/25: V11~V14 반영. 자동 불량 정책·AUTO_FAIL·확인 요청(정정·대기)·일괄 FAIL 확인 정상 행 추가,
--   N50~N57 판정 확인 요청, N58~N63 정책 자동 불량, N64~N71 검사 자동 불량 추가 (71건)
-- 테스트용 행은 v5t- 접두어로 따로 만들고, 마지막 ROLLBACK으로 모두 지운다. 기존 데이터는 건드리지 않는다.
-- 예상 오류: 3819(CHECK 위반), 1062(중복), 1452(외래키). [ ] 안은 걸려야 하는 제약 이름 (|는 그중 하나)

START TRANSACTION;

-- ---------------- 테스트용 기준 데이터 (이 문장들은 성공해야 함) ----------------
INSERT INTO users (id, login_id, password_hash, role, failed_login_count, locked, created_at) VALUES
 ('v5t-user-worker', 'v5t-worker', 'x', 'WORKER', 0, FALSE, '2026-10-28 10:00:00'),
 ('v5t-user-device', 'v5t-device', 'x', 'DEVICE', 0, FALSE, '2026-10-28 10:00:00'),
 ('v5t-user-admin', 'v5t-admin', 'x', 'ADMIN', 0, FALSE, '2026-10-28 10:00:00');
INSERT INTO part (id, part_code, name) VALUES
 ('v5t-part-a', 'V5TEST-A', 'V5 테스트 부품 A'),
 ('v5t-part-b', 'V5TEST-B', 'V5 테스트 부품 B');
INSERT INTO inspection_item (id, part_id, item_code, name) VALUES
 ('v5t-item-a', 'v5t-part-a', 'APPEARANCE', '테스트 A'),
 ('v5t-item-b', 'v5t-part-b', 'APPEARANCE', '테스트 B');
INSERT INTO ai_model (id, item_id, model_version, pipeline_config_json, checksum, metrics_json,
                      patch_inspection_supported, active, calibrator_version, created_at) VALUES
 ('v5t-model-a', 'v5t-item-a', 'v5t-model-a', '{}', 'x', NULL, FALSE, TRUE, 'v5t-cal', '2026-10-28 10:00:00');
INSERT INTO automation_policy (id, model_id, item_id, calibrator_version, policy_version, target_miss_rate,
                               pass_threshold, validated_min, validated_max, metrics_json, ready, active,
                               created_at, activated_at) VALUES
 ('v5t-policy-a', 'v5t-model-a', 'v5t-item-a', 'v5t-cal', 'v5t-policy-a', NULL,
  0.050000, 0.020000, 0.080000, '{}', TRUE, TRUE, '2026-10-28 10:00:00', '2026-10-28 10:00:00');
-- 정상 FAILED 검사 1건 (재검사 테스트용)
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status,
                        automation_policy_ready, error_code, received_at, completed_at) VALUES
 ('v5t-insp-failed', 'V5T-000001', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a',
  'FAILED', FALSE, 'AI_SERVER_TIMEOUT', '2026-10-28 10:01:00', '2026-10-28 10:01:10');
-- 정상 DEFECT + NO_ACTIVATION 검사 1건 (10/28 합의: 강조 반응 없음은 허용, 이미지 행 없음)
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  recommended_action, review_reason, gradcam_status, received_at, completed_at)
VALUES ('v5t-insp-noact', 'V5T-000002', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-a',
  'COMPLETED', 'DEFECT', 0.700000, 0.600000, 'v5t-cal', TRUE, 0.050000, 'REVIEW', 'DEFECT_PREDICTED', 'NO_ACTIVATION',
  '2026-10-28 10:01:20', '2026-10-28 10:01:22');
-- 정상 수동 판정 1건 (V6): 두 번째 FAILED → MANUAL 전환. AI 결과·정책 값 없이 완료
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status,
                        automation_policy_ready, error_code, received_at, completed_at) VALUES
 ('v5t-insp-failed2', 'V5T-000003', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a',
  'FAILED', FALSE, 'AI_SERVER_ERROR', '2026-10-28 10:01:30', '2026-10-28 10:01:31');
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status,
                        automation_policy_ready, recommended_action, review_reason, retry_of_inspection_id,
                        received_at, completed_at) VALUES
 ('v5t-insp-manual', 'V5T-000004', 'v5t-user-worker', 'MANUAL', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a',
  'COMPLETED', FALSE, 'REVIEW', 'AI_UNAVAILABLE', 'v5t-insp-failed2', '2026-10-28 10:01:40', '2026-10-28 10:01:40');
-- 정상 표본 재확인 1건 (V8·V9): 규칙 → AUTO_PASS(규칙 연결) → 추출 결정(MID, 뽑힘) → 재확인 FAIL → 관리자 확인함
INSERT INTO recheck_rule (id, rule_version, trial_name, near_ratio, mid_ratio, near_rate, mid_rate, low_rate, created_at)
VALUES ('v5t-rule-1', 'v5t-rule', NULL, 0.800000, 0.400000, 1.000000, 0.300000, 0.100000, '2026-10-28 10:00:00');
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  recommended_action, final_judgement, judged_by, gradcam_status, recheck_rule_id, received_at, completed_at)
VALUES ('v5t-insp-ap', 'V5T-000005', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-a',
  'COMPLETED', 'GOOD', 0.040000, 0.030000, 'v5t-cal', TRUE, 0.050000, 'AUTO_PASS', 'PASS', 'SYSTEM', 'NOT_REQUIRED',
  'v5t-rule-1', '2026-10-28 10:01:50', '2026-10-28 10:01:52');
INSERT INTO auto_pass_recheck (id, inspection_id, sampled, stratum, sampling_rate, sampled_at, result, comment, rechecked_by,
  rechecked_at, rule_id, ratio, draw_value, acknowledged_by, acknowledged_at, acknowledge_note,
  screen_dwell_ms, first_opened_at, open_count)
VALUES ('v5t-rc-1', 'v5t-insp-ap', TRUE, 'MID', 0.300000, '2026-10-28 10:01:53', 'FAIL', NULL, 'v5t-user-worker',
  '2026-10-28 10:02:30', 'v5t-rule-1', 0.6, 0.1, 'v5t-user-admin', '2026-10-28 10:03:00', NULL, 9000, '2026-10-28 10:02:20', 1);
-- V10 위반 테스트용: 결정 행 없는 AUTO_PASS 4건 (테스트마다 다른 검사)
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  recommended_action, final_judgement, judged_by, gradcam_status, recheck_rule_id, received_at, completed_at)
VALUES ('v5t-insp-ap2', 'V5T-000006', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-a',
  'COMPLETED', 'GOOD', 0.040000, 0.030000, 'v5t-cal', TRUE, 0.050000, 'AUTO_PASS', 'PASS', 'SYSTEM', 'NOT_REQUIRED',
  'v5t-rule-1', '2026-10-28 10:01:50', '2026-10-28 10:01:52');
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  recommended_action, final_judgement, judged_by, gradcam_status, recheck_rule_id, received_at, completed_at)
VALUES ('v5t-insp-ap3', 'V5T-000007', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-a',
  'COMPLETED', 'GOOD', 0.040000, 0.030000, 'v5t-cal', TRUE, 0.050000, 'AUTO_PASS', 'PASS', 'SYSTEM', 'NOT_REQUIRED',
  'v5t-rule-1', '2026-10-28 10:01:50', '2026-10-28 10:01:52');
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  recommended_action, final_judgement, judged_by, gradcam_status, recheck_rule_id, received_at, completed_at)
VALUES ('v5t-insp-ap4', 'V5T-000008', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-a',
  'COMPLETED', 'GOOD', 0.040000, 0.030000, 'v5t-cal', TRUE, 0.050000, 'AUTO_PASS', 'PASS', 'SYSTEM', 'NOT_REQUIRED',
  'v5t-rule-1', '2026-10-28 10:01:50', '2026-10-28 10:01:52');
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  recommended_action, final_judgement, judged_by, gradcam_status, recheck_rule_id, received_at, completed_at)
VALUES ('v5t-insp-ap5', 'V5T-000009', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-a',
  'COMPLETED', 'GOOD', 0.040000, 0.030000, 'v5t-cal', TRUE, 0.050000, 'AUTO_PASS', 'PASS', 'SYSTEM', 'NOT_REQUIRED',
  'v5t-rule-1', '2026-10-28 10:01:50', '2026-10-28 10:01:52');

-- V11~V14 (11/25): 자동 불량 정책(꺼진 상태로 등록) → AUTO_FAIL 검사 → 확인 요청 정정, 일괄 FAIL 작업자 확인
INSERT INTO automation_policy (id, model_id, item_id, calibrator_version, policy_version, pass_threshold, validated_min,
  validated_max, auto_fail_enabled, fail_threshold, fail_validated_min, fail_validated_max, metrics_json, ready, active, created_at)
VALUES ('v5t-policy-af', 'v5t-model-a', 'v5t-item-a', 'v5t-cal', 'v5t-policy-af', 0.050000, 0.020000, 0.080000, TRUE, 0.900000, 0.850000, 0.950000, '{}', TRUE, FALSE,
  '2026-10-28 10:09:00');
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  fail_threshold_applied, recommended_action, review_reason, final_judgement, judged_by, gradcam_status, received_at, completed_at)
VALUES ('v5t-insp-af', 'V5T-000010', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-af', 'COMPLETED', 'DEFECT',
  0.950000, 0.950000, 'v5t-cal', TRUE, 0.050000, 0.900000, 'AUTO_FAIL', NULL, 'FAIL', 'SYSTEM', 'NO_ACTIVATION', '2026-10-28 10:05:00', '2026-10-28 10:05:02');
INSERT INTO judgement_request (id, inspection_id, requested_by, requested_at, original_judgement, current_judgement,
  claimed_judgement, area, reason, status, resolved_by, resolved_at, resolve_note)
VALUES ('v5t-jr-1', 'v5t-insp-af', 'v5t-user-worker', '2026-10-28 10:10:00', 'FAIL', 'FAIL', 'PASS', NULL, '외관 정상', 'CORRECTED', 'v5t-user-admin', '2026-10-28 10:11:00', '정상 확인');
INSERT INTO judgement_request (id, inspection_id, requested_by, requested_at, original_judgement, current_judgement,
  claimed_judgement, area, reason, status, resolved_by, resolved_at, resolve_note)
VALUES ('v5t-jr-2', 'v5t-insp-ap', 'v5t-user-worker', '2026-10-28 10:10:00', 'PASS', 'PASS', 'FAIL', NULL, '긁힘 의심', 'OPEN', NULL, NULL, NULL);
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  fail_threshold_applied, recommended_action, review_reason, final_judgement, judged_by, gradcam_status, received_at, completed_at)
VALUES ('v5t-insp-rv', 'V5T-000011', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-a', 'COMPLETED', 'DEFECT',
  0.600000, 0.600000, 'v5t-cal', TRUE, 0.050000, NULL, 'REVIEW', 'DEFECT_PREDICTED', 'FAIL', 'WORKER', 'NO_ACTIVATION', '2026-10-28 10:05:00', '2026-10-28 10:05:02');
INSERT INTO worker_confirmation (id, inspection_id, worker_id, final_judgement, confirmed_at, batch_id)
VALUES ('v5t-conf-batch', 'v5t-insp-rv', 'v5t-user-worker', 'FAIL', '2026-10-28 10:06:00', 'v5t-batch-1');

-- ---------------- 거부되어야 하는 문장 ----------------

-- EXPECT ERROR: N01 DEFECT 예측인데 AUTO_PASS [chk_insp_auto_pass]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  recommended_action, final_judgement, judged_by, gradcam_status, received_at, completed_at)
VALUES ('v5t-n01', 'V5T-N01', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-a', 'COMPLETED', 'DEFECT',
  0.600000, 0.010000, 'v5t-cal', TRUE, 0.050000, 'AUTO_PASS', 'PASS', 'SYSTEM', 'GENERATED', '2026-10-28 10:02:00', '2026-10-28 10:02:02');

-- EXPECT ERROR: N02 AUTO_PASS인데 보정 확률이 기준치 초과 [chk_insp_auto_pass]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  recommended_action, final_judgement, judged_by, gradcam_status, received_at, completed_at)
VALUES ('v5t-n02', 'V5T-N02', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-a', 'COMPLETED', 'GOOD',
  0.200000, 0.090000, 'v5t-cal', TRUE, 0.050000, 'AUTO_PASS', 'PASS', 'SYSTEM', 'NOT_REQUIRED', '2026-10-28 10:02:00', '2026-10-28 10:02:02');

-- EXPECT ERROR: N03 AUTO_PASS인데 정책 준비 안 됨 [chk_insp_auto_pass]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready,
  recommended_action, final_judgement, judged_by, gradcam_status, received_at, completed_at)
VALUES ('v5t-n03', 'V5T-N03', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'COMPLETED', 'GOOD',
  0.020000, 0.010000, 'v5t-cal', FALSE, 'AUTO_PASS', 'PASS', 'SYSTEM', 'NOT_REQUIRED', '2026-10-28 10:02:00', '2026-10-28 10:02:02');

-- EXPECT ERROR: N04 DEFECT 예측 REVIEW인데 사유가 DEFECT_PREDICTED가 아님 [chk_insp_reason_defect]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  recommended_action, review_reason, gradcam_status, received_at, completed_at)
VALUES ('v5t-n04', 'V5T-N04', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-a', 'COMPLETED', 'DEFECT',
  0.900000, 0.800000, 'v5t-cal', TRUE, 0.050000, 'REVIEW', 'ABOVE_THRESHOLD', 'GENERATED', '2026-10-28 10:02:00', '2026-10-28 10:02:02');

-- EXPECT ERROR: N05 NO_ACTIVE_POLICY인데 정책 준비됨 [chk_insp_reason_no_policy]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  recommended_action, review_reason, gradcam_status, received_at, completed_at)
VALUES ('v5t-n05', 'V5T-N05', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-a', 'COMPLETED', 'GOOD',
  0.100000, 0.090000, 'v5t-cal', TRUE, 0.050000, 'REVIEW', 'NO_ACTIVE_POLICY', 'NOT_REQUIRED', '2026-10-28 10:02:00', '2026-10-28 10:02:02');

-- EXPECT ERROR: N06 ABOVE_THRESHOLD인데 보정 확률이 기준치 이하 [chk_insp_reason_above]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  recommended_action, review_reason, gradcam_status, received_at, completed_at)
VALUES ('v5t-n06', 'V5T-N06', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-a', 'COMPLETED', 'GOOD',
  0.030000, 0.020000, 'v5t-cal', TRUE, 0.050000, 'REVIEW', 'ABOVE_THRESHOLD', 'NOT_REQUIRED', '2026-10-28 10:02:00', '2026-10-28 10:02:02');

-- EXPECT ERROR: N07 CALIBRATION_UNAVAILABLE인데 보정 확률이 있음 [chk_insp_reason_calibration]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready,
  recommended_action, review_reason, gradcam_status, received_at, completed_at)
VALUES ('v5t-n07', 'V5T-N07', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'COMPLETED', 'GOOD',
  0.100000, 0.090000, 'v5t-cal', FALSE, 'REVIEW', 'CALIBRATION_UNAVAILABLE', 'NOT_REQUIRED', '2026-10-28 10:02:00', '2026-10-28 10:02:02');

-- EXPECT ERROR: N08 AUTO_PASS인데 REVIEW 사유가 있음 [chk_insp_auto_pass|chk_insp_reason_review_only|chk_insp_reason_above]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  recommended_action, review_reason, final_judgement, judged_by, gradcam_status, received_at, completed_at)
VALUES ('v5t-n08', 'V5T-N08', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-a', 'COMPLETED', 'GOOD',
  0.020000, 0.010000, 'v5t-cal', TRUE, 0.050000, 'AUTO_PASS', 'ABOVE_THRESHOLD', 'PASS', 'SYSTEM', 'NOT_REQUIRED', '2026-10-28 10:02:00', '2026-10-28 10:02:02');

-- EXPECT ERROR: N09 GOOD 예측인데 Grad-CAM 상태가 GENERATED [chk_insp_gradcam]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status, predicted_quality,
  raw_defect_probability, automation_policy_ready, recommended_action, review_reason, gradcam_status, received_at, completed_at)
VALUES ('v5t-n09', 'V5T-N09', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'COMPLETED', 'GOOD',
  0.100000, FALSE, 'REVIEW', 'NO_ACTIVE_POLICY', 'GENERATED', '2026-10-28 10:02:00', '2026-10-28 10:02:02');

-- EXPECT ERROR: N10 분석 완료인데 Grad-CAM 상태 없음 [chk_insp_completed_v6]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status, predicted_quality,
  raw_defect_probability, automation_policy_ready, recommended_action, review_reason, received_at, completed_at)
VALUES ('v5t-n10', 'V5T-N10', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'COMPLETED', 'GOOD',
  0.100000, FALSE, 'REVIEW', 'NO_ACTIVE_POLICY', '2026-10-28 10:02:00', '2026-10-28 10:02:02');

-- EXPECT ERROR: N11 보정 확률은 있는데 보정기 버전 없음 [chk_insp_calibrator_pair]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, automation_policy_ready, recommended_action, review_reason,
  gradcam_status, received_at, completed_at)
VALUES ('v5t-n11', 'V5T-N11', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'COMPLETED', 'GOOD',
  0.100000, 0.090000, FALSE, 'REVIEW', 'NO_ACTIVE_POLICY', 'NOT_REQUIRED', '2026-10-28 10:02:00', '2026-10-28 10:02:02');

-- EXPECT ERROR: N12 분석 중인데 예측값이 있음 [chk_insp_pending]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status, predicted_quality,
  automation_policy_ready, received_at)
VALUES ('v5t-n12', 'V5T-N12', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'ANALYZING', 'GOOD',
  FALSE, '2026-10-28 10:02:00');

-- EXPECT ERROR: N13 분석 실패인데 오류 코드 없음 [chk_insp_failed_v5]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status, automation_policy_ready,
  received_at, completed_at)
VALUES ('v5t-n13', 'V5T-N13', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'FAILED', FALSE,
  '2026-10-28 10:02:00', '2026-10-28 10:02:10');

-- EXPECT ERROR: N14 판정 주체만 있고 최종 판정 없음 [chk_insp_judged_by_null]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status, predicted_quality,
  raw_defect_probability, automation_policy_ready, recommended_action, review_reason, judged_by, gradcam_status,
  received_at, completed_at)
VALUES ('v5t-n14', 'V5T-N14', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'COMPLETED', 'GOOD',
  0.100000, FALSE, 'REVIEW', 'NO_ACTIVE_POLICY', 'WORKER', 'NOT_REQUIRED', '2026-10-28 10:02:00', '2026-10-28 10:02:02');

-- EXPECT ERROR: N15 정의되지 않은 접수 경로(source) [chk_insp_values]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status, automation_policy_ready, received_at)
VALUES ('v5t-n15', 'V5T-N15', 'v5t-user-device', 'APP', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'RECEIVED', FALSE, '2026-10-28 10:02:00');

-- EXPECT ERROR: N16 확률 범위 밖 (1.5) [chk_insp_prob_range]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status, predicted_quality,
  raw_defect_probability, automation_policy_ready, recommended_action, review_reason, gradcam_status, received_at, completed_at)
VALUES ('v5t-n16', 'V5T-N16', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'COMPLETED', 'DEFECT',
  1.500000, FALSE, 'REVIEW', 'DEFECT_PREDICTED', 'FAILED', '2026-10-28 10:02:00', '2026-10-28 10:02:02');

-- EXPECT ERROR: N17 부품과 검사항목이 서로 맞지 않음 (복합 FK) [fk_insp_item_part]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status, automation_policy_ready, received_at)
VALUES ('v5t-n17', 'V5T-N17', 'v5t-user-device', 'DEVICE', 'v5t-part-b', 'v5t-item-a', 'v5t-model-a', 'RECEIVED', FALSE, '2026-10-28 10:02:00');

-- EXPECT ERROR: N18 정책의 모델과 검사항목이 서로 맞지 않음 (복합 FK) [fk_policy_model_item]
INSERT INTO automation_policy (id, model_id, item_id, calibrator_version, policy_version, pass_threshold, validated_min,
  validated_max, metrics_json, ready, active, created_at)
VALUES ('v5t-n18', 'v5t-model-a', 'v5t-item-b', 'v5t-cal', 'v5t-n18', 0.05, 0.02, 0.08, '{}', TRUE, FALSE, '2026-10-28 10:02:00');

-- EXPECT ERROR: N19 같은 모델에 적용 중인 정책 2개 [uq_policy_active_model]
INSERT INTO automation_policy (id, model_id, item_id, calibrator_version, policy_version, pass_threshold, validated_min,
  validated_max, metrics_json, ready, active, created_at, activated_at)
VALUES ('v5t-n19', 'v5t-model-a', 'v5t-item-a', 'v5t-cal', 'v5t-n19', 0.04, 0.02, 0.08, '{}', TRUE, TRUE, '2026-10-28 10:02:00', '2026-10-28 10:02:00');

-- EXPECT ERROR: N20 같은 검사항목에 활성 모델 2개 [uq_model_active_item]
INSERT INTO ai_model (id, item_id, model_version, pipeline_config_json, checksum, patch_inspection_supported, active, created_at)
VALUES ('v5t-n20', 'v5t-item-a', 'v5t-n20', '{}', 'x', FALSE, TRUE, '2026-10-28 10:02:00');

-- EXPECT ERROR: N21 ready 정책인데 검증 범위 없음 [chk_policy_ready_values]
INSERT INTO automation_policy (id, model_id, item_id, calibrator_version, policy_version, pass_threshold, metrics_json,
  ready, active, created_at)
VALUES ('v5t-n21', 'v5t-model-a', 'v5t-item-a', 'v5t-cal', 'v5t-n21', 0.05, '{}', TRUE, FALSE, '2026-10-28 10:02:00');

-- EXPECT ERROR: N22 검증 범위 순서가 뒤집힘 (min > max) [chk_policy_valid_order]
INSERT INTO automation_policy (id, model_id, item_id, calibrator_version, policy_version, metrics_json, validated_min,
  validated_max, ready, active, created_at)
VALUES ('v5t-n22', 'v5t-model-a', 'v5t-item-a', 'v5t-cal', 'v5t-n22', '{}', 0.08, 0.02, FALSE, FALSE, '2026-10-28 10:02:00');

-- EXPECT ERROR: N23 적용 중인데 적용 시작 시각 없음 [chk_policy_active_at]
UPDATE automation_policy SET activated_at = NULL WHERE id = 'v5t-policy-a';

-- EXPECT ERROR: N24 같은 FAILED 검사를 두 번 재검사 (V4 UNIQUE 확인) [uq_insp_retry_of]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status, automation_policy_ready,
  retry_of_inspection_id, received_at)
VALUES ('v5t-n24a', 'V5T-N24A', 'v5t-user-worker', 'RETRY', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'RECEIVED', FALSE,
  'v5t-insp-failed', '2026-10-28 10:03:00'),
       ('v5t-n24b', 'V5T-N24B', 'v5t-user-worker', 'RETRY', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'RECEIVED', FALSE,
  'v5t-insp-failed', '2026-10-28 10:03:01');

-- EXPECT ERROR: N25 작업자 확인 판정값이 PASS·FAIL이 아님 [chk_confirm_judgement]
INSERT INTO worker_confirmation (id, inspection_id, worker_id, final_judgement, confirmed_at)
VALUES ('v5t-n25', 'v5t-insp-failed', 'v5t-user-worker', 'OK', '2026-10-28 10:04:00');

-- EXPECT ERROR: N26 이미지 크기 0 [chk_image_size]
INSERT INTO image_storage (id, inspection_id, image_type, storage_uri, content_type, size_bytes, width, height, checksum, created_at)
VALUES ('v5t-n26', 'v5t-insp-failed', 'ORIGINAL', 'original/v5t.jpg', 'image/jpeg', 100, 0, 3024, 'x', '2026-10-28 10:04:00');

-- EXPECT ERROR: N27 분석 실패인데 예측값이 있음 (10/28 백엔드 확인: AI_RESPONSE_INVALID도 저장 안 함) [chk_insp_failed_v5]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status, predicted_quality,
  automation_policy_ready, error_code, received_at, completed_at)
VALUES ('v5t-n27', 'V5T-N27', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'FAILED', 'GOOD',
  FALSE, 'AI_RESPONSE_INVALID', '2026-10-28 10:05:00', '2026-10-28 10:05:02');

-- EXPECT ERROR: N28 GOOD 예측인데 Grad-CAM 상태가 NO_ACTIVATION [chk_insp_gradcam]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status, predicted_quality,
  raw_defect_probability, automation_policy_ready, recommended_action, review_reason, gradcam_status, received_at, completed_at)
VALUES ('v5t-n28', 'V5T-N28', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'COMPLETED', 'GOOD',
  0.100000, FALSE, 'REVIEW', 'NO_ACTIVE_POLICY', 'NO_ACTIVATION', '2026-10-28 10:05:00', '2026-10-28 10:05:02');

-- ---------------- V6 수동 판정 (11/11) ----------------

-- EXPECT ERROR: N29 수동 판정 건에 AI 예측값이 있음 [chk_insp_manual]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status, predicted_quality,
  automation_policy_ready, recommended_action, review_reason, retry_of_inspection_id, received_at, completed_at)
VALUES ('v5t-n29', 'V5T-N29', 'v5t-user-worker', 'MANUAL', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'COMPLETED', 'GOOD',
  FALSE, 'REVIEW', 'AI_UNAVAILABLE', 'v5t-insp-failed', '2026-10-28 10:06:00', '2026-10-28 10:06:00');

-- EXPECT ERROR: N30 수동 판정 건에 원본 FAILED 연결 없음 [chk_insp_manual]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status,
  automation_policy_ready, recommended_action, review_reason, received_at, completed_at)
VALUES ('v5t-n30', 'V5T-N30', 'v5t-user-worker', 'MANUAL', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'COMPLETED',
  FALSE, 'REVIEW', 'AI_UNAVAILABLE', '2026-10-28 10:06:00', '2026-10-28 10:06:00');

-- EXPECT ERROR: N31 일반 검사(DEVICE)에 AI_UNAVAILABLE 사유 [chk_insp_reason_ai_unavailable]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status, predicted_quality,
  raw_defect_probability, automation_policy_ready, recommended_action, review_reason, gradcam_status, received_at, completed_at)
VALUES ('v5t-n31', 'V5T-N31', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'COMPLETED', 'GOOD',
  0.100000, FALSE, 'REVIEW', 'AI_UNAVAILABLE', 'NOT_REQUIRED', '2026-10-28 10:06:00', '2026-10-28 10:06:02');

-- EXPECT ERROR: N32 수동 전환한 FAILED를 다시 재검사 (재검사·수동 중 1건만) [uq_insp_retry_of]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status, automation_policy_ready,
  retry_of_inspection_id, received_at)
VALUES ('v5t-n32', 'V5T-N32', 'v5t-user-worker', 'RETRY', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'RECEIVED', FALSE,
  'v5t-insp-failed2', '2026-10-28 10:06:00');

-- EXPECT ERROR: N33 일반 검사(DEVICE)가 AI 예측 없이 완료 (V4 규칙이 V6 통합 후에도 유지되는지) [chk_insp_completed_v6]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status,
  automation_policy_ready, recommended_action, review_reason, received_at, completed_at)
VALUES ('v5t-n33', 'V5T-N33', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'COMPLETED',
  FALSE, 'REVIEW', 'NO_ACTIVE_POLICY', '2026-10-28 10:06:00', '2026-10-28 10:06:02');

-- ---------------- V8·V9 표본 재확인 (11/20) ----------------
-- auto_pass_recheck의 CHECK는 행 안에서만 보므로, 대상 검사가 AUTO_PASS가 아닌 경우(I15)는 여기서 다루지 않음

-- EXPECT ERROR: N34 AUTO_PASS가 아닌 검사(REVIEW)에 재확인 규칙 연결 [chk_insp_recheck_rule]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status, predicted_quality,
  raw_defect_probability, automation_policy_ready, recommended_action, review_reason, gradcam_status, recheck_rule_id,
  received_at, completed_at)
VALUES ('v5t-n34', 'V5T-N34', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'COMPLETED', 'GOOD',
  0.100000, FALSE, 'REVIEW', 'NO_ACTIVE_POLICY', 'NOT_REQUIRED', 'v5t-rule-1', '2026-10-28 10:07:00', '2026-10-28 10:07:02');

-- EXPECT ERROR: N35 뽑히지 않은 건에 재확인 결과가 있음 [chk_recheck_sampled]
INSERT INTO auto_pass_recheck (id, inspection_id, sampled, stratum, sampling_rate, sampled_at, result, rechecked_by, rechecked_at)
VALUES ('v5t-n35', 'v5t-insp-failed', FALSE, 'LOW', 0.100000, '2026-10-28 10:07:00', 'PASS', 'v5t-user-worker', '2026-10-28 10:08:00');

-- EXPECT ERROR: N36 규칙은 있는데 추출 값(draw_value)이 없음 [chk_recheck_rule]
INSERT INTO auto_pass_recheck (id, inspection_id, sampled, stratum, sampling_rate, sampled_at, rule_id, ratio)
VALUES ('v5t-n36', 'v5t-insp-failed', TRUE, 'NEAR', 1.000000, '2026-10-28 10:07:00', 'v5t-rule-1', 0.9);

-- EXPECT ERROR: N37 재확인 PASS 건에 관리자 확인함 [chk_recheck_ack]
INSERT INTO auto_pass_recheck (id, inspection_id, sampled, stratum, sampling_rate, sampled_at, result, rechecked_by, rechecked_at,
  acknowledged_by, acknowledged_at)
VALUES ('v5t-n37', 'v5t-insp-failed', TRUE, 'NEAR', 1.000000, '2026-10-28 10:07:00', 'PASS', 'v5t-user-worker', '2026-10-28 10:08:00',
  'v5t-user-admin', '2026-10-28 10:09:00');

-- EXPECT ERROR: N38 재확인 결과 없이 화면 체류 시간만 있음 [chk_recheck_timing]
INSERT INTO auto_pass_recheck (id, inspection_id, sampled, stratum, sampling_rate, sampled_at, screen_dwell_ms, first_opened_at, open_count)
VALUES ('v5t-n38', 'v5t-insp-failed', TRUE, 'NEAR', 1.000000, '2026-10-28 10:07:00', 5000, '2026-10-28 10:07:30', 1);

-- EXPECT ERROR: N39 작업자 확인의 화면 체류 시간 3개 중 일부만 있음 [chk_confirm_timing]
INSERT INTO worker_confirmation (id, inspection_id, worker_id, final_judgement, confirmed_at, screen_dwell_ms)
VALUES ('v5t-n39', 'v5t-insp-noact', 'v5t-user-worker', 'FAIL', '2026-10-28 10:07:00', 5000);

-- EXPECT ERROR: N40 같은 규칙 버전·시험 이름(NULL)으로 규칙 2행 [uk_recheck_rule]
INSERT INTO recheck_rule (id, rule_version, trial_name, near_ratio, mid_ratio, near_rate, mid_rate, low_rate, created_at)
VALUES ('v5t-n40', 'v5t-rule', NULL, 0.800000, 0.400000, 1.000000, 0.300000, 0.100000, '2026-10-28 10:07:00');

-- EXPECT ERROR: N41 구간 경계 순서가 뒤집힘 (MID > NEAR) [chk_recheck_rule_values]
INSERT INTO recheck_rule (id, rule_version, trial_name, near_ratio, mid_ratio, near_rate, mid_rate, low_rate, created_at)
VALUES ('v5t-n41', 'v5t-rule-bad', NULL, 0.400000, 0.800000, 1.000000, 0.300000, 0.100000, '2026-10-28 10:07:00');

-- EXPECT ERROR: N42 같은 검사에 추출 결정 2행 [auto_pass_recheck.inspection_id UNIQUE]
INSERT INTO auto_pass_recheck (id, inspection_id, sampled, stratum, sampling_rate, sampled_at)
VALUES ('v5t-n42', 'v5t-insp-ap', FALSE, 'LOW', 0.100000, '2026-10-28 10:07:00');

-- EXPECT ERROR: N43 비율 0인 구간에서 뽑힘 [chk_recheck_rate]
INSERT INTO auto_pass_recheck (id, inspection_id, sampled, stratum, sampling_rate, sampled_at)
VALUES ('v5t-n43', 'v5t-insp-failed', TRUE, 'LOW', 0.000000, '2026-10-28 10:07:00');

-- ---------------- V10 표본 재확인 CHECK 보강 (11/24) ----------------

-- EXPECT ERROR: N44 접수 상태(recommended_action NULL) 검사에 재확인 규칙 연결 (V9의 NULL 구멍) [chk_insp_recheck_rule]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, status, automation_policy_ready,
  recheck_rule_id, received_at)
VALUES ('v5t-n44', 'V5T-N44', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'RECEIVED', FALSE,
  'v5t-rule-1', '2026-10-28 10:08:00');

-- EXPECT ERROR: N45 추출 값이 비율 이상인데 뽑힘으로 기록 [chk_recheck_draw]
INSERT INTO auto_pass_recheck (id, inspection_id, sampled, stratum, sampling_rate, sampled_at, rule_id, ratio, draw_value)
VALUES ('v5t-n45', 'v5t-insp-ap2', TRUE, 'MID', 0.300000, '2026-10-28 10:08:00', 'v5t-rule-1', 0.6, 0.5);

-- EXPECT ERROR: N46 추출 값이 비율보다 작은데 안 뽑힘으로 기록 [chk_recheck_draw]
INSERT INTO auto_pass_recheck (id, inspection_id, sampled, stratum, sampling_rate, sampled_at, rule_id, ratio, draw_value)
VALUES ('v5t-n46', 'v5t-insp-ap3', FALSE, 'MID', 0.300000, '2026-10-28 10:08:00', 'v5t-rule-1', 0.6, 0.1);

-- EXPECT ERROR: N47 재확인 시각이 추출 결정 시각보다 앞섬 [chk_recheck_order]
INSERT INTO auto_pass_recheck (id, inspection_id, sampled, stratum, sampling_rate, sampled_at, result, rechecked_by,
  rechecked_at, rule_id, ratio, draw_value)
VALUES ('v5t-n47', 'v5t-insp-ap4', TRUE, 'MID', 0.300000, '2026-10-28 10:08:00', 'PASS', 'v5t-user-worker',
  '2026-10-28 10:07:00', 'v5t-rule-1', 0.6, 0.1);

-- EXPECT ERROR: N48 관리자 확인함이 재확인보다 앞섬 [chk_recheck_order]
UPDATE auto_pass_recheck SET acknowledged_at = '2026-10-28 10:02:00' WHERE id = 'v5t-rc-1';

-- EXPECT ERROR: N49 재확인 전(result NULL)인데 관리자 확인함 (V9의 NULL 구멍) [chk_recheck_ack|chk_recheck_order]
INSERT INTO auto_pass_recheck (id, inspection_id, sampled, stratum, sampling_rate, sampled_at, rule_id, ratio, draw_value,
  acknowledged_by, acknowledged_at)
VALUES ('v5t-n49', 'v5t-insp-ap5', TRUE, 'MID', 0.300000, '2026-10-28 10:08:00', 'v5t-rule-1', 0.6, 0.1,
  'v5t-user-admin', '2026-10-28 10:09:00');

-- ---------------- V12 판정 확인 요청 (11/25) ----------------

-- EXPECT ERROR: N50 작업자가 확인한 판정이 현재 판정과 같음 [chk_jreq_claim]
INSERT INTO judgement_request (id, inspection_id, requested_by, requested_at, original_judgement, current_judgement,
  claimed_judgement, area, reason, status, resolved_by, resolved_at, resolve_note)
VALUES ('v5t-n50', 'v5t-insp-ap2', 'v5t-user-worker', '2026-10-28 10:10:00', 'PASS', 'PASS', 'PASS', NULL, 'x', 'OPEN', NULL, NULL, NULL);

-- EXPECT ERROR: N51 상태 값이 목록에 없음 [chk_jreq_values]
INSERT INTO judgement_request (id, inspection_id, requested_by, requested_at, original_judgement, current_judgement,
  claimed_judgement, area, reason, status, resolved_by, resolved_at, resolve_note)
VALUES ('v5t-n51', 'v5t-insp-ap2', 'v5t-user-worker', '2026-10-28 10:10:00', 'PASS', 'PASS', 'FAIL', NULL, 'x', 'DONE', 'v5t-user-admin', '2026-10-28 10:11:00', 'x');

-- EXPECT ERROR: N52 처리 대기(OPEN)인데 처리자·시각·메모가 있음 [chk_jreq_resolved]
INSERT INTO judgement_request (id, inspection_id, requested_by, requested_at, original_judgement, current_judgement,
  claimed_judgement, area, reason, status, resolved_by, resolved_at, resolve_note)
VALUES ('v5t-n52', 'v5t-insp-ap2', 'v5t-user-worker', '2026-10-28 10:10:00', 'PASS', 'PASS', 'FAIL', NULL, 'x', 'OPEN', 'v5t-user-admin', '2026-10-28 10:11:00', 'x');

-- EXPECT ERROR: N53 정정(CORRECTED)인데 처리 메모가 없음 [chk_jreq_resolved]
INSERT INTO judgement_request (id, inspection_id, requested_by, requested_at, original_judgement, current_judgement,
  claimed_judgement, area, reason, status, resolved_by, resolved_at, resolve_note)
VALUES ('v5t-n53', 'v5t-insp-ap2', 'v5t-user-worker', '2026-10-28 10:10:00', 'PASS', 'PASS', 'FAIL', NULL, 'x', 'CORRECTED', 'v5t-user-admin', '2026-10-28 10:11:00', NULL);

-- EXPECT ERROR: N54 처리 시각이 요청 시각보다 앞섬 [chk_jreq_text_order]
INSERT INTO judgement_request (id, inspection_id, requested_by, requested_at, original_judgement, current_judgement,
  claimed_judgement, area, reason, status, resolved_by, resolved_at, resolve_note)
VALUES ('v5t-n54', 'v5t-insp-ap2', 'v5t-user-worker', '2026-10-28 10:10:00', 'PASS', 'PASS', 'FAIL', NULL, 'x', 'KEPT', 'v5t-user-admin', '2026-10-28 10:09:00', 'x');

-- EXPECT ERROR: N55 사유가 빈 문자열 [chk_jreq_text_order]
INSERT INTO judgement_request (id, inspection_id, requested_by, requested_at, original_judgement, current_judgement,
  claimed_judgement, area, reason, status, resolved_by, resolved_at, resolve_note)
VALUES ('v5t-n55', 'v5t-insp-ap2', 'v5t-user-worker', '2026-10-28 10:10:00', 'PASS', 'PASS', 'FAIL', NULL, '', 'OPEN', NULL, NULL, NULL);

-- EXPECT ERROR: N56 같은 검사에 처리 대기(OPEN) 요청 2건 [uk_judgement_request_open]
INSERT INTO judgement_request (id, inspection_id, requested_by, requested_at, original_judgement, current_judgement,
  claimed_judgement, area, reason, status, resolved_by, resolved_at, resolve_note)
VALUES ('v5t-n56', 'v5t-insp-ap', 'v5t-user-worker', '2026-10-28 10:10:00', 'PASS', 'PASS', 'FAIL', NULL, '다시 요청', 'OPEN', NULL, NULL, NULL);

-- EXPECT ERROR: N57 없는 검사에 요청 [fk_jreq_insp]
INSERT INTO judgement_request (id, inspection_id, requested_by, requested_at, original_judgement, current_judgement,
  claimed_judgement, area, reason, status, resolved_by, resolved_at, resolve_note)
VALUES ('v5t-n57', 'v5t-no-such-insp', 'v5t-user-worker', '2026-10-28 10:10:00', 'PASS', 'PASS', 'FAIL', NULL, 'x', 'OPEN', NULL, NULL, NULL);

-- ---------------- V13 정책 자동 불량 (11/25) ----------------

-- EXPECT ERROR: N58 불량 기준이 1 초과 [chk_policy_fail_range|chk_policy_fail_threshold_range]
INSERT INTO automation_policy (id, model_id, item_id, calibrator_version, policy_version, pass_threshold, validated_min,
  validated_max, auto_fail_enabled, fail_threshold, fail_validated_min, fail_validated_max, metrics_json, ready, active, created_at)
VALUES ('v5t-n58', 'v5t-model-a', 'v5t-item-a', 'v5t-cal', 'v5t-n58', 0.050000, 0.020000, 0.080000, FALSE, 1.500000, 0.900000, 1.000000, '{}', TRUE, FALSE,
  '2026-10-28 10:09:00');

-- EXPECT ERROR: N59 불량 기준 검증 범위가 뒤집힘 (min > max) [chk_policy_fail_valid_order]
INSERT INTO automation_policy (id, model_id, item_id, calibrator_version, policy_version, pass_threshold, validated_min,
  validated_max, auto_fail_enabled, fail_threshold, fail_validated_min, fail_validated_max, metrics_json, ready, active, created_at)
VALUES ('v5t-n59', 'v5t-model-a', 'v5t-item-a', 'v5t-cal', 'v5t-n59', 0.050000, 0.020000, 0.080000, FALSE, NULL, 0.950000, 0.850000, '{}', TRUE, FALSE,
  '2026-10-28 10:09:00');

-- EXPECT ERROR: N60 불량 기준이 검증 범위 밖 [chk_policy_fail_threshold_range]
INSERT INTO automation_policy (id, model_id, item_id, calibrator_version, policy_version, pass_threshold, validated_min,
  validated_max, auto_fail_enabled, fail_threshold, fail_validated_min, fail_validated_max, metrics_json, ready, active, created_at)
VALUES ('v5t-n60', 'v5t-model-a', 'v5t-item-a', 'v5t-cal', 'v5t-n60', 0.050000, 0.020000, 0.080000, FALSE, 0.800000, 0.850000, 0.950000, '{}', TRUE, FALSE,
  '2026-10-28 10:09:00');

-- EXPECT ERROR: N61 불량 기준은 있는데 검증 범위가 없음 (NULL 구멍) [chk_policy_fail_threshold_range]
INSERT INTO automation_policy (id, model_id, item_id, calibrator_version, policy_version, pass_threshold, validated_min,
  validated_max, auto_fail_enabled, fail_threshold, fail_validated_min, fail_validated_max, metrics_json, ready, active, created_at)
VALUES ('v5t-n61', 'v5t-model-a', 'v5t-item-a', 'v5t-cal', 'v5t-n61', 0.050000, 0.020000, 0.080000, FALSE, 0.900000, NULL, NULL, '{}', TRUE, FALSE,
  '2026-10-28 10:09:00');

-- EXPECT ERROR: N62 불량 기준이 통과 기준과 같음 [chk_policy_fail_above_pass]
INSERT INTO automation_policy (id, model_id, item_id, calibrator_version, policy_version, pass_threshold, validated_min,
  validated_max, auto_fail_enabled, fail_threshold, fail_validated_min, fail_validated_max, metrics_json, ready, active, created_at)
VALUES ('v5t-n62', 'v5t-model-a', 'v5t-item-a', 'v5t-cal', 'v5t-n62', 0.050000, 0.020000, 0.080000, FALSE, 0.050000, 0.010000, 0.100000, '{}', TRUE, FALSE,
  '2026-10-28 10:09:00');

-- EXPECT ERROR: N63 불량 기준 없이 자동 불량 켬 [chk_policy_auto_fail_configured]
INSERT INTO automation_policy (id, model_id, item_id, calibrator_version, policy_version, pass_threshold, validated_min,
  validated_max, auto_fail_enabled, fail_threshold, fail_validated_min, fail_validated_max, metrics_json, ready, active, created_at)
VALUES ('v5t-n63', 'v5t-model-a', 'v5t-item-a', 'v5t-cal', 'v5t-n63', 0.050000, 0.020000, 0.080000, TRUE, NULL, NULL, NULL, '{}', TRUE, FALSE,
  '2026-10-28 10:09:00');

-- ---------------- V14 검사 자동 불량 (11/25) ----------------

-- EXPECT ERROR: N64 GOOD 예측인데 AUTO_FAIL [chk_insp_auto_fail]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  fail_threshold_applied, recommended_action, review_reason, final_judgement, judged_by, gradcam_status, received_at, completed_at)
VALUES ('v5t-n64', 'V5T-N64', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-af', 'COMPLETED', 'GOOD',
  0.950000, 0.950000, 'v5t-cal', TRUE, 0.050000, 0.900000, 'AUTO_FAIL', NULL, 'FAIL', 'SYSTEM', 'NOT_REQUIRED', '2026-10-28 10:09:00', '2026-10-28 10:09:02');

-- EXPECT ERROR: N65 AUTO_FAIL인데 보정 확률이 불량 기준 미만 [chk_insp_auto_fail]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  fail_threshold_applied, recommended_action, review_reason, final_judgement, judged_by, gradcam_status, received_at, completed_at)
VALUES ('v5t-n65', 'V5T-N65', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-af', 'COMPLETED', 'DEFECT',
  0.890000, 0.890000, 'v5t-cal', TRUE, 0.050000, 0.900000, 'AUTO_FAIL', NULL, 'FAIL', 'SYSTEM', 'NO_ACTIVATION', '2026-10-28 10:09:00', '2026-10-28 10:09:02');

-- EXPECT ERROR: N66 AUTO_FAIL인데 불량 기준 스냅숏이 없음 (NULL 구멍) [chk_insp_auto_fail]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  fail_threshold_applied, recommended_action, review_reason, final_judgement, judged_by, gradcam_status, received_at, completed_at)
VALUES ('v5t-n66', 'V5T-N66', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-af', 'COMPLETED', 'DEFECT',
  0.950000, 0.950000, 'v5t-cal', TRUE, 0.050000, NULL, 'AUTO_FAIL', NULL, 'FAIL', 'SYSTEM', 'NO_ACTIVATION', '2026-10-28 10:09:00', '2026-10-28 10:09:02');

-- EXPECT ERROR: N67 AUTO_FAIL인데 최종 판정 PASS [chk_insp_auto_fail]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  fail_threshold_applied, recommended_action, review_reason, final_judgement, judged_by, gradcam_status, received_at, completed_at)
VALUES ('v5t-n67', 'V5T-N67', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-af', 'COMPLETED', 'DEFECT',
  0.950000, 0.950000, 'v5t-cal', TRUE, 0.050000, 0.900000, 'AUTO_FAIL', NULL, 'PASS', 'SYSTEM', 'NO_ACTIVATION', '2026-10-28 10:09:00', '2026-10-28 10:09:02');

-- EXPECT ERROR: N68 AUTO_FAIL인데 판정 주체가 작업자 [chk_insp_auto_fail]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  fail_threshold_applied, recommended_action, review_reason, final_judgement, judged_by, gradcam_status, received_at, completed_at)
VALUES ('v5t-n68', 'V5T-N68', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-af', 'COMPLETED', 'DEFECT',
  0.950000, 0.950000, 'v5t-cal', TRUE, 0.050000, 0.900000, 'AUTO_FAIL', NULL, 'FAIL', 'WORKER', 'NO_ACTIVATION', '2026-10-28 10:09:00', '2026-10-28 10:09:02');

-- EXPECT ERROR: N69 AUTO_FAIL인데 REVIEW 사유가 있음 [chk_insp_auto_fail|chk_insp_reason_review_only]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  fail_threshold_applied, recommended_action, review_reason, final_judgement, judged_by, gradcam_status, received_at, completed_at)
VALUES ('v5t-n69', 'V5T-N69', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-af', 'COMPLETED', 'DEFECT',
  0.950000, 0.950000, 'v5t-cal', TRUE, 0.050000, 0.900000, 'AUTO_FAIL', 'DEFECT_PREDICTED', 'FAIL', 'SYSTEM', 'NO_ACTIVATION', '2026-10-28 10:09:00', '2026-10-28 10:09:02');

-- EXPECT ERROR: N70 정책 없는 검사(NO_ACTIVE_POLICY)에 불량 기준 스냅숏 [chk_insp_fail_threshold]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  fail_threshold_applied, recommended_action, review_reason, final_judgement, judged_by, gradcam_status, received_at, completed_at)
VALUES ('v5t-n70', 'V5T-N70', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', NULL, 'COMPLETED', 'GOOD',
  0.030000, 0.030000, 'v5t-cal', FALSE, NULL, 0.900000, 'REVIEW', 'NO_ACTIVE_POLICY', NULL, NULL, 'NOT_REQUIRED', '2026-10-28 10:09:00', '2026-10-28 10:09:02');

-- EXPECT ERROR: N71 불량 기준 스냅숏이 1 초과 [chk_insp_fail_threshold]
INSERT INTO inspection (id, inspection_no, user_id, source, part_id, item_id, model_id, policy_id, status, predicted_quality,
  raw_defect_probability, calibrated_defect_probability, calibrator_version, automation_policy_ready, pass_threshold_applied,
  fail_threshold_applied, recommended_action, review_reason, final_judgement, judged_by, gradcam_status, received_at, completed_at)
VALUES ('v5t-n71', 'V5T-N71', 'v5t-user-device', 'DEVICE', 'v5t-part-a', 'v5t-item-a', 'v5t-model-a', 'v5t-policy-af', 'COMPLETED', 'DEFECT',
  0.600000, 0.600000, 'v5t-cal', TRUE, 0.050000, 1.500000, 'REVIEW', 'DEFECT_PREDICTED', NULL, NULL, 'NO_ACTIVATION', '2026-10-28 10:09:00', '2026-10-28 10:09:02');

-- ---------------- 정리 ----------------
ROLLBACK;
