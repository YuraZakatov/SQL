/* Проект «Секреты Тёмнолесья»
 * Цель проекта: изучить влияние характеристик игроков и их игровых персонажей 
 * на покупку внутриигровой валюты «райские лепестки», а также оценить 
 * активность игроков при совершении внутриигровых покупок
 * 
 * Автор: Закатов Ю.Н. 
*/

-- Часть 1. Исследовательский анализ данных
-- Задача 1. Исследование доли платящих игроков

-- 1.1. Доля платящих пользователей по всем данным:

SELECT
	COUNT(id) AS all_gamers, -- вычисляем общее количество игроков, зарегистрированных в игре
	(SELECT
		COUNT(id) 
	FROM fantasy.users
	WHERE payer = 1) AS pay_gamers, -- вычисляем количество платящих игроков
	ROUND(AVG(payer), 3) AS part_pay_gamers -- вычисляем долю платящих игроков от общего количества пользователей, зарегистрированных в игре
FROM fantasy.users;

-- 1.2. Доля платящих пользователей в разрезе расы персонажа:

WITH t1 AS (
	SELECT
		race_id,
		COUNT(id) AS all_gamers -- вычисляем общее количество игроков в разрезе рассы персонажа
	FROM fantasy.users
	GROUP BY race_id
),
t2 AS (
	SELECT
		race_id,
		COUNT(id) AS pay_gamers -- вычисляем количество платящих игроков в разрезе рассы персонажа
	FROM fantasy.users
	WHERE payer = 1
	GROUP BY race_id
),
t3 AS (
	SELECT
		race_id,
		ROUND(AVG(payer), 3) AS part_pay_gamers -- вычисляем долю платящих игроков от общего количества пользователей
	FROM fantasy.users
	GROUP BY race_id
)
SELECT 		
	race.race,
	pay_gamers,
	all_gamers,
	part_pay_gamers
FROM fantasy.race 
JOIN t1 USING (race_id)
JOIN t2 USING (race_id)
JOIN t3 USING (race_id)
ORDER BY part_pay_gamers DESC;
/* Поскольку в каждом CTE рассчитывается по одному показателю, 
 * название CTE присвоил просто t1, t2, t3, т.к. по расчитываемому показателю понятно, 
 * за что отвечает это табличное выражение. */

-- Задача 2. Исследование внутриигровых покупок
-- 2.1. Статистические показатели по полю amount:

SELECT
	COUNT(transaction_id) AS all_transaction,
	SUM(amount) AS sum_amount,
	MIN(amount) AS min_amount,
	MAX(amount) AS max_amount,
	AVG(amount) AS avg_amount,
	PERCENTILE_DISC(0.5) WITHIN GROUP (ORDER BY amount) AS median_amount,
	STDDEV(amount) as stand_dev_amount
FROM fantasy.events; 

-- 2.2: Аномальные нулевые покупки:

WITH transaction_info AS (
	SELECT
		COUNT(transaction_id) AS all_transaction, -- вычисляем общее число покупок 
		(SELECT
		COUNT(amount) 
	FROM fantasy.events
	WHERE amount = 0) AS count_zero_cost -- вычисляем покупки с нулевой стоимостью
	FROM fantasy.events
	)
SELECT 	
	all_transaction,
	count_zero_cost,
	count_zero_cost::numeric / all_transaction AS part_zero_cost -- вычисляем долю покупок с нулевой стоимостью от общего числа покупок
FROM transaction_info;

-- 2.3: Сравнительный анализ активности платящих и неплатящих игроков:

WITH transaction_stats AS (
	SELECT
		payer,
		users.id AS user_id,
		COUNT(transaction_id) AS total_transactions, -- вычисляем количество покупок для каждого пользователя
		SUM(amount) AS total_amount -- вычисляем суммарнкую стоимость покупок для каждого пользователя
	FROM fantasy.users
	JOIN fantasy.events USING (id)
	WHERE amount > 0
	GROUP BY payer, users.id
	)
SELECT 
	CASE 	
		WHEN payer = 1 THEN 'Платящий игрок'
		WHEN payer = 0 THEN 'Не платящий игрок'
	END AS type_users, -- разбиваем пользователей на группы
	COUNT(user_id) AS all_users, -- вычисляем количество пользователей в каждой группе
	ROUND(AVG(total_transactions), 2) AS avg_transactions, -- вычисляем среднее количество покупок на одного игрока
	ROUND(AVG(total_amount)::numeric, 2) AS avg_amount -- вычисляем среднюю суммарную стоимость покупок на одного игрока
FROM transaction_stats 
GROUP BY type_users;

-- 2.4: Популярные эпические предметы:

