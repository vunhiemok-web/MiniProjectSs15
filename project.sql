
CREATE DATABASE IF NOT EXISTS social_network_db;
USE social_network_db;

CREATE TABLE users (
    user_id INT PRIMARY KEY AUTO_INCREMENT,
    username VARCHAR(50) NOT NULL UNIQUE,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE posts (
    post_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    content TEXT NOT NULL,
    like_count INT DEFAULT 0,
    comment_count INT DEFAULT 0,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (user_id) REFERENCES users(user_id)
);

CREATE TABLE comments (
    comment_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    post_id INT NOT NULL,
    content TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (user_id) REFERENCES users(user_id),
    FOREIGN KEY (post_id) REFERENCES posts(post_id)
);

CREATE TABLE likes (
    like_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    post_id INT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (user_id) REFERENCES users(user_id),
    FOREIGN KEY (post_id) REFERENCES posts(post_id),

    UNIQUE(user_id, post_id)
);

CREATE TABLE friends (
    friend_ship_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    friend_id INT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (user_id) REFERENCES users(user_id),
    FOREIGN KEY (friend_id) REFERENCES users(user_id)
);

ALTER TABLE posts
ADD FULLTEXT(content);

INSERT INTO users(username, password, email)
VALUES
('john', '123456', 'john@gmail.com'),
('anna', '123456', 'anna@gmail.com'),
('mike', '123456', 'mike@gmail.com');

INSERT INTO posts(user_id, content)
VALUES
(1, 'Hello everyone'),
(2, 'Learning MySQL Trigger'),
(3, 'Today is beautiful');

INSERT INTO likes(user_id, post_id)
VALUES
(1, 2),
(2, 1),
(3, 1);

INSERT INTO comments(user_id, post_id, content)
VALUES
(1, 1, 'Nice post'),
(2, 1, 'Very good'),
(3, 2, 'Great');

INSERT INTO friends(user_id, friend_id)
VALUES
(1, 2),
(2, 3);


CREATE VIEW view_user_info AS
SELECT
    user_id,
    username,
    email,
    created_at
FROM users;

DELIMITER $$

CREATE PROCEDURE sp_add_user(
    IN p_username VARCHAR(50),
    IN p_password VARCHAR(255),
    IN p_email VARCHAR(100)
)
BEGIN

    IF EXISTS (
        SELECT 1
        FROM users
        WHERE username = p_username
    ) THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Username already exists';

    ELSEIF EXISTS (
        SELECT 1
        FROM users
        WHERE email = p_email
    ) THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Email already exists';

    ELSE

        INSERT INTO users(username, password, email)
        VALUES(p_username, p_password, p_email);

    END IF;

END $$

DELIMITER ;


CALL sp_add_user('alex', '123456', 'alex@gmail.com');

DELIMITER $$

CREATE TRIGGER tg_after_like_insert
AFTER INSERT ON likes
FOR EACH ROW
BEGIN

    UPDATE posts
    SET like_count = like_count + 1
    WHERE post_id = NEW.post_id;

END $$

DELIMITER ;

DELIMITER $$

CREATE TRIGGER tg_after_like_delete
AFTER DELETE ON likes
FOR EACH ROW
BEGIN

    UPDATE posts
    SET like_count =
        CASE
            WHEN like_count > 0 THEN like_count - 1
            ELSE 0
        END
    WHERE post_id = OLD.post_id;

END $$

DELIMITER ;

DELIMITER $$

CREATE TRIGGER tg_after_comment_insert
AFTER INSERT ON comments
FOR EACH ROW
BEGIN

    UPDATE posts
    SET comment_count = comment_count + 1
    WHERE post_id = NEW.post_id;

END $$

DELIMITER ;

DELIMITER $$

CREATE TRIGGER tg_after_comment_delete
AFTER DELETE ON comments
FOR EACH ROW
BEGIN

    UPDATE posts
    SET comment_count =
        CASE
            WHEN comment_count > 0 THEN comment_count - 1
            ELSE 0
        END
    WHERE post_id = OLD.post_id;

END $$

DELIMITER ;

DELIMITER $$

CREATE PROCEDURE sp_user_activity_report()
BEGIN

    SELECT
        u.user_id,
        u.username,

        COUNT(DISTINCT p.post_id) AS total_posts,
        COUNT(DISTINCT l.like_id) AS total_likes,
        COUNT(DISTINCT c.comment_id) AS total_comments

    FROM users u

    LEFT JOIN posts p
        ON u.user_id = p.user_id

    LEFT JOIN likes l
        ON u.user_id = l.user_id

    LEFT JOIN comments c
        ON u.user_id = c.user_id

    GROUP BY
        u.user_id,
        u.username;

END $$

DELIMITER ;


CALL sp_user_activity_report();


DELIMITER $$

CREATE PROCEDURE sp_delete_user(
    IN p_user_id INT
)
BEGIN

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
    END;

    START TRANSACTION;

    -- Xóa likes
    DELETE FROM likes
    WHERE user_id = p_user_id
       OR post_id IN (
            SELECT post_id
            FROM posts
            WHERE user_id = p_user_id
       );

    -- Xóa comments
    DELETE FROM comments
    WHERE user_id = p_user_id
       OR post_id IN (
            SELECT post_id
            FROM posts
            WHERE user_id = p_user_id
       );

    -- Xóa friends
    DELETE FROM friends
    WHERE user_id = p_user_id
       OR friend_id = p_user_id;

    -- Xóa posts
    DELETE FROM posts
    WHERE user_id = p_user_id;

    -- Xóa user
    DELETE FROM users
    WHERE user_id = p_user_id;

    COMMIT;

END $$

DELIMITER ;


CALL sp_delete_user(1);

DELIMITER $$

CREATE TRIGGER tg_before_friend_insert
BEFORE INSERT ON friends
FOR EACH ROW
BEGIN

    -- Không được tự kết bạn
    IF NEW.user_id = NEW.friend_id THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Cannot add yourself as friend';

    END IF;

    -- Không được trùng dữ liệu
    IF EXISTS (
        SELECT 1
        FROM friends
        WHERE user_id = NEW.user_id
          AND friend_id = NEW.friend_id
    ) THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Friendship already exists';

    END IF;

    -- Không được đảo chiều
    IF EXISTS (
        SELECT 1
        FROM friends
        WHERE user_id = NEW.friend_id
          AND friend_id = NEW.user_id
    ) THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Reverse friendship already exists';

    END IF;

END $$

DELIMITER ;


INSERT INTO friends(user_id, friend_id)
VALUES(1, 1);

INSERT INTO friends(user_id, friend_id)
VALUES(1, 2);

INSERT INTO friends(user_id, friend_id)
VALUES(2, 1);


SELECT *
FROM posts
WHERE MATCH(content)
AGAINST('mysql');
