-- Packaging specification & unit conversion factors for medicines.
-- Do NOT hardcode USE <db>; execute against target DB after attesting SELECT DATABASE().

ALTER TABLE medicines
  ADD COLUMN packaging_spec VARCHAR(120) NULL AFTER unit,
  ADD COLUMN units_per_pack INT UNSIGNED NULL AFTER packaging_spec,
  ADD COLUMN blisters_per_pack INT UNSIGNED NULL AFTER units_per_pack;

UPDATE medicines SET packaging_spec = 'Hộp 10 vỉ x 10 viên', units_per_pack = 100, blisters_per_pack = 10 WHERE id = 1;
UPDATE medicines SET packaging_spec = 'Hộp 15 vỉ x 12 viên', units_per_pack = 180, blisters_per_pack = 15 WHERE id = 2;
UPDATE medicines SET packaging_spec = 'Hộp 5 vỉ x 4 viên sủi', units_per_pack = 20, blisters_per_pack = 5 WHERE id = 3;
UPDATE medicines SET packaging_spec = 'Hộp 10 vỉ x 10 viên', units_per_pack = 100, blisters_per_pack = 10 WHERE id = 4;
UPDATE medicines SET packaging_spec = 'Hộp 2 vỉ x 10 viên', units_per_pack = 20, blisters_per_pack = 2 WHERE id = 5;
UPDATE medicines SET packaging_spec = 'Hộp 2 vỉ x 7 viên', units_per_pack = 14, blisters_per_pack = 2 WHERE id = 6;
UPDATE medicines SET packaging_spec = 'Hộp 1 vỉ x 6 viên', units_per_pack = 6, blisters_per_pack = 1 WHERE id = 7;
UPDATE medicines SET packaging_spec = 'Hộp 10 vỉ x 10 viên', units_per_pack = 100, blisters_per_pack = 10 WHERE id = 8;
UPDATE medicines SET packaging_spec = 'Tuýp 20 viên sủi', units_per_pack = 20, blisters_per_pack = NULL WHERE id = 9;
UPDATE medicines SET packaging_spec = 'Hộp 10 vỉ x 10 viên', units_per_pack = 100, blisters_per_pack = 10 WHERE id = 10;
UPDATE medicines SET packaging_spec = 'Hộp 3 vỉ x 10 viên', units_per_pack = 30, blisters_per_pack = 3 WHERE id = 11;
UPDATE medicines SET packaging_spec = 'Chai 125ml', units_per_pack = NULL, blisters_per_pack = NULL WHERE id = 12;
UPDATE medicines SET packaging_spec = 'Chai 60ml', units_per_pack = NULL, blisters_per_pack = NULL WHERE id = 13;
UPDATE medicines SET packaging_spec = 'Chai 250ml', units_per_pack = NULL, blisters_per_pack = NULL WHERE id = 14;
UPDATE medicines SET packaging_spec = 'Hộp 5 vỉ x 10 viên', units_per_pack = 50, blisters_per_pack = 5 WHERE id = 15;
UPDATE medicines SET packaging_spec = 'Hộp 20 gói bột pha', units_per_pack = 20, blisters_per_pack = NULL WHERE id = 16;
UPDATE medicines SET packaging_spec = 'Hộp 3 vỉ x 10 viên', units_per_pack = 30, blisters_per_pack = 3 WHERE id = 17;
UPDATE medicines SET packaging_spec = 'Hộp 3 vỉ x 10 viên', units_per_pack = 30, blisters_per_pack = 3 WHERE id = 18;
UPDATE medicines SET packaging_spec = 'Hộp 3 vỉ x 10 viên', units_per_pack = 30, blisters_per_pack = 3 WHERE id = 19;
UPDATE medicines SET packaging_spec = 'Hộp 3 vỉ x 10 viên', units_per_pack = 30, blisters_per_pack = 3 WHERE id = 20;
UPDATE medicines SET packaging_spec = 'Chai 10ml', units_per_pack = NULL, blisters_per_pack = NULL WHERE id = 21;
UPDATE medicines SET packaging_spec = 'Chai xịt 120 liều', units_per_pack = NULL, blisters_per_pack = NULL WHERE id = 22;
UPDATE medicines SET packaging_spec = 'Hộp 2 vỉ x 7 viên', units_per_pack = 14, blisters_per_pack = 2 WHERE id = 23;
UPDATE medicines SET packaging_spec = 'Bình xịt 200 liều', units_per_pack = NULL, blisters_per_pack = NULL WHERE id = 24;
