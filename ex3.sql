-- 1. Tạo bảng lưu trữ lịch sử biến động giá
CREATE TABLE Price_Changes_Log (
    log_id INT AUTO_INCREMENT PRIMARY KEY,
    medicine_id INT NOT NULL,
    old_price DECIMAL(15, 2),
    new_price DECIMAL(15, 2),
    change_type VARCHAR(20),
    price_diff DECIMAL(15, 2),
    changed_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- 2. Tạo Trigger kiểm soát và ghi log
DELIMITER //

CREATE TRIGGER trg_after_medicine_price_update
BEFORE UPDATE ON Medicines
FOR EACH ROW
BEGIN
    -- Biến tạm để lưu thông tin tính toán
    DECLARE diff DECIMAL(15, 2);
    DECLARE type_label VARCHAR(20);

    -- Bước 1: Chặn nếu giá mới không hợp lệ (nghiệp vụ 3)
    IF NEW.price <= 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Lỗi: Giá thuốc mới không hợp lệ';
    END IF;

    -- Bước 2: Kiểm tra nếu có sự thay đổi về giá mới xử lý tiếp (nghiệp vụ 3)
    IF NEW.price <> OLD.price THEN
        
        -- Bước 3: Phân loại Tăng/Giảm và tính chênh lệch (nghiệp vụ 2)
        IF NEW.price > OLD.price THEN
            SET type_label = 'TĂNG GIÁ';
            SET diff = NEW.price - OLD.price;
        ELSE
            SET type_label = 'GIẢM GIÁ';
            SET diff = OLD.price - NEW.price;
        END IF;

        -- Bước 4: Lưu log vào bảng nhật ký
        INSERT INTO Price_Changes_Log (medicine_id, old_price, new_price, change_type, price_diff)
        VALUES (OLD.medicine_id, OLD.price, NEW.price, type_label, diff);
        
    END IF;
END //

DELIMITER ;

-- Giả sử có thuốc ID = 1 đang có giá 100.000

-- Case 1: Tăng giá hợp lệ
UPDATE Medicines SET price = 120000 WHERE medicine_id = 1;
-- Kết quả: Thành công. Log: TĂNG GIÁ, chênh lệch 20.000.

-- Case 2: Giảm giá hợp lệ
UPDATE Medicines SET price = 90000 WHERE medicine_id = 1;
-- Kết quả: Thành công. Log: GIẢM GIÁ, chênh lệch 30.000 (so với giá 120k trước đó).

-- Case 3: Cập nhật tồn kho (giá không đổi)
UPDATE Medicines SET stock_quantity = 500 WHERE medicine_id = 1;
-- Kết quả: Thành công. KHÔNG sinh ra bản ghi nào trong Price_Changes_Log.

-- Case 4: Nhập giá âm (Chặn lỗi)
UPDATE Medicines SET price = -5000 WHERE medicine_id = 1;
-- Kết quả: Hệ thống báo lỗi "Lỗi: Giá thuốc mới không hợp lệ" và dừng cập nhật.

-- Kiểm tra lại bảng Log
SELECT * FROM Price_Changes_Log;

    