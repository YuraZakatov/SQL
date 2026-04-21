-- Задача 1. Время активности объявлений
-- Определим аномальные значения (выбросы) по значению перцентилей:
WITH limits AS (
    SELECT  
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY total_area) AS total_area_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY rooms) AS rooms_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY balcony) AS balcony_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY ceiling_height) AS ceiling_height_limit_h,
        PERCENTILE_DISC(0.01) WITHIN GROUP (ORDER BY ceiling_height) AS ceiling_height_limit_l
    FROM real_estate.flats     
),
-- Найдём id объявлений, которые не содержат выбросы:
filtered_id AS(
    SELECT id
    FROM real_estate.flats  
    WHERE 
        total_area < (SELECT total_area_limit FROM limits)
        AND (rooms < (SELECT rooms_limit FROM limits) OR rooms IS NULL)
        AND (balcony < (SELECT balcony_limit FROM limits) OR balcony IS NULL)
        AND ((ceiling_height < (SELECT ceiling_height_limit_h FROM limits)
            AND ceiling_height > (SELECT ceiling_height_limit_l FROM limits)) OR ceiling_height IS NULL)
),
-- Выведем объявления без выбросов:
flats_filtered AS (
	SELECT *
	FROM real_estate.flats
	WHERE id IN (SELECT * FROM filtered_id)
),
-- Категоризируем объявления:
flats_category AS (
	SELECT
		*,
		CASE 	
			WHEN city = 'Санкт-Петербург' THEN 'Санкт-Петербург'
			ELSE 'ЛенОбл'
		END AS region, 
		CASE 	
			WHEN days_exposition BETWEEN 1 AND 30 THEN 'до месяца'
			WHEN days_exposition BETWEEN 31 AND 90 THEN 'до трех месяцев'
			WHEN days_exposition BETWEEN 91 AND 180 THEN 'до полугода'
			WHEN days_exposition > 180 THEN 'более полугода'
			ELSE 'нет информации'
		END AS segment,
		last_price / total_area AS price_metre -- цена за квадратный метр
	FROM real_estate.flats
	LEFT JOIN real_estate.advertisement USING (id)
	LEFT JOIN real_estate.city USING (city_id)
	WHERE id IN (SELECT id FROM filtered_id) AND type_id = 'F8EM'
)
SELECT 
	region,
	segment,
	COUNT(*) AS all_ads,
	ROUND((COUNT(*)::numeric / SUM(COUNT(*)) OVER (PARTITION BY region)), 2) AS part_of_all_ads, -- доля от общего количества объявлений
	ROUND((SELECT COUNT(*) FROM flats_category WHERE is_apartment = 1) / COUNT(*)::NUMERIC, 3) AS part_of_apartment, -- доля аппартаментов среди объявлений
	ROUND(AVG(price_metre::NUMERIC)) AS avg_price_metre, -- средняя стоимость квадратного метра
	ROUND(AVG(total_area::NUMERIC), 2) AS avg_area, -- средняя общая площадь недвижимости
	PERCENTILE_DISC (0.5) WITHIN GROUP (ORDER BY rooms) AS mediana_rooms,
    PERCENTILE_DISC (0.5) WITHIN GROUP (ORDER BY balcony) AS mediana_balcony,
    PERCENTILE_DISC (0.5) WITHIN GROUP (ORDER BY floor) AS mediana_floors,
    ROUND(AVG(ceiling_height::NUMERIC), 2) AS avg_ceiling_height,  -- средняя высотаа потолка недвижимости
    ROUND((SELECT COUNT(*) FROM flats_category WHERE rooms = 0) / COUNT(*)::NUMERIC, 3) AS part_of_studio, -- доля студий среди объявлений
    ROUND((SELECT COUNT(*) FROM flats_category WHERE open_plan = 1) / COUNT(*)::NUMERIC, 3) AS part_of_openspace, -- доля квартир с открытой планировкой среди объявлений
    ROUND(AVG(airports_nearest::NUMERIC), 2) AS avg_airports_nearest, -- среднее расстояние до ближайшего аэропорта
    PERCENTILE_DISC (0.5) WITHIN GROUP (ORDER BY parks_around3000) AS mediana_parks_around3000,
    PERCENTILE_DISC (0.5) WITHIN GROUP (ORDER BY ponds_around3000) AS mediana_ponds_around3000
FROM flats_category
WHERE date_trunc('year', first_day_exposition) BETWEEN '2015-01-01' AND '2018-12-31' -- добавляем фильтрацию результатов только по полным годам статистики (с 2015 по 2018 годы)
GROUP BY region, segment
ORDER BY region DESC, all_ads DESC;



