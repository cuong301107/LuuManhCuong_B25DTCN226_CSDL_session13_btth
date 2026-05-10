-- phân tích : 
-- Để tự động hóa quy trình thanh toán ví trả trước, Trigger cần được kích hoạt trước khi dữ liệu dịch vụ được ghi vào bảng Service_Usages. 
-- Vì vậy, thời điểm phù hợp là BEFORE INSERT, nhằm đảm bảo hệ thống có thể kiểm tra trạng thái ví, kiểm tra số dư và gán giá dịch vụ trước
--  khi chấp nhận giao dịch.Trong quá trình xử lý, Trigger cần sử dụng một số biến cục bộ để lưu tạm dữ liệu tra cứu từ các bảng liên quan. 
--  Cụ thể, cần một biến để lưu giá dịch vụ, một biến để lưu số dư ví, và một biến để lưu trạng thái ví của bệnh nhân. Các biến này giúp Trigger 
--  đưa ra quyết định chính xác về việc cho phép hay từ chối giao dịch.Trigger sẽ lần lượt kiểm tra trạng thái ví và số dư. Nếu ví bị khóa hoặc 
--  không đủ tiền, giao dịch phải bị chặn ngay lập tức. Nếu mọi điều kiện đều hợp lệ, Trigger sẽ tự động gán giá dịch vụ vào bản ghi mới và trừ 
--  tiền trong ví, đảm bảo toàn bộ quy trình diễn ra tự động và an toàn.



DROP TRIGGER IF EXISTS AutoDeductWallet;
DELIMITER //

CREATE TRIGGER AutoDeductWallet
BEFORE INSERT ON Service_Usages
FOR EACH ROW
BEGIN
    DECLARE v_price DECIMAL(18,2);
    DECLARE v_balance DECIMAL(18,2);
    DECLARE v_status VARCHAR(20);

    -- 1. Lấy giá dịch vụ
    SELECT price INTO v_price
    FROM Services
    WHERE service_id = NEW.service_id;

    -- 2. Lấy thông tin ví
    SELECT balance, status INTO v_balance, v_status
    FROM Wallets
    WHERE patient_id = NEW.patient_id;

    -- 3. Chặn ví khóa
    IF v_status = 'Inactive' THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Thất bại: Ví trả trước đang bị khóa';
    END IF;

    -- 4. Chặn cháy ví
    IF v_balance < v_price THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Thất bại: Số dư ví không đủ để thanh toán';
    END IF;

    -- 5. Gán giá dịch vụ vào actual_price
    SET NEW.actual_price = v_price;

    -- 6. Trừ tiền ví
    UPDATE Wallets
    SET balance = balance - v_price
    WHERE patient_id = NEW.patient_id;

END //

DELIMITER ;
