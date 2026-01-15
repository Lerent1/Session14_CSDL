drop database if exists social_network;
create database social_network;
use social_network;

create table users (
    user_id int auto_increment primary key,
    username varchar(50) not null,
    posts_count int default 0
);

create table posts (
    post_id int auto_increment primary key,
    user_id int not null,
    content text not null,
    created_at datetime default current_timestamp,
    foreign key (user_id) references users(user_id)
);

create table likes (
    like_id int auto_increment primary key,
    post_id int not null,
    user_id int not null,
    foreign key (post_id) references posts(post_id),
    foreign key (user_id) references users(user_id),
    unique key unique_like (post_id, user_id)
);

create table followers (
    follower_id int not null,
    followed_id int not null,
    primary key (follower_id, followed_id),
    foreign key (follower_id) references users(user_id),
    foreign key (followed_id) references users(user_id)
);

create table follow_log (
    log_id int auto_increment primary key,
    follower_id int,
    followed_id int,
    error_message varchar(255),
    log_time datetime default current_timestamp
);

create table comments (
    comment_id int auto_increment primary key,
    post_id int not null,
    user_id int not null,
    content text not null,
    created_at datetime default current_timestamp,
    foreign key (post_id) references posts(post_id),
    foreign key (user_id) references users(user_id)
);

create table friend_requests (
    request_id int auto_increment primary key,
    from_user_id int,
    to_user_id int,
    status enum('pending','accepted','rejected') default 'pending',
    foreign key (from_user_id) references users(user_id),
    foreign key (to_user_id) references users(user_id)
);

create table friends (
    user_id int,
    friend_id int,
    primary key (user_id, friend_id),
    foreign key (user_id) references users(user_id),
    foreign key (friend_id) references users(user_id)
);

-- Bao01:
insert into users (username) values ('minh'), ('an');

start transaction;
insert into posts (user_id, content) values (1, 'bài viết đầu tiên của minh');
update users set posts_count = posts_count + 1 where user_id = 1;
commit;

start transaction;
insert into posts (user_id, content) values (999, 'bài viết gây lỗi');
update users set posts_count = posts_count + 1 where user_id = 999;
rollback;

select * from users;
select * from posts;

-- Bai02:
alter table posts
add column likes_count int default 0;

start transaction;
insert into likes (post_id, user_id) values (1, 1);
update posts set likes_count = likes_count + 1 where post_id = 1;
commit;

start transaction;
insert into likes (post_id, user_id) values (1, 1);
update posts set likes_count = likes_count + 1 where post_id = 1;
rollback;

-- Bai03:
alter table users
add column following_count int default 0,
add column followers_count int default 0;

delimiter $$

create procedure sp_follow_user (
    in p_follower_id int,
    in p_followed_id int
)
proc: begin
    declare cnt int default 0;

    start transaction;

    select count(*) into cnt
    from users
    where user_id = p_follower_id;

    if cnt = 0 then
        insert into follow_log (follower_id, followed_id, error_message)
        values (p_follower_id, p_followed_id, 'follower không tồn tại');
        rollback;
        leave proc;
    end if;

    select count(*) into cnt
    from users
    where user_id = p_followed_id;

    if cnt = 0 then
        insert into follow_log (follower_id, followed_id, error_message)
        values (p_follower_id, p_followed_id, 'followed không tồn tại');
        rollback;
        leave proc;
    end if;

    if p_follower_id = p_followed_id then
        insert into follow_log (follower_id, followed_id, error_message)
        values (p_follower_id, p_followed_id, 'không thể tự follow chính mình');
        rollback;
        leave proc;
    end if;

    select count(*) into cnt
    from followers
    where follower_id = p_follower_id
      and followed_id = p_followed_id;

    if cnt > 0 then
        insert into follow_log (follower_id, followed_id, error_message)
        values (p_follower_id, p_followed_id, 'đã follow trước đó');
        rollback;
        leave proc;
    end if;

    insert into followers (follower_id, followed_id)
    values (p_follower_id, p_followed_id);

    update users
    set following_count = following_count + 1
    where user_id = p_follower_id;

    update users
    set followers_count = followers_count + 1
    where user_id = p_followed_id;

    commit;
end$$

delimiter ;


call sp_follow_user(1, 2);
call sp_follow_user(1, 2);
call sp_follow_user(1, 1);
select * from users;
select * from followers;
select * from follow_log;

-- Bai04:
alter table posts
add column comments_count int default 0;

delimiter $$
create procedure sp_post_comment (
    in p_post_id int,
    in p_user_id int,
    in p_content text
)
proc: begin
    start transaction;

    insert into comments (post_id, user_id, content)
    values (p_post_id, p_user_id, p_content);

    savepoint after_insert;

    update posts set comments_count = comments_count + 1
    where post_id = p_post_id;

    commit;
end$$
delimiter ;

call sp_post_comment(1, 1, 'bình luận đầu tiên');

delimiter $$
create procedure sp_post_comment_test_error (
    in p_post_id int,
    in p_user_id int,
    in p_content text
)
proc: begin
    start transaction;

    insert into comments (post_id, user_id, content)
    values (p_post_id, p_user_id, p_content);

    savepoint after_insert;

    update posts set comments_count = comments_count + 1
    where post_id = 9999;

    if row_count() = 0 then
        rollback to after_insert;
        rollback;
        leave proc;
    end if;

    commit;
end$$
delimiter ;

call sp_post_comment_test_error(1, 1, 'bình luận gây lỗi update');

select * from posts;
select * from comments;

-- Bai05
delimiter $$
create procedure sp_delete_post (
    in p_post_id int,
    in p_user_id int
)
proc: begin
    declare post_owner int;

    start transaction;

    select user_id into post_owner
    from posts
    where post_id = p_post_id;

    if post_owner is null or post_owner <> p_user_id then
        rollback;
        leave proc;
    end if;

    delete from likes where post_id = p_post_id;
    delete from comments where post_id = p_post_id;
    delete from posts where post_id = p_post_id;

    update users
    set posts_count = posts_count - 1
    where user_id = p_user_id;

    commit;
end$$
delimiter ;

call sp_delete_post(1, 1);
call sp_delete_post(1, 2);

-- Bai06:
alter table users
add column friends_count int default 0;

delimiter $$
create procedure sp_accept_friend_request (
    in p_request_id int,
    in p_to_user_id int
)
proc: begin
    declare v_from_user_id int;
    declare v_status varchar(20);
    declare cnt int default 0;

    set transaction isolation level repeatable read;
    start transaction;

    select from_user_id, status
    into v_from_user_id, v_status
    from friend_requests
    where request_id = p_request_id
      and to_user_id = p_to_user_id
    for update;

    if v_from_user_id is null or v_status <> 'pending' then
        rollback;
        leave proc;
    end if;

    select count(*) into cnt
    from friends
    where user_id = v_from_user_id
      and friend_id = p_to_user_id;

    if cnt > 0 then
        rollback;
        leave proc;
    end if;

    insert into friends (user_id, friend_id)
    values (v_from_user_id, p_to_user_id);

    insert into friends (user_id, friend_id)
    values (p_to_user_id, v_from_user_id);

    update users
    set friends_count = friends_count + 1
    where user_id in (v_from_user_id, p_to_user_id);

    update friend_requests
    set status = 'accepted'
    where request_id = p_request_id;

    commit;
end$$
delimiter ;

insert into friend_requests (from_user_id, to_user_id) values (1, 2);
call sp_accept_friend_request(1, 2);
call sp_accept_friend_request(1, 2);

select * from friend_requests;
select * from friends;
select user_id, friends_count from users;