-- Задача 2. Сезонность объявлений
-- Определим аномальные значения (выбросы) по значению перцентилей:
set lc_time = 'ru_RU';
WITH limits AS (
    SELECT  
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY total_area) AS total_area_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY rooms) AS rooms_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY balcony) AS balcony_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY ceiling_height) AS ceiling_height_limit_h,
        PERCENTILE_DISC(0.01) WITHIN GROUP (ORDER BY ceiling_height) AS ceiling_height_limit_l
    FROM real_estate.flats     
),
-- Найдём id объявлений, которые не содержат выбросы:
filtered_id AS(
    SELECT id
    FROM real_estate.flats  
    WHERE 
        total_area < (SELECT total_area_limit FROM limits)
        AND (rooms < (SELECT rooms_limit FROM limits) OR rooms IS NULL)
        AND (balcony < (SELECT balcony_limit FROM limits) OR balcony IS NULL)
        AND ((ceiling_height < (SELECT ceiling_height_limit_h FROM limits)
            AND ceiling_height > (SELECT ceiling_height_limit_l FROM limits)) OR ceiling_height IS NULL)
),
-- Выведем объявления без выбросов:
flats_filtered AS (
	SELECT *
	FROM real_estate.flats
	WHERE id IN (SELECT * FROM filtered_id)
),
-- подготавливам значения для расчетов
tab1 AS (
	SELECT
		TO_CHAR(first_day_exposition, 'TMmon') AS month,
		TO_CHAR(first_day_exposition::DATE + days_exposition::INTEGER, 'TMmon') AS month_2,
		advertisement.id,
	    total_area,
	    last_price / total_area AS price_metre, -- цена за квадратный метр 
	    EXTRACT ('month' FROM first_day_exposition::DATE) AS start_month, -- выделяем месяц публикации объявления
	    EXTRACT ('month' FROM first_day_exposition::DATE + days_exposition::INTEGER) AS end_month -- выделяем месящ снятия объявления
	 FROM real_estate.flats
	 JOIN real_estate.advertisement ON advertisement.id = flats.id
	 WHERE flats.id IN (SELECT id FROM filtered_id) AND type_id = 'F8EM' AND date_trunc('year', first_day_exposition) BETWEEN '2015-01-01' AND '2018-12-31'
),
-- статистика по месяцу старта публикации
start_month_stats AS (            
	SELECT 
		start_month AS month_number,
		month,
		COUNT(id) AS all_ads, 
		ROUND(COUNT(id)::numeric / (SELECT COUNT(id) FROM tab1), 3) AS part_of_all_ads,
		ROUND(AVG(price_metre)::numeric, 2) AS avg_price_metre,
		ROUND(AVG(total_area)::numeric, 2) AS avg_total_area
	FROM tab1
	GROUP BY start_month, month
	ORDER BY start_month
),
-- статистика по месяцу снятия публикации
end_month_stats AS (            
	SELECT 
		end_month AS month_number,
		month_2 AS month,
		COUNT (id) AS all_ads,
		ROUND(COUNT(id)::numeric / (SELECT COUNT(id) FROM tab1 WHERE end_month IS NOT NULL), 3) AS part_of_all_ads,
		ROUND(AVG(price_metre)::numeric, 2) AS avg_price_metre,
		ROUND(AVG(total_area)::numeric, 2) AS avg_total_area
	FROM tab1
	WHERE end_month IS NOT NULL
	GROUP BY end_month, month_2
	ORDER BY end_month
)
SELECT 
	'Продавцы активны' AS type, 
	month,
	all_ads,
	part_of_all_ads,
	avg_price_metre,
	avg_total_area,
	RANK() OVER (ORDER BY all_ads DESC) AS rank_month
FROM start_month_stats
UNION ALL
SELECT 
	'Покупатели активны' AS type, 
	month,
	all_ads,
	part_of_all_ads,
	avg_price_metre,
	avg_total_area,
	RANK() OVER (ORDER BY all_ads DESC) AS rank_month
FROM end_month_stats;



-- Задача 3. Анализ рынка недвижимости Ленобласти
-- Определим аномальные значения (выбросы) по значению перцентилей:
WITH limits AS (
    SELECT  
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY total_area) AS total_area_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY rooms) AS rooms_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY balcony) AS balcony_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY ceiling_height) AS ceiling_height_limit_h,
        PERCENTILE_DISC(0.01) WITHIN GROUP (ORDER BY ceiling_height) AS ceiling_height_limit_l
    FROM real_estate.flats     
),
-- Найдём id объявлений, которые не содержат выбросы:
filtered_id AS(
    SELECT id
    FROM real_estate.flats  
    WHERE 
        total_area < (SELECT total_area_limit FROM limits)
        AND (rooms < (SELECT rooms_limit FROM limits) OR rooms IS NULL)
        AND (balcony < (SELECT balcony_limit FROM limits) OR balcony IS NULL)
        AND ((ceiling_height < (SELECT ceiling_height_limit_h FROM limits)
            AND ceiling_height > (SELECT ceiling_height_limit_l FROM limits)) OR ceiling_height IS NULL)
),
-- Выведем объявления без выбросов:
flats_filtered AS (
	SELECT *
	FROM real_estate.flats
	WHERE id IN (SELECT * FROM filtered_id)
)
SELECT
	city,
	type,
	COUNT(id) AS count_all_ads,
	ROUND(COUNT(id)::numeric / (SELECT COUNT(id) FROM flats_filtered WHERE city_id <> '6X8I'), 3) AS part_of_all_ads, 
	COUNT(days_exposition) AS off_ads, -- количество снятых с публикации объявлений
	ROUND(COUNT(days_exposition)::numeric / COUNT(id), 3) AS part_of_off_ads, -- доля снятых с публикации объявлений
	ROUND(AVG(total_area)::numeric, 2) AS avg_area,
	ROUND(AVG(last_price / total_area)::numeric, 2) AS avg_price_metre,
	ROUND(AVG(days_exposition)::numeric, 2) AS avg_days_exposition -- среднее время нахождения объявления на сайте
FROM flats_filtered
LEFT JOIN real_estate.city USING (city_id)
LEFT JOIN real_estate.advertisement USING (id)
LEFT JOIN real_estate.type USING (type_id)
WHERE city_id <> '6X8I' -- исключаем из выборки город Санкт-Петербург
GROUP BY city, TYPE
ORDER BY count_all_ads DESC 
LIMIT 16;

