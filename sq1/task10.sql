-- Task 10, ex. 2*
WITH Craftsdwarves_Stats AS (
    SELECT
        wc.dwarf_id,
        wc.workshop_id,
        wc.assignment_date,
        COALESCE(sl.skill_levels, 0) AS skill_levels,
        COALESCE(pv.produced_value, 0) AS produced_value,
        COALESCE(pv.produced_quantity, 0) AS produced_quantity,
        COALESCE(ROUND(pv.produced_value::DECIMAL /
            NULLIF(pv.produced_quantity, 0), 2), 0) AS avg_quality,
        dd.work_days,
        dd.days_at_workshop
    FROM
        Workshop_Craftsdwarves wc
    LEFT JOIN (
            SELECT ds.dwarf_id, SUM(ds.level) AS skill_levels
            FROM Dwarf_Skills ds
            GROUP BY ds.dwarf_id
        ) sl ON sl.dwarf_id = wc.dwarf_id
    LEFT JOIN (
            SELECT wc2.workshop_id, wc2.dwarf_id,
                SUM(wp.quantity * p.value) AS produced_value,
                SUM(wp.quantity) AS produced_quantity
            FROM Workshop_Craftsdwarves wc2
            JOIN Workshop_products wp ON wp.workshop_id = wc2.workshop_id
                AND wp.production_date >= wc2.assignment_date
            JOIN Products p ON p.product_id = wp.product_id
                AND p.created_by = wc2.dwarf_id
            GROUP BY wc2.workshop_id, wc2.dwarf_id
        ) pv ON pv.workshop_id = wc.workshop_id
            AND pv.dwarf_id = wc.dwarf_id
    LEFT JOIN (
            SELECT wc.workshop_id, wc.dwarf_id,
                COALESCE(SUM(EXTRACT (DAY FROM (da.end_date - da.start_date))), 0) AS work_days,
                COALESCE(EXTRACT (DAY FROM (MAX(da.end_date) - wc.assignment_date)), 0) AS days_at_workshop
            FROM Workshop_Craftsdwarves wc
            LEFT JOIN Dwarf_Assignments da ON da.dwarf_id = wc.dwarf_id
                AND da.start_date >= wc.assignment_date
                AND da.end_date IS NOT NULL
            GROUP BY wc.workshop_id, wc.dwarf_id, wc.assignment_date
        ) dd ON dd.workshop_id = wc.workshop_id
            AND dd.dwarf_id = wc.dwarf_id
),
Workshop_Stats AS (
    SELECT
        w.workshop_id,
        w.name AS workshop_name,
        w.type AS workshop_type,
        COALESCE(nd.num_dwarves, 0) AS num_craftsdwarves,
        COALESCE(np.num_products, 0) AS total_quantity_produced,
        COALESCE(np.production_value, 0) AS total_production_value,
        COALESCE(nm.num_materials, 0) AS total_materials_used,
        COALESCE(ns.num_skill_levels, 0) AS total_skill_levels
    FROM
        Workshops w
    LEFT JOIN (
            SELECT wc.workshop_id, COUNT(wc.dwarf_id) AS num_dwarves
            FROM Workshop_Craftsdwarves wc
            GROUP BY wc.workshop_id
        ) nd ON nd.workshop_id = w.workshop_id
    LEFT JOIN (
            SELECT wp.workshop_id, SUM(wp.quantity) AS num_products,
                SUM(wp.quantity * p.value) AS production_value
            FROM Workshop_Products wp
            JOIN Products p ON p.product_id = wp.product_id
            GROUP BY wp.workshop_id
        ) np ON np.workshop_id = w.workshop_id
    LEFT JOIN (
            SELECT wm.workshop_id, SUM(wm.quantity) AS num_materials
            FROM Workshop_Materials wm
            WHERE wm.is_input
            GROUP BY wm.workshop_id
        ) nm ON nm.workshop_id = w.workshop_id
    LEFT JOIN (
            SELECT cs.workshop_id, SUM(cs.skill_levels) AS num_skill_levels
            FROM Craftsdwarves_Stats cs
            GROUP BY cs.workshop_id
        ) ns ON ns.workshop_id = w.workshop_id
),
Workshop_Utilization AS (
    SELECT
        w.workshop_id,
        COALESCE(SUM(cs.work_days), 0) AS total_work_days,
        COALESCE(SUM(cs.days_at_workshop), 0) AS total_days_at_workshop,
        COALESCE(ROUND(SUM(cs.produced_quantity::DECIMAL /
            NULLIF(cs.days_at_workshop, 0)), 2), 0) AS daily_production_rate
    FROM
        Workshops w
    LEFT JOIN
        Craftsdwarves_Stats cs ON cs.workshop_id = w.workshop_id
    GROUP BY
        w.workshop_id
),
Skill_And_Product_Quality AS (
    SELECT var.workshop_id,
        -- Formula of the correlation coefficient
        ( (n.n * SUM(var.x * var.y) - SUM(var.x) * SUM(var.y))::DECIMAL /
        NULLIF(SQRT((n.n * SUM(POWER(var.x, 2)) - POWER(SUM(var.x), 2)) *
        (n.n * SUM(POWER(var.y, 2)) - POWER(SUM(var.y), 2))), 0) ) AS correlation
    FROM (
            SELECT workshop_id, skill_levels AS x, avg_quality AS y
            FROM Craftsdwarves_Stats
        ) var
    JOIN (
            SELECT workshop_id, COUNT(dwarf_id) AS n
            FROM Craftsdwarves_Stats
            GROUP BY workshop_id
        ) n ON n.workshop_id = var.workshop_id
    GROUP BY var.workshop_id, n.n
)
SELECT
    ws.workshop_id,
    ws.workshop_name,
    ws.workshop_type,
    ws.num_craftsdwarves,
    ws.total_quantity_produced,
    ws.total_production_value,

    wu.daily_production_rate,
    COALESCE(ROUND(ws.total_production_value::DECIMAL /
        NULLIF(ws.total_materials_used, 0), 2), 0) AS value_per_material_unit,
    COALESCE(ROUND(wu.total_work_days::DECIMAL /
        NULLIF(wu.total_days_at_workshop, 0) * 100, 2), 0) as workshop_utilization_percent,

    COALESCE(ROUND(ws.total_quantity_produced::DECIMAL /
        NULLIF(ws.total_materials_used, 0), 2), 0) AS material_conversion_ratio,

    COALESCE(ROUND(ws.total_skill_levels::DECIMAL /
        NULLIF(ws.num_craftsdwarves, 0), 2), 0) AS average_craftsdwarf_skill,

    COALESCE(ROUND(spq.correlation, 2), 0) AS skill_quality_correlation,

    JSON_OBJECT(
        'craftsdwarf_ids', (
            SELECT JSON_ARRAYAGG(wc.dwarf_id)
            FROM Workshop_Craftsdwarves wc
            WHERE wc.workshop_id = ws.workshop_id
        ),
        'product_ids', (
            SELECT JSON_ARRAYAGG(wp.product_id)
            FROM Workshop_Products wp
            WHERE wp.workshop_id = ws.workshop_id
        ),
        'material_ids', (
            SELECT JSON_ARRAYAGG(wm.material_id)
            FROM Workshop_Materials wm
            WHERE wm.workshop_id = ws.workshop_id
        ),
        'project_ids', (
            SELECT JSON_ARRAYAGG(p.project_id)
            FROM Projects p
            WHERE p.workshop_id = ws.workshop_id
        )
    ) AS related_entities
FROM
    Workshop_Stats ws
JOIN
    Workshop_Utilization wu ON wu.workshop_id = ws.workshop_id
LEFT JOIN
    Skill_And_Product_Quality spq ON spq.workshop_id = ws.workshop_id
ORDER BY
    ws.workshop_id
