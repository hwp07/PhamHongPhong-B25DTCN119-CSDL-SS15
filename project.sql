DROP DATABASE IF EXISTS mini_social_network;

CREATE DATABASE mini_social_network;

USE mini_social_network;

-- bảng users
CREATE TABLE users (
    user_id INT PRIMARY KEY AUTO_INCREMENT,
    username VARCHAR(50) UNIQUE NOT NULL,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- bảng posts
CREATE TABLE posts (
    post_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT,
    content TEXT NOT NULL,
    like_count INT DEFAULT 0,
    comment_count INT DEFAULT 0,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users (user_id)
);

-- fulltext search
CREATE FULLTEXT INDEX idx_posts_content ON posts (content);

-- bảng comments
CREATE TABLE comments (
    comment_id INT PRIMARY KEY AUTO_INCREMENT,
    post_id INT,
    user_id INT,
    content TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (post_id) REFERENCES posts (post_id),
    FOREIGN KEY (user_id) REFERENCES users (user_id)
);

-- bảng likes
CREATE TABLE likes (
    like_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT,
    post_id INT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (user_id, post_id),
    FOREIGN KEY (user_id) REFERENCES users (user_id),
    FOREIGN KEY (post_id) REFERENCES posts (post_id)
);

-- bảng friends
CREATE TABLE friends (
    friendship_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT,
    friend_id INT,
    status VARCHAR(20) DEFAULT 'pending',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users (user_id),
    FOREIGN KEY (friend_id) REFERENCES users (user_id)
);

-- bảng log
CREATE TABLE post_logs (
    log_id INT PRIMARY KEY AUTO_INCREMENT,
    post_id INT,
    post_content TEXT,
    deleted_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- users
INSERT INTO
    users (username, password, email)
VALUES (
        'alice',
        '123456',
        'alice@gmail.com'
    ),
    (
        'bob',
        '123456',
        'bob@gmail.com'
    ),
    (
        'charlie',
        '123456',
        'charlie@gmail.com'
    );

-- posts
INSERT INTO
    posts (user_id, content)
VALUES (1, 'Hello from Alice'),
    (2, 'Learning MySQL Trigger'),
    (
        3,
        'Database project is interesting'
    );

-- likes
INSERT INTO likes (user_id, post_id) VALUES (2, 1), (3, 1), (1, 2);

-- comments
INSERT INTO
    comments (post_id, user_id, content)
VALUES (1, 2, 'Nice post'),
    (1, 3, 'Very good'),
    (2, 1, 'Keep learning');

-- friends
INSERT INTO
    friends (user_id, friend_id, status)
VALUES 
    (1, 2, 'accepted'),
    (1, 3, 'pending');






-- đăng ký tài khoản
DELIMITER //
CREATE PROCEDURE sp_add_user (
    IN p_username VARCHAR(50),
    IN p_password VARCHAR(255),
    IN p_email VARCHAR(100)
) 
BEGIN
    -- kiểm tra sự tồn tại của username/email
    IF EXISTS (
        SELECT 1
        FROM users
        WHERE username = p_username OR email = p_email
    ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Username/email already exists!';
    END IF;

    INSERT INTO users (username, password, email)
    VALUES (
        p_username, 
        SHA2(p_password, 256),
        p_email
    );
END // 
DELIMITER ;


-- đăng bài viết
DELIMITER //
CREATE PROCEDURE sp_add_post(
    IN p_user_id INT,
    IN p_content TEXT
)
BEGIN
    INSERT INTO posts(user_id, content)
    VALUES(p_user_id, p_content);
END //
DELIMITER;


-- thích/hủy thích/cmt/hủy cmt
-- tăng 
DELIMITER //
CREATE TRIGGER tg_after_like_insert
AFTER INSERT ON likes
FOR EACH ROW
BEGIN
    UPDATE posts
    SET like_count = like_count + 1
    WHERE post_id = NEW.post_id;
END //
DELIMITER ;

-- giảm like
DELIMITER //
CREATE TRIGGER tg_after_like_delete
AFTER DELETE ON likes
FOR EACH ROW 
BEGIN
    UPDATE posts
    SET like_count =
        CASE 
            WHEN like_count > 0 THEN like_count - 1 
            ELSE  0
        END
    WHERE post_id = OLD.post_id;
END //
DELIMITER ;

-- tăng cmt
DELIMITER //
CREATE TRIGGER tg_after_comment_insert
AFTER INSERT ON comments
FOR EACH ROW
BEGIN
    UPDATE posts
    SET comment_count = comment_count + 1  
    WHERE post_id = NEW.post_id;
END //
DELIMITER;

-- giảm cmt
DELIMITER / /

CREATE TRIGGER tg_after_comment_delete
AFTER DELETE ON comments
FOR EACH ROW
BEGIN
    UPDATE posts
    SET comment_count =
        CASE
            WHEN comment_count > 0
            THEN comment_count - 1
            ELSE 0
        END
    WHERE post_id = OLD.post_id;
END //
DELIMITER;


-- kết bạn
DELIMITER //
CREATE TRIGGER tg_before_friend_insert
BEFORE INSERT
ON friends
FOR EACH ROW
BEGIN
    -- không cho tự kết bạn
    IF NEW.user_id = NEW.friend_id THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Không thể kết bạn với chính mình';
    END IF;

    -- kiểm tra trùng dữ liệu
    IF EXISTS (
        SELECT 1
        FROM friends
        WHERE user_id = NEW.user_id
          AND friend_id = NEW.friend_id
    ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Đã gửi yêu cầu kết bạn';
    END IF;

    -- kiểm tra đảo chiều
    IF EXISTS (
        SELECT 1
        FROM friends
        WHERE user_id = NEW.friend_id
          AND friend_id = NEW.user_id
    ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Đã là bạn ';
    END IF;
END //
DELIMITER;


-- chấp nhận kết bạn
DELIMITER //
CREATE PROCEDURE sp_accept_friend(
    IN p_user_id INT,
    IN p_friend_id INT
)
BEGIN
    UPDATE friends
    SET status = 'accepted'
    WHERE user_id = p_user_id
      AND friend_id = p_friend_id;
END //
DELIMITER;


-- hủy kết bạn
DELIMITER //
CREATE PROCEDURE sp_cancel_friend(
    IN p_user_id INT,
    IN p_friend_id INT
)
BEGIN
    DELETE FROM friends
    WHERE user_id = p_user_id
      AND friend_id = p_friend_id;
END //
DELIMITER;


-- khung nhìn hồ sơ
CREATE VIEW view_user_info AS
SELECT
    user_id,
    username,
    email,
    created_at
FROM users;


-- tìm kiếm
SELECT * FROM posts 
WHERE MATCH(content) -- chỉ định cột cần tìm kiếm
AGAINST ('mysql'); -- từ tìm kiếm liên quan

-- thống kee hoạt động
CREATE VIEW view_user_activity AS
SELECT
    u.user_id,
    u.username,
    COUNT(DISTINCT p.post_id) AS total_posts, -- đếm các giá trị không bị trùng lặp
    COALESCE(SUM(p.like_count), 0) AS total_likes, -- bỏ qua các giá trị NULL
    COALESCE(SUM(p.comment_count), 0) AS total_comments
FROM users u
    LEFT JOIN posts p ON u.user_id = p.user_id
GROUP BY
    u.user_id,
    u.username;

DELIMITER //
CREATE PROCEDURE sp_user_activity_report()
BEGIN
    SELECT 
        u.user_id,
        u.username,
        COUNT(DISTINCT p.post_id) AS total_posts,
        COALESCE(SUM(p.like_count), 0) AS total_likes,
        COALESCE(SUM(p.comment_count), 0) AS total_comments
    FROM users u

    LEFT JOIN posts p
    ON u.user_id = p.user_id

    LEFT JOIN likes l
    ON p.post_id = l.post_id

    LEFT JOIN comments c
    ON p.post_id = c.post_id

    GROUP BY u.user_id, u.username;
END //
DELIMITER;


-- gợi ý kết bạn
DELIMITER //
CREATE PROCEDURE sp_friend_suggestion(
    IN p_user_id INT
)
BEGIN
    -- tạo bảng tạm
    WITH mutual_friends AS (
        SELECT
            f2.friend_id AS suggested_friend,
            COUNT(*) AS mutual_count
        FROM friends f1
        JOIN friends f2
        ON f1.friend_id = f2.user_id
        WHERE f1.user_id = p_user_id
          AND f2.friend_id != p_user_id
        GROUP BY f2.friend_id
    )

    SELECT *
    FROM mutual_friends
    ORDER BY mutual_count DESC;
END //
DELIMITER;


-- xóa bài viết
DELIMITER //
CREATE PROCEDURE sp_delete_post(
    IN p_post_id INT
)
BEGIN
    START TRANSACTION;

    DELETE FROM likes
    WHERE post_id = p_post_id;

    DELETE FROM comments
    WHERE post_id = p_post_id;

    DELETE FROM posts
    WHERE post_id = p_post_id;

    COMMIT;
END //
DELIMITER;


-- xóa tài khoản
DELIMITER //
CREATE PROCEDURE sp_delete_user(
    IN p_user_id INT
)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
    END;

    START TRANSACTION;

    DELETE FROM likes
    WHERE user_id = p_user_id;

    DELETE FROM comments
    WHERE user_id = p_user_id;

    DELETE FROM friends
    WHERE user_id = p_user_id
       OR friend_id = p_user_id;

    DELETE FROM posts
    WHERE user_id = p_user_id;

    DELETE FROM users
    WHERE user_id = p_user_id;

    COMMIT;
END //
DELIMITER;