WITH t1 AS (
	SELECT 
		COUNT(DISTINCT id) AS all_pay_users,
		COUNT(transaction_id) AS all_transaction
	FROM fantasy.events
	WHERE amount > 0
)
SELECT 	
	DISTINCT item_code,
	COUNT(transaction_id) AS count_transaction, -- вычисляем общее количество внутриигровых продаж в разрезе предмета
	COUNT(DISTINCT id) AS count_users, -- вычисляем количество игроков, которые хотя бы раз покупали конкретный предмет
	ROUND(COUNT(transaction_id)::numeric / (SELECT all_transaction FROM t1), 4) AS part_of_transaction, -- вычисляем долю продаж каждого предмета от всех продаж
	ROUND(COUNT(DISTINCT id)::numeric / (SELECT all_pay_users FROM t1), 4) AS part_of_users -- вычисляем долю игроков, которые хотя бы раз покупали конкретный предмет
FROM fantasy.events 
WHERE amount > 0
GROUP BY item_code
ORDER BY count_transaction DESC;

-- Часть 2. Решение ad hoc-задач
-- Задача 1. Зависимость активности игроков от расы персонажа:

WITH t1 AS (
	SELECT 
		COUNT(DISTINCT id) AS all_pay_users,
		COUNT(transaction_id) AS all_transaction
	FROM fantasy.events
	WHERE amount > 0
)
SELECT 	
	DISTINCT item_code,
	COUNT(transaction_id) AS count_transaction, -- вычисляем общее количество внутриигровых продаж в разрезе предмета
	COUNT(DISTINCT id) AS count_users, -- вычисляем количество игроков, которые хотя бы раз покупали конкретный предмет
	ROUND(COUNT(transaction_id)::numeric / (SELECT all_transaction FROM t1), 4) AS part_of_transaction, -- вычисляем долю продаж каждого предмета от всех продаж
	ROUND(COUNT(DISTINCT id)::numeric / (SELECT all_pay_users FROM t1), 4) AS part_of_users -- вычисляем долю игроков, которые хотя бы раз покупали конкретный предмет
FROM fantasy.events 
WHERE amount > 0
GROUP BY item_code
ORDER BY count_transaction DESC;


WITH race_count_users AS (
	SELECT 	
		race_id,
		COUNT(id) AS count_users -- вычисляем общее количество зарегистрированных игроков в разрезе рассы
	FROM fantasy.users
	GROUP BY race_id
),
race_count_amount_users AS (
	SELECT 	
		race_id,
		COUNT(DISTINCT id) AS count_amount_users -- вычисляем общее количество игроков, которые совершают внутриигровые покупки в разрезе рассы
	FROM fantasy.users
	JOIN fantasy.events USING (id)
	WHERE amount > 0
	GROUP BY race_id
),
race_count_payer_users AS (
	SELECT 	
		race_id,
		COUNT(DISTINCT id) AS count_payer_users -- вычисляем общее количество платящих игроков в разрезе рассы
	FROM fantasy.users
	JOIN fantasy.events USING (id)
	WHERE payer = 1 AND amount > 0
	GROUP BY race_id
),
users_stats AS (
	SELECT
		race_id,
		COUNT(transaction_id) AS count_purchase, -- вычисляем общее количество покупок в разрезе рассы для дальнейших вычислений 
		SUM(amount) AS total_purchase, -- вычисляем общую сумму покупок в разрезе рассы для дальнейших вычислений
		ROUND(COUNT(transaction_id)::numeric / COUNT(DISTINCT id), 2) AS count_per_user, -- вычисляем среднее количество покупок на одного игрока
		ROUND(SUM(amount)::numeric / COUNT(DISTINCT id), 2) AS sum_per_user, -- вычисляем среднюю стоимость одной покупки на одного игрока
		ROUND(SUM(amount)::numeric / COUNT(transaction_id), 2) AS allsum_per_user -- вычисляем среднюю суммарную стоимость всех покупок на одного игрока
	FROM fantasy.users
	JOIN fantasy.events USING (id)
	JOIN race_count_users USING(race_id)
	JOIN race_count_amount_users USING(race_id)
	WHERE amount > 0
	GROUP BY race_id
)
SELECT
		race.race,
		count_users,
		count_amount_users,
		ROUND(count_amount_users::numeric / count_users, 3) AS part_count_amount_users, -- вычисляем долю игроков, которые совершают внутриигровые покупки от общего количества
		ROUND(count_payer_users::numeric / count_amount_users, 3) AS part_count_payer_users, -- вычисляем долю платящих игроков от количества игроков, которые совершили покупки
		count_per_user,
		sum_per_user,
		allsum_per_user
	FROM fantasy.users
	JOIN fantasy.events USING (id)
	JOIN fantasy.race USING(race_id)
	JOIN race_count_users USING(race_id)
	JOIN race_count_amount_users USING(race_id)
	JOIN race_count_payer_users USING(race_id)
	JOIN users_stats USING(race_id)
	GROUP BY 
		race, 
		count_users, 
		count_payer_users,
		count_amount_users,
		count_per_user,
		sum_per_user,
		allsum_per_user;


